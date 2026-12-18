extends SceneTree
## Real split-screen host + separate network processes. No public relay required.
const TOKEN := "0123456789abcdef0123456789abcdef0123456789abcdef"
var game: Node3D
var local_game: Node3D
var session: Control
var probe: Node
var failures:=0
var commands: Array[Dictionary]=[]
var reports: Dictionary={}
var role:="host"
var transport:="websocket"
var port:=27898
var marker_root:="res://qa/mixed-websocket"
var save_paths: Array[String]=[]
var smoke:=false
const PUBLIC_ROUTES := ["public", "backup", "auto"]
class Probe extends Node:
	var test: SceneTree
	@rpc("authority","reliable")
	func command(stage: String,data: Dictionary={}) -> void: test.commands.append({"stage":stage,"data":data})
	@rpc("any_peer","reliable")
	func report(stage: String,role_name: String,ok: bool,data: Dictionary={}) -> void:
		if multiplayer.is_server(): test.reports[stage+":"+role_name]={"ok":ok,"data":data,"peer":multiplayer.get_remote_sender_id()}
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> bool:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
	return ok
func wait_for(predicate: Callable,seconds: float=80) -> bool:
	var deadline:=Time.get_ticks_msec()+int(seconds*1000)
	while not predicate.call() and Time.get_ticks_msec()<deadline: await create_timer(.05).timeout
	return predicate.call()
func wait_report(stage: String,guest_role: String) -> bool:
	var key:=stage+":"+guest_role
	if not await wait_for(func(): return reports.has(key)):
		check(false,"timed out waiting for "+key); return false
	return check(reports[key].ok,"guest confirmed "+key)
func freeze(owner_game: Node3D) -> void:
	owner_game.set_process(false); owner_game.player.set_physics_process(false)
	owner_game.campaign.set_process(false); owner_game.supernatural.set_process(false); owner_game.rituals.set_process(false)
func quiesce_after_gameplay() -> void:
	# Only called once gameplay assertions have finished. Keep Internet processing
	# alive so TLS bridges can flush the reliable shutdown handshake.
	var seats: Array=session.games if is_instance_valid(session) else [game]
	for seat in seats:
		var internet: Node=seat.coop.internet
		var nodes: Array=[seat]
		nodes.append_array(seat.find_children("*","",true,false))
		for node in nodes:
			if node==internet or internet.is_ancestor_of(node): continue
			node.set_process(false); node.set_physics_process(false)
func finish_guests(guests: Dictionary) -> void:
	# Stop snapshots before guests leave: ENet may still enumerate a closing peer
	# for a frame after its channels have already been released.
	quiesce_after_gameplay()
	for id in guests: probe.rpc_id(id,"command","done",{})
	for guest_role in guests.values():
		if not await wait_report("shutdown_ready",guest_role): return
	for id in guests: probe.rpc_id(id,"command","shutdown_release",{})
	check(await wait_for(func():
		for id in guests:
			if game.coop.avatars.has(id): return false
		return true,15),"all final guests disconnect before the host releases its transport")
func add_probe() -> void:
	probe=Probe.new(); probe.name="MixedNetworkProbe"; probe.test=self; game.add_child(probe)
func connect_guest() -> void:
	game.coop.leave(); game.coop.awaiting_spawn=true; game.coop.join_deadline=Time.get_ticks_msec()+80000
	game.set_mode("connecting")
	if transport in PUBLIC_ROUTES:
		var invite:=FileAccess.get_file_as_string(marker_root+"/invite.txt").strip_edges()
		game.coop.join_session(invite); return
	if transport=="enet":
		game.coop.port=port; game.coop.join_session("127.0.0.1"); return
	game.coop.internet.token=TOKEN; game.coop.internet.configure_auth()
	var peer:=WebSocketMultiplayerPeer.new()
	check(peer.create_client("ws://127.0.0.1:%d"%port)==OK,"real WebSocket client opened")
	game.coop.multiplayer.multiplayer_peer=peer; game.coop.active=true
func hat_ok(avatar: Node3D,slot: int) -> bool:
	var hat=avatar.character.joints.head.get_node_or_null("ChristmasHat")
	return avatar.player_slot==slot and avatar.character.player_slot==slot and is_instance_valid(hat) and hat.player_slot==slot and hat.cloth.albedo_color.is_equal_approx(preload("res://scripts/christmas_hat.gd").color_for(slot))
