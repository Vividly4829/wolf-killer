extends "res://tests/test_seasonal_network.gd"
## Real ENet transport for the crow-specific flight and combat contract.
func scenario() -> String: return "CROW"
func run_host() -> void:
	if not await wait_report("joined"): return
	var id: int=reports.joined.peer
	var spawn: Vector3=game.world.exterior_rally_point+Vector3(0,15,0)
	var crow=game.campaign.spawn_threat("crow",spawn,false)
	crow.set_physics_process(false); crow.position=spawn
	crow.apply_network_flight("windup",.35,Vector3(.04,.7,-.12))
	probe.rpc_id(id,"command","flight",{"id":crow.get_instance_id(),"p":crow.position,"heading":crow.rotation,"phase":crow.flight_phase,"state":crow.flight_state})
	if not await wait_report("flight"): return
	crow.position+=Vector3(2,1,-2)
	crow.apply_network_flight("dive",1.1,Vector3(-.12,1.1,.05))
	probe.rpc_id(id,"command","dive",{"id":crow.get_instance_id(),"p":crow.position,"heading":crow.rotation,"phase":crow.flight_phase})
	if not await wait_report("dive"): return
	# Fire a real ballistic ray through a nonvital part of the visible body.
	crow.apply_network_flight("orbit",0,Vector3.ZERO)
	crow.model.get_child(0).set_process(false)
	await physics_frame; await physics_frame
	var ray_from: Vector3=crow.to_global(Vector3(0,.12,-2))
	var ray_to: Vector3=crow.to_global(Vector3(0,.12,2))
	var query:=PhysicsRayQueryParameters3D.create(ray_from,ray_to,2); query.collide_with_areas=true; query.collide_with_bodies=false
	var hit: Dictionary=game.get_world_3d().direct_space_state.intersect_ray(query)
	if not check(not hit.is_empty() and hit.collider.get_meta("wolf",null)==crow and hit.collider.get_meta("hit_zone","")=="body","real physics ray intersects crow body collider"): return
	var prior: float=crow.health
	var weapon: Dictionary=game.WeaponCatalog.weapon(0)
	weapon.damage=8.0; weapon.spread=0.0; weapon.flat_damage=0.0
	game.shot_review.begin_shot()
	var excluded: Array[RID]=[]
	game.fire_ballistic(ray_from,(ray_to-ray_from).normalized(),weapon,game.shot_review.serial,1,excluded)
	check(crow.health<prior and not crow.dead,"real ballistic hit damages crow without treating it as humanoid")
	check(not game.shot_review.reports.is_empty() and game.shot_review.reports.back().species=="crow","ballistic report selects crow anatomy")
	# The broad visible wings must also be shootable without inventing vital organs.
	await physics_frame; await physics_frame
	var wing: Node3D=crow.model.get_child(0).wings[1]
	var wing_from:=wing.to_global(Vector3(.45,1,-.1)); var wing_to:=wing.to_global(Vector3(.45,-1,-.1))
	var wing_query:=PhysicsRayQueryParameters3D.create(wing_from,wing_to,2); wing_query.collide_with_areas=true; wing_query.collide_with_bodies=false
	var wing_hit: Dictionary=game.get_world_3d().direct_space_state.intersect_ray(wing_query)
	if not check(not wing_hit.is_empty() and wing_hit.collider.get_meta("wolf",null)==crow and wing_hit.collider.get_meta("hit_zone","")=="wing","real ray hits the animated wing collider"): return
	game.shot_review.begin_shot()
	game.fire_ballistic(wing_from,(wing_to-wing_from).normalized(),weapon,game.shot_review.serial,1,excluded)
	check(not game.shot_review.reports.is_empty() and game.shot_review.reports.back().zone=="WING" and game.shot_review.reports.back().organs.is_empty() and not crow.dead,"wing hit deals ordinary damage without false vital hits")
	probe.rpc_id(id,"command","injury",{"id":crow.get_instance_id(),"health":crow.health})
	if not await wait_report("injury"): return
	game.rituals.give(id,"crow")
	probe.rpc_id(id,"command","perk",{})
	if not await wait_report("perk"): return
	check(game.rituals.count("crow",id)==1 and is_equal_approx(game.rituals.factor("accuracy",id),.85),"crow focus changes host-authoritative guest spread")
	crow.health=crow.max_health*.05
	check(game.rituals.eligible(crow),"incapacitated crow is eligible for its new ritual perk")
	crow.damage(10000,true)
	probe.rpc_id(id,"command","death",{"id":crow.get_instance_id()})
	if not await wait_report("death"): return
	probe.rpc_id(id,"command","done",{})
	await create_timer(.3).timeout
func run_guest() -> void:
	if not await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)):
		check(false,"guest ENet join completed"); return
	probe.rpc_id(1,"report","joined",game.coop.local_peer_id==0 and game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,{})
	var initial_wing:=0.0
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front(); var before:=failures
		match request.stage:
			"flight","dive":
				var expected: Dictionary=request.data
				var phase_state: String="windup" if request.stage=="flight" else "dive"
				if not await wait_for(func():return game.coop.replicas.has(expected.id) and game.coop.replicas[expected.id].flight_state==phase_state and game.coop.replicas[expected.id].position.distance_to(expected.p)<.001):
					check(false,"crow flight snapshot arrived")
				else:
					var bird=game.coop.replicas[expected.id]
					check(bird.species=="crow" and bird.health==45 and bird.max_health==45,"crow identity and HP replicate")
					check(bird.rotation.is_equal_approx(expected.heading) and is_equal_approx(bird.flight_phase,expected.phase),"flight orientation and phase replicate")
					var model=bird.model.get_child(0)
					check(model.wings.size()==2 and model.flight_state==phase_state,"wing model displays replicated "+phase_state+" cue")
					if request.stage=="flight": initial_wing=model.wings[0].rotation.z
					else: check(not is_equal_approx(initial_wing,model.wings[0].rotation.z),"dive changes the visible wing pose")
			"injury":
				check(await wait_for(func():return is_equal_approx(game.coop.replicas[request.data.id].health,request.data.health)),"real crow hit health reaches guest")
			"perk":
				check(await wait_for(func():return game.rituals.count("crow")==1),"crow focus arrives by ritual RPC")
				check(is_equal_approx(game.rituals.factor("accuracy"),.85) and game.progress.ritual_boons.get("crow",0)==1,"crow focus affects spread and persists in guest profile")
			"death":
				check(await wait_for(func():return game.coop.replicas[request.data.id].dead and game.coop.replicas[request.data.id].flight_state=="grounded"),"crow death and grounded pose replicate")
				var bird=game.coop.replicas[request.data.id]
				check(bird.find_children("*","Area3D",true,false).all(func(area):return area.collision_layer==0),"dead crow replica cannot block bullets")
			"done": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
