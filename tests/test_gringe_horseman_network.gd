extends "res://tests/test_seasonal_network.gd"
const Discovery=preload("res://scripts/seasonal_discovery_audio.gd")
func scenario() -> String: return "GRINGE_HORSEMAN"

func run_host() -> void:
	if not await wait_report("joined"): return
	var id: int=reports.joined.peer
	game.set_mode("playing"); game.level=5
	game.campaign.event="gringes"; game.campaign.event_origin=game.campaign.encounter_point()
	var quota: int=game.wave_total
	game.campaign.launch_event()
	var army=game.nodes_in_group("campaign_threats").filter(func(a):return a.species=="gringe")
	check(army.size()==7 and army.all(func(a):return not a.get_meta("mission",false)),"two-player Gringe encounter spawns seven optional soldiers")
	check(game.wave_total==quota,"optional army preserves mission quota")
	for actor in army: actor.set_physics_process(false)
	var gringe=army[0]; gringe.attack_windup=.6
	var boss=game.campaign.spawn_threat("headless_horseman",game.campaign.random_point(65),true)
	boss.set_physics_process(false); boss.attack_windup=.9
	var ids: Array=[]
	for actor in army: ids.append(actor.get_instance_id())
	probe.rpc_id(id,"command","replication",{"army":ids,"gringe":gringe.get_instance_id(),"boss":boss.get_instance_id(),"position":boss.position})
	if not await wait_report("replication"): return
	game.level=18; game.campaign.event="armoured_polar_bears"; game.campaign.launch_event()
	var bears=game.nodes_in_group("campaign_threats").filter(func(a):return a.species=="armoured_polar_bear")
	if not check(bears.size()==2 and bears.all(func(a):return not a.get_meta("mission",false) and a.pack_members.size()==2) and game.wave_total==quota,"level18 optional polar patrol leaves mission quota unchanged"): return
	var polar=bears[0]; polar.set_physics_process(false); polar.ground_motion_speed=4
	probe.rpc_id(id,"command","polar",{"id":polar.get_instance_id(),"wing":bears[1].get_instance_id()})
	if not await wait_report("polar"): return
	game.coop.broadcast_seasonal_discovery(gringe.get_instance_id(),"gringe",gringe.position)
	game.coop.broadcast_seasonal_discovery(gringe.get_instance_id(),"gringe",gringe.position)
	probe.rpc_id(id,"command","music",{})
	if not await wait_report("music"): return
	boss.attack_windup=0; boss.rush_left=8; boss.current_motion_speed=8
	probe.rpc_id(id,"command","gallop",{"id":boss.get_instance_id()})
	if not await wait_report("gallop"): return
	var hit_area: Area3D=boss.find_children("*","Area3D",true,false)[0]
	game.coop.shooter=id
	game.resolve_weapon_hit({"collider":hit_area,"position":boss.to_global(Vector3(0,1.0,-1.10))},boss.global_basis*Vector3.BACK,game.WeaponCatalog.weapon(0),2)
	game.coop.shooter=1
	check(boss.health>0 and boss.health<2400,"main weapon-hit pipeline damages mounted boss without phantom vital instant kill")
	probe.rpc_id(id,"command","boss_report",{})
	if not await wait_report("boss_report"): return
	game.coop.shooter=id
	game.resolve_weapon_hit({"collider":polar.get_node("SteelArmor"),"position":polar.to_global(Vector3(.595,1.02,-.4))},polar.global_basis*Vector3.LEFT,game.WeaponCatalog.weapon(0),2)
	game.coop.shooter=1
	check(polar.health>0 and polar.health<520,"main weapon pipeline accepts polar armor collision and applies reduced damage")
	probe.rpc_id(id,"command","polar_report",{})
	if not await wait_report("polar_report"): return
	gringe.health=5; gringe.reaction.hold_incapacitated()
	check(game.rituals.eligible(gringe),"incapacitated Gringe qualifies for its own ritual")
	game.rituals.give(id,"gringe")
	check(is_equal_approx(game.rituals.factor("sprint_speed",id),1.1),"host applies Gringe sprint boon to the recipient")
	probe.rpc_id(id,"command","perk",{})
	if not await wait_report("perk"): return
	gringe.damage(9999,true); boss.damage(9999,true); polar.damage(9999,true)
	probe.rpc_id(id,"command","death",{"gringe":gringe.get_instance_id(),"boss":boss.get_instance_id(),"polar":polar.get_instance_id()})
	if not await wait_report("death"): return
	probe.rpc_id(id,"command","done",{})
	await create_timer(.3).timeout

