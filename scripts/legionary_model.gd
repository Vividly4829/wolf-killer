extends "res://scripts/field_character.gd"
func ranger_details(head: Node3D,_leather: Material,_dark: Material,_trim: Material) -> void:
	var art=preload("res://scripts/festival_art.gd")
	art.attach(head,"RomanHelmet")
	art.attach(torso,"RomanCuirass")
	for side in [-1,1]:
		art.attach(joints["shoulderL" if side<0 else "shoulderR"],"RomanPauldron")
		var tail:=joint(torso,"coat_tail_%d"%side,Vector3(side*.12,0,0))
		art.attach(tail,"RomanTail")
	var shield: MeshInstance3D=art.attach(joints.elbowL,"RomanShield")
	shield.position=Vector3(-.06,-.21,-.20)
	var sword: MeshInstance3D=art.attach(joints.elbowR,"Gladius")
	sword.position=Vector3(0,-.33,-.02)

func _process(delta: float) -> void:
	super(delta)
	joints.shoulderL.rotation.x=.22; joints.elbowL.rotation.x=.38
	if attacking:
		joints.shoulderR.rotation.x=1.1+sin(phase*2)*.45
		joints.elbowR.rotation.x=.4
