extends "res://scripts/field_character.gd"
## Original low-poly black horse, headless armored rider, burning blade and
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
	var black:=mat("horse",Color("24232b"))
	var mane:=mat("mane",Color("101219"))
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
	horse=Node3D.new(); add_child(horse)
	oval(horse,Vector3(0,1.05,.05),Vector3(.43,.48,.98),black)
	oval(horse,Vector3(0,1.20,-.56),Vector3(.38,.5,.40),black)
	segment(horse,Vector3(0,1.95,-1.0),Vector3(0,1.08,-.63),.22,.34,black)
	oval(horse,Vector3(0,1.96,-1.12),Vector3(.23,.28,.40),black)
	oval(horse,Vector3(0,1.78,-1.41),Vector3(.21,.16,.25),black)
	for side in [-1,1]:
		segment(horse,Vector3(side*.15,2.40,-1.04),Vector3(side*.15,2.13,-1.0),.015,.075,black)
		oval(horse,Vector3(side*.219,2.02,-1.28),Vector3(.025,.04,.045),ember)
		segment(horse,Vector3(side*.21,1.82,-1.43),Vector3(side*.20,1.99,-.84),.018,.018,leather)
		for z in [-.62,.65]:
			var leg:=Node3D.new(); horse.add_child(leg); leg.position=Vector3(side*.29,1.0,z); horse_legs.append(leg)
			segment(leg,Vector3.ZERO,Vector3(0,-.43,.08),.13,.085,black)
			segment(leg,Vector3(0,-.43,.08),Vector3(0,-.87,0),.075,.06,black)
			oval(leg,Vector3(0,-.87,-.045),Vector3(.13,.105,.16),mane)
	for i in 6:
		segment(horse,Vector3(0,2.04-i*.13,-.78+i*.04),Vector3(0,1.85-i*.13,-.68+i*.05),.08,.11,mane)
	segment(horse,Vector3(0,1.17,.91),Vector3(0,.50,1.40),.13,.04,mane)
	oval(horse,Vector3(0,1.47,.10),Vector3(.46,.11,.46),leather)
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)
	_process(0)

func _process(delta: float) -> void:
	if not is_instance_valid(torso): return
	torso.position.y=.65
	super._process(delta)
	torso.position.y+=1.12
	torso.rotation.x=.12 if attacking else .02
	for i in horse_legs.size():
		horse_legs[i].rotation.x=sin(phase+(PI if i in [0,3] else 0))*clampf(motion/7,0,.8)
	joints.shoulderL.rotation.x=.35
	joints.elbowL.rotation.x=.15
	joints.shoulderR.rotation.x=2.55 if attacking else .65
	joints.elbowR.rotation.x=.2
	blade.emission_energy_multiplier=4.0 if attacking else 2.6
