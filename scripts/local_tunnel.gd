extends Node
## LocalTunnel's public transport only. Its relay-to-host leg is raw TCP.
## Consumers MUST run authenticated, encrypted traffic inside these WebSockets.
## Protocol: https://github.com/localtunnel/localtunnel (MIT), Tunnel/Cluster.

signal incoming(socket: WebSocketPeer)

const CONTROL_URL := "https://localtunnel.me/?new"
const REMOTE_HOST := "localtunnel.me"
const MAX_CONNECTIONS := 5
const BUFFER_BYTES := 1024 * 1024
const CONNECT_TIMEOUT_MS := 15000
const HANDSHAKE_TIMEOUT_MS := 15000
const START_TIMEOUT_MS := 45000
const OUTAGE_TIMEOUT_MS := 30000
const MIN_RECONNECT_MS := 250
const MAX_RECONNECT_MS := 8000

var endpoint: String = ""
var error: String = ""
var _running := false
var _epoch := 0
var _request: HTTPRequest
var _attempts := 0
var _retry_at := 0
var _allocated_endpoint := ""
var _port := 0
var _capacity := 0
var _resolver := IP.RESOLVER_INVALID_ID
var _addresses := PackedStringArray()
var _address_index := 0
var _entries: Array[Dictionary] = []
# Accepted peers belong to the consumer, but still occupy a server tunnel slot.
var _accepted: Array[WeakRef] = []
var _started_at := 0
var _last_healthy_at := 0
var _next_connect_at := 0
var _retry_delay := MIN_RECONNECT_MS

func guest_limit() -> int:
	return _capacity

func _ready() -> void:
	set_process(_running)

func start() -> void:
	stop()
	error = ""
	_running = true
	_started_at = Time.get_ticks_msec()
	_last_healthy_at = _started_at
	set_process(true)
	_request_endpoint()

func _request_endpoint() -> void:
	_attempts += 1
	_retry_at = 0
	_request = HTTPRequest.new()
	_request.timeout = 10.0
	_request.max_redirects = 0
	_request.body_size_limit = 16384
	_request.use_threads = true
	add_child(_request)
	_request.request_completed.connect(_allocated.bind(_epoch), CONNECT_ONE_SHOT)
	if _request.request(CONTROL_URL, PackedStringArray(["Accept: application/json"])) != OK:
		_fail("Could not contact the independent relay.")

func stop() -> void:
	_epoch += 1
	_running = false
	_retry_at = 0
	_attempts = 0
	set_process(false)
	if is_instance_valid(_request):
		_request.cancel_request()
		_request.queue_free()
	_request = null
	if _resolver != IP.RESOLVER_INVALID_ID:
		IP.erase_resolve_item(_resolver)
	_resolver = IP.RESOLVER_INVALID_ID
	for entry in _entries:
		_close_entry(entry)
	_entries.clear()
	# Do not close handed-off sockets: their encrypted bridge owns their lifetime.
	_accepted.clear()
	endpoint = ""
	_allocated_endpoint = ""
	_port = 0
	_capacity = 0
	_addresses.clear()
	_address_index = 0
	_next_connect_at = 0
	_retry_delay = MIN_RECONNECT_MS

func _exit_tree() -> void:
	stop()

func _fail(message: String) -> void:
	stop()
	error = message

static func _validated_allocation(value: Variant) -> Dictionary:
	if not value is Dictionary:
		return {}
	if not value.get("url") is String or not value.get("id") is String:
		return {}
	var pattern := RegEx.new()
	pattern.compile("^https://([a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)\\.loca\\.lt$")
	var match_result := pattern.search(value.url)
	if match_result == null or match_result.get_string() != value.url or value.id != match_result.get_string(1):
		return {}
	var port_value: Variant = value.get("port")
	if not (port_value is int or port_value is float):
		return {}
	if not is_finite(float(port_value)) or float(port_value) != floor(float(port_value)):
		return {}
	if port_value < 1024 or port_value > 65535:
		return {}
	var count: Variant = value.get("max_conn_count", 1)
	if not (count is int or count is float):
		return {}
	if not is_finite(float(count)) or float(count) != floor(float(count)) or count < 1:
		return {}
	# Never follow the response's optional IP address or open beyond its limit.
	return {"url": value.url, "port": int(port_value), "capacity": int(minf(float(count), MAX_CONNECTIONS))}

func _allocated(result: int, status: int, _headers: PackedStringArray, body: PackedByteArray, epoch: int) -> void:
	if not _running or epoch != _epoch:
		return
	if is_instance_valid(_request):
		_request.queue_free()
	_request = null
	if result != HTTPRequest.RESULT_SUCCESS or status != 200:
		# Never spin on an outage or retry rejected requests. Retain the
		# original startup deadline across transient service/network failures.
		if _attempts < 3 and (status == 0 or status in [408, 500, 502, 503, 504]):
			_retry_at = Time.get_ticks_msec() + 2000 * _attempts
			return
		var reason := "HTTP %d" % status if status > 0 else "network error %d" % result
		_fail("Backup relay unavailable (%s). Please retry later." % reason)
		return
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK:
		_fail("The independent relay returned an invalid allocation.")
		return
	var allocation := _validated_allocation(json.data)
	if allocation.is_empty():
		_fail("The independent relay returned an invalid allocation.")
		return
	_allocated_endpoint = allocation.url
	_port = allocation.port
	_capacity = allocation.capacity
	_resolver = IP.resolve_hostname_queue_item(REMOTE_HOST, IP.TYPE_ANY)
	if _resolver == IP.RESOLVER_INVALID_ID:
		_fail("Could not resolve the independent relay.")