func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--role="): role=argument.get_slice("=",1)
		if argument.begins_with("--port="): port=int(argument.get_slice("=",1))
		if argument.begins_with("--transport="): transport=argument.get_slice("=",1)
		if argument=="--smoke": smoke=true
	marker_root="res://qa/mixed-"+transport
	create_timer(2580 if transport in PUBLIC_ROUTES else 360).timeout.connect(func(): print("FAIL mixed-session timeout"); quit(2))
	if role=="overflow": await run_overflow(); quit(1 if failures else 0); return
	game=preload("res://scripts/main.gd").new()
	game.progress.save_path="user://mixed_%s_%d.cfg"%[role,OS.get_process_id()]
	game.progress.transient=true; root.add_child(game)
	if role=="host":
		session=preload("res://scripts/split_session.gd").new(); root.add_child(session)
		session.secondary_save_path="user://mixed_local_%d.cfg"%OS.get_process_id()
		await session.launch(game,2)
		game=session.games[0]; local_game=session.games[1]
		for seat in session.games:
			freeze(seat); save_paths.append(seat.progress.save_path); seat.progress.transient=true
		add_probe(); await run_host()
	else:
		freeze(game); add_probe(); connect_guest(); await run_guest()
	quiesce_after_gameplay()
	print("MIXED_",transport.to_upper(),"_",role.to_upper()," failures=",failures)
	if is_instance_valid(session):
		for seat in session.games: seat.coop.leave(); set_multiplayer(null,seat.get_path())
		session.queue_free()
	else: game.coop.leave(); set_multiplayer(null,game.get_path()); game.queue_free()
	await process_frame
	for path in save_paths:
		for suffix in ["",".bak",".tmp"]:
			if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	quit(1 if failures else 0)
