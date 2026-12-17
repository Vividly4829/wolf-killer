extends SceneTree
## Isolated physics/visual-resource fixtures; no main scene, profiles, or audio.
const Snowball = preload("res://scripts/snowball_projectile.gd")
var failures := 0
var checks := 0

class Hunter extends Node3D:
	var health := 100.0
	var dead := false
class World extends Node3D:
	func is_mob_excluded(point: Vector3) -> bool:
		return point.x >= 70.0
class Coop extends RefCounted:
	var avatars: Dictionary = {}
	var guest := false
	func client() -> bool:
		return guest
class Game extends Node3D:
	var player := Hunter.new()
	var world := World.new()
	var coop := Coop.new()
	var health := 100.0
	var playing := true
	func _ready() -> void:
		add_child(player)
		add_child(world)
		player.position = Vector3(40, 0, 40)
	func is_playing() -> bool:
		return playing
class Thrower extends StaticBody3D:
	var game: Game
	var hits: Array[Node3D] = []
	var health := 100.0
	var dead := false
	func apply_projectile_hit(victim: Node3D, damage: float) -> void:
		hits.append(victim)
		if victim == game.player:
			game.health -= damage
		else:
			victim.health -= damage

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print("PASS " if ok else "FAIL ", label)

func fixture() -> Game:
	var game := Game.new()
	root.add_child(game)
	return game

func thrower(game: Game) -> Thrower:
	var owner := Thrower.new()
	owner.game = game
	owner.collision_layer = 1
	owner.collision_mask = 0
	game.add_child(owner)
	owner.position = Vector3(-4, 1, 0)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE
	collision.shape = shape
	owner.add_child(collision)
	return owner

func guest(game: Game, id: int, point: Vector3) -> Hunter:
	var hunter := Hunter.new()
	game.add_child(hunter)
	hunter.position = point
	game.coop.avatars[id] = hunter
	return hunter

func projectile(game: Game, owner: Thrower, point: Vector3 = Vector3(0, 1, 0), motion: Vector3 = Vector3(20, 0, 0)) -> Node3D:
	var ball := Snowball.new()
	ball.game = game
	ball.attacker = owner
	ball.power = 7.0
	game.add_child(ball)
	ball.set_physics_process(false)
	ball.global_position = point
	ball.velocity = motion
	return ball

