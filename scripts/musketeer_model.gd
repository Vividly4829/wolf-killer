extends "res://scripts/field_character.gd"
var reloading:=false
func ranger_details(head: Node3D,_leather: Material,_dark: Material,_trim: Material) -> void:
	var art=preload("res://scripts/festival_art.gd")
	art.attach(head,"Shako")
	art.attach(torso,"Crossbelts")
	art.attach(torso,"GiftSack").scale=Vector3(.76,.88,.9)
	for side in [-1,1]:
		art.attach(joints["shoulderL" if side<0 else "shoulderR"],"Epaulette")
		art.attach(joints["elbowL" if side<0 else "elbowR"],"UniformCuff")
		var tail:=joint(torso,"coat_tail_%d"%side,Vector3(side*.13,.02,.06))
		var cloth: MeshInstance3D=art.attach(tail,"UniformTail")
		cloth.set_surface_override_material(0,art.material(Color("263b61")))

func _process(delta: float) -> void:
	super(delta)
	if reloading:
		joints.shoulderR.rotation.x=.5+sin(phase*1.8)*.25
		joints.elbowR.rotation.x=.6
		joints.shoulderL.rotation.x=.7
