extends SceneTree
## Real split worlds: northern lights, the pumpkin encounter, sanctuary and rewards.
var failures := 0
var host: Node3D
var guest: Node3D
var session: Control
var creeper_cases_completed := false

func _initialize() -> void: call_deferred("run")
func check(ok: bool, caption: String) -> void:
	print("PASS " if ok else "FAIL ", caption)
	if not ok: failures += 1

func freeze(game: Node3D) -> void:
	game.set_process(false); game.player.set_physics_process(false); game.coop.set_process(false)
	# Initialize the ritual overlay before freezing its presentation callback.
	game.rituals._process(0)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.rituals.set_process(false)
	game.world.weather.set_process(false)
	for actor in game.wolves + game.nodes_in_group("wildlife") + game.nodes_in_group("campaign_threats"):
		actor.set_physics_process(false)

func sync() -> void:
	host.coop.clock += 1; host.coop._process(.1)

func place_guest(point: Vector3) -> void:
	guest.player.reset_at(point)
	host.coop.avatars[2].position = point
	host.coop.avatars[2].is_climbing = false; host.coop.avatars[2].jump_height = 0

func key(code: int, down: bool) -> void:
	var event := InputEventKey.new(); event.physical_keycode = code; event.pressed = down
	Input.parse_input_event(event); Input.flush_buffered_events()

func head_clearance() -> void:
	var info: Dictionary = preload("res://scripts/tower_house.gd").data().upper_floor
	var center := Vector3(info.center[0], info.height, info.center[2])
	host.player.reset_at(center)
	key(KEY_CTRL, true)
	for frame in 45: host.player._physics_process(1.0 / 60)
	check(host.player._eye_height < 1.10, "Upper-room jump fixture begins at crouched eye height")
	key(KEY_CTRL, false); host.player._physics_process(1.0 / 60); host.player.jump()
	check(host.player._jump_velocity > 0, "Jump starts immediately after releasing crouch")
	var highest: float = host.player.camera.global_position.y
	for frame in 150:
		host.player._physics_process(1.0 / 60)
		highest = maxf(highest, host.player.camera.global_position.y)
	check(highest < float(info.ceiling_height) - .05 and absf(host.player.position.y - float(info.height)) < .04, "Crouch-release jump respects the upper ceiling and lands upstairs")
	var ground: float = host.world.nav.height_at(center.x, center.z)
	host.player.reset_at(Vector3(center.x, ground, center.z))
	host.rituals.boons.wererabbit = 1
	host.player.jump(); host.player._jump_velocity = 14
	highest = host.player.camera.global_position.y
	for frame in 180:
		host.player._physics_process(1.0 / 60)
		highest = maxf(highest, host.player.camera.global_position.y)
	check(highest < float(info.height) - .05 and absf(host.player.position.y - ground) < .04, "Boosted ground-floor jump cannot pass through the upper slab or change floors")
	host.rituals.boons.erase("wererabbit")

func outdoor_stage() -> Vector3:
	# Prefer a northern coastal clearing so actual gameplay and the aurora share a frame.
	var candidates: Array[Vector3] = []
	var nav: RefCounted = host.world.wolf_nav
	for cell in nav.reachable:
		var point: Vector3 = nav.point(cell)
		if point.y < .5 or host.world.is_mob_excluded(point): continue
		if Vector2(point.x, point.z).distance_to(Vector2(host.world.spawn_position.x, host.world.spawn_position.z)) < 18: continue
		candidates.append(point)
	candidates.sort_custom(func(a: Vector3, b: Vector3): return a.z < b.z)
	for point in candidates:
		var valid := true
		for offset: Vector3 in [Vector3(-1, 0, 0), Vector3(1, 0, 0), Vector3(-1.3, 0, -7), Vector3(1.3, 0, -7)]:
			var target := point + offset
			var cell: int = nav.at(target.x, target.z)
			if not nav.valid(cell) or nav.distances[cell] < 0 or absf(nav.point(cell).y - point.y) > .4:
				valid = false; break
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 1.4, target + Vector3.UP * 1.4, 1)
			if not host.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): valid = false; break
		if valid: return point
	return Vector3.INF

