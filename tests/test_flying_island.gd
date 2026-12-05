extends SceneTree
## Bounded autonomous cycles against the real island/nav/house exclusion.
var failures:=0
var game: Node3D
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func actor_for(kind: String) -> Node3D:
	var script=preload("res://scripts/crow_enemy.gd") if kind=="crow" else preload("res://scripts/supernatural_actor.gd") if kind=="angel" else preload("res://scripts/seasonal_enemy.gd")
	var actor=script.new(); actor.game=game; actor.species=kind; game.add_child(actor)
	actor.set_physics_process(false); actor.cooldown=0; actor.warning=0; actor.alerted=true
	return actor
func find_stage(probe: Node3D) -> Vector3:
	var nav=game.world.wolf_nav
	var stride:=maxi(1,nav.reachable.size()/240)
	for index in range(0,nav.reachable.size(),stride):
		var p: Vector3=nav.point(nav.reachable[index])
		if p.y<.3 or game.world.is_mob_excluded(p) or p.distance_to(game.world.spawn_position)<25: continue
		var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.1,p+Vector3.UP*20,1)
		if not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		probe.position=p+Vector3(0,7,-9)
		if probe.flight_nav.safe_fraction(probe.position,p+Vector3.UP*.3)>.999: return p
	return Vector3.INF
func run() -> void:
	game=preload("res://scripts/main.gd").new(); game.progress.transient=true; root.add_child(game)
	game.start_free_play(); game.set_process(false); game.player.set_physics_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.coop.set_process(false)
	game.world.weather.set_process(false); game.world.weather.set_encounter_weather("clear")
	for creature in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"): creature.set_physics_process(false)
	await physics_frame; await physics_frame
	var probe=actor_for("angel")
	var stage:=find_stage(probe); probe.queue_free(); await process_frame
	check(stage.is_finite(),"real reachable island terrain provides a clear aerial approach")
	if not stage.is_finite(): game.queue_free(); await process_frame; quit(1); return
	print("ISLAND FLIGHT STAGE ",stage)
	for kind in ["crow","angel","santa"]:
		game.player.reset_at(stage); game.health=10000; game.set_mode("playing")
		var actor=actor_for(kind); actor.home=stage
		var placed: bool=actor.place_in_clear_air(stage) if kind=="crow" else actor.place_in_clear_air(stage+Vector3(0,13 if kind=="santa" else 7,-14 if kind=="santa" else -9))
		check(placed,kind+" spawns in clear real-island air")
		var attacks:=0; var recoveries:=0; var cycles:=0; var warnings:=0
		var old: String=actor.flight_state; var retreat_distance:=0.0; var backed_off:=true
		var progressed:=false; var start: Vector3=actor.position
		var prior_health: float=game.health; var projectiles:=0
		for tick in 1600:
			actor._physics_process(.05)
			if actor.position.distance_to(start)>2: progressed=true
			var state: String=actor.flight_state
			if state!=old:
				if state=="windup": warnings+=1
				if state in ["dive","attack"]: attacks+=1
				if state=="recover": recoveries+=1; retreat_distance=actor.position.distance_to(stage)
				if old=="recover" and state in ["approach","orbit"]:
					cycles+=1; backed_off=backed_off and actor.position.distance_to(stage)>retreat_distance+1
				old=state
			for bolt in game.nodes_in_group("enemy_bolts"):
				if bolt.is_queued_for_deletion(): continue
				bolt.set_physics_process(false)
				if not bolt.get_meta("island_counted",false): projectiles+=1; bolt.set_meta("island_counted",true)
				bolt._physics_process(.05)
			if cycles>=2 and state=="windup": break
			if tick%40==0: await process_frame
		print(kind," actual-island warnings=",warnings," attacks=",attacks," retreats=",recoveries," cycles=",cycles," position=",actor.position)
		check(progressed and warnings>=3 and attacks>=2 and recoveries>=2 and cycles>=2,kind+" autonomously flies attacks retreats and reengages twice on real terrain")
		check(backed_off,kind+" increases distance during real-island recovery")
		check(game.health<prior_health if kind!="santa" else projectiles>=2,kind+" delivers actual attacks in the island world")
		game.player.reset_at(game.world.bed_wake_position)
		check(game.world.is_mob_excluded(game.player.position),"shelter fixture is inside the real house exclusion")
		var hp: float=game.health; actor._physics_process(.1)
		check(actor.flight_state=="recover" and game.health==hp,kind+" cancels its next committed attack when hunter enters actual house")
		actor.health=actor.max_health*.06; actor._physics_process(.1)
		var landing: Vector3=actor.find_landing_point() if kind=="crow" else actor.flight_nav.landing_point()
		var cell: int=game.world.wolf_nav.at(landing.x,landing.z) if landing.is_finite() else -1
		check(landing.is_finite() and cell>=0 and game.world.wolf_nav.distances[cell]>=0 and not game.world.is_mob_excluded(landing),kind+" finds a ritual landing in the reachable outdoor region")
		actor.queue_free()
		for bolt in game.nodes_in_group("enemy_bolts"): bolt.queue_free()
		await process_frame; await process_frame
	game.queue_free(); await process_frame; await process_frame
	print("FLYING ISLAND failures=",failures); quit(1 if failures else 0)