func _process(_delta: float) -> void:
	if not _running:
		return
	var now := Time.get_ticks_msec()
	if endpoint.is_empty() and now - _started_at > START_TIMEOUT_MS:
		_fail("The independent relay did not become ready in time.")
		return
	if _retry_at > 0 and now >= _retry_at:
		_request_endpoint()
		return
	if _resolver != IP.RESOLVER_INVALID_ID:
		var status := IP.get_resolve_item_status(_resolver)
		if status == IP.RESOLVER_STATUS_WAITING:
			return
		if status == IP.RESOLVER_STATUS_DONE:
			for address in IP.get_resolve_item_addresses(_resolver):
				if String(address).is_valid_ip_address():
					_addresses.append(address)
		IP.erase_resolve_item(_resolver)
		_resolver = IP.RESOLVER_INVALID_ID
		if _addresses.is_empty():
			_fail("Could not resolve the independent relay.")
			return
	if _addresses.is_empty():
		return
	var healthy := false
	for i in range(_accepted.size() - 1, -1, -1):
		var accepted: WebSocketPeer = _accepted[i].get_ref()
		if accepted == null or accepted.get_ready_state() == WebSocketPeer.STATE_CLOSED:
			_accepted.remove_at(i)
		else:
			healthy = true
	for i in range(_entries.size() - 1, -1, -1):
		var entry := _entries[i]
		var tcp: StreamPeerTCP = entry.tcp
		tcp.poll()
		var tcp_state := tcp.get_status()
		if tcp_state == StreamPeerTCP.STATUS_CONNECTING:
			if now - int(entry.started) > CONNECT_TIMEOUT_MS:
				_drop_entry(i, now)
			continue
		if tcp_state != StreamPeerTCP.STATUS_CONNECTED:
			_drop_entry(i, now)
			continue
		healthy = true
		if not entry.connected:
			entry.connected = true
			tcp.set_no_delay(true)
			_retry_delay = MIN_RECONNECT_MS
			endpoint = _allocated_endpoint
		var ws: WebSocketPeer = entry.ws
		# An idle relay stream may wait minutes for a visitor. Start the WebSocket
		# handshake only when HTTP bytes arrive, never when the TCP socket opens.
		if ws == null:
			if tcp.get_available_bytes() == 0:
				continue
			ws = WebSocketPeer.new()
			ws.inbound_buffer_size = BUFFER_BYTES
			ws.outbound_buffer_size = BUFFER_BYTES
			ws.max_queued_packets = 512
			entry.ws = ws
			entry.handshake_started = now
			if ws.accept_stream(tcp) != OK:
				_drop_entry(i, now)
				continue
		ws.poll()
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			_entries.remove_at(i)
			_accepted.append(weakref(ws))
			var epoch := _epoch
			incoming.emit(ws)
			if not _running or epoch != _epoch:
				return
		elif ws.get_ready_state() == WebSocketPeer.STATE_CLOSED or now - int(entry.handshake_started) > HANDSHAKE_TIMEOUT_MS:
			_drop_entry(i, now)
	if healthy:
		_last_healthy_at = now
	elif not endpoint.is_empty() and now - _last_healthy_at > OUTAGE_TIMEOUT_MS:
		_fail("The independent relay connection was lost.")
		return
	if _entries.size() + _accepted.size() < _capacity and now >= _next_connect_at:
		_connect_one(now)

func _connect_one(now: int) -> void:
	_next_connect_at = now + _retry_delay
	var tcp := StreamPeerTCP.new()
	var address := _addresses[_address_index % _addresses.size()]
	_address_index += 1
	if tcp.connect_to_host(address, _port) != OK:
		tcp.disconnect_from_host()
		_retry_delay = mini(MAX_RECONNECT_MS, _retry_delay * 2)
		_next_connect_at = now + _retry_delay
		return
	_entries.append({"tcp": tcp, "ws": null, "started": now, "connected": false, "handshake_started": 0})

func _drop_entry(index: int, now: int) -> void:
	_close_entry(_entries[index])
	_entries.remove_at(index)
	_retry_delay = mini(MAX_RECONNECT_MS, _retry_delay * 2)
	_next_connect_at = now + _retry_delay

func _close_entry(entry: Dictionary) -> void:
	var ws: WebSocketPeer = entry.ws
	if ws != null:
		ws.close(-1)
	var tcp: StreamPeerTCP = entry.tcp
	tcp.disconnect_from_host()
