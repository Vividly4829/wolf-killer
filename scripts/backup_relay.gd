extends RefCounted
## Public LocalTunnel WebSockets carry an inner, certificate-pinned TLS session.
## The relay sees the public certificate and TLS records, never the invite secret.
const Tunnel = preload("res://scripts/local_tunnel.gd")
const Stream = preload("res://scripts/relay_stream.gd")
const Guest = preload("res://scripts/relay_guest.gd")
const READY_TIMEOUT_MS := 55000
var tunnel: Node
var server: WebSocketMultiplayerPeer
var check: RefCounted
var links: Array[RefCounted] = []
var endpoint := ""
var fingerprint := ""
var error := ""
var deadline := 0
var port := 0
var certificate := ""
var keygen: Thread
var next_check := 0
var checked := false

func start(parent: Node,now: int) -> void:
	stop()
	error=""; deadline=now+READY_TIMEOUT_MS
	tunnel=Tunnel.new()
	parent.add_child(tunnel)
	tunnel.incoming.connect(accept_socket)
	tunnel.start()
	keygen=Thread.new()
	if keygen.start(create_identity)!=OK: error="Could not create a secure backup session."

static func create_identity() -> Dictionary:
	var crypto:=Crypto.new()
	var key:=crypto.generate_rsa(2048)
	if not key: return {}
	var cert:=crypto.generate_self_signed_certificate(key,"CN="+Guest.TLS_NAME+",O=Wolf Island,C=NO","20200101000000","20991231235959")
	if not cert: return {}
	# Godot 4.6.2 save_to_string() includes a C terminator in its UTF-8
	# decode. Export only the public certificate, dropping that terminator.
	var path:="user://session-"+crypto.generate_random_bytes(16).hex_encode()+".crt"
	if cert.save(path)!=OK: return {}
	var pem:=FileAccess.get_file_as_bytes(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	while not pem.is_empty() and pem[-1]==0: pem.resize(pem.size()-1)
	if pem.is_empty(): return {}
	return {"key":key,"cert":cert,"pem":pem.get_string_from_ascii()}

func open_server(identity: Dictionary) -> void:
	if identity.is_empty():
		error="Could not create a session certificate."
		return
	certificate=identity.pem
	fingerprint=certificate.sha256_text()
	var tls:=TLSOptions.server(identity.key,identity.cert)
	server=WebSocketMultiplayerPeer.new()
	server.handshake_timeout=20
	for attempt in 12:
		port=randi_range(30000,55000)
		if server.create_server(port,"127.0.0.1",tls)==OK: return
	error="Could not open the encrypted game listener."

func accept_socket(socket: WebSocketPeer) -> void:
	if not server or links.size()>=8 or socket.send_text(certificate)!=OK:
		socket.close()
		return
	var connection:=StreamPeerTCP.new()
	if connection.connect_to_host("127.0.0.1",port)!=OK:
		socket.close()
		return
	var link:=Stream.new()
	link.start(socket,connection)
	links.append(link)

func poll(now: int) -> void:
	if not tunnel or not error.is_empty(): return
	if keygen and not keygen.is_alive():
		open_server(keygen.wait_to_finish())
		keygen=null
	if not tunnel.error.is_empty():
		error=tunnel.error
		return
	for i in range(links.size()-1,-1,-1):
		links[i].poll()
		if links[i].closed: links.remove_at(i)
	if checked or not server: return
	# The existing listener stays in place until a complete TLS handshake
	# through the public endpoint reaches our second, ephemeral listener.
	server.poll()
	if now>deadline:
		error="Could not verify the backup relay. Retry hosting or use LAN / VPN."
		return
	if tunnel.endpoint.is_empty() or now<next_check: return
	if not check:
		check=Guest.new()
		check.start(tunnel.endpoint,fingerprint)
	check.poll()
	if check.peer:
		check.peer.poll()
		if check.peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
			var check_id: int=check.peer.get_unique_id()
			server.disconnect_peer(check_id,true)
			check.stop(); check=null
			checked=true; endpoint=tunnel.endpoint
			return
		if check.peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED:
			check.error="TLS check failed."
	if not check.error.is_empty():
		check.stop(); check=null; next_check=now+2000

func stop() -> void:
	if keygen and keygen.is_started(): keygen.wait_to_finish()
	keygen=null
	if check: check.stop(); check=null
	if is_instance_valid(tunnel):
		tunnel.stop(); tunnel.queue_free()
	tunnel=null
	for link in links: link.close()
	links.clear()
	if server: server.close()
	server=null; checked=false; next_check=0
	port=0; endpoint=""; certificate=""; fingerprint=""