func bandage(expected: float, caption: String) -> void:
	guest.player.bleeding_rate = 1.0; guest.bandage_left = 0; guest.health = guest.maximum_health()
	guest.use_bandage()
	check(is_equal_approx(guest.bandage_left, expected), caption + " uses the expected duration")
	guest._process(expected + .01)
	check(guest.bandage_left == 0 and guest.player.bleeding_rate == 0, caption + " still stops bleeding on completion")

func capture_scene(point: Vector3, label: String = "pumpkin-aurora-split") -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	for index in session.games.size():
		var game: Node3D = session.games[index]
		game.player.camera.current = true
		game.player.camera.look_at(game.player.camera.global_position + Vector3(-.10, .23, -1) * 20)
		game.player.weapon.visible = false; game.notice_left = 0; game.dialogue_left = 0
		session.views[index].size = Vector2i(1280, 360)
	session._process(0)
	await create_timer(.3).timeout; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/" + label + ".png")
	for index in session.views.size():
		session.views[index].get_texture().get_image().save_png("res://qa/" + label + "-player-%d.png" % (index + 1))
	print("PUMPKIN_AURORA_CAPTURE stage=", point)
	for game in session.games:
		game.player._update_rotation(); game.player.weapon.visible = true

func capture_island(original: Node3D) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	host = original; original.start_run(false, false, 3); freeze(original)
	await physics_frame; await physics_frame
	var point := outdoor_stage()
	if not point.is_finite(): return
	original.player.reset_at(point)
	var weather: Node = original.world.weather
	weather.condition = "aurora"; weather.hour = 22; weather.blood_moon = false
	weather.encounter_weather = ""; weather.aurora_phase = 1.25; weather.apply()
	original.campaign.event = "pumpkins"; original.campaign.event_origin = point + Vector3(0, 0, -7)
	original.campaign.launch_event()
	var pumpkins: Array = original.nodes_in_group("campaign_threats").filter(func(actor): return actor.species == "pumpkin_man")
	for index in pumpkins.size():
		pumpkins[index].set_physics_process(false)
		pumpkins[index].position = original.campaign.reachable(point + Vector3(-1.25 if index == 0 else 1.25, 0, -7))
		pumpkins[index].rotation.y = 0
	original.player.camera.current = true
	original.player.camera.look_at(original.player.camera.global_position + Vector3(-.10, .23, -1) * 20)
	original.player.weapon.hide(); original.notice_left = 0; original.dialogue_left = 0
	await create_timer(.5).timeout; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/pumpkin-aurora-island.png")

