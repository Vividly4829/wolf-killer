extends "res://tests/test_seasonal_network.gd"
## Real ENet fuse, cancellation, blast authority and blast-ward regression.
func scenario() -> String: return "CREEPER"
func arena() -> Vector3:
	var nav=game.world.wolf_nav
	for index in range(0,nav.reachable.size(),31):
		var p: Vector3=nav.point(nav.reachable[index])
		if game.world.is_mob_excluded(p): continue
		var clear:=true
		for direction in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var endpoint: Vector3=game.player.move_ground(p,direction.x*5,direction.z*5)
			if endpoint.distance_to(p+direction*5)>.15 or game.world.is_mob_excluded(endpoint): clear=false; break
			var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP,p+direction*5+Vector3.UP,1)
			if not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): clear=false; break
		if clear: return p
	return Vector3.INF
func place_guest(id: int,p: Vector3) -> void:
	game.coop.avatars[id].position=p; game.coop.avatars[id].jump_height=0; game.coop.avatars[id].is_climbing=false
	game.coop.send_to(id,"correct_position",[p,false,0.0])
func run_host() -> void:
	if not await wait_report("joined"): return
	var id: int=reports.joined.peer
	game.set_mode("playing"); game.level=4; game.sounds.silent=false
	var Director=preload("res://scripts/campaign_director.gd")
	check(not Director.encounter_choices(3).has("creepers") and Director.encounter_choices(4).has("creepers"),"creeper encounters start at level four")
	game.campaign.event="creepers"; game.campaign.event_origin=game.campaign.encounter_point(); game.campaign.launch_event()
	var actors=game.nodes_in_group("campaign_threats").filter(func(actor):return actor.species=="creeper")
	if not check(actors.size()==2 and actors.all(func(a):return a.health==90 and not a.get_meta("mission",false)),"encounter creates two optional 90HP creepers"): return
	for actor in actors: actor.set_physics_process(false)
	var point:=arena()
	if not check(point.is_finite(),"found open navigable blast arena"): return
	var creeper=actors[0]; creeper.position=point
	var offering=actors[1]; offering.position=point+Vector3(0,0,-10)
	game.player.reset_at(point+Vector3(0,0,5))
	var stand: Vector3=game.player.move_ground(point,1.6,0)
	place_guest(id,stand)
	probe.rpc_id(id,"command","ready_fuse",{"id":creeper.get_instance_id(),"p":stand})
	if not await wait_report("ready_fuse"): return
	check(creeper.begin_fuse(game.coop.avatars[id]),"host starts proximity fuse for guest")
	creeper._physics_process(.60)
	probe.rpc_id(id,"command","fuse",{"id":creeper.get_instance_id(),"progress":creeper.fuse_progress})
	if not await wait_report("fuse"): return
	probe.rpc_id(id,"command","escape",{"target":game.player.move_ground(point,5,0)})
	if not await wait_report("escape"): return
	creeper._physics_process(.05)
	check(creeper.creeper_state=="idle" and not creeper.exploded and is_zero_approx(creeper.fuse_progress),"escaping the radius cancels authoritative fuse")
	probe.rpc_id(id,"command","cancelled",{"id":creeper.get_instance_id()})
	if not await wait_report("cancelled"): return

	place_guest(id,stand)
	game.player.reset_at(game.player.move_ground(point,0,2.4))
	var cover:=StaticBody3D.new(); cover.collision_layer=1; game.add_child(cover)
	var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new(); box.size=Vector3(1.6,3,.25)
	shape.shape=box; cover.add_child(shape); cover.position=point+Vector3(0,1.3,1.15)
	await physics_frame; await physics_frame
	var hp: float=game.health; var guest_hp: float=game.coop.avatars[id].health
	var credit: int=game.coop.reward_serial
	probe.rpc_id(id,"command","ready_blast",{"p":stand})
	if not await wait_report("ready_blast"): return
	check(creeper.begin_fuse(game.coop.avatars[id]),"creeper can start a fresh fuse after escape")
	creeper._physics_process(1.51)
	var damaged: float=game.coop.avatars[id].health
	var expected: float=42.0*(1.0-(point+Vector3.UP*.9).distance_to(stand+Vector3.UP)/4.5)
	check(creeper.exploded and creeper.dead and creeper.creeper_state=="spent","completed fuse explodes and consumes creeper")
	check(is_equal_approx(guest_hp-damaged,expected) and is_equal_approx(game.health,hp),"host applies falloff damage to exposed guest and respects solid cover")
	check(game.nodes_in_group("explosion_effects").size()==1 and game.coop.reward_serial==credit,"self explosion creates one effect and no hunter payout")
	creeper.detonate(); creeper._physics_process(1.6)
	check(is_equal_approx(game.coop.avatars[id].health,damaged) and game.nodes_in_group("explosion_effects").size()==1,"repeated fuse ticks cannot duplicate explosion or damage")
	probe.rpc_id(id,"command","exploded",{"id":creeper.get_instance_id(),"health":damaged})
	if not await wait_report("exploded"): return
	cover.queue_free(); await physics_frame; await physics_frame

	# Shoot a separate creeper through its block head with the real guest RPC.
	var shot=game.campaign.spawn_threat("creeper",point,false); shot.position=point; shot.set_physics_process(false)
	stand=game.player.move_ground(point,0,-1.8)
	place_guest(id,stand); game.player.reset_at(point+Vector3(0,0,5))
	probe.rpc_id(id,"command","shoot",{"id":shot.get_instance_id(),"p":stand,"origin":point+Vector3(0,1.54,-1.8)})
	if not await wait_report("shoot"): return
	check(shot.dead and not shot.exploded,"ballistic headshot kills creeper without a blast")

	# A disabled offering grants the new perk through the ordinary remote ritual.
	offering.position=point; offering.health=5; offering.reaction.hold_incapacitated()
	game.kill_board.mark(offering,"DISABLING SHOT",id)
	probe.rpc_id(id,"command","sacrifice",{"id":offering.get_instance_id()})
	if not check(await wait_for(func():return game.rituals.tasks.has(id),8),"host accepts incapacitated creeper sacrifice"): return
	game.rituals._process(game.rituals.DURATION+.01)
	if not await wait_report("sacrifice"): return
	check(offering.dead and not offering.exploded and is_equal_approx(game.rituals.factor("blast_resistance",id),.75),"creeper sacrifice grants host-authoritative blast ward")

	# The existing grenade detonation path must share the new perk with creature blasts.
	var local_pos: Vector3=game.player.move_ground(point,-4.8,0)
	var remote_pos: Vector3=game.player.move_ground(point,4.8,0)
	game.player.reset_at(local_pos); place_guest(id,remote_pos)
	probe.rpc_id(id,"command","ready_grenade",{"p":remote_pos})
	if not await wait_report("ready_grenade"): return
	hp=game.health; guest_hp=game.coop.avatars[id].health
	var grenade=preload("res://scripts/crossbow_bolt.gd").new(); game.add_child(grenade)
	var spec: Dictionary=game.WeaponCatalog.weapon(24)
	var origin:=point+Vector3.UP*.8
	grenade.launch(game,origin,Vector3.UP,spec); grenade.set_physics_process(false)
	game.shot_review.begin_shot(); grenade.review_serial=game.shot_review.serial
	grenade.detonate()
	var local_expected: float=spec.damage*(1-origin.distance_to(local_pos+Vector3.UP*.8)/spec.blast_radius)
	var remote_expected: float=spec.damage*(1-origin.distance_to(remote_pos+Vector3.UP*.8)/spec.blast_radius)*.75
	check(is_equal_approx(hp-game.health,local_expected),"unprotected hunter keeps original grenade damage")
	check(is_equal_approx(guest_hp-game.coop.avatars[id].health,remote_expected),"actual grenade detonation applies guest blast ward once")
	probe.rpc_id(id,"command","grenade",{"health":game.coop.avatars[id].health})
	if not await wait_report("grenade"): return
	probe.rpc_id(id,"command","done",{})
	await create_timer(.3).timeout
