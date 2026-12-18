extends "res://scripts/campaign_threat.gd"
## The host picks a spot when the mitten goes up. Moving after that point
## dodges the throw. The projectile can still hit someone crossing its path.
const Snowball = preload("res://scripts/snowball_projectile.gd")
const WALK_SPEED := 2.65
const THROW_RANGE := 18.0
const WINDUP := .8
const DAMAGE := 8.0
const SECTIONS := [Vector2(.43,.46), Vector2(1.04,.36), Vector2(1.56,.285)]

var army_slot := 0
var attack_windup := 0.0
var release_left := 0.0
var attack_victim: Node3D
var aim := Vector3.INF
var first_volley := true

func _ready() -> void:
	species = "snowman"
	super._ready()
	max_health = 90
	health = max_health
	warning = 2.0
	think = float(appearance_seed % 19) * .01

func build_raider() -> void:
	var character := preload("res://scripts/snowman_model.gd").new()
	character.appearance_seed = appearance_seed
	model.add_child(character)

func build_hit_areas() -> void:
	for section: Vector2 in SECTIONS:
		var area := Area3D.new()
		area.collision_layer = 2
		area.collision_mask = 0
		area.set_meta("wolf", self)
		area.set_meta("hit_zone", "head" if section == SECTIONS.back() else "body")
		add_child(area)
		var shape := CollisionShape3D.new()
		var snow := SphereShape3D.new()
		snow.radius = section.y
		shape.shape = snow
		shape.position.y = section.x
		area.add_child(shape)

func march() -> void:
	# A guest outside the cabin can attract the army even if P1 stays inside.
	var hunter := _nearest_hunter(false)
	hear(hunter.position if hunter else game.world.exterior_rally_point)

func hear(origin: Vector3) -> void:
	if dead or game.world.is_mob_excluded(origin): return
	memory = origin
	memory_left = 30
	alerted = true

func _nearest_hunter(require_sight: bool) -> Node3D:
	var best: Node3D
	var distance: float = (65.0 if alerted else 40.0) * game.world.weather.visibility_multiplier() if require_sight else INF
	for hunter in [game.player] + game.coop.avatars.values():
		if not combat_target_valid(hunter): continue
		var d := position.distance_to(hunter.position)
		if d < distance and (not require_sight or visible_to(hunter.position)):
			best = hunter
			distance = d
	return best

func _physics_process(delta: float) -> void:
	if dead or game.coop.client() or not game.is_playing(): return
	delta = preload("res://scripts/animal_simulation.gd").step(self,delta)
	if delta <= 0: return
	ground_motion_speed = 0
	cooldown = maxf(0, cooldown - delta)
	release_left = maxf(0, release_left - delta)
	warning = maxf(0, warning - delta)
	memory_left = maxf(0, memory_left - delta)
	if reaction.hold_incapacitated() or reaction.down > 0:
		_cancel_throw()
		return
	var recovered: Vector3 = game.world.wolf_nav.recover_position(position)
	if not recovered.is_equal_approx(position):
		position = recovered
		clear_ground_path()
		_cancel_throw()
	if attack_windup > 0:
		if not combat_target_valid(attack_victim):
			_cancel_throw()
			return
		attack_windup = maxf(0, attack_windup - delta)
		if attack_windup <= 0: throw_snowball()
		return
	if release_left > 0:
		update_motion()
		return
	if game.get("guardians") and game.guardians.defend_against(self,delta): return
	think -= delta
	if think <= 0:
		target = _nearest_hunter(true)
		think = .20
		if target: hear(target.position)
	if combat_target_valid(target):
		var offset: Vector3 = target.position - position
		if offset.length() <= THROW_RANGE:
			clear_ground_path()
			rotation.y = lerp_angle(rotation.y,atan2(offset.x,offset.z),minf(1,delta*7))
			# Stagger on entering range, even after a long walk from spawn.
			if first_volley:
				cooldown = maxf(cooldown, .35 + .33 * army_slot)
				first_volley = false
			if warning <= 0 and cooldown <= 0:
				begin_throw(target)
			update_motion()
			return
	if memory_left > 0 and memory.is_finite() and position.distance_to(memory) > 1.5:
		update_ground_path(memory,delta)
		move_ground_path(WALK_SPEED,delta)
	else:
		clear_ground_path()
		alerted = false
	update_motion()

