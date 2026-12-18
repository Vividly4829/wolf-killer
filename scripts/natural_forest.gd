extends Node3D
## Four shared Blender botanical meshes, grouped into modest culling tiles.
## Visual only: authored trunks, collision bodies and navigation are retained.
static func make_material() -> ShaderMaterial:
	var material:=ShaderMaterial.new(); material.shader=preload("res://assets/foliage/natural_trees.gdshader")
	for texture in ["bark_albedo","bark_normal","needles_normal","broadleaf_normal"]:
		material.set_shader_parameter(texture,load("res://assets/environment/nature/"+texture+".jpg"))
	for texture in ["needles_albedo","broadleaf_albedo"]:
		material.set_shader_parameter(texture,load("res://assets/environment/nature/"+texture+".png"))
	return material
func _ready() -> void:
	name="NaturalForest"
	var records: Array=JSON.parse_string(FileAccess.get_file_as_string("res://assets/foliage/tree_instances.json"))
	var library: Node3D=(load("res://assets/foliage/tree-library.glb") as PackedScene).instantiate()
	var meshes: Array[Mesh]=[]
	for label in ["Spruce0","Spruce1","Birch0","Birch1"]:meshes.append(library.get_node(label).mesh)
	library.free()
	var material:=make_material()
	var tiles: Dictionary={}
	for index in records.size():
		var tree: Dictionary=records[index]
		var kind:=index%2 if tree.evergreen else 2+index%2
		var key:=Vector3i(floori(tree.x/48),floori(tree.z/48),kind)
		if not tiles.has(key):tiles[key]=[]
		var pose:=Transform3D(Basis(Vector3.UP,index*2.39996).scaled(Vector3(tree.radius,tree.height/4.0,tree.radius)),Vector3(tree.x,tree.y,tree.z))
		tiles[key].append(pose)
	for key: Vector3i in tiles:
		var poses: Array=tiles[key]
		var batch:=MultiMeshInstance3D.new(); batch.name="Forest_%d_%d_%d" % [key.x,key.y,key.z]
		batch.multimesh=MultiMesh.new(); batch.multimesh.transform_format=MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh=meshes[key.z]; batch.multimesh.instance_count=poses.size()
		for index in poses.size():batch.multimesh.set_instance_transform(index,poses[index])
		batch.material_override=material; batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
