extends RefCounted
## Shared Blender meshes and scanned, world-metre surfaces. Separate the
## original navigation solids from these fast, instanced render batches.
const LIBRARY = preload("res://assets/models/harbour.glb")
const FINISH = preload("res://assets/environment/harbour/harbour.gdshader")
const COAST = "res://assets/environment/harbour/"
static var shapes: Dictionary={}
static var surface: ShaderMaterial
var parts: Dictionary={}

static func mesh(key: String) -> ArrayMesh:
	if shapes.is_empty():
		var kit:=LIBRARY.instantiate()
		for m: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
			shapes[str(m.name)]=m.mesh
		kit.free()
	return shapes[key]

static func bind_maps(mat: ShaderMaterial,names: Dictionary) -> void:
	for label: String in names:
		for ext in ["color","normal","rough"]:
			var path: String=COAST+names[label]+"_"+ext+".jpg"
			var suffix: String={"color":"","normal":"_n","rough":"_r"}[ext]
			mat.set_shader_parameter(label+suffix,load(path))

static func material() -> ShaderMaterial:
	if not surface:
		surface=ShaderMaterial.new()
		surface.shader=FINISH
		bind_maps(surface,{"siding":"weathered_plank_siding","oak":"rough_wood","patina":"rusty_metal_02"})
	return surface

static func attach(parent: Node3D,key: String,position: Vector3,label: String="") -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name=label if label else key
	part.mesh=mesh(key)
	part.material_override=material()
	part.position=position
	parent.add_child(part)
	return part

func add(key: String,pose: Transform3D,tint: Color=Color.WHITE) -> void:
	if not parts.has(key): parts[key]=[]
	parts[key].append([pose,tint])

func finish(parent: Node3D) -> void:
	for key: String in parts:
		var poses: Array=parts[key]
		var data:=MultiMesh.new()
		data.transform_format=MultiMesh.TRANSFORM_3D
		data.use_colors=true
		data.mesh=mesh(key)
		data.instance_count=poses.size()
		for i in poses.size():
			data.set_instance_transform(i,poses[i][0])
			data.set_instance_color(i,poses[i][1].srgb_to_linear())
		var batch:=MultiMeshInstance3D.new()
		batch.multimesh=data
		batch.name=key
		batch.material_override=material()
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(batch)
	parts.clear()
