extends RefCounted
## Share visual smoothing across split worlds; positions/indices and therefore
## every collision triangle stay identical. No subdivisions or runtime ticks.
static var meshes: Dictionary={}
static func smooth(source: ArrayMesh) -> ArrayMesh:
	var key:=source.get_rid()
	if meshes.has(key): return meshes[key]
	var result:=ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays:=source.surface_get_arrays(surface)
		var points: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(points.size())
			for i in points.size():indices[i]=i
		var accumulated: Dictionary={}
		for t in indices.size()/3:
			var a:=points[indices[t*3]];var b:=points[indices[t*3+1]];var c:=points[indices[t*3+2]]
			var normal: Vector3=(c-a).cross(b-a)
			# Godot triangle winding is clockwise. Existing source normals decide
			# the sign, including the underside of coastal overhangs.
			if arrays[Mesh.ARRAY_NORMAL]!=null and normal.dot(arrays[Mesh.ARRAY_NORMAL][indices[t*3]])<0:normal=-normal
			for p: Vector3 in [a,b,c]:accumulated[p]=accumulated.get(p,Vector3.ZERO)+normal
		var normals:=PackedVector3Array();normals.resize(points.size())
		for i in points.size():normals[i]=Vector3(accumulated.get(points[i],Vector3.UP)).normalized()
		arrays[Mesh.ARRAY_NORMAL]=normals
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		result.surface_set_material(surface,source.surface_get_material(surface))
	meshes[key]=result
	return result