func run_host() -> void:
	game.progress.money=333; local_game.progress.money=444
	game.rituals.give(1,"wolf"); game.rituals.give(2,"wolf")
	var generation: int=game.coop.generation
	if transport=="enet": game.coop.port=port; game.coop.host_session()
	elif transport in PUBLIC_ROUTES:
		if transport=="backup":
			game.coop.internet.host_backup()
			check(game.coop.internet.helper_pid<0 and not is_instance_valid(game.coop.internet.request),"manual backup skips Cloudflare entirely")
		else:
			if transport=="public": game.coop.internet.auto_backup=false
			game.coop.internet.host()
		game.set_mode("playing") # Resume while the public address is still pending.
		var ready:=await wait_for(func(): return not game.coop.internet.invite.is_empty() or not game.coop.connection_error.is_empty(),2200)
		if not check(ready and not game.coop.internet.invite.is_empty(),"production public relay invite opens for split host"):
			print("TRANSPORT_DIAGNOSTIC ",game.coop.connection_error)
			return
		var is_cloudflare: bool=game.coop.internet.invite.get_slice("#",0).ends_with(".trycloudflare.com")
		print("PUBLIC_ROUTE ", "cloudflare" if is_cloudflare else "backup")
		if not is_cloudflare:
			print("RELAY_CAPACITY ",game.coop.internet.backup.tunnel.guest_limit())
			check(game.coop.internet.helper_pid<0 and game.coop.internet.resolver_id==IP.RESOLVER_INVALID_ID,"backup closes the Cloudflare helper and pending DNS")
		check(game.coop.avatars.size()==1 and game.coop.avatars.has(2),"public readiness check never takes a guest seat")
		check(game.mode=="playing" and local_game.mode=="playing","both seats continue playing as the invite becomes ready")
		if transport!="auto":
			check(is_cloudflare==(transport=="public"),"invite used the requested public route")
		var invite_file:=FileAccess.open(marker_root+"/invite.txt",FileAccess.WRITE)
		invite_file.store_string(game.coop.internet.invite); invite_file.close()
	else:
		check(game.coop.prepare_host_transport(),"split host can prepare a network listener")
		game.coop.internet.token=TOKEN; game.coop.internet.configure_auth()
		var peer:=WebSocketMultiplayerPeer.new()
		check(peer.create_server(port,"127.0.0.1")==OK,"real WebSocket host opened")
		game.coop.activate_host_transport(peer); game.coop.finish_host_transport()
	check(game.coop.network_hosting() and game.coop.local_partners.has(2),"network listener preserves second local seat")
	check(game.coop.generation==generation and game.progress.money==333 and local_game.progress.money==444 and local_game.rituals.count("wolf")==1,"opening listener preserves the running local expedition")
	print("MIXED_HOST_LISTENING")
	if not await wait_report("joined","A"): return
	if smoke:
		check(game.coop.avatars.size()==2 and local_game.coop.active,"production public connection joins host with its local partner intact")
		game.coop.award(1250); game.rituals.give(reports["joined:A"].peer,"wolf")
		probe.rpc_id(reports["joined:A"].peer,"command","resources",{})
		if not await wait_report("resources","A"): return
		await finish_guests({reports["joined:A"].peer:"A"})
		return
	if not await wait_report("joined","B"): return
	var a: int=reports["joined:A"].peer; var b: int=reports["joined:B"].peer
	check(game.coop.avatars.size()==3 and game.coop.connected_peers().size()==3,"two local plus two online hunters fill exactly four seats")
	var a_slot: int=game.coop.slots[a]+1; var b_slot: int=game.coop.slots[b]+1
	check(a_slot!=b_slot and a_slot in [3,4] and b_slot in [3,4] and hat_ok(game.coop.avatars[2],2),"online slots avoid reserved local seat and hats match stable slots")
	for id in [a,b]: check(hat_ok(game.coop.avatars[id],game.coop.slots[id]+1),"authority hat identifies online slot")
	if game.coop.internet.provider=="BACKUP":
		var relay=game.coop.internet.backup.tunnel
		if relay.guest_limit()==2:
			check(relay._accepted.size()==2 and game.coop.connected_peers().size()==3,"both allocated public streams belong to accepted guests")
			print("PUBLIC_STREAMS_FULL")
	print("MIXED_CAPACITY_READY")
	check(await wait_for(func(): return FileAccess.file_exists(marker_root+"/overflow.done")),"fifth process attempted the full session")
	check(game.coop.avatars.size()==3 and local_game.coop.active,"capacity rejection preserves both local and accepted online hunters")
	game.coop.award(1250); game.rituals.give(2,"wolf")
	for id in [a,b]: game.rituals.give(id,"wolf"); probe.rpc_id(id,"command","resources",{"slot":game.coop.slots[id]+1})
	check(local_game.progress.money==1694 and local_game.rituals.count("wolf")==2,"local second seat receives host rewards and powers")
	if not await wait_report("resources","A") or not await wait_report("resources","B"): return
	game.coop.send_all("campaign_notice",["MIXED ROUTE NOTICE"])
	check(local_game.notice=="MIXED ROUTE NOTICE","broadcast reaches local seat")
	for id in [a,b]: probe.rpc_id(id,"command","notice",{})
	if not await wait_report("notice","A") or not await wait_report("notice","B"): return
	await check_crossfire(a)
	# The normal recovery wake must cross both transports, preserving earned perks.
	game.level=2; game.begin_rest()
	game.coop.last_snapshot=-100; game.coop._process(.2)
	check(local_game.level==2 and local_game.mode=="resting","wave recovery reaches second local seat")
	for id in [a,b]: probe.rpc_id(id,"command","rest",{})
	if not await wait_report("rest","A") or not await wait_report("rest","B"): return
	game.finish_rest(); local_game.finish_rest()
	game.start_run()
	check(local_game.progress.money==1694 and local_game.rituals.boons.is_empty(),"mixed restart keeps local earnings")
	for id in [a,b]: probe.rpc_id(id,"command","reset",{})
	if not await wait_report("reset","A") or not await wait_report("reset","B"): return
	probe.rpc_id(b,"command","disconnect",{})
	check(await wait_for(func(): return not game.coop.avatars.has(b)),"online guest disconnect is removed by host")
	check(game.coop.active and local_game.coop.active and game.coop.local_partners.has(2) and hat_ok(game.coop.avatars[a],a_slot),"disconnect preserves local session and remaining guest identity")
	print("MIXED_REJOIN_READY")
	if not await wait_report("joined","C"): return
	var c: int=reports["joined:C"].peer
	check(game.coop.slots[c]+1==b_slot and hat_ok(game.coop.avatars[c],b_slot),"replacement guest reuses freed slot and correct hat colour")
	check(hat_ok(game.coop.avatars[a],a_slot) and hat_ok(game.coop.avatars[2],2),"rejoin never renumbers existing local or online hats")
	for id in [a,c]: probe.rpc_id(id,"command","roster",{"slots":{1:1,2:2,a:a_slot,c:b_slot}})
	if not await wait_report("roster","A") or not await wait_report("roster","C"): return
	game.coop.award(50)
	check(local_game.progress.money==1744,"local seat remains playable after online leave and rejoin")
	await finish_guests({a:"A",c:"C"})
