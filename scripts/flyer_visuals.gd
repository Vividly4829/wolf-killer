extends RefCounted
## The procedural flyer rigs use flat, opaque colours. Bake those colours into
## vertices so each articulated joint needs one draw, rather than one per colour.
## Joint nodes remain intact: wings, limbs and reindeer still animate normally.
static var colour_material: StandardMaterial3D
static var mesh_cache: Dictionary={}
static func batch_joints(parent: Node3D,cache_key: String="") -> void:
	var parts: Array[MeshInstance3D]=[]
	var children:=parent.get_children()
	for index in children.size():
		var child=children[index]
		if child is MeshInstance3D:
			if can_batch(child): parts.append(child)
		elif child is Node3D: batch_joints(child,cache_key+"/"+str(index) if not cache_key.is_empty() else "")
	if parts.is_empty(): return
	# These two rigs have fixed geometry and colours. Share the baked meshes
	# between swarm members while keeping every actor's joint transforms separate.
	if not cache_key.is_empty() and mesh_cache.has(cache_key):
		for part in parts: parent.remove_child(part); part.free()
		add_batch(parent,mesh_cache[cache_key]); return
	if colour_material==null:
		colour_material=StandardMaterial3D.new()
		colour_material.vertex_color_use_as_albedo=true
		colour_material.vertex_color_is_srgb=true
		colour_material.roughness=.94
	var vertices:=PackedVector3Array(); var normals:=PackedVector3Array()
	var colours:=PackedColorArray(); var indices:=PackedInt32Array()
	for part in parts:
		var normal_basis:=part.basis.inverse().transposed()
		for surface in part.mesh.get_surface_count():
			var material: Material=part.material_override if part.material_override!=null else part.mesh.surface_get_material(surface)
			var arrays:=part.mesh.surface_get_arrays(surface)
			var positions: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var source_normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
			var base:=vertices.size()
			var paint=arrays[Mesh.ARRAY_COLOR]
			for i in positions.size():
				vertices.append(part.transform*positions[i])
				normals.append((normal_basis*source_normals[i]).normalized())
				colours.append(paint[i].linear_to_srgb() if paint!=null else material.albedo_color)
			var source_indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			if source_indices.is_empty():
				for i in positions.size(): indices.append(base+i)
			else:
				for index in source_indices: indices.append(base+index)
		parent.remove_child(part); part.free()
	var arrays:=[]; arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices; arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colours; arrays[Mesh.ARRAY_INDEX]=indices
	var combined:=ArrayMesh.new(); combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	combined.surface_set_material(0,colour_material)
	if not cache_key.is_empty(): mesh_cache[cache_key]=combined
	add_batch(parent,combined)
static func add_batch(parent: Node3D,mesh: ArrayMesh) -> void:
	var result:=MeshInstance3D.new(); result.name="BatchedFlyerColours"; result.mesh=mesh
	result.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(result)
static func can_batch(part: MeshInstance3D) -> bool:
	if part.mesh==null: return false
	# Bake the imported beard with the hat. Its vertex paint is linear glTF
	# colour, while the shared batch stores all the other colours in sRGB.
	if part.name=="WinterBeard": return true
	for surface in part.mesh.get_surface_count():
		var material: Material=part.material_override if part.material_override!=null else part.mesh.surface_get_material(surface)
		if not material is StandardMaterial3D: return false
		if material.albedo_texture!=null or material.emission_enabled or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED: return false
		var arrays:=part.mesh.surface_get_arrays(surface)
		if arrays[Mesh.ARRAY_NORMAL]==null or arrays[Mesh.ARRAY_COLOR]!=null: return false
	return true
