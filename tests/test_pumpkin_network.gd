extends "res://tests/test_seasonal_network.gd"
## New encounter and aurora use the same real ENet authority path as released co-op.
func scenario() -> String: return "PUMPKIN"

func run_host() -> void:
	if not await wait_report("joined"): return
	var id: int=reports.joined.peer
	var Director=preload("res://scripts/campaign_director.gd")
	check(not Director.encounter_choices(2).has("pumpkins") and Director.encounter_choices(3).has("pumpkins"),"pumpkin encounters begin at level three")
	game.set_mode("playing"); game.level=3
	game.campaign.event="pumpkins"; game.campaign.event_origin=game.campaign.encounter_point(); game.campaign.launch_event()
	var pumpkins=game.nodes_in_group("campaign_threats").filter(func(a):return a.species=="pumpkin_man")
	if not check(pumpkins.size()==2,"optional encounter spawns exactly two pumpkin men"): return
	for actor in pumpkins: actor.set_physics_process(false)
	check(pumpkins.all(func(a):return not a.get_meta("mission",false) and a.max_health==240),"encounter keeps mission quotas and fair fixed HP")
	var pumpkin=pumpkins[0]
	pumpkin.attack_windup=.8; pumpkin.current_motion_speed=0
	var weather=game.world.weather
	weather.season=3; weather.hour=22; weather.blood_moon=false
	weather.condition="aurora"; weather.encounter_weather=""; weather.aurora_phase=1.25; weather.revision=92; weather.apply()
	weather.set_process(false)
	probe.rpc_id(id,"command","replication",{"id":pumpkin.get_instance_id(),"p":pumpkin.position,"phase":weather.aurora_phase})
	if not await wait_report("replication"): return
	pumpkin.attack_windup=0; pumpkin.rush_left=.4; pumpkin.current_motion_speed=5
	pumpkin.position=game.world.wolf_nav.move_position(pumpkin.position,1.0,0)
	probe.rpc_id(id,"command","rush",{"id":pumpkin.get_instance_id(),"p":pumpkin.position})
	if not await wait_report("rush"): return
	pumpkin.rush_left=0; pumpkin.current_motion_speed=0; pumpkin.rotation=Vector3.ZERO
	# Place a real remote hunter behind the actor for a nonvital ballistic shot.
	var stand: Vector3=game.world.nav.move_position(pumpkin.position,0,-1.8)
	var avatar=game.coop.avatars[id]
	avatar.position=stand; avatar.jump_height=0; avatar.is_climbing=false
	game.coop.send_to(id,"correct_position",[stand,false,0.0])
	var ray_from: Vector3=pumpkin.position+Vector3(0,.95,-1.8)
	var ray_to: Vector3=pumpkin.position+Vector3(0,.95,1.0)
	probe.rpc_id(id,"command","shoot",{"id":pumpkin.get_instance_id(),"stand":stand,"origin":ray_from,"direction":(ray_to-ray_from).normalized()})
	if not await wait_report("shoot"): return
	check(pumpkin.health>0 and pumpkin.health<240 and int(pumpkin.get_meta("kill_peer",0))==id,"remote ballistic RPC damages pumpkin and records guest credit")
	# Incapacitation offers the new perk through the real ritual request RPC.
	pumpkin.health=12; pumpkin.reaction.hold_incapacitated()
	var before_money: int=game.progress.money
	var before_rewards: int=game.coop.reward_serial
	probe.rpc_id(id,"command","sacrifice",{"id":pumpkin.get_instance_id()})
	if not check(await wait_for(func():return game.rituals.tasks.has(id),8),"host accepts guest pumpkin sacrifice request"): return
	game.rituals._process(game.rituals.DURATION+.01)
	if not await wait_report("sacrifice"): return
	check(pumpkin.dead and game.rituals.count("pumpkin_man",id)==1 and is_equal_approx(game.rituals.factor("bandage",id),.75),"host grants distinct pumpkin bandaging perk")
	await process_frame
	check(game.progress.money==before_money+35 and game.coop.reward_serial==before_rewards+1,"pumpkin sacrifice pays standard kill reward exactly once")
	var slot: int=int(game.coop.slots[id])+1
	check(game.kill_board.rows.get(slot,{}).get("species",{}).get("pumpkin_man",0)==1,"pumpkin kill is recorded for the guest in hunt ledger")
	pumpkin.damage(9999,true)
	check(game.coop.reward_serial==before_rewards+1,"dead pumpkin cannot award a second payout")
	probe.rpc_id(id,"command","perk_and_death",{"id":pumpkin.get_instance_id(),"slot":slot})
	if not await wait_report("perk_and_death"): return
	# Same condition during daytime must suppress the effect on both peers.
	weather.hour=12; weather.apply()
	probe.rpc_id(id,"command","daylight",{})
	if not await wait_report("daylight"): return
	probe.rpc_id(id,"command","done",{})
	await create_timer(.3).timeout