func combat_line() -> Array[Vector3]:
	var nav=game.world.nav
	var stride:=maxi(1,nav.reachable.size()/160)
	for index in range(0,nav.reachable.size(),stride):
		var p: Vector3=nav.point(nav.reachable[index])
		if game.world.is_safe_position(p): continue
		for direction in [Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT,Vector3.BACK]:
			var q: Vector3=nav.move_position(p,direction.x*2.0,direction.z*2.0)
			if p.distance_to(q)<1.8 or game.world.is_safe_position(q): continue
			var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP,q+Vector3.UP,1)
			if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return [p,q]
	return []
func check_crossfire(id: int) -> void:
	var line:=combat_line()
	if not check(line.size()==2,"actual terrain provides a clear friendly-fire lane"): return
	var p: Vector3=line[0]; var q: Vector3=line[1]
	game.player.position=p+Vector3(0,0,3)
	local_game.player.position=p; game.coop.avatars[2].position=p; game.coop.avatars[2].equip(0)
	game.coop.avatars[id].position=q; game.coop.avatars[id].equip(0)
	probe.rpc_id(id,"command","fire_local",{"point":q,"aim":p+Vector3.UP})
	if not await wait_report("fire_local","A"): return
	check(await wait_for(func(): return local_game.health<100 and game.coop.avatars[2].health<100),"online shot runs host collision and damages the second local player")
	check(game.coop.last_shot.has(id),"online RPC uses its actual sender identity on a split host")
	if local_game.health<=0:
		game.player.position=p+Vector3(.6,0,0)
		check(game.coop.revive_teammate(1,2),"local downed seat can be revived while online guests are connected")
	local_game.shot_review.begin_shot()
	local_game.coop.submit_shot(p+Vector3.UP,(q-p).normalized(),0,local_game.shot_review.serial)
	check(await wait_for(func(): return game.coop.avatars[id].health<100),"local controller shot runs host authority and hits online guest")
	probe.rpc_id(id,"command","hit_online",{})
	if not await wait_report("hit_online","A"): return
	if game.coop.avatars[id].health<=0:
		game.player.position=q+Vector3(.6,0,0)
		check(game.coop.revive_teammate(1,id),"host revives online victim through mixed-session route")