func begin_throw(victim: Node3D) -> bool:
	if game.coop.client() or dead or not game.is_playing() or reaction.down > 0: return false
	if attack_windup > 0 or release_left > 0 or not combat_target_valid(victim): return false
	if position.distance_to(victim.position) > THROW_RANGE or not visible_to(victim.position): return false
	clear_ground_path()
	attack_victim = victim
	aim = victim.position + Vector3.UP
	rotation.y = atan2(aim.x - position.x, aim.z - position.z)
	attack_windup = WINDUP
	update_motion()
	return true

func throw_snowball() -> void:
	if game.coop.client() or not game.is_playing(): return
	if dead or reaction.down > 0 or not combat_target_valid(attack_victim) or not aim.is_finite():
		_cancel_throw()
		return
	var start: Vector3 = model.get_child(0).release_position()
	# A mitten poking through a wall must not launch from the other side.
	var shoulder := global_position + Vector3.UP * 1.3
	var ray := PhysicsRayQueryParameters3D.create(shoulder, start, 1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		_cancel_throw()
		return
	var ball := Snowball.new()
	ball.game = game
	ball.attacker = self
	ball.power = DAMAGE
	ball.velocity = Snowball.arc_velocity(start, aim)
	game.add_child(ball)
	ball.global_position = start
	attack_victim = null
	attack_windup = 0
	aim = Vector3.INF
	release_left = .32
	cooldown = 3.4 + float(army_slot % 4) * .22
	update_motion()

func _cancel_throw() -> void:
	if attack_windup > 0: cooldown = maxf(cooldown,1.0)
	attack_victim = null
	aim = Vector3.INF
	attack_windup = 0
	release_left = 0
	update_motion()

func update_motion() -> void:
	var character := model.get_child(0)
	character.set_motion(ground_motion_speed,not dead and attack_windup > 0,not dead and release_left > 0)
	if dead: character.set_process(false)

func apply_projectile_hit(victim: Node3D, amount: float) -> void:
	if game.coop.client() or not combat_target_valid(victim): return
	var id: int = 1 if victim == game.player else victim.peer_id
	game.coop.impact_hit(id, amount * preload("res://scripts/mob_damage.gd").SCALE * game.rituals.factor("snow_resistance",id))

func receive_ballistic_hit(amount: float, point: Vector3, direction: Vector3, zone: String,
		_force: float, vital_bonus: float = 1, penetration: float = .65) -> Dictionary:
	var local: Transform3D = reaction.anatomy_transform().affine_inverse()
	var entry := local * point
	var ray := (local.basis * direction).normalized()
	var volumes := []
	for section: Vector2 in SECTIONS:
		volumes.append({"center":Vector3.UP*section.x,"radii":Vector3.ONE*section.y})
	var depth := preload("res://scripts/wolf_anatomy.gd").tissue_length(entry,ray,penetration,volumes)
	var multiplier := 1.5 * vital_bonus if zone == "head" else 1.0
	var before := health
	damage(amount * multiplier,true)
	if not dead:
		hear(point - direction * 4)
		Snowball.puff(game,point)
	return {"species":species,"zone":"SNOWMAN / " + zone.to_upper(),"organs":[],
		"entry":entry,"end":entry + ray * depth,
		"damage":before-health,"calculated_damage":amount*multiplier,"multiplier":multiplier,
		"fatal":dead,"instant_fatal":false,"bleed":0.0}

func death_effect() -> void:
	_cancel_throw()
	Snowball.puff(game,global_position + Vector3.UP)

func get_identification() -> String:
	return "SNOWMAN / " + ("THROWING" if attack_windup > 0 else "ALERTED" if alerted else "UNAWARE")
