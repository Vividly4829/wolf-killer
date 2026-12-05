extends SceneTree
## Actual island movement plus lifecycle, water and guardian collision regressions.
var game: Node3D
var failures := 0
var completed := false
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func animal(kind: String) -> Node3D:
	var actor = load("res://scripts/were_rabbit.gd" if kind == "wererabbit" else "res://scripts/wildlife.gd").new()
	actor.game = game; actor.species = kind; game.add_child(actor); actor.set_physics_process(false)
	return actor
func find_stage() -> Vector3:
	var nav: RefCounted = game.world.wolf_nav
	for index in range(0, nav.reachable.size(), 17):
		var point: Vector3 = nav.point(nav.reachable[index])
		if point.y < .5 or point.distance_to(game.world.spawn_position) < 45: continue
		var end := point + Vector3(8, 0, 0)
		var cell: int = nav.at(end.x, end.z)
		if not nav.valid(cell) or nav.distances[cell] < 0 or absf(nav.point(cell).y - point.y) > .15: continue
		if not nav.line_clear(point.x, point.z, end.x, end.z): continue
		var clear := true
		for height in [.3, 1.0, 1.6]:
			var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * height, end + Vector3.UP * height, 1)
			if not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): clear = false
		if clear: return point
	return Vector3.INF
func tick(actor: Node3D, count: int, delta: float = .05) -> void:
	for i in count:
		actor._physics_process(delta)
		await physics_frame
