extends SceneTree
## Captures the real game serializer, without user saves or external services.
const Stream = preload("res://scripts/snapshot_stream.gd")
var failures := 0
class CaptureCoop extends "res://scripts/coop_session.gd":
	var recipients: Array[int] = [2,98,99]
	var built := 0
	var deliveries: Array[Dictionary] = []
	func connected_peers() -> Array[int]: return recipients
	func build_snapshot() -> Array:
		built+=1
		return [[],[],built,"playing",false,0,0,[],[],0,-1,{},[],[]]
	func send_to(id: int,method: String,args: Array=[]) -> void:
		deliveries.append({"id":id,"method":method,"args":args})
		if id==98 and method=="compressed_state": snapshot_stream.acknowledge(id,args[0])
	func server() -> bool: return false
func _initialize() -> void: call_deferred("run")
func check(value: bool,label: String) -> void:
	print("PASS " if value else "FAIL ",label)
	if not value: failures += 1
func run() -> void:
	var capture:=CaptureCoop.new()
	capture.local_partners[2]=null
	for i in 7: capture.send_snapshot()
	var local_frames:=0; var slow_frames:=0; var fast_frames:=0
	for delivery in capture.deliveries:
		if delivery.id==2: local_frames+=1
		if delivery.id==99: slow_frames+=1
		if delivery.id==98: fast_frames+=1
	check(capture.built==7 and local_frames==7 and fast_frames==7 and slow_frames==3,"production routing builds once per tick and isolates a stalled remote from split/fast peers")
	capture.snapshot_stream.acknowledge(99,1)
	capture.send_snapshot()
	var newest: Array=Stream.decode(capture.deliveries[-1].args[1])
	check(capture.deliveries[-1].id==99 and newest[2]==8,"ACK resumes with the current world, discarding superseded frames")
	capture.recipients.clear()
	capture.send_snapshot()
	check(capture.built==8,"empty host does not serialize an unused world")
	capture.active=true
	capture.compressed_state(99,Stream.encode(newest))
	check(capture.deliveries[-1].method=="snapshot_ack" and capture.deliveries[-1].args==[99],"old-generation snapshot still releases transport credit")
	capture.free()
	var stream := Stream.new()
	for id in [11,12]:
		for serial in 3: stream.sent(id,serial,2000)
	check(not stream.available(11) and not stream.available(12),"three unacknowledged frames bound every guest independently")
	stream.acknowledge(11,999)
	check(not stream.available(11),"unknown ACK cannot release credit")
	stream.acknowledge(11,1)
	check(stream.available(11) and not stream.available(12),"slow guest does not throttle another guest")
	stream.forget(12)
	check(stream.available(12),"disconnect/rejoin releases the old transport credit")
	stream.clear(); stream.sent(11,4,Stream.MAX_FLIGHT_BYTES)
	check(not stream.available(11),"large frames also obey a byte budget")
	check(Stream.decode(PackedByteArray()).is_empty(),"empty frame is rejected")
	var bad := PackedByteArray([255,255,255,255,0])
	check(Stream.decode(bad).is_empty(),"oversized decompression allocation is rejected")
	var game := preload("res://scripts/main.gd").new()
	game.progress.transient=true
	game.progress.save_path="user://snapshot_perf_%d.cfg"%OS.get_process_id()
	root.add_child(game)
	game.start_run()
	game.set_process(false); game.player.set_physics_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false)
	game.rituals.set_process(false)
	for i in 16: game._add_wolf_at(game.world.exterior_rally_point+Vector3(i,0,7),7000+i)
	for i in 24: game.campaign.spawn_threat("snowman",game.world.exterior_rally_point+Vector3(i,0,12),false)
	for actor in game.nodes_in_group("campaign_threats")+game.wolves+game.nodes_in_group("wildlife"):
		actor.set_physics_process(false)
	var arguments: Array=game.coop.build_snapshot()
	var start:=Time.get_ticks_usec()
	for i in 50: game.coop.build_snapshot()
	var build_us:=(Time.get_ticks_usec()-start)/50.0
	var raw:=var_to_bytes(arguments)
	start=Time.get_ticks_usec()
	var packet:=PackedByteArray()
	for i in 100: packet=Stream.encode(arguments)
	var encode_us:=(Time.get_ticks_usec()-start)/100.0
	start=Time.get_ticks_usec()
	var decoded: Array
	for i in 100: decoded=Stream.decode(packet)
	var decode_us:=(Time.get_ticks_usec()-start)/100.0
	check(decoded==arguments,"real hunter/animal/limb/campaign/projectile data round-trips exactly")
	check(packet.size()<raw.size()*.4,"world traffic drops by at least 60 percent")
	var results: Dictionary={"animals":arguments[1].size(),"raw_bytes":raw.size(),"compressed_bytes":packet.size(),"reduction_percent":100.0*(1.0-float(packet.size())/raw.size()),"build_us":build_us,"encode_us":encode_us,"decode_us":decode_us,"links":[]}
	for bandwidth in [65536,16384]:
		var before:=simulate(raw.size(),bandwidth,false)
		var after:=simulate(packet.size(),bandwidth,true)
		results.links.append({"bytes_per_second":bandwidth,"rtt_ms":250,"baseline":before,"bounded_compressed":after})
		check(after.action_delay_ms<before.action_delay_ms*.5,"ordered-stream combat event delay reduced at %d bytes/s"%bandwidth)
		check(after.queued_bytes<float(packet.size()*Stream.MAX_IN_FLIGHT+256),"snapshot backlog remains bounded at %d bytes/s"%bandwidth)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/network-performance"))
	var output:=FileAccess.open("res://qa/network-performance/snapshot-metrics.json",FileAccess.WRITE)
	output.store_string(JSON.stringify(results,"\t")); output.close()
	# The loopback benchmark consumes these exact full-world arguments.
	output=FileAccess.open("res://qa/network-performance/snapshot.bin",FileAccess.WRITE)
	output.store_buffer(raw); output.close()
	print("SNAPSHOT_METRICS ",JSON.stringify(results))
	game.coop.leave(); game.queue_free(); await process_frame
	print("SNAPSHOT_STREAM failures=",failures)
	quit(1 if failures else 0)

