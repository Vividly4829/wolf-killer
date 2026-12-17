extends "res://scripts/raider_projectile.gd"
## A fixed-aim, dodgeable lob. Only the host resolves combat; replicas use visuals.
const GRAVITY := 9.8
const RANGE := 20.0
const MIN_FLIGHT_TIME := .5
const MAX_FLIGHT_TIME := 1.6
const HIT_RADIUS := .48
const MAX_LIFE := 6.0
const MAX_STEP := .05
const MAX_PUFFS := 24
static var _ball_mesh: SphereMesh
static var _flake_mesh: SphereMesh
static var _fade: Gradient
var _finished := false
var _excluded: Array[RID] = []

static func arc_velocity(origin: Vector3, destination: Vector3) -> Vector3:
	if not origin.is_finite() or not destination.is_finite():
		return Vector3.ZERO
	var displacement := destination - origin
	var horizontal := Vector2(displacement.x, displacement.z)
	if horizontal.length() > RANGE:
		horizontal = horizontal.limit_length(RANGE)
		displacement.x = horizontal.x
		displacement.z = horizontal.y
	var duration := clampf(horizontal.length() / 12.5, MIN_FLIGHT_TIME, MAX_FLIGHT_TIME)
	return displacement / duration + Vector3.UP * GRAVITY * duration * .5

static func _snow_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("e4f8ff")
	material.roughness = .85
	material.emission_enabled = true
	material.emission = Color("9fdfff")
	material.emission_energy_multiplier = .55
	return material

static func make_visual() -> Node3D:
	if _ball_mesh == null:
		_ball_mesh = SphereMesh.new()
		_ball_mesh.radius = .18
		_ball_mesh.height = .36
		_ball_mesh.radial_segments = 10
		_ball_mesh.rings = 4
		_ball_mesh.material = _snow_material()
	var visual := MeshInstance3D.new()
	visual.name = "IcySnowball"
	visual.mesh = _ball_mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return visual

static func puff(parent: Node3D, point: Vector3) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree() or not point.is_finite():
		return
	var holder := parent.get_node_or_null("SnowballPuffs")
	if holder == null:
		holder = Node3D.new()
		holder.name = "SnowballPuffs"
		parent.add_child(holder)
	while holder.get_child_count() >= MAX_PUFFS:
		var oldest := holder.get_child(0)
		holder.remove_child(oldest)
		oldest.queue_free()
	if _flake_mesh == null:
		_flake_mesh = SphereMesh.new()
		_flake_mesh.radius = .045
		_flake_mesh.height = .09
		_flake_mesh.radial_segments = 6
		_flake_mesh.rings = 3
		var material := _snow_material()
		material.vertex_color_use_as_albedo = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flake_mesh.material = material
		_fade = Gradient.new()
		_fade.set_color(0, Color.WHITE)
		_fade.set_color(1, Color(1, 1, 1, 0))
	var particles := CPUParticles3D.new()
	particles.name = "SnowPuff"
	particles.amount = 8
	particles.lifetime = .38
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.direction = Vector3.UP
	particles.spread = 150.0
	particles.initial_velocity_min = .65
	particles.initial_velocity_max = 1.65
	particles.gravity = Vector3.DOWN * 3.0
	particles.mesh = _flake_mesh
	particles.color_ramp = _fade
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(particles)
	particles.global_position = point
	particles.restart()
	var cleanup := particles.create_tween()
	cleanup.tween_interval(.65)
	cleanup.tween_callback(particles.queue_free)

func _ready() -> void:
	spec = {"id": "enemy_snowball"}
	add_to_group("enemy_bolts")
	add_child(make_visual())
	if is_instance_valid(attacker):
		if attacker is CollisionObject3D:
			_excluded.append(attacker.get_rid())
		for collider in attacker.find_children("*", "CollisionObject3D", true, false):
			_excluded.append(collider.get_rid())

func _physics_process(delta: float) -> void:
	if _finished or is_queued_for_deletion():
		return
	if not is_instance_valid(game):
		queue_free()
		return
	if game.coop.client():
		return
	if not is_instance_valid(attacker) or life >= MAX_LIFE or not velocity.is_finite():
		queue_free()
		return
	if not game.is_playing() or not is_finite(delta) or delta <= 0:
		return
	# Small curve segments also preserve cover when a slow frame spans the apex.
	var remaining := minf(delta, MAX_LIFE - life)
	while remaining > .000001 and not _finished:
		var step := minf(remaining, MAX_STEP)
		var origin := global_position
		var next := origin + velocity * step + Vector3.DOWN * .5 * GRAVITY * step * step
		velocity += Vector3.DOWN * GRAVITY * step
		life += step
		remaining -= step
		var hit := _ray(origin, next)
		var end: Vector3 = hit.position if not hit.is_empty() else next
		var chosen: Node3D
		var nearest := INF
		var impact := end
		for candidate in [game.player] + game.coop.avatars.values():
			if not is_instance_valid(candidate) or not candidate is Node3D or candidate == attacker or candidate.is_queued_for_deletion():
				continue
			var victim := candidate as Node3D
			var hp: Variant = game.health if victim == game.player else victim.get("health")
			if not (hp is float or hp is int) or hp <= 0 or victim.get("dead") == true:
				continue
			if game.world.is_mob_excluded(game.world.to_local(victim.global_position)):
				continue
			var chest := victim.global_position + Vector3.UP
			var closest := Geometry3D.get_closest_point_to_segment(chest, origin, end)
			if closest.distance_squared_to(chest) > HIT_RADIUS * HIT_RADIUS:
				continue
			if not _ray(origin, chest).is_empty():
				continue
			var distance := origin.distance_squared_to(closest)
			if distance < nearest:
				nearest = distance
				chosen = victim
				impact = closest
		if chosen != null:
			_finish_at(impact, chosen)
		elif not hit.is_empty():
			_finish_at(end)
		else:
			global_position = next
	if life >= MAX_LIFE and not _finished:
		queue_free()

func _ray(from: Vector3, to: Vector3) -> Dictionary:
	if from.is_equal_approx(to):
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, 1, _excluded)
	return get_world_3d().direct_space_state.intersect_ray(query)

func _finish_at(point: Vector3, victim: Node3D = null) -> void:
	if _finished:
		return
	_finished = true
	set_physics_process(false)
	global_position = point
	puff(game, point)
	if victim != null:
		attacker.apply_projectile_hit(victim, power)
	queue_free()
