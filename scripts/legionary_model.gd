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
	var thrust:=_intent*smoothstep(.09,.29,_attack_age)
	torso.rotation.y+=.162-.31*thrust
	joints.shoulderL.rotation.x=.45+.044*sin(phase)-.09*thrust
	joints.shoulderL.rotation.z=-.16
	joints.elbowL.rotation.x=-.17
	joints.shoulderR.rotation.z=.16
	joints.shoulderR.rotation.x=.139+.47*thrust
	joints.elbowR.rotation.x=.29-.64*thrust
	torso.position.z=-.097*thrust
