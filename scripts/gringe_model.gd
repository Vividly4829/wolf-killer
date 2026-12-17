extends "res://scripts/field_character.gd"
## Original green winter troublemaker, assembled and batched per moving joint.
func _ready() -> void:
	costume="gringe"; coat_color=Color("8c2029")
	super._ready()
	var fur:=mat("gringe_fur",Color("70a73d"))
	var dark_fur:=mat("gringe_dark_fur",Color("345a22"))
	var snow:=mat("gringe_trim",Color("e8dfb9"))
	var red: Material=materials.coat
	var ink:=mat("gringe_ink",Color("162116"))
	var head: Node3D=joints.head
	for child in head.get_children(): head.remove_child(child); child.queue_free()
	oval(head,Vector3(0,-.01,0),Vector3(.19,.20,.15),fur)
	oval(head,Vector3(0,-.08,-.095),Vector3(.18,.085,.10),fur)
	oval(head,Vector3(0,.005,-.164),Vector3(.047,.032,.040),dark_fur)
	for side in [-1,1]:
		oval(head,Vector3(side*.075,.042,-.131),Vector3(.044,.028,.018),mat("gringe_eyes",Color("f3ce63")))
		oval(head,Vector3(side*.073,.043,-.147),Vector3(.010,.020,.007),ink)
		segment(head,Vector3(side*.024,.068,-.143),Vector3(side*.12,.095,-.116),.013,.018,dark_fur)
		segment(head,Vector3(side*.12,-.072,-.156),Vector3(side*.05,-.105,-.181),.009,.009,ink)
		segment(head,Vector3(side*.20,.03,-.005),Vector3(side*.285,.13,.015),.035,0,fur)
		var suffix:="L" if side<0 else "R"
		oval(joints["elbow"+suffix],Vector3(0,-.32,-.018),Vector3(.078,.09,.06),fur)
		oval(joints["elbow"+suffix],Vector3(0,-.26,0),Vector3(.089,.04,.084),snow)
		oval(joints["knee"+suffix],Vector3(0,-.35,-.12),Vector3(.10,.08,.25),fur)
		segment(joints["knee"+suffix],Vector3(0,-.35,-.25),Vector3(side*.04,-.29,-.36),.065,0,fur)
	segment(head,Vector3(-.02,.40,.015),Vector3(0,.15,0),.025,.17,red)
	segment(head,Vector3(.12,.34,.01),Vector3(-.02,.40,.015),.02,.06,red)
	oval(head,Vector3(.13,.32,.01),Vector3(.06,.065,.06),snow)
	oval(head,Vector3(0,.15,0),Vector3(.18,.038,.155),snow)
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
