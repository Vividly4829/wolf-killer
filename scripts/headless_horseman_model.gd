extends "res://scripts/field_character.gd"
## Articulated Blender horse, headless armored rider, burning blade and
## hand-carried jack-o-lantern. Static detail is merged within moving joints.
var horse_legs: Array[Node3D]=[]
var horse: Node3D
var blade: StandardMaterial3D

func _ready() -> void:
	costume="horseman"; coat_color=Color("252332"); seated=true
	super._ready()
	for child in joints.head.get_children():
		joints.head.remove_child(child); child.queue_free()
	var iron:=mat("iron",Color("555a68"))
	var leather:=mat("saddle",Color("4a2828"))
	var ember:=mat("ember",Color("ff9e25")); ember.emission_enabled=true
	ember.emission=Color("ff6b16"); ember.emission_energy_multiplier=2.6; blade=ember
	# An unmistakably empty collar, with a small ember where a neck would be.
	oval(torso,Vector3(0,.64,0),Vector3(.22,.08,.18),iron)
	oval(torso,Vector3(0,.71,0),Vector3(.075,.025,.065),ember)
	panel(torso,Vector3(0,.34,-.18),Vector3(.36,.46,.05),iron)
	panel(torso,Vector3(0,.27,.20),Vector3(.63,.72,.035),mat("cape",Color("5b1824")))
	for side in [-1,1]:
		var arm: Node3D=joints["shoulderL" if side<0 else "shoulderR"]
		oval(arm,Vector3.ZERO,Vector3(.16,.12,.16),iron)
	# Held in one hand, never perched on the rider's neck.
	var hand: Node3D=joints.elbowL
	var pumpkin:=mat("pumpkin",Color("d56b1d"))
	oval(hand,Vector3(0,-.48,-.04),Vector3(.24,.22,.23),pumpkin)
	for side in [-1,1]: oval(hand,Vector3(side*.085,-.43,-.25),Vector3(.04,.035,.016),ember)
	panel(hand,Vector3(0,-.55,-.25),Vector3(.17,.035,.02),ember)
	var sword: Node3D=joints.elbowR
	segment(sword,Vector3(0,-.30,0),Vector3(0,-.48,0),.025,.025,leather)
	segment(sword,Vector3(-.15,-.48,0),Vector3(.15,-.48,0),.025,.025,iron)
	segment(sword,Vector3(0,-1.35,0),Vector3(0,-.49,0),.005,.065,ember)
	horse=preload("res://scripts/animal_visual.gd").new(); add_child(horse)
	horse.build(null,"horse"); horse.rotation.y=PI
	for code in ["LF","LR","RF","RR"]: horse_legs.append(horse.joints["UpperLeg_"+code])
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)
	_process(0)

func _process(delta: float) -> void:
	if not is_instance_valid(torso): return
	torso.position.y=.65
	super._process(delta)
	torso.position.y+=1.12
	torso.rotation.x=.12 if attacking else .02
	horse.update_motion(motion,phase*.12,false,attacking)
	joints.shoulderL.rotation.x=.35
	joints.elbowL.rotation.x=.15
	joints.shoulderR.rotation.x=2.55 if attacking else .65
	joints.elbowR.rotation.x=.2
	blade.emission_energy_multiplier=4.0 if attacking else 2.6
