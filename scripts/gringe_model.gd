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
	var art=preload("res://scripts/festival_art.gd")
	art.attach(torso,"ShearlingEdges")
	art.attach(torso,"GiftSack")
	for side in [-1,1]: art.attach(joints["elbowL" if side<0 else "elbowR"],"ShearlingCuff")
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)

func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(torso): return
	torso.rotation.x=-.16*_activity-.17*_intent
	torso.rotation.z+=.051*sin(phase*1.36)*_activity
	joints.head.rotation.z+=.125*sin(phase*.55)
	var slash:=smoothstep(.42,.70,_attack_age)
	joints.shoulderR.rotation.x=lerpf(joints.shoulderR.rotation.x,2.31-1.12*slash,_intent)
	joints.elbowR.rotation.x+=.37*_intent
	torso.rotation.y+=.39*(1.-2.*slash)*_intent
