extends Node3D
## Shared Blender anatomy and separately articulated primary flight feathers.
const SCENE=preload("res://assets/models/crow_detailed.glb")
var wings: Array[Node3D]=[]
var tips: Array[Node3D]=[]
var flight_state:="orbit"
var flight_phase:=0.0
var torso: Node3D
func _ready() -> void:
	var source: Node3D=SCENE.instantiate(); add_child(source)
	torso=source.find_child("Spine",true,false)
	var actor:=get_parent().get_parent()
	if actor and actor.get("species")=="crow": get_parent().set_meta("detailed_rig",self)
	for side in ["L","R"]:
		wings.append(source.find_child("Wing_"+side,true,false))
		tips.append(source.find_child("WingTip_"+side,true,false))
	for mesh in source.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.set_surface_override_material(0,preload("res://scripts/animal_visual.gd").coat_material())
func get_ragdoll_joints() -> Dictionary:
	return {"Wing_L":wings[0],"Wing_R":wings[1]} if wings.size()==2 else {}
func set_motion(_speed: float,_crouch: bool=false,_aim: bool=false,_attack: bool=false) -> void: pass
func set_flight_pose(state: String,phase: float) -> void:
	flight_state=state; flight_phase=phase; animate()
func _process(delta: float) -> void:
	flight_phase+=delta; animate()
func animate() -> void:
	var actor:=get_parent().get_parent()
	if actor and (actor.get("dead")==true or (actor.get("reaction")!=null and actor.reaction.down>0)): return
	if wings.size()!=2: return
	for i in 2:
		var side: float=-1 if i==0 else 1
		wings[i].rotation.z=side*(.18+sin(flight_phase*17)*.62)
		tips[i].rotation.z=side*sin(flight_phase*17-.65)*.24
		if flight_state=="windup":
			wings[i].rotation.z=side*(.45+sin(flight_phase*25)*.8)
			tips[i].rotation.z=side*sin(flight_phase*25-.65)*.32
		elif flight_state=="dive":
			wings[i].rotation.z=side*.10; tips[i].rotation.y=side*.18
		elif flight_state=="grounded":
			wings[i].rotation.z=side*1.35; tips[i].rotation.z=-side*.55
		if flight_state!="dive": tips[i].rotation.y=0
	torso.rotation.x=.20 if flight_state=="dive" else -.14 if flight_state=="recover" else 0.0
