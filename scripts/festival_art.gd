extends RefCounted
## Single imported library. Moving joints instance its mesh resources directly.
const SCENE = preload("res://assets/models/festival.glb")
const CABIN = preload("res://assets/models/interior.glb")
const COSTUMES = preload("res://assets/models/character_costumes.glb")
const FABRIC = preload("res://assets/models/field_cloth.gdshader")
const TEXTILE = preload("res://assets/models/character_textile.png")
const HIDE = preload("res://assets/models/character_hide.png")
const SKIN = preload("res://assets/models/character_skin.png")
const SNOW = preload("res://assets/models/character_snow.png")
static var meshes := {}
static var cloth := {}

static func mesh(id: String) -> Mesh:
	if meshes.is_empty():
		for library: PackedScene in [SCENE,CABIN,COSTUMES]:
			var source := library.instantiate()
			for part: MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
				meshes[str(part.name)] = part.mesh
			source.free()
	return meshes[id]

static func material(color: Color = Color.WHITE) -> ShaderMaterial:
	if not cloth.has(color):
		var surface := ShaderMaterial.new()
		surface.shader = FABRIC
		surface.set_shader_parameter("coat",color)
		surface.set_shader_parameter("complexion",Color.WHITE)
		finish_material(surface)
		cloth[color]=surface
	return cloth[color]

static func finish_material(surface: ShaderMaterial) -> void:
	surface.set_shader_parameter("textile_detail",TEXTILE)
	surface.set_shader_parameter("hide_detail",HIDE)
	surface.set_shader_parameter("skin_detail",SKIN)
	surface.set_shader_parameter("snow_detail",SNOW)

static func attach(parent: Node3D,id: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name=id
	part.mesh=mesh(id)
	part.set_surface_override_material(0,material())
	part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part
