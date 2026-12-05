class_name TowerAccess
extends RefCounted
## Separate walk surfaces preserve the armory below the lantern balcony.
const CLIMB_SPEED := 1.5
const FOOT_MARGIN := .10
var world: Node3D
var enabled := false
var upper_height := 7.3
var upper_outline := PackedVector2Array()
var interior_outline := PackedVector2Array()
var ladder_bottom := Vector3.ZERO
var ladder_top := Vector3.ZERO
var bottom_exit := Vector3.ZERO
var top_exit := Vector3.ZERO
var facing_yaw := 0.0

func configure(owner_world: Node3D, metadata: Dictionary = {}) -> void:
	world = owner_world
	var data := preload("res://scripts/tower_house.gd").data() if metadata.is_empty() else metadata
	var floor: Dictionary = data.get("upper_floor", {})
	var ladder: Dictionary = data.get("ladder", {})
	upper_outline.clear(); interior_outline.clear()
	for p: Array in floor.get("outline", []): upper_outline.append(Vector2(p[0], p[1]))
	for p: Array in floor.get("interior_outline", []): interior_outline.append(Vector2(p[0], p[1]))
	upper_height = float(floor.get("height", 7.3))
	ladder_bottom = _vector(ladder.get("bottom", [0, 0, 0]))
	ladder_top = _vector(ladder.get("top", [0, 0, 0]))
	bottom_exit = _vector(ladder.get("bottom_exit", [0, 0, 0]))
	top_exit = _vector(ladder.get("top_exit", [0, 0, 0]))
	facing_yaw = float(ladder.get("facing_yaw", 0))
	enabled = upper_outline.size() >= 3 and ladder_top.y > ladder_bottom.y + 1.0

func _vector(values: Array) -> Vector3:
	return Vector3(values[0], values[1], values[2])

func contains_upper(pos: Vector3) -> bool:
	return enabled and Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), upper_outline)

func supports_upper(origin: Vector3) -> bool:
	return contains_upper(origin) and absf(origin.y - upper_height) <= .20

func is_upper_interior(pos: Vector3) -> bool:
	return enabled and pos.y >= upper_height - .2 and pos.y <= upper_height + 2.7 and interior_outline.size() >= 3 and Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), interior_outline)

func support_height(pos: Vector3) -> float:
	if contains_upper(pos) and pos.y >= upper_height - .2: return upper_height
	if is_instance_valid(world) and world.get("nav") != null: return world.nav.height_at(pos.x, pos.z)
	return INF

func ladder_position(progress: float) -> Vector3:
	return ladder_bottom.lerp(ladder_top, clampf(progress, 0, 1))

func ladder_progress(pos: Vector3) -> float:
	return clampf((pos.y - ladder_bottom.y) / maxf(.01, ladder_top.y - ladder_bottom.y), 0, 1)

func is_on_ladder(pos: Vector3, tolerance: float = .25) -> bool:
	return enabled and pos.distance_to(ladder_position(ladder_progress(pos))) <= tolerance

func entry_end(pos: Vector3) -> int:
	if not enabled: return -1
	for end in [0, 1]:
		var landing := bottom_exit if end == 0 else top_exit
		var endpoint := ladder_bottom if end == 0 else ladder_top
		if absf(pos.y - landing.y) > .35 or pos.distance_to(landing) > .9: continue
		if end == 1 and not contains_upper(pos): continue
		if _body_clear(pos, landing) and _body_clear(landing, endpoint): return end
	return -1

func interaction_prompt(player: Node3D) -> String:
	if not enabled: return ""
	var key := "E" if int(player.controller_device) < 0 else "Y"
	if player.is_tower_climbing():
		return "W / S  Climb up / down" if int(player.controller_device) < 0 else "Left stick  Climb up / down"
	var end := entry_end(player.position)
	if end < 0: return ""
	return key + ("  Climb tower ladder" if end == 0 else "  Descend tower ladder")

func interact(player: Node3D) -> bool:
	if not enabled: return false
	if player.is_tower_climbing(): return true
	var end := entry_end(player.position)
	if end < 0: return false
	player.begin_tower_climb(end)
	return true

func move_position(origin: Vector3, dx: float, dz: float) -> Vector3:
	var current := Vector3(origin.x, upper_height, origin.z)
	var steps := maxi(1, ceili(Vector2(dx, dz).length() / .12))
	var step := Vector3(dx, 0, dz) / steps
	for i in steps:
		var next := current + step
		if _can_walk(current, next): current = next
		else:
			next = current + Vector3(step.x, 0, 0)
			if _can_walk(current, next): current = next
			next = current + Vector3(0, 0, step.z)
			if _can_walk(current, next): current = next
	return current

func _can_walk(origin: Vector3, destination: Vector3) -> bool:
	if not contains_upper(destination): return false
	var point := Vector2(destination.x, destination.z)
	for i in upper_outline.size():
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, upper_outline[i], upper_outline[(i + 1) % upper_outline.size()])) < FOOT_MARGIN: return false
	return _body_clear(origin, destination)

func _body_clear(origin: Vector3, destination: Vector3) -> bool:
	if not is_instance_valid(world) or not world.is_inside_tree(): return true
	var movement := destination - origin
	if movement.length_squared() < .000001: return true
	var side := Vector3(-movement.z, 0, movement.x).normalized() * .14
	for height in [.25, .85, 1.5]:
		for offset: Vector3 in [Vector3.ZERO, side, -side]:
			var ray := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * height + offset, destination + Vector3.UP * height + offset, 1)
			if not world.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return false
	return true

func validate_ladder_motion(previous: Vector3, claimed: Vector3, was_climbing: bool, wants_climbing: bool, delta_budget: float) -> Dictionary:
	var rejected := {"position": previous, "climbing": was_climbing, "accepted": false}
	if not enabled: return rejected
	var allowance := CLIMB_SPEED * clampf(delta_budget, 0, .30) + .12
	if not was_climbing:
		var end := entry_end(previous)
		if not wants_climbing or end < 0 or not is_on_ladder(claimed, .12): return rejected
		if absf(claimed.y - ladder_position(float(end)).y) > allowance: return rejected
		return {"position": ladder_position(ladder_progress(claimed)), "climbing": true, "accepted": true}
	if not is_on_ladder(previous, .3): return rejected
	if wants_climbing:
		if not is_on_ladder(claimed, .12) or absf(claimed.y - previous.y) > allowance: return rejected
		return {"position": ladder_position(ladder_progress(claimed)), "climbing": true, "accepted": true}
	for end in [0, 1]:
		var landing := bottom_exit if end == 0 else top_exit
		var climb_left := absf(previous.y - ladder_position(float(end)).y)
		if climb_left > allowance: continue
		# A pose packet can arrive after dismount and a few walking frames.
		var walk_time := maxf(0, clampf(delta_budget, 0, .30) - climb_left / CLIMB_SPEED)
		var offset := Vector2(claimed.x - landing.x, claimed.z - landing.z)
		if offset.length() > walk_time * 6.1 + .20 or absf(claimed.y - landing.y) > .25: continue
		var walked := landing
		if end == 1: walked = move_position(landing, offset.x, offset.y)
		elif is_instance_valid(world) and world.get("nav") != null:
			walked = world.nav.move_position(landing, offset.x, offset.y)
		else: walked += Vector3(offset.x, 0, offset.y)
		if Vector2(walked.x - claimed.x, walked.z - claimed.z).length() <= .12 and _body_clear(landing, walked):
			return {"position": walked, "climbing": false, "accepted": true}
	return rejected
