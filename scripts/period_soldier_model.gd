extends "res://scripts/musketeer_model.gd"
var faction:="confederate"
func ranger_details(head:Node3D,_leather:Material,_dark:Material,_trim:Material) -> void:
	var art=preload("res://scripts/festival_art.gd")
	var helmet: MeshInstance3D=art.attach(head,"Kepi" if faction=="confederate" else "SteelHelmet")
	if faction=="confederate": helmet.set_surface_override_material(0,art.material(coat_color))
	art.attach(torso,"PeriodKit").set_surface_override_material(0,art.material(coat_color))
	for side in [-1,1]:
		var tail:=joint(torso,"coat_tail_%d"%side,Vector3(side*.13,.02,.06))
		var cloth: MeshInstance3D=art.attach(tail,"UniformTail"); cloth.scale.y=.65
		cloth.set_surface_override_material(0,art.material(coat_color))