func run_guest() -> void:
	if not await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)):
		check(false,"guest ENet join completed"); return
	probe.rpc_id(1,"report","joined",game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,{})
	var wallet_before: int=game.progress.money
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front(); var before:=failures
		match request.stage:
			"replication":
				var expected: Dictionary=request.data
				if not check(await wait_for(func():return game.coop.replicas.has(expected.id) and game.world.weather.condition=="aurora",8),"pumpkin and aurora snapshots arrive over ENet"): return
				var actor=game.coop.replicas[expected.id]
				check(actor.get_script().resource_path=="res://scripts/pumpkin_man.gd" and actor.health==240 and actor.max_health==240,"guest creates custom pumpkin actor with 240 HP")
				check(actor.position.distance_to(expected.p)<.01 and actor.model.get_child(0).attacking,"pumpkin position and warning animation replicate")
				check(actor.get_identification().begins_with("PUMPKIN MAN"),"pumpkin identification uses readable name")
				var weather=game.world.weather
				check(weather.aurora_visible() and weather.hour==22 and weather.season==3 and absf(angle_difference(weather.aurora_phase,expected.phase))<.03,"northern lights and animation phase synchronize")
				var sky: ShaderMaterial=game.world.get_node("CoastalAtmosphere").environment.sky.sky_material
				check(float(sky.get_shader_parameter("aurora_strength"))>0 and absf(angle_difference(float(sky.get_shader_parameter("aurora_phase")),weather.aurora_phase))<.001,"guest sky displays synchronized aurora")
			"rush":
				var expected: Dictionary=request.data
				check(await wait_for(func():return game.coop.replicas[expected.id].position.distance_to(expected.p)<.01 and is_equal_approx(game.coop.replicas[expected.id].model.get_child(0).motion,5.0),6),"active pumpkin rush speed and position reach guest")
				check(game.coop.replicas[expected.id].model.get_child(0).attacking,"rush remains visibly threatening after windup")
			"shoot":
				var expected: Dictionary=request.data
				check(await wait_for(func():return game.player.position.distance_to(expected.stand)<.05,6),"guest arrives at ballistic test position")
				game.shot_review.begin_shot()
				game.coop.submit_shot(expected.origin,expected.direction,0,game.shot_review.serial)
				check(await wait_for(func():return game.coop.replicas[expected.id].health<240,6),"real guest shot damages authoritative pumpkin")
				check(await wait_for(func():return not game.shot_review.reports.is_empty(),6),"pumpkin ballistic report returns to shooter")
				if not game.shot_review.reports.is_empty():
					check(game.shot_review.reports.back().species=="pumpkin_man","shot report preserves pumpkin anatomy identity")
					game.shot_review._process(0)
					check(game.shot_review.human.visible,"pumpkin hit selects humanoid X-ray")
			"sacrifice":
				var actor=game.coop.replicas[request.data.id]
				check(await wait_for(func():return game.rituals.eligible(actor),6),"incapacitated pumpkin is available for sacrifice")
				wallet_before=game.progress.money
				game.coop.send_to(1,"ritual_request",[request.data.id])
				check(await wait_for(func():return game.rituals.count("pumpkin_man")==1,8),"guest receives pumpkin perk after authoritative ritual")
			"perk_and_death":
				check(await wait_for(func():return game.coop.replicas[request.data.id].dead and game.progress.money==wallet_before+35,6),"pumpkin death and single reward reach guest")
				check(game.progress.ritual_boons.get("pumpkin_man",0)==1 and is_equal_approx(game.rituals.factor("bandage"),.75),"pumpkin perk persists and changes local bandaging factor")
				check(game.rituals.status_entries().any(func(entry):return entry.name=="HARVEST MENDING" and entry.description=="25% shorter bandaging"),"new perk has compact meaningful status text")
				check(await wait_for(func():return game.kill_board.rows.get(request.data.slot,{}).get("species",{}).get("pumpkin_man",0)==1,6),"guest sees pumpkin kill in synchronized ledger")
				game.player.bleeding_rate=1; game.bandage_left=0; game.use_bandage()
				check(is_equal_approx(game.bandage_left,1.8),"new perk reduces real bandage application to 1.8 seconds")
				check(game.coop.replicas[request.data.id].find_children("*","Area3D",true,false).all(func(area):return area.collision_layer==0),"dead pumpkin replica stops blocking shots")
			"daylight":
				check(await wait_for(func():return game.world.weather.hour==12 and not game.world.weather.aurora_visible(),6),"daytime suppresses northern lights on guest")
				var sky: ShaderMaterial=game.world.get_node("CoastalAtmosphere").environment.sky.sky_material
				check(is_zero_approx(float(sky.get_shader_parameter("aurora_strength"))),"daytime sky removes aurora effect")
			"done": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
