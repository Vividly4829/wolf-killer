extends Node3D
## Cosmetic slot identity shared by local and online hunters, never enemy rigs.
const COLORS := [Color("df344b"),Color("358de8"),Color("25b97f"),Color("a764de")]
const COLOR_NAMES := ["RED","BLUE","GREEN","PURPLE"]
var player_slot := 1
var cloth: StandardMaterial3D

static func color_for(slot: int) -> Color:
	return COLORS[clampi(slot,1,4)-1]

const WARDROBE := preload("res://assets/models/wardrobe.glb")
static var _wardrobe_meshes: Dictionary = {}

static func garment(id: String) -> MeshInstance3D:
	if _wardrobe_meshes.is_empty():
		var scene := WARDROBE.instantiate()
		for item: MeshInstance3D in scene.find_children("*","MeshInstance3D",true,false):
			_wardrobe_meshes[str(item.name)] = item.mesh
		scene.free()
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = _wardrobe_meshes[id]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _ready() -> void:
	name="ChristmasHat"
	cloth=StandardMaterial3D.new()
	cloth.albedo_color=color_for(player_slot)
	cloth.roughness=.96
	cloth.vertex_color_use_as_albedo=true
	var cap := garment("Cap")
	cap.set_surface_override_material(0,cloth)
	add_child(cap)
	add_child(garment("Shearling"))
