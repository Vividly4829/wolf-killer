extends SceneTree
const Bridge = preload("res://scripts/relay_stream.gd")
var failures:=0
class ThrottledBridge extends "res://scripts/relay_stream.gd":
	var tcp_calls:=0
	var socket_calls:=0
	func _write_tcp(data: PackedByteArray) -> Array:
		tcp_calls+=1
		if tcp_calls<=40 or tcp_calls%3==0: return [OK,0]
		return tcp.put_partial_data(data.slice(0,97))
	func _send_socket(data: PackedByteArray) -> Error:
		socket_calls+=1
		if socket_calls<=40: return ERR_BUSY
		return socket.send(data,WebSocketPeer.WRITE_MODE_BINARY)
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func fixture(throttled: bool=false) -> Dictionary:
	var websocket_server:=TCPServer.new(); var stream_server:=TCPServer.new()
	if websocket_server.listen(0,"127.0.0.1")!=OK or stream_server.listen(0,"127.0.0.1")!=OK: return {}
	var client:=WebSocketPeer.new(); var server:=WebSocketPeer.new()
	client.inbound_buffer_size=1048576; client.outbound_buffer_size=1048576; client.max_queued_packets=512
	server.inbound_buffer_size=1048576; server.outbound_buffer_size=1048576; server.max_queued_packets=512
	if client.connect_to_url("ws://127.0.0.1:%d"%websocket_server.get_local_port())!=OK: return {}
	var accepted:=false
	var until:=Time.get_ticks_msec()+3000
	while Time.get_ticks_msec()<until:
		client.poll()
		if not accepted and websocket_server.is_connection_available():
			server.accept_stream(websocket_server.take_connection()); accepted=true
		if accepted: server.poll()
		if client.get_ready_state()==WebSocketPeer.STATE_OPEN and server.get_ready_state()==WebSocketPeer.STATE_OPEN: break
		await process_frame
	if client.get_ready_state()!=WebSocketPeer.STATE_OPEN: return {}
	var upstream:=StreamPeerTCP.new()
	if upstream.connect_to_host("127.0.0.1",stream_server.get_local_port())!=OK: return {}
	var was_connecting:=upstream.get_status()==StreamPeerTCP.STATUS_CONNECTING
	var bridge=ThrottledBridge.new() if throttled else Bridge.new()
	bridge.start(server,upstream)
	var raw: StreamPeerTCP
	until=Time.get_ticks_msec()+3000
	while Time.get_ticks_msec()<until and raw==null:
		bridge.poll(); client.poll()
		if stream_server.is_connection_available(): raw=stream_server.take_connection()
		await process_frame
	websocket_server.stop(); stream_server.stop()
	if raw==null: bridge.close(); client.close(-1); return {}
	raw.set_no_delay(true)
	return {"bridge":bridge,"client":client,"raw":raw,"was_connecting":was_connecting}
func payload(length: int,salt: int) -> PackedByteArray:
	var bytes:=PackedByteArray(); bytes.resize(length)
	for i in length: bytes[i]=(i*37+(i/251)+salt)%256
	return bytes
func transfer(pair: Dictionary,count: int) -> Dictionary:
	var bridge=pair.bridge; var client: WebSocketPeer=pair.client; var raw: StreamPeerTCP=pair.raw
	var from_tcp:=payload(count+13,19); var from_ws:=payload(count,211)
	var tcp_sent:=0; var ws_sent:=0
	var tcp_received:=PackedByteArray(); var ws_received:=PackedByteArray()
	var binary_only:=true; var bounded:=true; var biggest_pending:=0; var longest_poll:=0
	var until:=Time.get_ticks_msec()+10000
	while Time.get_ticks_msec()<until and not bridge.closed and (tcp_received.size()<from_ws.size() or ws_received.size()<from_tcp.size()):
		raw.poll(); client.poll()
		if tcp_sent<from_tcp.size():
			var sent:=raw.put_partial_data(from_tcp.slice(tcp_sent,mini(tcp_sent+8192,from_tcp.size())))
			if sent[0]!=OK: break
			tcp_sent+=int(sent[1])
		if ws_sent<from_ws.size() and client.get_current_outbound_buffered_amount()<client.outbound_buffer_size-8192:
			var chunk:=from_ws.slice(ws_sent,mini(ws_sent+8192,from_ws.size()))
			if client.send(chunk,WebSocketPeer.WRITE_MODE_BINARY)==OK: ws_sent+=chunk.size()
		var start:=Time.get_ticks_usec(); bridge.poll(); longest_poll=maxi(longest_poll,Time.get_ticks_usec()-start)
		if bridge.closed: break
		biggest_pending=maxi(biggest_pending,bridge._to_tcp.size()+bridge._to_socket.size())
		bounded=bounded and bridge._to_tcp.size()<=Bridge.MAX_INBOUND_BYTES and bridge._to_socket.size()<=Bridge.CHUNK_BYTES and bridge.socket.get_current_outbound_buffered_amount()<=Bridge.MAX_OUTBOUND_BYTES
		raw.poll(); var ready:=raw.get_available_bytes()
		if ready>0:
			var data:=raw.get_partial_data(mini(ready,32768))
			if data[0]!=OK: break
			tcp_received.append_array(data[1])
		client.poll()
		while client.get_available_packet_count()>0:
			var data:=client.get_packet(); binary_only=binary_only and not client.was_string_packet(); ws_received.append_array(data)
		await process_frame
	return {"tcp_ok":tcp_received==from_ws,"ws_ok":ws_received==from_tcp,"binary":binary_only,"bounded":bounded,"pending":biggest_pending,"poll_us":longest_poll,"error":bridge.error}
