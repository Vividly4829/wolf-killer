extends "res://scripts/unicorn_model.gd"
## The same continuous equine anatomy, fitted tack and articulated skin at mount scale.
var joints: Dictionary={}
func _ready() -> void:
	asset_path="res://assets/models/horse_natural.glb"
	super._ready()
	for key in bones:
		var anchor:=BoneAttachment3D.new(); anchor.name=key; anchor.bone_name=key
		skeleton.add_child(anchor); joints[key]=anchor
	set_process(false)
var last_stamp:=0.0
func update_motion(speed: float,stamp: float=0,_aquatic: bool=false,attack: bool=false) -> void:
	if motion_frozen(): return
	motion=maxf(0,speed)
	# Integrate cadence so transitions never reset the stance foot.
	phase+=clampf(stamp-last_stamp,0,.15)*stride_rate(motion)
	last_stamp=stamp
	windup=1.0 if attack and speed<.1 else 0.0; charging=attack and speed>.1
	animate_pose(); skeleton.force_update_all_bone_transforms()
func get_ragdoll_joints() -> Dictionary:
	return joints