func creeper_checks(stage: Vector3) -> void:
	host.level = 4; guest.level = 4
	host.campaign.event = "creepers"; host.campaign.event_origin = stage + Vector3(0, 0, -7)
	host.campaign.launch_event()
	var creepers: Array = host.nodes_in_group("campaign_threats").filter(func(actor): return actor.species == "creeper")
	check(creepers.size() == 2, "Wave-four encounter adds two creepers alongside the completed pumpkin encounter")
	if creepers.size() != 2: return
	for i in creepers.size():
		creepers[i].set_physics_process(false)
		creepers[i].position = host.campaign.reachable(stage + Vector3(-1.3 if i == 0 else 1.3, 0, -5))
		creepers[i].rotation.y = 0
	var creeper: Node3D = creepers[0]
	host.player.reset_at(stage + Vector3(-.8, 0, 0)); place_guest(creeper.position + Vector3(0, 0, 2))
	guest.health = guest.maximum_health(); host.coop.avatars[2].health = guest.health
	check(creeper.begin_fuse(host.coop.avatars[2]), "Nearby split guest starts the authoritative creeper fuse")
	var flash_states: Dictionary = {}
	var matched := true
	for tick in 6:
		creeper._physics_process(.12); sync()
		var copy = guest.coop.replicas.get(creeper.get_instance_id())
		if not is_instance_valid(copy): matched = false; continue
		var model: Node3D = creeper.model.get_child(0)
		var remote_model: Node3D = copy.model.get_child(0)
		flash_states[model.flash_on] = true
		matched = matched and copy.creeper_state == "fusing" and is_equal_approx(copy.fuse_progress, creeper.fuse_progress) and model.flash_on == remote_model.flash_on and model.scale.is_equal_approx(remote_model.scale) and model.white_material != remote_model.white_material
	check(matched and flash_states.size() == 2, "Both viewports alternate the same white fuse flashes and swelling")
	await capture_scene(stage, "creeper-aurora-split")
	var before_host: int = host.nodes_in_group("explosion_effects").size()
	var before_guest: int = guest.nodes_in_group("explosion_effects").size()
	var hp: float = guest.health
	var host_money: int = host.progress.money; var guest_money: int = guest.progress.money
	# Setup a complete real cull job: this fixture is otherwise in preparation,
	# where the director has not installed a job yet.
	host.campaign.job = preload("res://scripts/campaign_catalog.gd").wave(1, 2).duplicate(true)
	host.campaign.job.kill["wolf"] = 2; host.campaign.done.clear()
	host.campaign.done["kill_wolf"] = 0; host.campaign.running = true
	host.campaign.completion_pending = false
	var blast_wolf: Node3D = host.campaign.spawn_wolf(creeper.position + Vector3(-1, 0, 0), false, true, 9001)
	blast_wolf.health = 5; blast_wolf.set_physics_process(false)
	var hunter_kills: int = host.run_kills
	creeper._physics_process(.9); sync()
	check(creeper.exploded and creeper.dead and creeper.creeper_state == "spent", "Completed proximity fuse detonates and consumes the creeper")
	check(host.nodes_in_group("explosion_effects").size() == before_host + 1 and guest.nodes_in_group("explosion_effects").size() == before_guest + 1, "One explosion effect appears in each independent viewport")
	check(guest.health < hp and is_equal_approx(guest.health, host.coop.avatars[2].health), "Blast damage agrees between the split guest and host authority")
	check(blast_wolf.dead and host.campaign.done.get("kill_wolf", 0) == 1, "Creeper blast can kill an actual mission wolf and advance the required cull")
	check(host.run_kills == hunter_kills and host.progress.money == host_money and guest.progress.money == guest_money, "Self-detonation and its environmental wolf kill award no hunter kills or credits")
	check(not blast_wolf.has_meta("environmental_damage"), "Temporary environmental-damage metadata is removed after the wolf blast")
	creeper.detonate(); creeper._physics_process(.1); sync()
	check(host.nodes_in_group("explosion_effects").size() == before_host + 1 and guest.nodes_in_group("explosion_effects").size() == before_guest + 1, "Repeated detonation and state updates cannot duplicate explosion effects")
	var replica = guest.coop.replicas.get(creeper.get_instance_id())
	check(replica.creeper_state == "spent" and not replica.model.get_child(0).visible, "Guest hides the consumed creeper after its single explosion")
	var second: Node3D = creepers[1]
	place_guest(second.position + Vector3(0, 0, 2)); second.begin_fuse(host.coop.avatars[2]); second._physics_process(.3)
	var upper: Dictionary = preload("res://scripts/tower_house.gd").data().upper_floor
	host.player.reset_at(host.world.spawn_position)
	place_guest(Vector3(upper.center[0], upper.height, upper.center[2]))
	second._physics_process(.1); sync()
	var second_replica = guest.coop.replicas.get(second.get_instance_id())
	check(second.creeper_state != "fusing" and second.fuse_progress == 0 and second_replica.creeper_state != "fusing" and not second_replica.model.get_child(0).flash_on, "Entering the upper sanctuary cancels the fuse and warning in both worlds")
	place_guest(second.position + Vector3(0, 0, 2)); second.begin_fuse(host.coop.avatars[2]); second._physics_process(.3)
	place_guest(second.position + Vector3(0, 0, 5)); second._physics_process(.1); sync()
	check(not second.exploded and second.creeper_state != "fusing" and second.fuse_progress == 0, "Escaping beyond four metres defuses the creeper")
	place_guest(second.position + Vector3(0, 0, 2)); second.begin_fuse(host.coop.avatars[2]); second._physics_process(.3)
	second.damage(second.health + 1, false); sync()
	check(second.dead and not second.exploded and guest.coop.replicas[second.get_instance_id()].creeper_state == "dead", "Killing a fusing creeper cancels detonation in both viewports")
	check(host.nodes_in_group("explosion_effects").size() == before_host + 1 and guest.nodes_in_group("explosion_effects").size() == before_guest + 1, "Shelter, retreat and lethal cancellation add no explosion effect")
	host.rituals.give(2, "creeper")
	guest.health = guest.maximum_health(); host.coop.avatars[2].health = guest.health
	hp = guest.health
	var inflicted: float = host.coop.explosion_hit(2, 40)
	check(is_equal_approx(inflicted, 30) and is_equal_approx(guest.health, hp - 30) and is_equal_approx(guest.health, host.coop.avatars[2].health), "BLAST WARD reduces explosion damage equally on both split peers")
	check(guest.rituals.count("pumpkin_man") == 2 and guest.rituals.count("creeper") == 1 and is_equal_approx(guest.rituals.factor("bandage"), pow(.75,1.75)), "Pumpkin bandaging and creeper blast protection perks coexist")
	creeper_cases_completed = true

