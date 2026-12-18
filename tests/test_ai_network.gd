extends "res://tests/test_seasonal_network.gd"
## Real ENet snapshots/events; complete flight cycles live in test_flying_ai.gd.
const Discovery=preload("res://scripts/seasonal_discovery_audio.gd")
const FLYERS: Array[String]=["santa","angel","crow"]
var actors: Dictionary={}
var actor_ids: Dictionary={}

func scenario() -> String: return "AI"

func open_ground() -> Vector3:
	var anchor: Vector3=game.world.exterior_rally_point
	for radius in [0.0,5.0,10.0,20.0,30.0]:
		for i in 12:
			var sample: Vector3=anchor+Vector3(cos(i*TAU/12),0,sin(i*TAU/12))*radius
			var cell: int=game.world.wolf_nav.nearest(sample.x,sample.z,3)
			if cell<0: continue
			var point: Vector3=game.world.wolf_nav.point(cell)
			if game.world.is_mob_excluded(point): continue
			var box:=BoxShape3D.new(); box.size=Vector3(4.0,18,7.0)
			var query:=PhysicsShapeQueryParameters3D.new(); query.shape=box; query.collision_mask=1
			query.transform=Transform3D(Basis.IDENTITY,point+Vector3(0,9.4,1.75))
			if game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return point
	return Vector3.INF

func create_actor(kind: String,point: Vector3) -> Node3D:
	var script=load("res://scripts/crow_enemy.gd") if kind=="crow" else load("res://scripts/supernatural_actor.gd") if kind in ["angel","devil"] else load("res://scripts/seasonal_enemy.gd")
	var actor=script.new(); actor.game=game; actor.species=kind; game.add_child(actor)
	actor.home=point; actor.position=point; actor.set_physics_process(false); actor.set_process(false)
	actor.reaction.set_process(false); actor.reaction.set_physics_process(false)
	actors[kind]=actor; actor_ids[kind]=actor.get_instance_id()
	return actor

func stage_flight(index: int) -> Dictionary:
	var expected: Dictionary={}
	for kind in FLYERS:
		var actor=actors[kind]
		var states: Array=["orbit","windup","dive","recover"] if kind=="crow" else ["approach","windup","dive","recover"] if kind=="angel" else ["approach","windup","attack","recover"]
		actor.flight_state=states[index]; actor.flight_phase=2.25+index
		actor.position=actor.home+Vector3(index*.12,6.0 if kind!="santa" else 12.0,0)
		actor.rotation=Vector3(.08*index,.35+.1*index,-.04*index) if kind=="crow" else Vector3(0,.35+.1*index,0)
		if kind!="crow": actor.flight_motion_speed=0.0 if index==1 else 4.2; actor.update_flight_visual()
		else: actor.update_visual()
		expected[kind]={"id":actor_ids[kind],"p":actor.position,"heading":actor.rotation,"state":actor.flight_state,"phase":actor.flight_phase,"speed":0.0 if index==1 else 4.2}
	return expected

