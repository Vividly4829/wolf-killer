extends RefCounted
## Opaque byte transport. The owner supplies TLS and authenticates the endpoints.
## Configure the WebSocket's bounded inbound buffer before its handshake.
const CHUNK_BYTES := 16384
const MAX_INBOUND_BYTES := 1048576
const MAX_OUTBOUND_BYTES := 262144
const MAX_PACKETS := 4096
const OPERATIONS_PER_POLL := 16
var tcp: StreamPeerTCP
var socket: WebSocketPeer
var closed := true
var error := ""
var _to_tcp := PackedByteArray()
var _tcp_offset := 0
var _to_socket := PackedByteArray()
var _no_delay := false

func start(peer: WebSocketPeer,connection: StreamPeerTCP) -> void:
	close()
	socket=peer; tcp=connection; closed=false; error=""; _no_delay=false
	if socket==null or tcp==null or socket.get_ready_state()!=WebSocketPeer.STATE_OPEN:
		_fail("Relay requires an open WebSocket and a TCP connection."); return
	# Native inbound storage is allocated during the WebSocket handshake, so it
	# cannot be retroactively bounded here. Reject unsafe caller configuration.
	if socket.inbound_buffer_size<=0 or socket.inbound_buffer_size>MAX_INBOUND_BYTES or socket.max_queued_packets<=0 or socket.max_queued_packets>MAX_PACKETS:
		_fail("Relay WebSocket buffers exceed the supported bounds."); return
	socket.outbound_buffer_size=MAX_OUTBOUND_BYTES if socket.outbound_buffer_size<=0 else mini(socket.outbound_buffer_size,MAX_OUTBOUND_BYTES)
	if socket.get_current_outbound_buffered_amount()>socket.outbound_buffer_size:
		_fail("Relay WebSocket already exceeds its outbound buffer limit."); return
	socket.set_no_delay(true)
	if tcp.get_status() not in [StreamPeerTCP.STATUS_CONNECTING,StreamPeerTCP.STATUS_CONNECTED]:
		_fail("Relay TCP connection is not connecting or connected.")

func poll() -> void:
	if closed: return
	tcp.poll()
	var state:=tcp.get_status()
	if state not in [StreamPeerTCP.STATUS_CONNECTING,StreamPeerTCP.STATUS_CONNECTED]:
		_fail("Relay TCP connection closed."); return
	socket.poll()
	if socket.get_ready_state()!=WebSocketPeer.STATE_OPEN:
		_fail("Relay WebSocket closed."); return
	if state==StreamPeerTCP.STATUS_CONNECTING: return
	if not _no_delay:
		tcp.set_no_delay(true); _no_delay=true
	# Each direction has its own bounded work budget, preventing a busy sender
	# from starving the other direction or monopolizing the game's frame.
	for operation in OPERATIONS_PER_POLL:
		if _to_tcp.is_empty():
			if socket.get_available_packet_count()==0: break
			_to_tcp=socket.get_packet(); _tcp_offset=0
			if socket.get_packet_error()!=OK or socket.was_string_packet():
				_fail("Relay accepts binary WebSocket messages only."); return
			if _to_tcp.size()>MAX_INBOUND_BYTES:
				_fail("Relay frame exceeds its buffer limit."); return
			if _to_tcp.is_empty(): continue
		var result:=_write_tcp(_to_tcp.slice(_tcp_offset,mini(_tcp_offset+CHUNK_BYTES,_to_tcp.size())))
		var code: int=result[0]
		var sent: int=result[1]
		if sent<0 or sent>mini(CHUNK_BYTES,_to_tcp.size()-_tcp_offset):
			_fail("Relay TCP returned an invalid write count."); return
		_tcp_offset+=sent
		if _tcp_offset==_to_tcp.size(): _to_tcp.clear(); _tcp_offset=0
		if code not in [OK,ERR_BUSY]:
			_fail("Relay TCP write failed: "+error_string(code)); return
		if code==ERR_BUSY or sent==0: break
	for operation in OPERATIONS_PER_POLL:
		if _to_socket.is_empty():
			var available:=tcp.get_available_bytes()
			var room:=socket.outbound_buffer_size-socket.get_current_outbound_buffered_amount()
			if available<=0 or room<=0: break
			var result:=tcp.get_partial_data(mini(CHUNK_BYTES,mini(available,room)))
			var code: int=result[0]
			if code not in [OK,ERR_BUSY]:
				_fail("Relay TCP read failed: "+error_string(code)); return
			_to_socket=result[1]
			if _to_socket.is_empty(): break
		if socket.get_current_outbound_buffered_amount()+_to_socket.size()>socket.outbound_buffer_size: break
		var code:=_send_socket(_to_socket)
		if code in [ERR_BUSY,ERR_OUT_OF_MEMORY]: break
		if code!=OK:
			_fail("Relay WebSocket write failed: "+error_string(code)); return
		_to_socket.clear()

func _write_tcp(data: PackedByteArray) -> Array:
	return tcp.put_partial_data(data)
func _send_socket(data: PackedByteArray) -> Error:
	return socket.send(data,WebSocketPeer.WRITE_MODE_BINARY)
func _fail(message: String) -> void:
	error=message; close()
func close() -> void:
	closed=true
	if tcp!=null: tcp.disconnect_from_host()
	if socket!=null: socket.close(-1)
	tcp=null; socket=null
	_to_tcp.clear(); _tcp_offset=0; _to_socket.clear(); _no_delay=false