func run() -> void:
	create_timer(240).timeout.connect(func(): print("PUMPKIN_AURORA timeout"); quit(2))
	if "--capture" in OS.get_cmdline_user_args(): root.mode = Window.MODE_WINDOWED; root.size = Vector2i(1280, 720)
	var original = load("res://scripts/main.gd").new()
	original.progress.transient = true; original.progress.save_path = "user://pumpkin_host_%d.cfg" % OS.get_process_id()
	root.add_child(original)
	await capture_island(original)
	if "--capture-island-only" in OS.get_cmdline_user_args():
		original.queue_free(); await process_frame; quit(0); return
	session = load("res://scripts/split_session.gd").new()
	session.secondary_save_path = "user://pumpkin_guest_%d.cfg" % OS.get_process_id(); root.add_child(session)
	await session.launch(original, 2)
	host = session.games[0]; guest = session.games[1]
	for game in session.games:
		game.progress.transient = true; freeze(game); game.rituals.clear()
	session.set_process(false)
	await physics_frame; await physics_frame
	head_clearance()
	var stage := outdoor_stage()
	check(stage.is_finite(), "Actual island offers a clear outdoor pumpkin-and-aurora encounter stage")
	if not stage.is_finite(): await cleanup(); finish(); return
	host.player.reset_at(stage + Vector3(-.8, 0, 0)); place_guest(stage + Vector3(.8, 0, 0))
	host.level = 3; guest.level = 3
	var weather: Node = host.world.weather
	weather.condition = "aurora"; weather.hour = 22; weather.blood_moon = false
	weather.encounter_weather = ""; weather.aurora_phase = 1.25; weather.apply()
	host.campaign.event = "pumpkins"; host.campaign.event_origin = stage + Vector3(0, 0, -7)
	host.campaign.launch_event()
	var pumpkins: Array = host.nodes_in_group("campaign_threats").filter(func(actor): return actor.species == "pumpkin_man")
	check(pumpkins.size() == 2, "Wave-three pumpkin encounter creates exactly two men in the real game")
	if pumpkins.size() != 2: await cleanup(); finish(); return
	for i in pumpkins.size():
		pumpkins[i].set_physics_process(false)
		pumpkins[i].position = host.campaign.reachable(stage + Vector3(-1.3 if i == 0 else 1.3, 0, -7))
		pumpkins[i].rotation.y = 0
	check(pumpkins.all(func(actor): return actor.max_health == 240 and not actor.get_meta("mission", false) and not host.world.is_mob_excluded(actor.position)), "Pumpkin pair has 240 HP, stays outside sanctuary and leaves mission quota unchanged")
	check(weather.active_condition() == "aurora" and weather.aurora_visible(), "Pumpkin encounter coexists with northern lights at night")
	sync()
	var host_sky: ShaderMaterial = host.world.get_node("CoastalAtmosphere").environment.sky.sky_material
	var guest_sky: ShaderMaterial = guest.world.get_node("CoastalAtmosphere").environment.sky.sky_material
	check(host.get_world_3d() != guest.get_world_3d() and host_sky != guest_sky, "Split hunters render independent worlds and sky materials")
	check(guest.world.weather.snapshot() == weather.snapshot() and guest.world.weather.aurora_visible(), "Split guest receives the exact active northern-lights state")
	check(float(host_sky.get_shader_parameter("aurora_strength")) > 0 and host_sky.get_shader_parameter("aurora_strength") == guest_sky.get_shader_parameter("aurora_strength") and host_sky.get_shader_parameter("aurora_phase") == guest_sky.get_shader_parameter("aurora_phase"), "Both split skies show the same aurora brightness and ribbon phase")
	for actor in pumpkins:
		var replica = guest.coop.replicas.get(actor.get_instance_id())
		check(is_instance_valid(replica) and replica.species == "pumpkin_man" and replica.health == actor.health and replica.model.get_child(0).get_script().resource_path == "res://scripts/pumpkin_man_model.gd", "Guest sees the pumpkin model and authoritative 240 HP")
	await capture_scene(stage)
	var tower: Dictionary = preload("res://scripts/tower_house.gd").data().upper_floor
	var upstairs := Vector3(tower.center[0], tower.height, tower.center[2])
	host.player.reset_at(host.world.spawn_position); place_guest(upstairs)
	pumpkins[0].alerted = true
	check(host.world.is_safe_position(host.player.position) and host.world.is_safe_position(guest.player.position) and pumpkins[0].choose_target() == null, "Ground house and upper lantern both prevent pumpkin targeting")
	place_guest(guest.world.tower_access.top_exit)
	check(not guest.world.is_safe_position(guest.player.position) and host.world.is_mob_excluded(guest.player.position) and pumpkins[0].choose_target() == null, "Ground pumpkin cannot target through the tower onto its exposed upper balcony")
	place_guest(pumpkins[0].position + Vector3(0, 0, 2))
	check(pumpkins[0].choose_target() == host.coop.avatars[2], "Pumpkin selects the exposed hunter while the other hunter stays sheltered")
	bandage(2.4, "Unmodified field dressing")
	var second: Node3D = pumpkins[1]
	var first_wallet: int = host.progress.money; var second_wallet: int = guest.progress.money
	host.kill_board.mark(second, "TEST MUSKET", 2)
	second.damage(10000, true)
	await process_frame; sync()
	check(second.dead and host.progress.money == first_wallet and guest.progress.money == second_wallet + 35, "Pumpkin kill pays only the split-screen shooter exactly 35 credits")
	check(host.kill_board.rows.get(2, {}).get("species", {}).get("pumpkin_man", 0) == 1 and guest.kill_board.rows == host.kill_board.rows, "Pumpkin kill credit belongs to the shooter in both hunt ledgers")
	second.damage(10000, true); await process_frame
	check(host.progress.money == first_wallet and guest.progress.money == second_wallet + 35, "Repeated damage to the dead pumpkin cannot pay again")
	var sacrifice: Node3D = pumpkins[0]
	sacrifice.health = sacrifice.max_health * .05; sacrifice.reaction.hold_incapacitated()
	check(host.rituals.start(2, sacrifice.get_instance_id()), "Guest can begin a real ritual on the weakened pumpkin")
	host.rituals._process(host.rituals.DURATION + .01)
	check(sacrifice.dead and guest.rituals.count("pumpkin_man") == 1 and host.rituals.count("pumpkin_man", 2) == 1, "Completed pumpkin sacrifice grants HARVEST MENDING to the correct hunter")
	bandage(1.8, "First HARVEST MENDING stack")
	host.rituals.give(2, "pumpkin_man")
	bandage(2.4 * pow(.75, 1.75), "Second HARVEST MENDING stack")
	check(guest.rituals.status_entries().any(func(entry): return entry.name == "HARVEST MENDING" and entry.count == 2 and entry.description == "40% shorter bandaging"), "Player status explains the stacked pumpkin perk")
	guest.progress.transient = false; guest.progress.save_progress()
	var saved = load("res://scripts/progress_store.gd").new(); saved.save_path = guest.progress.save_path; saved.load_progress()
	check(saved.ritual_boons.get("pumpkin_man", 0) == 2, "Pumpkin perk stacks survive saving this local hunter's profile")
	guest.progress.transient = true
	host.coop.wake_remote(2, false, false)
	check(guest.rituals.count("pumpkin_man") == 2 and host.rituals.count("pumpkin_man", 2) == 2, "Co-op profile restoration retains both pumpkin perk stacks")
	await creeper_checks(stage)
	check(creeper_cases_completed, "Entire creeper integration sequence completes")
	await cleanup(); finish()

func cleanup() -> void:
	var paths: Array = []
	for game in session.games: paths.append(game.progress.save_path); game.coop.leave()
	session.queue_free(); await process_frame; await process_frame
	for path in paths:
		for suffix in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))

func finish() -> void:
	print("PUMPKIN_AURORA_FAILURES=", failures)
	quit(1 if failures else 0)
