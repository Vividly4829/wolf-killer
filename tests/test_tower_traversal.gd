extends SceneTree
## Multilevel overlap, ladder authority and per-player transitions on a tiny fixture.
class GroundNav extends RefCounted:
	func height_at(_x: float, _z: float) -> float: return 0.0
	func move_position(p: Vector3, dx: float, dz: float) -> Vector3: return Vector3(p.x + dx, 0, p.z + dz)
class TowerWorld extends Node3D:
	var nav := GroundNav.new()
	var tower_access: RefCounted
class PlayerGame extends Node:
	var world: Node3D
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(condition: bool, label: String) -> void:
	print("PASS " if condition else "FAIL ", label)
	if not condition: failures += 1
func run() -> void:
	var world := TowerWorld.new()
	var access = preload("res://scripts/tower_access.gd").new()
	world.tower_access = access
	access.configure(world, {
		"upper_floor": {"height": 4.0, "outline": [[-2,-2],[2,-2],[2,2],[-2,2]], "interior_outline": [[-.9,-.9],[.9,-.9],[.9,.9],[-.9,.9]]},
		"ladder": {"bottom": [3,0,0], "top": [1.9,4,0], "bottom_exit": [3.4,0,0], "top_exit": [1.6,4,0], "facing_yaw": 1.57}
	})
	var game := PlayerGame.new(); game.world = world
	var player = preload("res://scripts/player.gd").new(); player.game = game; player.nav = world.nav
	check(player.move_ground(Vector3(0,0,0), 0, 0).y == 0, "stationary lower floor stays below the upper floor at shared XZ")
	check(player.move_ground(Vector3(0,4,0), 0, 0).y == 4, "stationary upper floor never snaps to ground navigation")
	check(player.move_ground(Vector3(0,4,0), 5, 0).x < 2, "upper walking respects the actual floor edge")
	check(not access.is_upper_interior(Vector3(0,0,0)) and access.is_upper_interior(Vector3(0,4,0)), "upper sanctuary selects the correct height")
	check(access.entry_end(Vector3(1.6,0,0)) == -1, "ground directly below upper landing cannot enter the upper ladder end")
	player.position = access.bottom_exit
	check(access.interact(player) and player.is_tower_climbing(), "interaction at bottom enters the ladder")
	var initial: Vector3 = player.position
	player.tick_tower_climb(0, .5)
	check(player.position == initial, "releasing climb input holds position")
	player.tick_tower_climb(-1, .5)
	check(is_equal_approx(player.position.y, .75), "upward input climbs at 1.5 meters per second")
	var halfway: Vector3 = player.position
	var legal: Vector3 = access.ladder_position(access.ladder_progress(halfway) + .075 / 4.0)
	check(access.validate_ladder_motion(halfway, legal, true, true, .05).accepted, "authority accepts a time-bounded ladder step")
	check(not access.validate_ladder_motion(halfway, access.ladder_top, true, true, .05).accepted, "authority rejects a vertical teleport")
	check(not access.validate_ladder_motion(halfway, halfway + Vector3.RIGHT, true, true, .05).accepted, "authority rejects leaving the ladder sideways")
	check(not access.validate_ladder_motion(halfway, access.top_exit, true, false, .05).accepted, "authority rejects dismounting through a floor from mid-ladder")
	check(not access.validate_ladder_motion(Vector3(0,0,0), access.ladder_bottom, false, true, .05).accepted, "authority rejects mounting from far away")
	for tick in 200: player.tick_tower_climb(-1, 1.0 / 60) if player.is_tower_climbing() else null
	check(not player.is_tower_climbing() and player.position == access.top_exit, "ascent exits onto the upper floor")
	check(access.validate_ladder_motion(access.ladder_top, access.top_exit, true, false, .05).accepted, "authority accepts an endpoint dismount")
	check(access.validate_ladder_motion(access.ladder_top, access.top_exit + Vector3(-.35,0,0), true, false, .1).accepted, "authority accepts walking after a dismount between pose packets")
	player.settle_downed()
	check(player.position.y == 4, "downed player stays on upper floor")
	access.interact(player)
	for tick in 200: player.tick_tower_climb(1, 1.0 / 60) if player.is_tower_climbing() else null
	check(not player.is_tower_climbing() and player.position == access.bottom_exit, "descent exits onto the ground floor")
	access.interact(player); player.tick_tower_climb(-1, .5); player.settle_downed()
	check(not player.is_tower_climbing() and player.position == access.bottom_exit, "downing on ladder clears climbing and resolves to a real landing")
	player.begin_tower_climb(0); player.tick_tower_climb(-1, .2); player.reset_at(Vector3(0,0,0))
	check(not player.is_tower_climbing() and player._jump_height == 0, "respawn or travel clears ladder state")
	player.position = Vector3(0,4.2,0); player._jump_height = 4.2; player.settle_downed()
	check(player.position.y == 0, "downing during a boosted ground jump does not promote the player upstairs")
	player.apply_tower_correction(Vector3(0,4.6,0), false, .6)
	check(player.move_ground(player.position - Vector3.UP * player._jump_height, 0, 0).y == 4, "network correction preserves the support layer during an upper-floor jump")
	player.free(); game.free(); world.free()
	print("TOWER_TRAVERSAL_FAILURES=", failures)
	quit(1 if failures else 0)