func run_host() -> void:
	for actor in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"): actor.set_physics_process(false)
	if not await wait_report("joined"): return
	var peer: int=reports.joined.peer
	var ground:=open_ground()
	if not check(ground.is_finite() and not game.world.is_mob_excluded(ground),"fixture uses clear reachable outdoor terrain"): return
	game.player.reset_at(ground); game.set_mode("playing")
	for kind in FLYERS: create_actor(kind,ground)
	var sint=create_actor("sinterklaas",ground)
	sint.position=game.world.wolf_nav.move_position(ground,1.5,0)
	var devil=create_actor("devil",ground)
	await physics_frame; await physics_frame
	for stage in 4:
		var expected:=stage_flight(stage)
		sint.ground_motion_speed=2.3 if stage==0 else 0.0
		# A retained route must not make a planted attacker look as if walking.
		sint.route=PackedVector3Array([sint.position+Vector3(2,0,0)])
		expected.sinterklaas={"id":actor_ids.sinterklaas,"speed":sint.ground_motion_speed}
		devil.ground_motion_speed=sint.ground_motion_speed
		expected.devil={"id":actor_ids.devil,"speed":devil.ground_motion_speed}
		probe.rpc_id(peer,"command","phase_%d"%stage,expected)
		if not await wait_report("phase_%d"%stage): return
	check(Discovery.manager_for(game).event_count==0,"flight snapshots alone never trigger discovery songs")
	check(Discovery.discover(actors.santa,game.player),"actual Santa discovery passes exposed-target and LOS validation")
	check(Discovery.discover(sint,game.player),"actual Sinterklaas discovery passes exposed-target and LOS validation")
	check(Discovery.manager_for(game).event_count==2,"host plays exactly one discovery event per leader")
	probe.rpc_id(peer,"command","discovery",{"ids":actor_ids})
	if not await wait_report("discovery"): return
	for i in 6:
		for kind in ["santa","sinterklaas"]:
			actors[kind].alerted=not actors[kind].alerted
			Discovery.discover(actors[kind],game.player)
	# Deliberately duplicate one reliable event and send another with a stale epoch.
	game.coop.broadcast_seasonal_discovery(actor_ids.santa,"santa",actors.santa.position)
	game.coop.send_to(peer,"seasonal_discovery",[987654321,"santa",actors.santa.position,game.coop.generation-1])
	probe.rpc_id(peer,"command","dedupe",{})
	if not await wait_report("dedupe"): return
	check(Discovery.manager_for(game).event_count==2,"host deduplicates explicit repeated discovery packets")
	# Recreate existing actors as a late join would, with no historical event replay.
	probe.rpc_id(peer,"command","late_snapshot",{"ids":actor_ids})
	if not await wait_report("late_snapshot"): return
	for kind in FLYERS:
		var actor=actors[kind]
		actor.health=actor.max_health*.55; actor.reaction.down=1.2; actor.reaction.flinch=.8
		actor.flight_state="recover"; actor.flight_phase=9.5
	probe.rpc_id(peer,"command","injury",{"ids":actor_ids})
	if not await wait_report("injury"): return
	var grounded: Dictionary={}
	for kind in FLYERS:
		var actor=actors[kind]
		actor.damage(100000,false)
		for i in 180: actor._physics_process(1.0/30.0)
		var floor_height: float=game.world.wolf_nav.height_at(actor.position.x,actor.position.z)
		check(actor.dead and actor.flight_state=="grounded" and is_finite(floor_height) and absf(actor.position.y-floor_height)<.25,kind+" death settles onto a reachable floor")
		grounded[kind]={"id":actor_ids[kind],"p":actor.position,"phase":actor.flight_phase}
	probe.rpc_id(peer,"command","grounded",grounded)
	if not await wait_report("grounded"): return
	# A living wolf can leave its maul while the avatar still holds the old ID.
	# The host snapshot guard must release the real guest's local struggle.
	var avatar=game.coop.avatars[peer]
	avatar.position=ground; avatar.jump_height=0; avatar.is_climbing=false
	game.coop.send_to(peer,"correct_position",[ground,false,0.0])
	var attacker=game.supernatural.spawn("angel",ground+Vector3.UP*7)
	attacker.set_physics_process(false)
	check(attacker.begin_dive_warning(avatar),"Angel targets the online guest")
	attacker.fly(.26)
	check(attacker.aim_locked,"Host locks the dive before warning the guest")
	probe.rpc_id(peer,"command","dive_warning",{})
	if not await wait_report("dive_warning"): return
	attacker.queue_free()
	for reason in ["killed","retreated"]:
		var wolf=game.WolfScript.new()
		wolf.configure(game,game.world.wolf_nav,1,11337)
		game.add_child(wolf); game.wolves.append(wolf)
		wolf.set_physics_process(false); wolf._ensure_reaction(); wolf.reaction.set_process(false)
		wolf.position=game.world.wolf_nav.move_position(ground,1.0,0)
		probe.rpc_id(peer,"command","maul_prepare_"+reason,{"id":wolf.get_instance_id(),"p":ground})
		if not await wait_report("maul_prepare_"+reason): return
		wolf.hunted_hunter=avatar; wolf._enter_state("maul",99)
		check(game.coop.begin_remote_maul(wolf,avatar),"authority starts a real remote maul before "+reason)
		probe.rpc_id(peer,"command","maul_active_"+reason,{"id":wolf.get_instance_id()})
		if not await wait_report("maul_active_"+reason): return
		if reason=="killed":
			wolf.health=wolf.max_health*.05; wolf.reaction.hold_incapacitated()
			check(wolf.locked_bite(),"ordinary wolf stays attached even at low health")
			wolf.damage(1000)
		else: wolf.end_struggle(false)
		check(wolf.behavior!="maul","wolf leaves maul after "+reason)
		check(await wait_for(func():return avatar.mauling==0,12),"host clears stale remote maul lock after "+reason)
		probe.rpc_id(peer,"command","maul_released_"+reason,{"id":wolf.get_instance_id()})
		if not await wait_report("maul_released_"+reason): return
	probe.rpc_id(peer,"command","done",{})
	await create_timer(.3).timeout

func flight_matches(expected: Dictionary) -> bool:
	for kind in FLYERS:
		var item: Dictionary=expected[kind]
		if not game.coop.replicas.has(item.id): return false
		var actor=game.coop.replicas[item.id]
		if actor.flight_state!=item.state or actor.position.distance_to(item.p)>.02: return false
		if absf(actor.flight_phase-float(item.phase))>.25: return false
	return true