func run() -> void:
	create_timer(180).timeout.connect(func(): print("WILDLIFE_GUARDIAN timeout"); quit(2))
	game = load("res://scripts/main.gd").new(); game.progress.transient = true
	game.progress.save_path = "user://wildlife_guardian_%d.cfg" % OS.get_process_id(); root.add_child(game)
	game.start_run(false, false, 10)
	game.set_process(false); game.player.set_physics_process(false); game.coop.set_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.guardians.set_physics_process(false)
	game.world.weather.set_process(false); game.guardians.clear()
	for actor in game.wolves + game.nodes_in_group("wildlife") + game.nodes_in_group("campaign_threats"):
		actor.set_physics_process(false); actor.queue_free()
	game.wolves.clear()
	await physics_frame; await physics_frame
	var stage := find_stage()
	check(stage.is_finite(), "Real island supplies a clear connected eight-metre ground route")
	if not stage.is_finite(): finish(); return
	print("WILDLIFE_GUARDIAN_STAGE=", stage)
	var deer := animal("deer"); deer.position = stage; deer.defensive_cooldown = 999
	game.player.reset_at(stage + Vector3(2, 0, 0)); game.health = 0
	check(not deer.notices(game.player), "Wildlife ignores a downed hunter at close range")
	game.health = 100; check(deer.notices(game.player), "The same living nearby hunter is detectable")
	game.player.reset_at(stage + Vector3(8, 0, 0)); game.player.is_crouching = true
	game.world.weather.hour = 12; game.world.weather.condition = "clear"; game.world.weather.encounter_weather = ""
	check(deer.notices(game.player), "A quiet crouched hunter is visible across the clear daytime route")
	game.world.weather.hour = 0; game.world.weather.condition = "fog"
	check(not deer.notices(game.player), "Night fog reduces wildlife sight while the hunter remains outside hearing range")
	game.world.weather.hour = 12; game.world.weather.condition = "clear"; game.player.is_crouching = false
	deer.fear_left = 5; deer.goal = stage + Vector3(6, 0, 0); deer.bleeding_rate = 1
	var before: Vector3 = deer.position; var hp: float = deer.health
	deer.network_replica = true; deer._physics_process(.2); deer.frighten(stage, 30); deer.damage(10)
	check(deer.position == before and deer.health == hp and deer.fear_left == 5, "Network wildlife replicas cannot run decisions, fright or damage locally")
	deer.network_replica = false; game.coop.active = true; game.coop.local_peer_id = 2
	deer._physics_process(.2)
	check(deer.position == before and deer.health == hp and deer.fear_left == 5, "A client cannot advance unflagged wildlife simulation")
	game.coop.active = false; game.coop.local_peer_id = 0; deer.bleeding_rate = 0
	game.player.reset_at(stage - Vector3(3, 0, 0)); deer.frighten(game.player.position, 8)
	await tick(deer, 50)
	check(deer.position.distance_to(before) > 3 and not game.world.is_mob_excluded(deer.position), "Frightened deer actually escapes across connected island ground")
	deer.position = stage; deer.defensive_left = 5; deer.defensive_target = game.player
	game.health = 0; deer._physics_process(.05)
	check(deer.defensive_left == 0 and deer.defensive_target == null, "Defensive wildlife abandons a hunter immediately when they go down")
	game.health = 100; game.player.reset_at(stage + Vector3(0, 5, 0))
	deer.position = stage; deer.defensive_left = 5; deer.defensive_target = game.player; deer.defensive_hit = 0
	deer._physics_process(.1)
	check(game.health == 100, "Ground defensive attacks cannot hit a hunter five metres above them")
	game.player.reset_at(stage + Vector3(4, 0, 0)); deer.defensive_left = 5; deer.defensive_target = game.player
	deer.timer = 0; deer.route.clear(); deer.search = null; deer._physics_process(.1)
	check(deer.velocity.length() > .5, "Defensive movement reports actual velocity for animation and replication")
	deer.defensive_left = 0; deer.dead = true
	var rabbit := animal("wererabbit"); rabbit.position = stage
	game.player.reset_at(stage + Vector3(7, 0, 0)); game.health = 100
	await tick(rabbit, 8)
	check(rabbit.position.distance_to(stage) > 1.5 and rabbit.velocity.length() > 0, "Were-rabbit pursues a living hunter on the real island route")
	game.health = 0; rabbit.hunt_think = .25; rabbit._physics_process(.05)
	check(rabbit.prey == null and rabbit.route.is_empty() and rabbit.search == null and rabbit.velocity == Vector3.ZERO, "Were-rabbit drops dead prey and pending movement without waiting for its next search")
	game.health = 100; game.player.reset_at(game.world.spawn_position); rabbit._physics_process(.05)
	check(rabbit.prey == null and not rabbit.alerted, "Were-rabbit leaves a hunter in sanctuary alone")
	game.player.reset_at(stage + Vector3(7, 0, 0)); rabbit._physics_process(.1)
	check(rabbit.prey == game.player and rabbit.velocity.length() > 0, "Were-rabbit reengages when the hunter returns outdoors")
	rabbit.dead = true
	var duck := animal("duck"); game.campaign.rng.seed = 8401; game.campaign.place_waterbird(duck)
	duck.perception_at = INF; duck.timer = 10; duck.fear_left = 0
	var start: Vector3 = duck.position; var direction := Vector3.ZERO
	for probe: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		if duck.water_segment_clear(start, start + probe * .04): direction = probe; break
	check(direction != Vector3.ZERO and duck.water_clear(start), "Waterbird spawns on actual coastal water with a clear local route")
	duck.goal = start + direction * .04; duck._physics_process(.2)
	check(Vector2(duck.position.x - duck.goal.x, duck.position.z - duck.goal.z).length() < .002 and duck.velocity.length() > 0, "Swimming bird reaches a nearby goal without overshoot and publishes motion")
	duck._physics_process(.2)
	check(duck.velocity == Vector3.ZERO, "Swimming bird settles instead of oscillating across its goal")
	duck.position = start; duck.water_home = start
	duck.water_polygons.assign([PackedVector2Array([Vector2(start.x + .3, -start.z - 1), Vector2(start.x + .7, -start.z - 1), Vector2(start.x + .7, -start.z + 1), Vector2(start.x + .3, -start.z + 1)])])
	check(duck.water_clear(start) and duck.water_clear(start + Vector3.RIGHT) and not duck.water_segment_clear(start, start + Vector3.RIGHT), "Clear water endpoints cannot allow swimming across an intervening land strip")
	duck.threat_memory = start - Vector3.RIGHT; duck.choose_escape()
	check(duck.goal.distance_to(start) > .5 and duck.water_segment_clear(start, duck.goal), "Swimming escape selects a continuous water route around the obstruction")
	duck.dead = true
	var guards: Node3D = game.guardians
	guards.add_cat(0, stage, 150); var cat: Dictionary = guards.cats[0]
	var enemy: Node3D = game.campaign.spawn_threat("zombie", stage + Vector3(2, 0, 0), false)
	enemy.set_physics_process(false); enemy.position = stage + Vector3(0, 8, 0)
	cat.think = 0; guards._physics_process(.1)
	check(cat.target == null, "Ground cat does not chase an enemy eight metres in the air")
	enemy.position = stage + Vector3(.9, 0, 0); enemy.health = 1
	check(not guards.hostile(enemy), "Guardian leaves an incapacitated enemy available for a ritual")
	enemy.health = enemy.max_health; enemy.set_meta("ritual_owner", 1)
	check(not guards.hostile(enemy), "Guardian cannot interrupt an active sacrifice")
	enemy.remove_meta("ritual_owner"); enemy.reaction.down = 2
	var cat_hp: float = cat.hp
	check(not guards.defend_against(enemy, .1) and cat.hp == cat_hp, "A downed enemy cannot retaliate against a guardian")
	enemy.reaction.down = 0; enemy.attack_windup = .6
	check(not guards.defend_against(enemy, .1), "Guardian redirection cannot pause an authored attack windup")
	enemy.attack_windup = 0; enemy.position = stage + Vector3(3, 0, 0)
	check(guards.defend_against(enemy, .1) and enemy.ground_motion_speed > 0 and enemy.model.get_child(0).motion > 0, "Guardian retaliation uses the shared ground path and publishes actual movement")
	cat.target = enemy; enemy.queue_free(); await physics_frame
	guards._physics_process(.05)
	check(cat.target == null, "Guardian safely drops a target removed from the world")
	var moose := animal("moose"); moose.position = cat.p + Vector3(.8, 0, 0)
	moose.defensive_left = 10; moose.defensive_target = game.player; moose.reaction.down = 2
	before = moose.position; moose._physics_process(.1)
	check(moose.position == before and cat.hp == cat_hp, "Downed defensive wildlife remains immobile before guardian combat hooks")
	moose.dead = true
	cat.p = stage + Vector3(5, 0, 0); cat.node.position = cat.p; cat.target = null; cat.think = 0
	await tick(guards, 65)
	check(cat.p.distance_to(cat.home) < .7, "Small guardian returns home over an actual island route")
	cat.p = stage; cat.node.position = stage
	var barrier := StaticBody3D.new(); var wall := CollisionShape3D.new(); var box := BoxShape3D.new()
	box.size = Vector3(.01, .8, 2); wall.shape = box; barrier.add_child(wall); game.add_child(barrier)
	barrier.position = stage + Vector3(.175, .43, 0)
	await physics_frame; await physics_frame
	check(guards.body_clear(stage) and guards.body_clear(stage + Vector3(.35, 0, 0)), "Thin-wall fixture has individually clear cat endpoints")
	check(not guards.step_clear(stage, stage + Vector3(.35, 0, 0)), "Swept cat body prevents tunnelling through a thin wall")
	check(not guards.clear_sight(stage, stage + Vector3(.35, 0, 0), .35, .6), "Domestic-height guardian attack sight cannot pass through a low wall")
	guards.move_cat(cat, Vector3.RIGHT, 5.2, .1)
	check(cat.p.x < stage.x + .04, "Guardian slides along the wall instead of crossing it")
	barrier.queue_free(); await physics_frame
	cat.p = game.world.shop_position; guards.recover_cat(cat)
	check(not game.world.is_mob_excluded(cat.p) and guards.body_clear(cat.p), "Invalid guardian position recovers onto clear outdoor ground")
	check(cat.node.scale.is_equal_approx(Vector3.ONE * .18) and not guards.request(1) and guards.occupied(1) == -1, "Guardian remains domestic-cat size and cannot be ridden")
	completed = true; finish()
func finish() -> void:
	check(completed, "Entire wildlife and guardian regression sequence completes")
	print("WILDLIFE_GUARDIAN_FAILURES=", failures)
	game.queue_free(); await process_frame
	quit(1 if failures else 0)