func cleanup(pair: Dictionary) -> void:
	pair.bridge.close(); pair.client.close(-1); pair.raw.disconnect_from_host()
func run() -> void:
	var normal: Dictionary=await fixture()
	check(not normal.is_empty(),"Private loopback TCP and WebSocket endpoints open")
	if normal.is_empty(): quit(1); return
	check(normal.was_connecting and not normal.bridge.closed,"Bridge accepts an asynchronously connecting TCP socket")
	check(normal.bridge.socket.outbound_buffer_size==Bridge.MAX_OUTBOUND_BYTES,"Already-open WebSocket outbound buffering is bounded")
	var direct: Dictionary=await transfer(normal,524288)
	check(direct.tcp_ok and direct.ws_ok,"Bidirectional binary streams preserve all bytes and order across many frames")
	check(direct.binary and direct.bounded,"Forwarded frames stay binary and buffers remain bounded")
	normal.bridge.close(); normal.bridge.close(); normal.bridge.poll()
	check(normal.bridge.closed and normal.bridge.tcp==null and normal.bridge.socket==null and normal.bridge._to_tcp.is_empty() and normal.bridge._to_socket.is_empty(),"Close is idempotent and releases both peers and pending data")
	cleanup(normal)
	var limited: Dictionary=await fixture(true)
	check(not limited.is_empty(),"Loopback partial-write fixture opens")
	if limited.is_empty(): quit(1); return
	var partial: Dictionary=await transfer(limited,131071)
	check(partial.tcp_ok and partial.ws_ok,"Short TCP writes, zero-byte writes and busy WebSocket sends lose or duplicate no bytes")
	check(partial.bounded and partial.pending>0,"Stalled receivers apply bounded backpressure instead of accumulating unbounded queues")
	check(partial.poll_us<200000,"Poll returns promptly while either direction is blocked")
	cleanup(limited)
	var text_case: Dictionary=await fixture()
	text_case.client.send_text("unexpected plaintext")
	var until:=Time.get_ticks_msec()+2000
	while not text_case.bridge.closed and Time.get_ticks_msec()<until:
		text_case.client.poll(); text_case.bridge.poll(); await process_frame
	check(text_case.bridge.closed and "binary" in text_case.bridge.error,"Unexpected text frames abort the opaque binary bridge")
	cleanup(text_case)
	var tcp_case: Dictionary=await fixture(); tcp_case.raw.disconnect_from_host()
	until=Time.get_ticks_msec()+2000
	while not tcp_case.bridge.closed and Time.get_ticks_msec()<until: tcp_case.bridge.poll(); await process_frame
	check(tcp_case.bridge.closed and tcp_case.bridge.socket==null,"TCP disconnect closes and releases its WebSocket partner")
	cleanup(tcp_case)
	var ws_case: Dictionary=await fixture(); ws_case.client.close(-1)
	until=Time.get_ticks_msec()+2000
	while not ws_case.bridge.closed and Time.get_ticks_msec()<until: ws_case.bridge.poll(); await process_frame
	check(ws_case.bridge.closed and ws_case.bridge.tcp==null,"WebSocket disconnect closes and releases its TCP partner")
	cleanup(ws_case)
	var invalid:=Bridge.new(); invalid.start(null,null)
	check(invalid.closed and not invalid.error.is_empty(),"Invalid endpoints fail closed without retaining resources")
	print("RELAY_STREAM failures=",failures," direct_poll_us=",direct.poll_us," partial_poll_us=",partial.poll_us)
	quit(1 if failures else 0)
