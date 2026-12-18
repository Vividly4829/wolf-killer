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
	var ember:=mat("ember",Color("ff9e25")); ember.emission_enabled=true
	ember.emission=Color("ff6b16"); ember.emission_energy_multiplier=2.6; blade=ember
	# Authored hollow gorget, fluted plate and folded cape retain the same
	# articulated rider anchors; none of this geometry affects collision.
	var art=preload("res://scripts/festival_art.gd")
	for part in ["HorseGorget","HorseCuirass","HorseCape"]:art.attach(torso,part)
	for side in [-1,1]:
		var arm: Node3D=joints["shoulderL" if side<0 else "shoulderR"]
		art.attach(arm,"HorsePauldron")
	# Held in one hand, never perched on the rider's neck.
	var hand: Node3D=joints.elbowL
	for part in ["RibbedLantern","LanternEmbers"]:
		var lantern: MeshInstance3D=art.attach(hand,part)
		lantern.position=Vector3(0,-.48,-.04); lantern.scale=Vector3(.78,.81,.85)
		if part=="LanternEmbers":lantern.material_override=ember
	var sword: Node3D=joints.elbowR
	for part in ["HorseHilt","HorseBlade","HorseBladeEmbers"]:
		var blade_part: MeshInstance3D=art.attach(sword,part)
		if part=="HorseBladeEmbers":blade_part.material_override=ember
	horse=preload("res://scripts/horse_model.gd").new(); add_child(horse)
	horse.rotation.y=PI; horse.scale=Vector3.ONE*.84
	for code in ["LF","LR","RF","RR"]: horse_legs.append(horse.joints["UpperLeg_"+code])
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)
	_process(0)

func _process(delta: float) -> void:
	if not is_instance_valid(torso): return
	torso.position.y=.65
	super._process(delta)
	torso.position.y+=1.12
	torso.rotation.x=.12 if attacking else .02
	horse.update_motion(motion,horse.last_stamp+delta,false,attacking)
	torso.position.y+=horse.body_rise*.84
	joints.shoulderL.rotation.x=.35
	joints.elbowL.rotation.x=.15
	joints.shoulderR.rotation.x=2.55 if attacking else .65
	joints.elbowR.rotation.x=.2
	blade.emission_energy_multiplier=4.0 if attacking else 2.6
