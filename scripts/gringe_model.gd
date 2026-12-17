extends "res://scripts/field_character.gd"
## Original green winter troublemaker, assembled and batched per moving joint.
func _ready() -> void:
	costume="gringe"; coat_color=Color("8c2029")
	super._ready()
	mat("gringe_fur",Color("70a73d"))
	var snow:=mat("gringe_trim",Color("e8dfb9"))
	var red: Material=materials.coat

	var head: Node3D=joints.head
	for child in head.get_children(): head.remove_child(child); child.queue_free()
	preload("res://scripts/festival_art.gd").attach(head,"PineImp")
	for side in [-1,1]:
		var suffix:="L" if side<0 else "R"
		oval(joints["elbow"+suffix],Vector3(0,-.26,0),Vector3(.089,.04,.084),snow)
	oval(torso,Vector3(0,.63,0),Vector3(.27,.045,.19),snow)
	oval(torso,Vector3(0,.03,0),Vector3(.275,.045,.19),snow)
	panel(torso,Vector3(0,.31,-.18),Vector3(.045,.53,.025),snow)
	var sack:=mat("gringe_sack",Color("7b6541"))
	oval(torso,Vector3(.07,.30,.24),Vector3(.24,.30,.17),sack)
	segment(torso,Vector3(.20,.63,.04),Vector3(-.16,.17,-.18),.026,.026,sack)
	panel(torso,Vector3(.10,.60,.25),Vector3(.18,.19,.15),mat("gringe_gift",Color("d5a442")))
	panel(torso,Vector3(.10,.60,.335),Vector3(.035,.20,.015),red)
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)

func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(torso): return
	torso.rotation.x=.12 if motion>0 else 0.0
	if attacking:
		joints.shoulderR.rotation.x=2.0; joints.elbowR.rotation.x=.4
		joints.shoulderL.rotation.x=.8
