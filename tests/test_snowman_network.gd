extends "res://tests/test_seasonal_network.gd"
## Two real ENet processes; --host --port=N and --port=N on loopback.
## Every process uses a fresh transient profile. No external relay is involved.
const SNOWMAN_COUNT := 3
const SNOWBALL_DAMAGE := 8.0

func scenario() -> String: return "SNOWMAN"

func run() -> void:
	AudioServer.set_bus_mute(0,true)
	var host:=OS.get_cmdline_user_args().has("--host")
	game=load("res://scripts/main.gd").new()
	game.progress.save_path="user://snowman_network_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	game.progress.transient=true
	root.add_child(game)
	game.set_process(false); game.player.set_physics_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.rituals.set_process(false)
	probe=NetworkProbe.new(); probe.name="SnowmanNetworkProbe"; probe.test=self; game.add_child(probe)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="): game.coop.port=int(arg.get_slice("=",1))
	if host:
		game.coop.host_session()
		for actor in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"):
			actor.set_physics_process(false)
		print(scenario(),"_NETWORK_HOST_LISTENING")
		await run_host()
	else:
		game.coop.join_session("127.0.0.1")
		await run_guest()
	await finish(host)

func finish(host: bool) -> void:
	game.coop.set_process(false)
	game.coop.leave()
	game.queue_free()
	await process_frame
	await process_frame
	print(scenario(),"_NETWORK_","HOST" if host else "CLIENT"," failures=",failures)
	quit(1 if failures else 0)

func open_lane() -> Dictionary:
	var anchor: Vector3=game.world.exterior_rally_point
	for radius in [8.0,16.0,24.0,36.0,48.0]:
		for index in 16:
			var sample: Vector3=anchor+Vector3(cos(index*TAU/16),0,sin(index*TAU/16))*radius
			var cell: int=game.world.wolf_nav.nearest(sample.x,sample.z,3)
			if cell<0: continue
			var start: Vector3=game.world.wolf_nav.point(cell)
			var victim: Vector3=game.world.nav.move_position(start,0,5)
			var observer: Vector3=game.world.nav.move_position(start,3,4)
			if game.world.is_mob_excluded(start) or game.world.is_mob_excluded(victim) or game.world.is_mob_excluded(observer): continue
			if Vector2(victim.x-start.x,victim.z-start.z).length()<4 or observer.distance_to(victim)<2: continue
			var box:=BoxShape3D.new(); box.size=Vector3(8,6,10)
			var query:=PhysicsShapeQueryParameters3D.new(); query.shape=box; query.collision_mask=1
			query.transform=Transform3D(Basis.IDENTITY,start+Vector3(0,3.5,2))
			if not game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): continue
			var ray:=PhysicsRayQueryParameters3D.create(start+Vector3.UP*1.2,victim+Vector3.UP,1)
			if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return {"start":start,"victim":victim,"observer":observer}
	return {}

func snowballs() -> Array:
	return game.nodes_in_group("enemy_bolts").filter(func(bolt):return bolt.spec.id=="enemy_snowball")

func run_host() -> void:
	if not await wait_report("joined"): return
	var peer: int=reports.joined.peer
	if not check(game.coop.avatars.has(peer),"real ENet guest has its own authoritative avatar"): return
	var lane:=open_lane()
	if not check(not lane.is_empty(),"fixture finds a clear outdoor throwing lane away from shelter"): return
	game.set_mode("playing"); game.health=100; game.player.reset_at(lane.observer)
	var victim=game.coop.avatars[peer]
	victim.position=lane.victim; victim.health=100; victim.jump_height=0; victim.is_climbing=false
	game.coop.send_to(peer,"correct_position",[lane.victim,false,0.0])
	probe.rpc_id(peer,"command","position",{"position":lane.victim})
	if not await wait_report("position"): return
	var quota: int=game.wave_total
	var army: Array=[]
	var expected: Array=[]
	for index in SNOWMAN_COUNT:
		var point: Vector3=lane.start+Vector3((index-1)*2,0,0)
		var actor=game.campaign.spawn_threat("snowman",point,false)
		actor.set_physics_process(false)
		army.append(actor)
		expected.append({"id":actor.get_instance_id(),"p":actor.position,"appearance":actor.appearance_seed,"health":actor.max_health})
	check(army.size()==SNOWMAN_COUNT and army.all(func(actor):return actor.species=="snowman" and not actor.get_meta("mission",false)),"host spawns an optional snowman army through campaign API")
	check(game.wave_total==quota,"optional snowmen do not change the mission quota")
	var thrower=army[1]
	thrower.begin_throw(victim)
	check(is_equal_approx(thrower.attack_windup,.8) and snowballs().is_empty(),"throw begins with a visible 0.8-second warning and no projectile")
	probe.rpc_id(peer,"command","army",{"army":expected,"thrower":thrower.get_instance_id()})
	if not await wait_report("army"): return
	thrower.throw_snowball()
	var released:=snowballs()
	if not check(released.size()==1,"one committed throw creates one authoritative snowball"): return
	var bolt=released[0]
	bolt.set_physics_process(false)
	var bolt_id: int=bolt.get_instance_id()
	check(bolt.get_script().resource_path=="res://scripts/snowball_projectile.gd" and is_equal_approx(bolt.power,SNOWBALL_DAMAGE),"snowball uses the dedicated projectile and eight-point damage")
	probe.rpc_id(peer,"command","projectile",{"id":bolt_id,"p":bolt.position,"thrower":thrower.get_instance_id()})
	if not await wait_report("projectile"): return
	check(game.health==100 and victim.health==100 and snowballs().size()==1,"replica attack attempts cannot change host damage or projectile counts")
	bolt.set_physics_process(true)
	if not check(await wait_for(func():return victim.health<100,8),"host projectile collision damages the remote avatar"): return
	check(is_equal_approx(victim.health,100-SNOWBALL_DAMAGE) and game.health==100,"only the intended guest loses exactly eight HP on authority")
	probe.rpc_id(peer,"command","hit",{"id":bolt_id,"health":victim.health})
	if not await wait_report("hit"): return
	await create_timer(.3).timeout
	check(is_equal_approx(victim.health,100-SNOWBALL_DAMAGE) and game.health==100 and snowballs().is_empty(),"spent snowball cannot damage twice and is removed on host")
	thrower.damage(10000,true)
	probe.rpc_id(peer,"command","death",{"id":thrower.get_instance_id()})
	if not await wait_report("death"): return
	for actor in army: actor.queue_free()
	await process_frame
	probe.rpc_id(peer,"command","cleanup",{"ids":expected.map(func(actor):return actor.id),"bolt":bolt_id})
	if not await wait_report("cleanup"): return
	check(game.nodes_in_group("campaign_threats").all(func(actor):return actor.species!="snowman") and snowballs().is_empty(),"host cleanup removes the entire test army and all snowballs")
	# Stop snapshots only after all gameplay assertions; reliable RPCs remain active.
	game.coop.set_process(false)
	probe.rpc_id(peer,"command","done",{})
	if not await wait_report("done"): return
	probe.rpc_id(peer,"command","release",{})
	check(await wait_for(func():return not game.coop.avatars.has(peer),8),"guest acknowledges final result and disconnects before host shutdown")

