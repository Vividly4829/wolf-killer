extends SceneTree
## Check the rendered geometry as well as the absence of physical blockers.
const TowerHouse = preload("res://scripts/tower_house.gd")
var failures := 0

# Godot's headless renderer discards MultiMesh transforms. Read each group
# immediately before upload so the same clearance checks also work in CI.
class Survey:
	extends "res://scripts/christmas_decor.gd"
	var bounds: Array[AABB] = []
	func _batch(area: String) -> void:
		for shape in _parts:
			var unit: AABB = _meshes[shape].get_aabb()
			for part in _parts[shape]:
				bounds.append(_decor.global_transform * part[0] * unit)
		super._batch(area)

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var survey := Survey.new()
	survey.build(world, TowerHouse._cabin_transform())
	var decor := world.get_node("ChristmasDecor") as Node3D
	check(decor.find_children("*", "CollisionObject3D", true, false).is_empty(),
		"holiday props add no collision bodies or interaction zones")
	var lamps := decor.find_children("*", "Light3D", true, false)
	check(lamps.size() <= 2 and lamps.all(func(lamp): return not lamp.shadow_enabled),
		"bulbs share at most two shadowless lights")
	var batches := decor.find_children("*", "MultiMeshInstance3D", true, false)
	check(batches.size() <= 20 and batches.all(func(batch): return batch.cast_shadow == 0),
		"decor stays within twenty static batches without shadow passes")
	for area in ["HouseExterior", "HouseInterior", "TowerExterior", "TowerInterior"]:
		var lights := decor.get_node_or_null(area + "/Lights") as MultiMeshInstance3D
		check(lights != null and lights.multimesh.instance_count > 0, area + " has Christmas lighting")

	var bounds := survey.bounds
	print("CHRISTMAS_DECOR pieces=", bounds.size(), " batches=", batches.size())
	var info := TowerHouse.data()
	check(bounds.any(func(box): return box.position.y > info.upper_floor.ceiling_height),
		"decor extends up to the lantern roof")
	var doors: Array = info.portals.duplicate()
	doors.append(info.upper_floor.entrance)
	for door: Dictionary in doors:
		var feet := Vector3(door.center[0], door.get("floor_height", info.floor_height), door.center[2])
		var doorway := Transform3D(Basis(Vector3.UP, door.yaw), feet).affine_inverse()
		var aisle := AABB(Vector3(-.30, 0, -.64), Vector3(.60, 1.85, 1.28))
		check(bounds.all(func(box): return not aisle.intersects(doorway * box)),
			"clear view and walking space through door at " + str(feet))
	var bottom: Array = info.ladder.bottom_exit
	var top: Array = info.ladder.top_exit
	var ladder := AABB(Vector3(top[0], bottom[1], top[2]), Vector3.ZERO)
	ladder = ladder.expand(Vector3(bottom[0], top[1] + 1.85, bottom[2]))
	ladder = AABB(ladder.position - Vector3(.22, 0, .22), ladder.size + Vector3(.44, 0, .44))
	check(bounds.all(func(box): return not ladder.intersects(box)), "ladder and both dismounts are clear")
	world.free()
	print("CHRISTMAS_DECOR_FAILURES=", failures)
	quit(1 if failures else 0)
