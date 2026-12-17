extends SceneTree
## Real WebSocket RPCs through tools/benchmark_snapshot_link.py's localhost
## latency/rate proxy. Uses the production codec and per-guest credit window.
const Stream = preload("res://scripts/snapshot_stream.gd")
var probe: Node
var host := false
var bounded := false
var port := 27904
var started := 0.0
var next := 0.0
var sent := 0
var action_sent := false
var finished := false
var arguments: Array
var stream := Stream.new()
var ages: Array[float] = []
var action_delay := -1.0
var output := "baseline"
var byte_count := 0
class Probe extends Node:
	var test: SceneTree
	@rpc("authority","call_remote","reliable",1)
	func plain(serial: int,created: float,data: Array) -> void:
		test.receive(serial,created,data,false)
	@rpc("authority","call_remote","reliable",1)
	func packed(serial: int,created: float,packet: PackedByteArray) -> void:
		test.receive(serial,created,Stream.decode(packet),true)
	@rpc("any_peer","call_remote","reliable",2)
	func ack(serial: int) -> void: test.stream.acknowledge(multiplayer.get_remote_sender_id(),serial)
	@rpc("authority","reliable")
	func action(created: float) -> void: test.action_delay=(Time.get_unix_time_from_system()-created)*1000
	@rpc("authority","call_remote","reliable",1)
	func finish() -> void: test.complete()
	@rpc("any_peer","reliable")
	func completed(ok: bool) -> void: test.quit(0 if ok else 1)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--host": host=true
		if arg=="--bounded": bounded=true; output="bounded"
		if arg.begins_with("--port="): port=int(arg.get_slice("=",1))
	probe=Probe.new(); probe.name="SnapshotLink"; probe.test=self; root.add_child(probe)
	arguments=bytes_to_var(FileAccess.get_file_as_bytes("res://qa/network-performance/snapshot.bin"))
	var peer:=WebSocketMultiplayerPeer.new()
	# Hold enough baseline traffic to measure the prior unbounded stream. The
	# new stream's credit window is the production bound, independent of buffers.
	peer.outbound_buffer_size=4194304; peer.inbound_buffer_size=4194304
	var error:=peer.create_server(port,"127.0.0.1") if host else peer.create_client("ws://127.0.0.1:%d"%port)
	if error!=OK: push_error(error_string(error)); quit(1); return
	get_multiplayer().multiplayer_peer=peer
	create_timer(50).timeout.connect(func(): print("FAIL snapshot link timed out"); quit(2))
	if host: print("SNAPSHOT_LISTENING")
func _process(_delta: float) -> bool:
	if not host or not probe or finished or get_multiplayer().get_peers().is_empty(): return false
	var now:=Time.get_unix_time_from_system()
	if started==0: started=now; next=now
	var id: int=get_multiplayer().get_peers()[0]
	if now-started>=4.0:
		finished=true; probe.rpc_id(id,"finish"); return false
	if now>=next:
		next=now+.08
		if not bounded or stream.available(id):
			sent+=1
			# Changing geometry prevents an unrealistically identical byte stream.
			for animal: Dictionary in arguments[1]: animal.p+=Vector3(.025,0,.012)
			if bounded:
				var packet:=Stream.encode(arguments)
				stream.sent(id,sent,packet.size()); byte_count+=packet.size()
				probe.rpc_id(id,"packed",sent,now,packet)
			else:
				byte_count+=var_to_bytes(arguments).size()
				probe.rpc_id(id,"plain",sent,now,arguments)
	if now-started>=2.0 and not action_sent:
		action_sent=true; probe.rpc_id(id,"action",now)
	return false
func receive(serial: int,created: float,data: Array,packed: bool) -> void:
	if data.size()!=14 or data[1].size()!=arguments[1].size():
		print("FAIL snapshot payload was not preserved"); quit(1); return
	ages.append((Time.get_unix_time_from_system()-created)*1000)
	if packed: probe.rpc_id(1,"ack",serial)
func complete() -> void:
	ages.sort()
	var ok:=not ages.is_empty() and action_delay>0
	var result: Dictionary={"transport":"real localhost WebSocket via TCP rate/latency proxy","rtt_ms":250,"bytes_per_second":65536,"snapshots":ages.size(),"p50_snapshot_ms":ages[ages.size()/2] if ok else 0,"p95_snapshot_ms":ages[int(ages.size()*.95)] if ok else 0,"action_delay_ms":action_delay,"passed":ok}
	var file:=FileAccess.open("res://qa/network-performance/link-"+output+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"\t")); file.close()
	print("SNAPSHOT_LINK ",JSON.stringify(result))
	probe.rpc_id(1,"completed",ok)
	await create_timer(.5).timeout
	quit(0 if ok else 1)
