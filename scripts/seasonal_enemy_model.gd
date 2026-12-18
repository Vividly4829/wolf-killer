extends "res://scripts/field_character.gd"
const COSTUMES = preload("res://scripts/festival_art.gd")
## Original articulated festive characters and island monsters.
var species := "sinterklaas"
var deer_legs: Array[Node3D] = []
var deer_models: Array[Node3D] = []
func _ready() -> void:
	costume="seasonal"
	coat_color={"sinterklaas":Color("a51f32"),"piet":Color("503da0"),"santa":Color("bd2430"),"zombie":Color("46564a"),"troll":Color("5c7050")}.get(species,Color("777777"))
	seated=species=="santa"
	super._ready()
	var ivory:=mat("festive_ivory",Color("fff0ce"))
	var gold:=mat("festive_gold",Color("d4a844"))
	var head: Node3D=joints.head
	match species:
		"sinterklaas":
			COSTUMES.attach(head,"Mitre")
			beard(head,ivory)
			COSTUMES.attach(torso,"Cape")
			COSTUMES.attach(joints.elbowR,"Crozier")
		"piet":
			var cap:=COSTUMES.attach(head,"PageCap")
			cap.set_surface_override_material(0,COSTUMES.material(coat_color))
			COSTUMES.attach(torso,"LinenRuff")
			COSTUMES.attach(torso,"GiftSack")
			for side in [-1,1]: COSTUMES.attach(joints["shoulderL" if side<0 else "shoulderR"],"PageSleeve")
		"santa":
			beard(head,ivory)
			var cap:=preload("res://scripts/christmas_hat.gd").garment("Cap")
			cap.scale=Vector3(1.35,1.6,1.35); cap.set_surface_override_material(0,materials.coat); head.add_child(cap)
			var trim:=preload("res://scripts/christmas_hat.gd").garment("Shearling")
			trim.scale=cap.scale; head.add_child(trim)
			COSTUMES.attach(torso,"WinterCoat")
			build_sleigh(gold,ivory)
		"zombie":
			materials.skin.albedo_color=Color("82916b")
			materials.leather.albedo_color=Color("66745a")
			COSTUMES.attach(torso,"TatteredHem").set_surface_override_material(0,COSTUMES.material(coat_color))
			COSTUMES.attach(torso,"ScarecrowPatches")
			COSTUMES.attach(torso,"RagCollar")
		"troll":
			materials.coat.albedo_color=Color("657b55")
			torso.scale=Vector3(1.28,1.0,1.22)
			for child in head.get_children(): head.remove_child(child); child.queue_free()
			COSTUMES.attach(head,"TrollFace")
			COSTUMES.attach(torso,"TrollVest")
			COSTUMES.attach(joints.elbowR,"RootClub")
	# Batch detail per articulated joint to keep multi-enemy waves inexpensive.
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)
	if species=="santa": preload("res://scripts/flyer_visuals.gd").batch_joints(self,"santa")
func beard(head: Node3D,_ivory: Material) -> void:
	preload("res://scripts/festival_art.gd").attach(head,"WinterBeard")
func build_sleigh(gold: Material,_ivory: Material) -> void:
	COSTUMES.attach(self,"Sleigh")
	for row in 2:
		for side in [-1,1]:
			var deer=preload("res://scripts/reindeer_model.gd").new(); add_child(deer)
			deer.position=Vector3(side*.60,.25,-2.15-row*1.75); deer.rotation.y=PI
			deer_models.append(deer); deer_legs.append_array(deer.legs)

var pose_elapsed:=0.
func _process(delta: float) -> void:
	if species=="troll" and not attacking and is_inside_tree():
		var camera:=get_viewport().get_camera_3d()
		if camera:
			pose_elapsed+=delta
			var d2:=global_position.distance_squared_to(camera.global_position)
			if (d2>1600. and pose_elapsed<.09) or (d2>400. and pose_elapsed<.032):return
			delta=pose_elapsed
			pose_elapsed=0.
	super._process(delta)
	var pulse:=sin(_walk*TAU)
	match species:
		"zombie":
			# Forward reach, uneven shoulder recovery and a dragging left leg.
			joints.shoulderL.rotation.x=1.08+sin(phase*.41)*.16+.4*_intent
			joints.shoulderR.rotation.x=.9+cos(phase*.41)*.21+.54*_intent
			joints.hipL.rotation.x*=.61
			joints.kneeL.rotation.x*=.56
			joints.head.rotation.z=.21+sin(phase*.58)*.11
			torso.rotation.x=-.21-_intent*.136
			torso.rotation.z=pulse*.081-.07
		"troll":
			var follow:=smoothstep(.39,.84,_attack_age)
			torso.rotation.z=pulse*.076+.115*_intent
			torso.rotation.x=-.137+.21*_intent-.36*follow*_intent
			torso.rotation.y+=.24*_intent*(1.-2.*follow)
			joints.shoulderR.rotation.x=lerpf(joints.shoulderR.rotation.x,2.55-1.84*follow,_intent)
			joints.elbowR.rotation.x=.195+.33*_intent
			joints.head.rotation.x=-.64*torso.rotation.x
		"santa":
			joints.shoulderL.rotation.x=.77+.14*sin(phase*.5)
			joints.shoulderR.rotation.x=.92+1.21*_intent
			joints.elbowL.rotation.x=.548
			torso.rotation.z=.047*sin(phase*.344)
			for i in deer_models.size():
				var cycle:=phase*.86+i*1.34
				deer_models[i].update_motion(cycle)
				deer_models[i].position.y=.25+.038*sin(cycle)
		"sinterklaas":
			joints.shoulderR.rotation.x=.26+.16*pulse+.63*_intent
			joints.elbowR.rotation.x=.38+.051*pulse
			torso.rotation.y*=.71
		"piet":
			torso.rotation.x-=.13*_activity
			joints.shoulderR.rotation.x+=.23*pulse
			torso.position.y+=absf(pulse)*.016*_activity