func run_guest() -> void:
	if not await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)):
		check(false,"guest ENet join completed"); return
	game.sounds.silent=false
	probe.rpc_id(1,"report","joined",game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,{})
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front(); var before:=failures
		match request.stage:
			"ready_fuse","ready_blast","ready_grenade":
				check(await wait_for(func():return game.player.position.distance_to(request.data.p)<.05,6),"guest reaches "+request.stage+" fixture")
				if request.stage=="ready_fuse":
					check(await wait_for(func():return game.coop.replicas.has(request.data.id),6),"creeper custom replica arrives")
					var actor=game.coop.replicas[request.data.id]
					check(actor.get_script().resource_path=="res://scripts/creeper_enemy.gd" and actor.max_health==90 and actor.model.get_child(0).legs.size()==4,"creeper uses four-legged block model and90HP")
			"fuse":
				var actor=game.coop.replicas[request.data.id]
				check(await wait_for(func():return actor.creeper_state=="fusing" and is_equal_approx(actor.fuse_progress,request.data.progress),6),"fuse phase synchronizes over ENet")
				var model=actor.model.get_child(0)
				check(model.scale.x>1.01 and model.fuse_state=="fusing" and model.flash_on==(int(request.data.progress*(7+request.data.progress*5))%2==0),"guest sees authoritative swelling and flash warning")
				check(actor.hiss_player.stream.get_length()>=1.4 and actor.hiss_player.playing,"guest plays fuse hiss")
			"escape":
				var target: Vector3=request.data.target
				for index in 50:
					var step: Vector3=(target-game.player.position).limit_length(.25)
					game.player.position=game.player.move_ground(game.player.position,step.x,step.z)
					await create_timer(.05).timeout
					if game.player.position.distance_to(target)<.05: break
				await create_timer(.2).timeout
				check(game.player.position.distance_to(target)<.05,"guest can escape fuse through normal network movement")
			"cancelled":
				var actor=game.coop.replicas[request.data.id]
				check(await wait_for(func():return actor.creeper_state=="idle" and actor.fuse_progress==0,6),"cancelled fuse reaches guest")
				check(not actor.hiss_player.playing and actor.model.get_child(0).scale.is_equal_approx(Vector3.ONE),"defuse stops hiss and resets swelling")
			"exploded":
				var actor=game.coop.replicas[request.data.id]
				check(await wait_for(func():return actor.dead and actor.creeper_state=="spent" and is_equal_approx(game.health,request.data.health),6),"guest receives authoritative blast damage and spent state")
				check(not actor.model.get_child(0).visible and not actor.hiss_player.playing,"exploded creeper disappears and stops hissing")
				check(game.nodes_in_group("explosion_effects").size()==1,"guest receives exactly one explosion visual/audio effect")
				check(is_zero_approx(game.player.bleeding_rate),"blast does not add guest-only gunshot bleeding")
			"shoot":
				check(await wait_for(func():return game.coop.replicas.has(request.data.id) and game.player.position.distance_to(request.data.p)<.05,6),"guest reaches block-head shot fixture")
				game.shot_review.begin_shot(); game.coop.submit_shot(request.data.origin,Vector3.BACK,0,game.shot_review.serial)
				check(await wait_for(func():return game.coop.replicas[request.data.id].dead and not game.shot_review.reports.is_empty(),6),"real guest headshot kills creeper")
				if not game.shot_review.reports.is_empty():
					var hit: Dictionary=game.shot_review.reports.back()
					check(hit.species=="creeper" and hit.organs.has("brain"),"headshot uses creeper brain at visible block head")
					game.shot_review._process(0)
					check(game.shot_review.wildlife.visible and not game.shot_review.human.visible and game.shot_review.wildlife.species=="creeper","shot review selects dedicated block anatomy")
			"sacrifice":
				var actor=game.coop.replicas[request.data.id]
				check(await wait_for(func():return game.rituals.eligible(actor),6),"disabled creeper can be sacrificed")
				game.coop.send_to(1,"ritual_request",[request.data.id])
				check(await wait_for(func():return game.rituals.count("creeper")==1,8),"remote sacrifice grants blast ward")
				check(game.progress.ritual_boons.get("creeper",0)==1 and game.rituals.status_entries().any(func(entry):return entry.name=="BLAST WARD" and entry.description=="25% less explosion damage"),"blast ward persists with meaningful status text")
			"grenade":
				check(await wait_for(func():return is_equal_approx(game.health,request.data.health),6),"protected grenade damage agrees between host and guest")
				check(is_zero_approx(game.player.bleeding_rate),"grenade blast uses same injury semantics for both hunters")
			"done": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
