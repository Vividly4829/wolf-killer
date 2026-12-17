extends RefCounted
## The public certificate must match the out-of-band invite before opening
## the game TLS connection. Only the game transport handles authentication.
const Stream = preload("res://scripts/relay_stream.gd")
const TLS_NAME := "wolf-island.invalid"
var socket: WebSocketPeer
var listener: TCPServer
var link: RefCounted
var peer: WebSocketMultiplayerPeer
var fingerprint := ""
var error := ""
var deadline := 0

static func valid_endpoint(url: String) -> bool:
	var pattern:=RegEx.new()
	pattern.compile("^https://[a-z0-9][a-z0-9-]{0,61}[a-z0-9]\\.loca\\.lt$")
	var matched:=pattern.search(url)
	return matched!=null and matched.get_string()==url

func start(url: String,pin: String) -> void:
	if not valid_endpoint(url) or pin.length()!=64 or not pin.is_valid_hex_number(false):
		error="Invalid backup invite. Paste the complete invite from Player 1."
		return
	fingerprint=pin; deadline=Time.get_ticks_msec()+20000
	socket=WebSocketPeer.new()
	socket.inbound_buffer_size=1048576; socket.outbound_buffer_size=1048576
	socket.max_queued_packets=512
	if socket.connect_to_url(url.replace("https://","wss://"))!=OK:
		error="Could not connect to the backup relay."

func accept_certificate(pem: String) -> void:
	if pem.length()>8192 or pem.sha256_text()!=fingerprint:
		error="The host certificate does not match the invite. Request a fresh invite."
		return
	var cert:=X509Certificate.new()
	if cert.load_from_string(pem)!=OK:
		error="The host certificate could not be verified."
		return
	listener=TCPServer.new()
	if listener.listen(0,"127.0.0.1")!=OK:
		error="Could not open the local game connection."
		return
	peer=WebSocketMultiplayerPeer.new()
	peer.handshake_timeout=20
	var url:="wss://127.0.0.1:%d"%listener.get_local_port()
	if peer.create_client(url,TLSOptions.client(cert,TLS_NAME))!=OK:
		error="Could not start the secure game connection."

func poll() -> void:
	if not error.is_empty(): return
	if link:
		link.poll()
		if link.closed: error="Backup connection ended. Ask for the latest invite."
		return
	if Time.get_ticks_msec()>deadline:
		error="Backup timed out. Check for a free slot and ask for the latest invite."
		return
	socket.poll()
	match socket.get_ready_state():
		WebSocketPeer.STATE_CLOSED,WebSocketPeer.STATE_CLOSING:
			error="Backup relay is full or unavailable. Check with the host."
		WebSocketPeer.STATE_OPEN:
			if not listener and socket.get_available_packet_count()>0:
				var bytes:=socket.get_packet()
				if not socket.was_string_packet() or bytes.size()>8192:
					error="Invalid session certificate."
					return
				accept_certificate(bytes.get_string_from_utf8())
			if listener and listener.is_connection_available():
				var connection:=listener.take_connection()
				listener.stop(); listener=null
				link=Stream.new()
				link.start(socket,connection)

func stop() -> void:
	if listener: listener.stop()
	# Forward the game's WebSocket close before releasing the carrier.
	if peer and link and not link.closed and peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		peer.disconnect_peer(1)
		peer.poll()
		link.poll()
		socket.poll()
	if peer: peer.close()
	if link: link.close()
	elif socket: socket.close()
	link=null; listener=null; socket=null; peer=null
