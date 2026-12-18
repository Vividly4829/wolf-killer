extends SceneTree
## Full-game input and physical traversal checks for the house's two floors.
const DT := 1.0 / 60.0
var failures := 0
var input_steps := 0
var game: Node3D
var access: RefCounted

func _initialize() -> void: call_deferred("run")
func check(ok: bool, caption: String) -> void:
	print("PASS " if ok else "FAIL ", caption)
	if not ok: failures += 1

func key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code; event.keycode = code; event.pressed = down
	Input.parse_input_event(event); Input.flush_buffered_events()

func tap_key(code: int) -> void:
	key(code, true); key(code, false)

func button(code: int, down: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 0; event.button_index = code; event.pressed = down
	Input.parse_input_event(event); Input.flush_buffered_events()

func tap_button(code: int) -> void:
	button(code, true); button(code, false)

func stick(value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0; event.axis = JOY_AXIS_LEFT_Y; event.axis_value = value
	Input.parse_input_event(event); Input.flush_buffered_events()

func step(frames: int = 1) -> void:
	for frame in frames:
		game.player._physics_process(DT); input_steps += 1

func clear_movement() -> void:
	key(KEY_W, false); key(KEY_S, false); stick(0)
	game.player._velocity = Vector2.ZERO

func clearance(from: Vector3, to: Vector3) -> String:
	for height in [.65, 1.4, 1.72]:
		var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * height, to + Vector3.UP * height, 1)
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty(): return str(hit.collider.get_path()) + " at " + str(hit.position)
	return ""

func walk_upper(target: Vector3, caption: String) -> bool:
	var reached := false
	var issue := ""
	key(KEY_W, true)
	for frame in 900:
		var before: Vector3 = game.player.position
		var direction := target - before; direction.y = 0
		if direction.length() < .16:
			reached = true; break
		game.player.yaw = atan2(-direction.x, -direction.z)
		game.player._update_rotation()
		step()
		var after: Vector3 = game.player.position
		issue = clearance(before, after)
		if not issue.is_empty(): break
		if absf(after.y - access.upper_height) > .12:
			issue = "wrong floor " + str(after); break
	clear_movement()
	if not reached: print("UPPER_ROUTE_DIAGNOSTIC ", caption, " stopped=", game.player.position, " target=", target, " issue=", issue)
	check(reached and issue.is_empty(), caption + " has physical clearance and remains on the upper floor")
	return reached and issue.is_empty()

func walk_ground(target: Vector3, caption: String) -> bool:
	var nav: RefCounted = game.world.nav
	var cell: int = nav.nearest(target.x, target.z, .6)
	if cell < 0:
		check(false, caption + " has a navigation destination"); return false
	var destination: Vector3 = nav.point(cell)
	nav.field(destination.x, destination.z)
	var reached := false
	var issue := ""
	key(KEY_W, true)
	for frame in 2400:
		var before: Vector3 = game.player.position
		if Vector2(before.x - destination.x, before.z - destination.z).length() < .20:
			reached = true; break
		var next: Vector3 = nav.next_point(before.x, before.z)
		if not next.is_finite(): issue = "no navigation route"; break
		var direction := next - before; direction.y = 0
		game.player.yaw = atan2(-direction.x, -direction.z)
		game.player._update_rotation()
		step()
		issue = clearance(before, game.player.position)
		if not issue.is_empty(): break
	clear_movement()
	if not reached: print("GROUND_ROUTE_DIAGNOSTIC ", caption, " stopped=", game.player.position, " target=", destination, " issue=", issue)
	check(reached and issue.is_empty(), caption + " is physically traversable using walking input")
	return reached and issue.is_empty()

func climb_to_exit(up: bool, controller: bool = false) -> bool:
	var monotonic := true
	var previous: Vector3 = game.player.position
	var count := 0
	if controller: stick(-1 if up else 1)
	else: key(KEY_W if up else KEY_S, true)
	while game.player.is_tower_climbing() and count < 600:
		step(); count += 1
		var current: Vector3 = game.player.position
		if (current.y - previous.y) * (1 if up else -1) < -.06: monotonic = false
		if absf(current.y - previous.y) > .30: monotonic = false
		previous = current
	clear_movement()
	check(count > 30 and count < 600 and not game.player.is_tower_climbing(), ("Ascent" if up else "Descent") + " completes from held " + ("stick" if controller else "keyboard") + " input")
	check(monotonic, ("Ascent" if up else "Descent") + " changes height continuously without snapping through a floor")
	return count < 600 and not game.player.is_tower_climbing()

func freeze_simulation() -> void:
	game.set_process(false); game.player.set_physics_process(false); game.coop.set_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.world.weather.set_process(false)
	for actor in game.wolves + game.nodes_in_group("wildlife") + game.nodes_in_group("campaign_threats"):
		actor.set_physics_process(false)

func capture(filename: String, target: Vector3) -> void:
	if "--capture" not in OS.get_cmdline_user_args(): return
	game.world.weather.hour = 13; game.world.weather.condition = "clear"; game.world.weather.blood_moon = false
	game.world.weather.apply()
	game.player.camera.current = true; game.player.camera.look_at(target)
	game.player.weapon.visible = false; game.notice_left = 0; game.dialogue_left = 0
	await create_timer(.3).timeout; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/" + filename)
	game.player._update_rotation(); game.player.weapon.visible = true

func begin_fixture_climb() -> void:
	clear_movement(); game.player.reset_at(access.bottom_exit)
	tap_key(KEY_E); key(KEY_W, true); step(40); key(KEY_W, false)
	check(game.player.is_tower_climbing() and game.player.position.y > access.ladder_bottom.y + .8, "Recovery fixture enters the ladder through E and W")

func run() -> void:
	game = load("res://scripts/main.gd").new()
	game.progress.transient = true
	game.progress.save_path = "user://tower_access_%d.cfg" % OS.get_process_id()
	root.add_child(game)
	game.start_run(false, false, 1)
	freeze_simulation()
	await physics_frame; await physics_frame
	access = game.world.tower_access
	check(is_instance_valid(access), "Full game installs tower access")
	check(access.enabled and access.upper_outline.size() >= 8, "Exported ladder and full upper-floor outline enable access")
	var armory: Vector3 = game.world.shop_position + Vector3(-1, 0, 0)
	check(game.world.services.near_store(armory) and not game.world.services.near_store(Vector3(armory.x, access.upper_height, armory.z)), "Identical armory X/Z grants shopping only at ground-floor height")
	if "--capture" in OS.get_cmdline_user_args():
		root.mode = Window.MODE_WINDOWED; root.size = Vector2i(1280, 720)
	walk_ground(access.bottom_exit, "House spawn to outdoor ladder landing")
	check(access.entry_end(game.player.position) == 0 and "Climb" in game.interaction_prompt(), "Approaching the ladder advertises the real E interaction")
	tap_key(KEY_E)
	check(game.player.is_tower_climbing() and game.mode == "playing", "E enters the ladder without opening the armory")
	climb_to_exit(true)
	check(game.player.position.distance_to(access.top_exit) < .12, "Climbing exits onto the authored upper balcony landing")
	step(90)
	check(absf(game.player.position.y - access.upper_height) < .08, "Idle player remains on the upper floor above ground navigation")
	var info: Dictionary = preload("res://scripts/tower_house.gd").data().upper_floor
	var center := Vector3(info.center[0], info.height, info.center[2])
	walk_upper(center, "Balcony through the upper lantern doorway")
	check(access.is_upper_interior(game.player.position), "Player can occupy the upper lantern interior")
	check(game.world.is_safe_position(game.player.position), "Enclosed upper lantern interior provides house safety")
	check(not game.near_shop(), "Upper interior cannot shop through the armory ceiling")
	check(game.world.services.nearby_coffee(game.player.position) < 0, "Upper interior cannot drink ground-floor coffee through the ceiling")
	await capture("tower-upper-interior.png", access.top_exit + Vector3.UP * 1.4)
	for offset: Vector2 in [Vector2(-.4, -.4), Vector2(-.4, .4), Vector2(.4, .4), Vector2(.4, -.4), Vector2.ZERO]:
		walk_upper(center + Vector3(offset.x, 0, offset.y), "Lantern interior section " + str(offset))
	walk_upper(access.top_exit, "Lantern doorway back to balcony")
	check(not game.world.is_safe_position(game.player.position), "Open upper balcony remains exposed to enemies")
	var ring: Array[Vector2] = [Vector2(-5.55099, 11.50358), Vector2(-6.26572, 10.44393), Vector2(-7.52040, 10.20003), Vector2(-8.58005, 10.91476), Vector2(-8.82395, 12.16944), Vector2(-8.10922, 13.22909), Vector2(-6.85454, 13.47299), Vector2(-5.79489, 12.75826), Vector2(-5.55099, 11.50358)]
	for i in range(1, ring.size()):
		walk_upper(Vector3(ring[i].x, access.upper_height, ring[i].y), "Balcony circuit segment %d" % i)
		if i == 4: await capture("tower-balcony-circuit.png", center + Vector3.UP * 1.4)
	var outward: Vector3 = (game.player.position - center).normalized()
	game.player.yaw = atan2(-outward.x, -outward.z); game.player._update_rotation()
	key(KEY_W, true); step(120); key(KEY_W, false); clear_movement()
	check(access.contains_upper(game.player.position) and absf(game.player.position.y - access.upper_height) < .08, "Walking toward the balcony edge cannot fall or snap to the ground floor")
	walk_upper(access.top_exit, "Balcony edge back to ladder landing")
	check("Descend" in game.interaction_prompt(), "Upper landing advertises descent")
	tap_key(KEY_E); check(game.player.is_tower_climbing(), "E starts descent from the upper landing")
	climb_to_exit(false)
	check(game.player.position.distance_to(access.bottom_exit) < .12, "Descent exits at the outdoor ground landing")
	step(60)
	check(absf(game.player.position.y - access.bottom_exit.y) < .15, "Ground landing remains grounded after descent")
	walk_ground(game.world.shop_position + Vector3(-1, 0, 0), "Ladder landing back into the ground-floor tower armory")
	tap_key(KEY_E); check(game.mode == "shop", "Ground-floor armory still opens after using both ladder directions")
	game.close_shop()
	game.player.reset_at(access.bottom_exit)
	tap_button(JOY_BUTTON_Y)
	check(game.player.controller_device == 0 and game.player.is_tower_climbing(), "Controller Y enters the ladder")
	climb_to_exit(true, true)
	tap_button(JOY_BUTTON_Y); climb_to_exit(false, true)
	check(game.player.position.distance_to(access.bottom_exit) < .12, "Controller stick can complete ascent and descent")
	begin_fixture_climb()
	var paused_at: Vector3 = game.player.position
	step(60)
	check(game.player.position.distance_to(paused_at) < .001, "Releasing movement holds position on the ladder")
	key(KEY_S, true); step(20); key(KEY_S, false)
	check(game.player.position.y < paused_at.y - .4 and game.player.is_tower_climbing(), "Player can reverse direction midway up the ladder")
	game.player.reset_at(game.world.spawn_position); step(2)
	check(not game.player.is_tower_climbing() and game.player.position.distance_to(game.world.spawn_position) < .15, "Resetting position clears climbing without pulling the player back")
	begin_fixture_climb()
	game.fast_travel.arrived(1); step(2)
	check(not game.player.is_tower_climbing() and game.player.position.distance_to(game.fast_travel.points[1]) < .15, "Fast-travel arrival clears climbing and remains at its destination")
	begin_fixture_climb()
	game._apply_health_damage(game.maximum_health() * 2); step(2)
	check(game.health <= 0 and not game.player.is_tower_climbing(), "Death while climbing releases the ladder")
	check(game.player.position.distance_to(access.bottom_exit) < .15, "Downed climber settles at the reachable ground landing")
	game.progress.money = 2000; game.paid_revive(); step(2)
	check(game.health > 0 and game.mode == "playing" and not game.player.is_tower_climbing(), "Paid recovery after a ladder death restores normal movement")
	check(game.progress.owned==[0] and game.current_weapon==0 and game.player.weapon.visible, "Paid ladder recovery keeps the protected starter after the one-time death loss")
	begin_fixture_climb(); game.player.reset_at(game.world.spawn_position); step(2)
	check(game.progress.owned==[0] and game.current_weapon==0 and game.player.weapon.visible, "Resetting a recovered climber restores the surviving starter without duplicating equipment")
	begin_fixture_climb()
	game.start_run(false, false, 1); freeze_simulation(); step(2)
	check(not game.player.is_tower_climbing() and game.player.position.distance_to(game.world.spawn_position) < .15, "Starting a fresh run clears the old ladder state")
	print("TOWER_ACCESS_FAILURES=", failures, " input_steps=", input_steps)
	game.queue_free(); await process_frame
	quit(1 if failures else 0)
