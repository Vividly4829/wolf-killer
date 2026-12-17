extends RefCounted
## Split the authored tree triangles out of merged collision batches. Both
## shapes retain layer 1: only flight queries exclude the tree body's RID.
## These are the exact, unique bark vertex palettes from export_island.py and
## build_surroundings.py. Unknown/new geometry stays solid (fail closed).
const GROUP := "flight_tree_collision"
const ISLAND_BARK := [Vector3i(19,17,11),Vector3i(48,27,14),Vector3i(168,173,156),Vector3i(87,43,19)]
const COAST_BARK := Vector3i(51,45,33) # Godot stores the float-color GLB at 8-bit precision.
static var cache: Dictionary = {}

static func add_to(instance: MeshInstance3D, coastal: bool=false) -> void:
	var source := str(instance.name).to_lower()
	var can_have_trees := source.begins_with("context_timber") if coastal else source.begins_with("solid")
	var key := str(instance.mesh.get_rid())+":"+str(can_have_trees)+":"+str(coastal)
	if not cache.has(key): cache[key]=split(instance.mesh,can_have_trees,coastal)
	var parts: Array=cache[key]
	for index in parts.size():
		if parts[index]==null: continue
		var body:=StaticBody3D.new()
		body.name="TreeCollision" if index==1 else "BulletCollision"
		body.collision_layer=1; body.collision_mask=0
		if index==1: body.add_to_group(GROUP)
		var shape:=CollisionShape3D.new(); shape.shape=parts[index]
		body.add_child(shape); instance.add_child(body)

static func split(mesh: Mesh, can_have_trees: bool, coastal: bool) -> Array:
	if not can_have_trees: return [mesh.create_trimesh_shape(),null]
	var solid:=PackedVector3Array(); var trees:=PackedVector3Array()
	for surface in mesh.get_surface_count():
		var arrays:=mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray=arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			for i in vertices.size(): indices.append(i)
		for i in range(0,indices.size(),3):
			var is_tree:=colors.size()==vertices.size()
			for corner in 3:
				if not is_tree: break
				var color:=colors[indices[i+corner]]
				var rgb:=Vector3i(roundi(color.r*255),roundi(color.g*255),roundi(color.b*255))
				is_tree=rgb==COAST_BARK if coastal else rgb in ISLAND_BARK
			for corner in 3:
				if is_tree: trees.append(vertices[indices[i+corner]])
				else: solid.append(vertices[indices[i+corner]])
	return [_shape(solid),_shape(trees)]

static func _shape(faces: PackedVector3Array) -> ConcavePolygonShape3D:
	if faces.is_empty(): return null
	var shape:=ConcavePolygonShape3D.new(); shape.set_faces(faces); return shape