func run_guest() -> void:
	if not await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)):
		check(false,"guest ENet join completed"); return
	probe.rpc_id(1,"report","joined",game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,{})
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front(); var before:=failures
		if str(request.stage).begins_with("phase_"):
			var expected: Dictionary=request.data
			if check(await wait_for(func():return flight_matches(expected),12),"flight states and poses arrive over real ENet: "+request.stage):
				for kind in FLYERS:
					var actor=game.coop.replicas[expected[kind].id]
					var visual=actor.model.get_child(0)
					check(not actor.is_physics_processing(),kind+" replica remains host-authoritative")
					if kind=="crow":
						check(visual.flight_state==expected[kind].state and actor.rotation.is_equal_approx(expected[kind].heading),"crow wing pose and bank angle follow flight state")
					else:
						check(is_equal_approx(visual.motion,float(expected[kind].speed)),kind+" flight animation distinguishes hovering from movement")
						check(visual.attacking==(expected[kind].state in ["windup","attack","dive"]),kind+" warning/attack animation follows state")
				var sint=game.coop.replicas[expected.sinterklaas.id]
				check(is_equal_approx(sint.model.get_child(0).motion,float(expected.sinterklaas.speed)),"ground actor uses actual speed despite a retained route")
				var devil=game.coop.replicas[expected.devil.id]
				check(is_equal_approx(devil.model.get_child(0).motion,float(expected.devil.speed)),"devil animation replicates moving versus planted speed")
		elif request.stage=="dive_warning":
			check(await wait_for(func():return game.notice.contains("ANGEL DIVING"),6),"Only the targeted guest receives the dodge cue")
		elif str(request.stage).begins_with("maul_prepare_"):
			check(await wait_for(func():return game.coop.replicas.has(request.data.id) and game.player.position.distance_to(request.data.p)<.05,12),"remote victim and living wolf are ready outdoors")
			game.struggle_grace=0
			check(not game.is_player_safe() and not game.is_struggling(),"remote hunter is eligible for the next maul")
		elif str(request.stage).begins_with("maul_active_"):
			check(await wait_for(func():return game.is_struggling(),12),"actual maul RPC starts the guest's struggle")
			check(game.struggle_wolf==game.coop.replicas[request.data.id],"guest struggle targets the authoritative wolf replica")
		elif str(request.stage).begins_with("maul_released_"):
			check(await wait_for(func():return not game.is_struggling(),12),"wolf "+str(request.stage).trim_prefix("maul_released_")+" reliably releases guest struggle")
			if request.stage=="maul_released_killed":
				check(await wait_for(func(): return not game.coop.replicas.has(request.data.id) or game.coop.replicas[request.data.id].dead,12),"guest sees wolf death")
			else:
				check(game.coop.replicas.has(request.data.id) and not game.coop.replicas[request.data.id].dead,"forced retreat clears stale locks")
		else:
			match request.stage:
				"discovery":
					check(await wait_for(func():return Discovery.manager_for(game).event_count==2,12),"Santa and Sinterklaas reliable discovery events arrive exactly once")
					check(Discovery.manager_for(game).seen.has(request.data.ids.santa) and Discovery.manager_for(game).seen.has(request.data.ids.sinterklaas),"received cues identify both authoritative enemies")
				"dedupe":
					await create_timer(.4).timeout
					check(Discovery.manager_for(game).event_count==2 and not Discovery.manager_for(game).seen.has(987654321),"repeated engagement, duplicate packet and stale epoch do not replay music")
				"late_snapshot":
					Discovery.reset(game)
					for id in request.data.ids.values():
						if game.coop.replicas.has(id): game.coop.replicas[id].queue_free(); game.coop.replicas.erase(id)
					check(await wait_for(func():return request.data.ids.values().all(func(id):return game.coop.replicas.has(id)),12),"existing enemies rebuild from snapshots for a late viewer")
					await create_timer(.3).timeout
					check(Discovery.manager_for(game).event_count==0,"recreated alerted actors do not replay historical discovery songs")
				"injury":
					for kind in FLYERS:
						var id: int=request.data.ids[kind]
						check(await wait_for(func():return game.coop.replicas.has(id) and game.coop.replicas[id].health<game.coop.replicas[id].max_health*.6 and game.coop.replicas[id].reaction.down>.2,12),kind+" damage and injury state replicate")
				"grounded":
					for kind in FLYERS:
						var item: Dictionary=request.data[kind]
						check(await wait_for(func():return game.coop.replicas.has(item.id) and game.coop.replicas[item.id].dead and game.coop.replicas[item.id].flight_state=="grounded" and game.coop.replicas[item.id].position.distance_to(item.p)<.02,12),kind+" death and grounded pose replicate")
						var actor=game.coop.replicas[item.id]
						check(actor.find_children("*","Area3D",true,false).all(func(area):return area.collision_layer==0),kind+" dead replica loses combat hitboxes")
					check(Discovery.manager_for(game).event_count==0,"injuries and deaths never synthesize discovery events")
				"done": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