func run_guest() -> void:
	var ready:=await wait_for(func(): return not game.coop.connection_error.is_empty() or (game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1) and game.coop.avatars.has(2)))
	if not game.coop.connection_error.is_empty(): print("TRANSPORT_DIAGNOSTIC ",game.coop.connection_error.replace(game.coop.join_address,"[invite]"))
	if not check(ready and game.coop.connection_error.is_empty(),"online guest receives split host and second local avatar"): return
	probe.rpc_id(1,"report","joined",role,true,{})
	while true:
		if not await wait_for(func(): return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front(); var before:=failures
		match request.stage:
			"resources":
				check(await wait_for(func(): return game.progress.money==1250 and game.rituals.count("wolf")==1),"host money and powers reach real network guest")
				check(hat_ok(game.coop.avatars[1],1) and hat_ok(game.coop.avatars[2],2),"remote guest sees red host and blue local-seat hats")
			"notice": check(await wait_for(func(): return game.notice=="MIXED ROUTE NOTICE"),"broadcast reaches online guest alongside local seat")
			"fire_local":
				game.player.position=request.data.point
				var origin: Vector3=game.player.position+Vector3.UP
				game.shot_review.begin_shot()
				game.coop.submit_shot(origin,(request.data.aim-origin).normalized(),0,game.shot_review.serial)
				check(await wait_for(func(): return not game.shot_review.reports.is_empty()),"online firing receives a real authoritative hit report")
			"hit_online": check(await wait_for(func(): return game.health<100),"online victim receives damage from local controller shot")
			"rest":
				check(await wait_for(func(): return game.level==2 and game.mode=="resting"),"wave recovery crosses real network connection")
				game.finish_rest()
			"reset": check(await wait_for(func(): return game.level==1 and game.mode=="playing" and game.progress.money==1250 and game.rituals.boons.is_empty()),"new run keeps network guest earnings and clears powers")
			"roster":
				check(await wait_for(func(): return game.coop.avatars.size()==3),"updated four-player roster reaches guest")
				for peer in request.data.slots:
					if int(peer)==game.coop.peer_id(): continue
					check(game.coop.avatars.has(peer) and hat_ok(game.coop.avatars[peer],request.data.slots[peer]),"replicated hat stays tied to stable player slot")
			"disconnect": game.coop.leave(); return
			"done":
				quiesce_after_gameplay()
				probe.rpc_id(1,"report","shutdown_ready",role,failures==0,{})
				check(await wait_for(func(): return commands.any(func(command): return command.stage=="shutdown_release"),15),"host acknowledges final shutdown before guest closes its transport")
				return
		probe.rpc_id(1,"report",request.stage,role,failures==before,{})
func run_overflow() -> void:
	var api: SceneMultiplayer=get_multiplayer()
	var bridge: RefCounted
	var rejected:=[false]; var accepted:=[false]
	api.connection_failed.connect(func(): rejected[0]=true)
	api.server_disconnected.connect(func(): rejected[0]=true)
	api.connected_to_server.connect(func(): accepted[0]=true)
	if transport=="websocket" or transport in PUBLIC_ROUTES:
		var address:="ws://127.0.0.1:%d"%port
		var auth_token:=TOKEN
		if transport in PUBLIC_ROUTES:
			var invite:=FileAccess.get_file_as_string(marker_root+"/invite.txt").strip_edges().split("#")
			address=invite[0].replace("https://","wss://"); auth_token=invite[1].get_slice(".",0)
			if ".loca.lt" in address:
				bridge=preload("res://scripts/relay_guest.gd").new()
				bridge.start(invite[0],invite[1].get_slice(".",1))
				var verified:=await wait_for(func(): bridge.poll(); return bridge.peer!=null or not bridge.error.is_empty(),22)
				if "--public-streams-full" in OS.get_cmdline_user_args() and not bridge.peer:
					# LocalTunnel can allocate exactly two upstream connections.
					# Both were verified occupied before this fifth process started.
					check(verified and not bridge.error.is_empty() and not accepted[0],"fifth hunter cannot enter a saturated two-stream relay")
					bridge.stop()
					print("MIXED_",transport.to_upper(),"_OVERFLOW failures=",failures)
					return
				if not check(verified and bridge.peer!=null,"fifth hunter reaches verified relay"):
					print("RELAY_OVERFLOW_DIAGNOSTIC ",str(bridge.error).replace(invite[0],"[relay]"))
					bridge.stop(); return
		api.auth_timeout=15
		api.peer_authentication_failed.connect(func(_id): rejected[0]=true)
		api.peer_authenticating.connect(func(id): api.send_auth(id,auth_token.to_utf8_buffer()))
		api.auth_callback=func(id,data):
			if data=="wolf-island-v1".to_utf8_buffer(): api.complete_auth(id)
		if bridge: api.multiplayer_peer=bridge.peer
		else:
			var peer:=WebSocketMultiplayerPeer.new(); peer.handshake_timeout=15; peer.create_client(address); api.multiplayer_peer=peer
	else:
		var peer:=ENetMultiplayerPeer.new(); peer.create_client("127.0.0.1",port); api.multiplayer_peer=peer
	if transport=="enet":
		# ENet's full transport peer budget drops the initial connection request;
		# there is no established peer to disconnect or authenticate at game level.
		await wait_for(func(): return rejected[0],8)
		check(rejected[0] or not accepted[0],"full ENet peer budget refuses the fifth hunter")
	else:
		var refused:=await wait_for(func():
			if bridge: bridge.poll()
			return rejected[0],25)
		check(refused,"fifth hunter is rejected from four-player mixed session")
	if transport=="websocket" or transport in PUBLIC_ROUTES: check(not accepted[0],"full WebSocket session refuses authentication before gameplay join")
	api.auth_callback=Callable()
	for connection in api.peer_authenticating.get_connections(): api.peer_authenticating.disconnect(connection.callable)
	api.multiplayer_peer.close()
	api.multiplayer_peer=OfflineMultiplayerPeer.new()
	if bridge: bridge.stop()
	await process_frame
	print("MIXED_",transport.to_upper(),"_OVERFLOW failures=",failures)