func run_guest() -> void:
	if not await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)):
		check(false,"guest ENet join completed"); return
	probe.rpc_id(1,"report","joined",game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,{})
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front(); var before:=failures
		match request.stage:
			"replication":
				var data: Dictionary=request.data
				if not check(await wait_for(func():return data.army.all(func(id):return game.coop.replicas.has(id)) and game.coop.replicas.has(data.boss),12),"all army members and boss arrive over ENet"): return
				var gringe=game.coop.replicas[data.gringe]; var boss=game.coop.replicas[data.boss]
				check(gringe.get_script().resource_path=="res://scripts/gringe.gd" and gringe.health==125 and gringe.model.get_child(0).attacking,"Gringe custom model, health and warning synchronize")
				check(boss.get_script().resource_path=="res://scripts/headless_horseman.gd" and boss.health==2400 and boss.max_health==2400,"Headless Horseman custom actor and boss health synchronize")
				check(boss.position.distance_to(data.position)<.01 and boss.model.get_child(0).attacking and boss.get_meta("mission",false),"mounted boss position, warning and mission identity synchronize")
			"music":
				var manager=Discovery.manager_for(game)
				check(await wait_for(func():return manager.event_count==1,8),"one Gringe music event arrives despite duplicate reliable send")
				check(manager.last_event.species=="gringe" and absf(Discovery.CUES.gringe.get_length()-(32.0*60.0/138.0+.08))<.001,"guest selects historical Grieg score excerpt")
			"polar":
				if not check(await wait_for(func():return game.coop.replicas.has(request.data.id) and game.coop.replicas.has(request.data.wing),12),"polar pack arrives over ENet"): return
				var polar=game.coop.replicas[request.data.id]
				check(polar.get_script().resource_path=="res://scripts/armoured_polar_bear.gd" and polar.health==520 and polar.scale.is_equal_approx(Vector3.ONE*1.15),"polar type, health and anatomy scale replicate")
				check(polar.has_node("SteelArmor") and polar.limbs.parts.size()==4,"polar replica retains armor and limb state")
				check(await wait_for(func():return absf(polar.legs[0].rotation.x)>.01,4),"polar replica animates its gait from authoritative snapshot movement")
			"gallop":
				var boss=game.coop.replicas[request.data.id]
				check(await wait_for(func():return boss.model.get_child(0).motion>7.9 and boss.model.get_child(0).attacking,8),"boss gallop speed and attack animation reach guest")
			"perk":
				check(await wait_for(func():return game.rituals.count("gringe")==1,8),"Gringe power reliably reaches its recipient")
				check(is_equal_approx(game.rituals.factor("sprint_speed"),1.1) and game.progress.ritual_boons.get("gringe",0)==1,"Gringe sprint bonus and profile agree")
			"boss_report":
				check(await wait_for(func():return not game.shot_review.reports.is_empty(),8),"mounted boss shot report returns to guest through real RPC")
				if not game.shot_review.reports.is_empty():
					var report: Dictionary=game.shot_review.reports.back()
					check(report.species=="headless_horseman" and report.entry.is_finite() and report.end.is_finite() and report.body_depth_m>=0 and report.organs.is_empty(),"boss report includes complete finite trajectory with mounted anatomy")
					game.shot_review._process(0)
					check(game.shot_review.wildlife.visible and not game.shot_review.human.visible,"mounted boss selects custom wildlife X-ray rather than phantom human organs")
			"death":
				check(await wait_for(func():return game.coop.replicas[request.data.gringe].dead and game.coop.replicas[request.data.boss].dead,8),"Gringe and boss deaths synchronize")
				check(await wait_for(func():return game.coop.replicas[request.data.polar].dead,8),"polar bear death synchronizes")
			"polar_report":
				check(await wait_for(func():return not game.shot_review.reports.is_empty() and game.shot_review.reports.back().species=="armoured_polar_bear",8),"polar armor hit report returns through real RPC")
				if not game.shot_review.reports.is_empty():
					var report: Dictionary=game.shot_review.reports.back()
					check(report.get("armor_reduction",0)==.95 and report.organs.is_empty() and report.bleed==0 and report.entry.is_finite() and report.end.is_finite(),"remote report preserves armor reduction and complete trajectory")
					game.shot_review._process(0)
					check(game.shot_review.wildlife.visible and not game.shot_review.human.visible,"polar hit selects bear anatomy X-ray")
			"done": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
