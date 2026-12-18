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
			panel(deer,Vector3(0,.71,.20),Vector3(.50,.05,.05),gold)
func _process(delta: float) -> void:
	super._process(delta)
	if species=="zombie":
		joints.shoulderL.rotation.x=-1.25+sin(phase*.4)*.12
		joints.shoulderR.rotation.x=-1.15+cos(phase*.4)*.12
		torso.rotation.z=sin(phase*.5)*.06
	if species=="santa":
		for i in deer_models.size(): deer_models[i].update_motion(phase*1.6+i*PI*.5)