func wall(game: Game, point: Vector3, dimensions: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	game.add_child(body)
	body.position = point
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = dimensions
	collision.shape = box
	body.add_child(collision)
	return body

func run() -> void:
	for distance in [0.0, 1.0, 6.25, 10.0, 20.0]:
		var origin := Vector3(0, 1.5, 0)
		var aim := Vector3(distance, 1, 0)
		var motion := Snowball.arc_velocity(origin, aim)
		var duration := clampf(distance / 12.5, .5, 1.6)
		var end := origin + motion * duration + Vector3.DOWN * .5 * Snowball.GRAVITY * duration * duration
		check(end.distance_to(aim) < .0001 and duration >= .5 and duration <= 1.6, "lob reaches fixed aim within dodgeable time at %sm" % distance)
	var capped := Snowball.arc_velocity(Vector3.ZERO, Vector3(100, 0, 0))
	check(is_equal_approx(capped.x * 1.6, 20.0), "out-of-range horizontal aim is capped at20m")
	check(Snowball.arc_velocity(Vector3.INF, Vector3.ZERO) == Vector3.ZERO, "invalid aim does not create non-finite velocity")
	var visual_a := Snowball.make_visual() as MeshInstance3D
	var visual_b := Snowball.make_visual() as MeshInstance3D
	var material := visual_a.mesh.material as StandardMaterial3D
	check(visual_a.mesh == visual_b.mesh and material.emission_enabled and material.emission_energy_multiplier > .3, "snowball shares one bright icy mesh for day and night")
	visual_a.free()
	visual_b.free()

	var game := fixture()
	var owner := thrower(game)
	var ball := projectile(game, owner)
	check(ball.spec.id == "enemy_snowball" and ball.is_in_group("enemy_bolts"), "snowballs use existing enemy projectile replication contract")
	var initial_motion: Vector3 = ball.velocity
	game.playing = false
	ball._physics_process(10.0)
	check(ball.life == 0 and ball.position == Vector3(0, 1, 0) and ball.velocity == initial_motion, "paused game freezes position velocity and lifetime")
	game.playing = true
	game.coop.guest = true
	game.player.position = Vector3(2, 0, 0)
	ball._physics_process(.3)
	check(ball.life == 0 and owner.hits.is_empty() and game.health == 100, "client replica cannot move or apply damage")
	game.coop.guest = false
	game.player.position = Vector3(40, 0, 40)
	ball.velocity = Snowball.arc_velocity(ball.global_position, Vector3(20, 1, 0))
	ball._physics_process(.8)
	check(ball.position.y > 3.5, "lob visibly rises above its fixed destination")
	game.player.position = Vector3(-10, 0, 9)
	ball._physics_process(.8)
	check(ball.position.distance_to(Vector3(20, 1, 0)) < .001, "moving hunter does not steer an already released lob")
	game.free()
	await physics_frame

	game = fixture()
	owner = thrower(game)
	game.player.position = Vector3(4.5, 0, 0)
	var farther := guest(game, 2, Vector3(4, 0, 0))
	var nearest := guest(game, 3, Vector3(2, 0, 0))
	ball = projectile(game, owner)
	await physics_frame
	ball._physics_process(.3)
	check(owner.hits == [nearest] and nearest.health == 93 and farther.health == 100 and game.health == 100, "swept hit chooses nearest living guest regardless of dictionary order")
	check(ball.is_queued_for_deletion() and game.get_node("SnowballPuffs").get_child_count() == 1, "hunter impact ends projectile and creates one local snow puff")
	ball._physics_process(.3)
	check(owner.hits.size() == 1 and nearest.health == 93, "queued projectile cannot hit twice in the same frame")
	game.free()
	await physics_frame

	game = fixture()
	owner = thrower(game)
	owner.position = Vector3(0, 1, 0)
	game.coop.avatars[77] = owner
	game.player.position = Vector3(1, 0, 0)
	game.health = 0
	guest(game, 2, Vector3(1.5, 0, 0)).health = 0
	guest(game, 3, Vector3(2, 0, 0)).dead = true
	var queued := guest(game, 4, Vector3(2.2, 0, 0))
	queued.queue_free()
	var stale := guest(game, 5, Vector3(2.4, 0, 0))
	stale.free()
	nearest = guest(game, 6, Vector3(3, 0, 0))
	ball = projectile(game, owner)
	await physics_frame
	ball._physics_process(.25)
	check(owner.hits == [nearest] and nearest.health == 93, "dead queued invalid and self targets are skipped while owner collision is excluded")
	game.free()
	await physics_frame

	game = fixture()
	owner = thrower(game)
	game.player.position = Vector3(3, 0, 0)
	owner.dead = true
	ball = projectile(game, owner)
	await physics_frame
	ball._physics_process(.25)
	check(game.health == 93 and owner.hits == [game.player], "released snowball still reaches host after thrower dies")
	game.free()
	await physics_frame

	game = fixture()
	owner = thrower(game)
	game.player.position = Vector3(4, 0, 0)
	wall(game, Vector3(2, 1, 0), Vector3(.2, 5, 4))
	ball = projectile(game, owner)
	await physics_frame
	await physics_frame
	ball._physics_process(.3)
	check(owner.hits.is_empty() and game.health == 100 and ball.is_queued_for_deletion(), "first solid wall stops the swept projectile before a hunter")
	check(absf(ball.position.x - 1.9) < .02 and game.get_node("SnowballPuffs").get_child_count() == 1, "cover impact places the puff on the actual wall")
	game.free()
	await physics_frame

	game = fixture()
	owner = thrower(game)
	game.player.position = Vector3(20, 0, 0)
	wall(game, Vector3(10, 3, 0), Vector3(12, .2, 4))
	ball = projectile(game, owner, Vector3(0, 1, 0), Snowball.arc_velocity(Vector3(0, 1, 0), Vector3(20, 1, 0)))
	await physics_frame
	await physics_frame
	ball._physics_process(1.6)
	check(ball.is_queued_for_deletion() and owner.hits.is_empty() and ball.position.x < 10, "large frame sweeps curved ascent into roof instead of using a chord under it")
	game.free()
	await physics_frame

	game = fixture()
	owner = thrower(game)
	game.player.position = Vector3(3, 0, .4)
	wall(game, Vector3(3, 1, .2), Vector3(1.4, 4, .05))
	ball = projectile(game, owner)
	await physics_frame
	await physics_frame
	ball._physics_process(.3)
	check(owner.hits.is_empty() and game.health == 100, "hit radius does not damage a nearby hunter through side cover")
	game.free()
	await physics_frame

	game = fixture()
	owner = thrower(game)
	game.player.position = Vector3(75, 0, 0)
	nearest = guest(game, 2, Vector3(76, 0, 0))
	ball = projectile(game, owner, Vector3(74, 1, 0))
	ball._physics_process(.2)
	check(game.health == 100 and nearest.health == 100 and owner.hits.is_empty(), "house and tower sanctuary protects host and guests")
	ball.life = Snowball.MAX_LIFE - .01
	ball._physics_process(20)
	check(ball.is_queued_for_deletion() and ball.life <= Snowball.MAX_LIFE + .0001, "missed lob has a bounded lifetime even with a very large delta")
	ball = projectile(game, owner)
	owner.free()
	ball._physics_process(.1)
	check(ball.is_queued_for_deletion(), "orphaned snowball expires without touching a freed attacker")
	game.free()
	await process_frame

	var replica_parent := Node3D.new()
	root.add_child(replica_parent)
	replica_parent.position = Vector3(10, 0, 0)
	for i in 40:
		Snowball.puff(replica_parent, Vector3(11, 2, 3))
	var holder := replica_parent.get_node("SnowballPuffs")
	check(holder.get_child_count() == Snowball.MAX_PUFFS, "client-callable puffs stay bounded during an army volley")
	check(holder.get_child(0).global_position == Vector3(11, 2, 3) and holder.get_child(0).amount == 8, "replica puff uses impact world position and only eight particles")
	check(replica_parent.find_children("*", "CollisionObject3D", true, false).is_empty(), "snow puff is cosmetic and creates no collision")
	await create_timer(.8).timeout
	check(holder.get_child_count() == 0, "all impact puffs clean themselves up promptly")
	replica_parent.queue_free()
	await process_frame
	print("SNOWBALL_PROJECTILE checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
