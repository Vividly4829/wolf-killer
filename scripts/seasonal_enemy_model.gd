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
			# Festive page clothes, feather cap and small chimney-soot smudges.
			oval(head,Vector3(0,.18,.01),Vector3(.19,.09,.17),materials.coat)
			oval(head,Vector3(.16,.37,.03),Vector3(.035,.20,.012),gold).rotation.z=-.35
			for side in [-1,1]:
				oval(head,Vector3(side*.09,-.015,-.125),Vector3(.025,.035,.007),mat("soot",Color("57534f")))
				oval(joints["shoulder"+("L" if side<0 else "R")],Vector3(0,-.10,0),Vector3(.15,.17,.14),gold)
			for i in 10:
				var a:=i*TAU/10
				oval(torso,Vector3(cos(a)*.16,.64,sin(a)*.16),Vector3(.06,.06,.06),ivory)
			oval(torso,Vector3(.13,.20,.23),Vector3(.24,.31,.17),mat("sack",Color("9c7349")))
			panel(torso,Vector3(0,.13,-.21),Vector3(.48,.06,.025),gold)
		"santa":
			beard(head,ivory)
			segment(head,Vector3(.12,.48,.01),Vector3(0,.16,.01),.015,.17,materials.coat)
			oval(head,Vector3(.13,.46,.01),Vector3(.065,.065,.065),ivory)
			oval(head,Vector3(0,.15,0),Vector3(.17,.035,.15),ivory)
			COSTUMES.attach(torso,"WinterCoat")
			build_sleigh(gold,ivory)
		"zombie":
			materials.skin.albedo_color=Color("82916b")
			materials.leather.albedo_color=Color("66745a")
			for side in [-1,1]:
				oval(head,Vector3(side*.06,.035,-.132),Vector3(.026,.016,.01),mat("undead_eyes",Color("c2db64")))
				panel(torso,Vector3(side*.13,.27,-.185),Vector3(.10,.23,.012),materials.skin)
			for i in 5:
				panel(torso,Vector3((i-2)*.085,.02,-.16),Vector3(.06,.20+float(i%2)*.10,.035),materials.coat)
		"troll":
			materials.skin.albedo_color=Color("718366"); materials.leather.albedo_color=Color("516145")
			materials.coat.albedo_color=Color("657b55"); materials.shadow.albedo_color=Color("516242")
			torso.scale=Vector3(1.28,1.0,1.22)
			oval(torso,Vector3(0,.45,.15),Vector3(.39,.32,.25),materials.coat)
			oval(head,Vector3(0,-.02,-.20),Vector3(.075,.10,.12),materials.skin)
			for side in [-1,1]:
				segment(head,Vector3(side*.31,.08,.015),Vector3(side*.11,0,0),0,.08,materials.skin)
				segment(head,Vector3(side*.09,-.03,-.20),Vector3(side*.09,-.14,-.17),0,.025,ivory)
				oval(torso,Vector3(side*.29,.48,.05),Vector3(.17,.17,.14),mat("moss",Color("3b5b35")))
			var hand: Node3D=joints.elbowR
			segment(hand,Vector3(0,-.25,0),Vector3(0,-1.0,0),.045,.11,mat("club",Color("5a3f29")))
			oval(hand,Vector3(0,-1.04,0),Vector3(.15,.26,.15),materials.club)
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
