extends Node3D
## Cosmetic slot identity shared by local and online hunters, never enemy rigs.
const COLORS := [Color("df344b"),Color("358de8"),Color("25b97f"),Color("a764de")]
const COLOR_NAMES := ["RED","BLUE","GREEN","PURPLE"]
var player_slot := 1
var cloth: StandardMaterial3D

static func color_for(slot: int) -> Color:
	return COLORS[clampi(slot,1,4)-1]

func _ready() -> void:
	name="ChristmasHat"
	cloth=StandardMaterial3D.new(); cloth.albedo_color=color_for(player_slot); cloth.roughness=.95
	var white:=StandardMaterial3D.new(); white.albedo_color=Color("fff4df"); white.roughness=1.0
	# Two tapered sections make a soft bent tip with a hanging pom-pom.
	taper(Vector3(0,.17,.015),Vector3(.025,.40,.025),.17,.08,cloth)
	taper(Vector3(.025,.40,.025),Vector3(.16,.39,.005),.08,.018,cloth)
	oval(Vector3(.175,.35,.005),Vector3.ONE*.065,white)
	oval(Vector3(0,.155,.015),Vector3(.183,.038,.16),white)
	for index in 12:
		var angle:=TAU*index/12.0
		oval(Vector3(cos(angle)*.157,.15,.015+sin(angle)*.136),Vector3(.037,.043,.037),white)
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)

func oval(point: Vector3,radii: Vector3,material: Material) -> void:
	var node:=MeshInstance3D.new(); var shape:=SphereMesh.new()
	shape.radius=1; shape.height=2; shape.radial_segments=12; shape.rings=6
	node.mesh=shape; node.position=point; node.scale=radii; node.material_override=material; add_child(node)

func taper(bottom: Vector3,top: Vector3,wide: float,narrow: float,material: Material) -> void:
	var node:=MeshInstance3D.new(); var shape:=CylinderMesh.new()
	shape.bottom_radius=wide; shape.top_radius=narrow; shape.height=bottom.distance_to(top); shape.radial_segments=16
	node.mesh=shape; node.position=(bottom+top)*.5; node.quaternion=Quaternion(Vector3.UP,(top-bottom).normalized())
	node.material_override=material; add_child(node)
