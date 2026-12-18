extends Node3D
## One shared skin per deer, with independent articulated leg and neck bones.
const SCENE=preload("res://assets/models/reindeer_detailed.glb")
var skeleton: Skeleton3D
var legs: Array[Node3D]=[]
var bones: Dictionary={}
var rests: Dictionary={}
func _ready() -> void:
	var source: Node3D=SCENE.instantiate(); add_child(source)
	skeleton=source.find_children("*","Skeleton3D",true,false)[0]
	for index in skeleton.get_bone_count():
		var label:=skeleton.get_bone_name(index)
		bones[label]=index; rests[label]=skeleton.get_bone_pose_rotation(index)
	for code in ["LF","LR","RF","RR"]:
		var joint:=BoneAttachment3D.new(); skeleton.add_child(joint)
		joint.bone_name="UpperLeg_"+code; joint.name="ReindeerLeg_"+code; legs.append(joint)
	for mesh in source.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.set_surface_override_material(0,preload("res://scripts/animal_visual.gd").coat_material())
func pose(joint: String,angle: float) -> void:
	if bones.has(joint): skeleton.set_bone_pose_rotation(bones[joint],rests[joint]*Quaternion(Vector3.RIGHT,angle))
func update_motion(phase: float) -> void:
	for code in ["LF","LR","RF","RR"]:
		var beat: float=phase+{"LF":.21,"RF":0.0,"LR":3.56,"RR":3.14}[code]
		var cycle:=sin(beat)
		pose("UpperLeg_"+code,cycle*.55)
		pose("LowerLeg_"+code,(.21+.79*maxf(0,-cos(beat)))*(.65 if code.ends_with("F") else -.59))
		pose("Paw_"+code,-cycle*.18)
	pose("Neck",sin(phase*2)*.025)
	pose("Head",sin(phase*2-.38)*.048+sin(phase*.31)*.028)
	pose("Ear_L",sin(phase*.59)*.15)
	pose("Ear_R",cos(phase*.43)*.094)
	pose("Tail",sin(phase-.4)*.19)
