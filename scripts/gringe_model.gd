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
	torso.rotation.x=.12 if motion>0 else 0.0
	if attacking:
		joints.shoulderR.rotation.x=2.0; joints.elbowR.rotation.x=.4
		joints.shoulderL.rotation.x=.8