func simulate(size: int,bandwidth: int,bounded: bool) -> Dictionary:
	# FIFO serialization + propagation + receiver ACK. This intentionally models
	# the TCP head-of-line behaviour shared by both existing Internet providers.
	var stream:=Stream.new()
	var deliveries: Array[Dictionary]=[]
	var acknowledgements: Array[Dictionary]=[]
	var end:=0.0
	var next:=0.0
	var action_delay:=0.0
	var last_received:=0.0
	var ages: Array[float]=[]
	var sent:=0
	var max_pending:=0
	for step in 4000:
		var now:=step*.005
		while not acknowledgements.is_empty() and acknowledgements[0].at<=now:
			var ack: Dictionary=acknowledgements.pop_front()
			stream.acknowledge(2,ack.serial)
		while not deliveries.is_empty() and deliveries[0].at<=now:
			var received: Dictionary=deliveries.pop_front()
			last_received=received.created
			ages.append((now-received.created)*1000)
		if now>=next:
			next+=.08
			if not bounded or stream.available(2):
				sent+=1
				end=maxf(now,end)+float(size)/bandwidth
				deliveries.append({"created":now,"at":end+.125})
				if bounded:
					stream.sent(2,sent,size)
					acknowledgements.append({"serial":sent,"at":end+.25})
		if step==2000:
			end=maxf(now,end)+128.0/bandwidth
			action_delay=(end+.125-now)*1000
		max_pending=maxi(max_pending,deliveries.size())
	ages.sort()
	return {"sent":sent,"received":ages.size(),"snapshot_age_p95_ms":ages[int(ages.size()*.95)] if not ages.is_empty() else 0,"last_visible_age_ms":(20-last_received)*1000,"action_delay_ms":action_delay,"queued_bytes":maxf(0,end-20)*bandwidth,"max_pending":max_pending}