func run_guest() -> void:
	if not check(await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)),"guest joins the real loopback ENet host"): return
	var real_peer:=check(game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,"guest uses ENet rather than simulated local transport")
	probe.rpc_id(1,"report","joined",real_peer,{})
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front()
		var before:=failures
		match request.stage:
			"position":
				check(await wait_for(func():return game.mode=="playing" and game.player.position.distance_to(request.data.position)<.05,8),"guest reaches the exposed throwing lane")
				check(game.health==100 and game.rituals.boons.is_empty(),"fresh guest starts with no resistance powers or prior damage")
			"army":
				var expected: Array=request.data.army
				if not check(await wait_for(func():return expected.all(func(actor):return game.coop.replicas.has(actor.id)),12),"all snowman army members arrive over real ENet"): return
				for entry: Dictionary in expected:
					var actor=game.coop.replicas[entry.id]
					check(actor.get_script().resource_path=="res://scripts/snowman.gd" and actor.species=="snowman" and actor.appearance_seed==entry.appearance,"snowman custom actor and appearance replicate")
					check(actor.position.distance_to(entry.p)<.01 and actor.health==entry.health and not actor.get_meta("mission",false),"snowman position, health and optional identity replicate")
				var thrower=game.coop.replicas[request.data.thrower]
				check(thrower.model.get_child(0).get_script().resource_path=="res://scripts/snowman_model.gd" and is_equal_approx(thrower.attack_windup,.8),"guest sees the custom snowman model and exact throwing warning")
			"projectile":
				if not check(await wait_for(func():return game.coop.bolt_replicas.has(request.data.id),8),"released snowball visual arrives over ENet"): return
				var visual=game.coop.bolt_replicas[request.data.id]
				check(visual.has_meta("snowball") and visual.position.distance_to(request.data.p)<.01,"guest selects the snowball visual at the authoritative position")
				check(visual.get_script()==null and visual.find_children("*","Area3D",true,false).is_empty(),"client projectile is only a visual without a local damage simulation")
				var thrower=game.coop.replicas[request.data.thrower]
				var hp: float=game.health
				var count: int=snowballs().size()
				thrower.begin_throw(game.player); thrower.throw_snowball(); thrower._physics_process(1.0)
				await create_timer(.2).timeout
				check(game.health==hp and snowballs().size()==count and not thrower.is_physics_processing(),"replica attack methods cannot create snowballs or damage the guest")
			"hit":
				check(await wait_for(func():return is_equal_approx(game.health,float(request.data.health)),8),"guest receives exactly the host-authorized snowball damage")
				check(is_equal_approx(game.health,92) and game.coop.avatars[1].health==100,"remote victim loses eight HP while local host remains unharmed")
				check(is_zero_approx(game.player.bleeding_rate),"snowball impact does not add gunshot bleeding")
				check(await wait_for(func():return not game.coop.bolt_replicas.has(request.data.id),8),"spent snowball disappears from the guest snapshot")
			"death":
				check(await wait_for(func():return game.coop.replicas.has(request.data.id) and game.coop.replicas[request.data.id].dead,8),"authoritative snowman death reaches guest")
			"cleanup":
				check(await wait_for(func():return request.data.ids.all(func(id):return not game.coop.replicas.has(id)) and not game.coop.bolt_replicas.has(request.data.bolt),8),"army and snowball cleanup removes all guest replicas")
			"done":
				game.coop.set_process(false)
			"release": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
