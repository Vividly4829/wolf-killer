extends Node3D
## Blender-authored quadruped with dense baked coat, articulated hocks and jaw.
var rig: Node3D
var joints: Dictionary={}
var knees: Array[Node3D]=[]
var phase:=0.0
var travel:=0.0
var attacking:=false
var head: Node3D
var jaw: Node3D
var tail: Node3D
func _ready() -> void:
	rig=preload("res://scripts/animal_visual.gd").new(); add_child(rig); rig.build(null,"werewolf")
	set_meta("detailed_rig",rig)
	head=rig.joints.Head; jaw=rig.joints.Jaw; tail=rig.joints.Tail
	for side in ["L","R"]:
		for front in [true,false]:
			var code: String=side+("F" if front else "R")
			joints[("shoulder" if front else "hip")+("R" if side=="L" else "L")]=rig.joints["UpperLeg_"+code]
			knees.append(rig.joints["LowerLeg_"+code])
func set_motion(speed: float,_crouch: bool=false,_aim: bool=false,bite: bool=false) -> void:
	travel=speed; attacking=bite
var accumulated:=0.
func _process(delta: float) -> void:
	var actor:=get_parent()
	if actor and (actor.get("dead")==true or (actor.get("reaction")!=null and actor.reaction.down>0)): return
	phase+=delta*(5.0+travel*1.15)
	if not attacking and is_inside_tree():
		var camera:=get_viewport().get_camera_3d()
		if camera:
			accumulated+=delta
			var d2:=global_position.distance_squared_to(camera.global_position)
			if (d2>1600. and accumulated<.08) or (d2>400. and accumulated<.032):return
			accumulated=0.
	var activity:=clampf(travel/3.0,0,1)
	var i:=0
	for key in joints:
		var offset:=0.0 if key in ["shoulderL","hipR"] else PI
		if travel>6: offset=(0.0 if key.begins_with("shoulder") else PI*.87)+(.49 if key.ends_with("R") else .0)
		joints[key].rotation.x=sin(phase+offset)*.48*activity
		var flex: float=(.14+maxf(0,-cos(phase+offset))*.64)*activity*(1. if key.begins_with("shoulder") else -1.)
		joints[key].rotation.x-=flex*.45
		knees[i].rotation.x=flex
		i+=1
	head.rotation.x=sin(phase*2)*.035*activity+sin(phase*.17)*.025+(-.18 if attacking else 0)
	jaw.rotation.x=(-.26-absf(sin(phase*2))*.22) if attacking else -.045-absf(sin(phase*.6))*.035
	tail.rotation.y=sin(phase*.45)*.16
	rig.joints.Spine.rotation.z=sin(phase)*activity*.045
	rig.joints.Spine.rotation.x=.066*sin(phase*2-.34)*activity
	head.rotation.y=sin(phase*.33)*.11*(1-activity)
	rig.joints.Ear_L.rotation.x=.23 if attacking else .12*sin(phase*.41)
	rig.joints.Ear_R.rotation.x=.23 if attacking else .09*cos(phase*.54)
	rig.sync_skin()
