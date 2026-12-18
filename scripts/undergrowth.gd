extends Node3D
## Deterministic, batched game-only shrubs. A spatial hash is shared with navigation.
var world: Node3D
var patches: Dictionary = {}
var material:=ShaderMaterial.new()
func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 96021
	var library: Node3D=(load("res://assets/foliage/shrub-library.glb") as PackedScene).instantiate()
	var mesh: Mesh=library.get_node("Vaccinium").mesh
	library.free()
	material=preload("res://scripts/natural_forest.gd").make_material()
	var poses: Array[Transform3D] = []
	var colors: Array[Color] = []
	for attempt in 2400:
		var i: int = world.nav.reachable[rng.randi_range(0,world.nav.reachable.size()-1)]
		var p: Vector3 = world.nav.point(i)
		if p.y<.65 or p.distance_to(world.spawn_position)<11: continue
		if world.is_safe_position(p): continue
		if world.shooting_range and p.distance_to(world.shooting_range.firing_point)<30: continue
		var clear := true
		for bridge: Dictionary in world.exploration_data.bridges:
			var a := Vector3(bridge.a[0],bridge.a[1],bridge.a[2])
			var b := Vector3(bridge.b[0],bridge.b[1],bridge.b[2])
			if Geometry3D.get_closest_point_to_segment(p,a,b).distance_to(p)<5: clear = false
		for house: Dictionary in world.exploration_data.get("houses",[]):
			if Vector2(p.x-house.center[0],p.z-house.center[1]).length()<12: clear = false
		if not clear: continue
		var key := Vector2i(floori(p.x/4),floori(p.z/4))
		if patches.has(key): continue
		patches[key] = p
		for branch in 5:
			var at := p+Vector3(rng.randf_range(-.8,.8),rng.randf_range(.25,.5),rng.randf_range(-.8,.8))
			poses.append(Transform3D(Basis.IDENTITY.scaled(Vector3(rng.randf_range(.45,.8),rng.randf_range(.3,.65),rng.randf_range(.45,.8))),at))
			colors.append(Color(.18+rng.randf()*.14,.23+rng.randf()*.12,.10))
	# Keep navigation points and the random sequence fixed. Divide only the
	# render instances into cells so far hills do not draw through the camera.
	var tiles: Dictionary={}
	for i in poses.size():
		var p:=poses[i].origin
		var tile:=Vector2i(floori(p.x/30),floori(p.z/30))
		if not tiles.has(tile): tiles[tile]=[]
		tiles[tile].append(i)
	for ids: Array in tiles.values():
		var batch:=MultiMeshInstance3D.new()
		batch.multimesh=MultiMesh.new()
		batch.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		batch.multimesh.use_colors=true
		batch.multimesh.mesh=mesh
		batch.multimesh.instance_count=ids.size()
		batch.material_override=material
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for slot in ids.size():
			var i: int=ids[slot]
			var pose:=poses[i]
			pose.basis=Basis(Vector3.UP,i*2.39996)*pose.basis
			batch.multimesh.set_instance_transform(slot,pose)
			batch.multimesh.set_instance_color(slot,colors[i].lightened(.44))
		add_child(batch)
	world.nav.brush = patches
	world.wolf_nav.brush = patches
