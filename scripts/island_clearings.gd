extends RefCounted
## The original island GLB batches trunks, leaves and buildings by tile.
## Select whole source trees before rendering, collision and twig generation.
const PATH := "res://assets/foliage/island_clearings.json"
static var data: Dictionary={}
static var removed: Dictionary={}
static var cache: Dictionary={}

static func manifest() -> Dictionary:
	if data.is_empty():
		data=JSON.parse_string(FileAccess.get_file_as_string(PATH))
		for key in data.removed_faces: removed[int(key)]=true
	return data

static func apply_navigation(grid: Dictionary) -> void:
	for cell in manifest().unblock:
		grid.blocked[int(cell)]=0

# A millimetre-scale key from the centroid, independent of import winding
# and vertex reordering. The bake checks for clashes with retained faces.
static func face_id(a: Vector3,b: Vector3,c: Vector3) -> int:
	var x:=floori((a.x+b.x+c.x)*300)+65536
	var y:=floori((a.y+b.y+c.y)*300)+32768
	var z:=floori((a.z+b.z+c.z)*300)+131072
	return (x<<34)|(y<<18)|z

static func thin(source: Mesh) -> Mesh:
	var rid:=source.get_rid()
	if cache.has(rid): return cache[rid]
	manifest()
	var output:=ArrayMesh.new()
	var modified:=false
	for surface in source.get_surface_count():
		var arrays:=source.surface_get_arrays(surface)
		var v: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			indices.resize(v.size())
			for i in v.size(): indices[i]=i
		var write:=0
		for i in range(0,indices.size(),3):
			var a:=indices[i]
			var b:=indices[i+1]
			var c:=indices[i+2]
			if removed.has(face_id(v[a],v[b],v[c])):
				modified=true
				continue
			indices[write]=a
			indices[write+1]=b
			indices[write+2]=c
			write+=3
		if write==0: continue
		indices.resize(write)
		arrays[Mesh.ARRAY_INDEX]=indices
		output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		output.surface_set_material(output.get_surface_count()-1,source.surface_get_material(surface))
	cache[rid]=output if modified else source
	return cache[rid]
