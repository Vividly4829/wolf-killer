extends "res://scripts/field_character.gd"
## Original articulated festive characters and island monsters.
var species := "sinterklaas"
var deer_legs: Array[Node3D] = []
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
			# Tall red mitre, gold cross, long white beard and a curled crozier.
			var mitre:=MeshInstance3D.new(); var shape:=PrismMesh.new(); shape.size=Vector3(.32,.52,.24)
			mitre.mesh=shape; mitre.position=Vector3(0,.34,.015); mitre.material_override=materials.coat; head.add_child(mitre)
			panel(head,Vector3(0,.33,-.114),Vector3(.035,.30,.015),gold)
			panel(head,Vector3(0,.37,-.122),Vector3(.19,.035,.015),gold)
			beard(head,ivory)
			segment(torso,Vector3(0,.2,0),Vector3(0,-.70,0),.24,.38,materials.coat)
			for side in [-1,1]: panel(torso,Vector3(side*.17,.17,-.23),Vector3(.065,.88,.025),gold)
			var hand: Node3D=joints.elbowR
			segment(hand,Vector3(.03,-.9,-.09),Vector3(.03,.78,-.09),.025,.025,gold)
			for i in 18:
				var a:=float(i)*PI*1.65/18; var b:=float(i+1)*PI*1.65/18
				segment(hand,Vector3(.03+sin(a)*.15,.91+cos(a)*.15,-.09),Vector3(.03+sin(b)*.15,.91+cos(b)*.15,-.09),.022,.022,gold)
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
			oval(torso,Vector3(0,.32,0),Vector3(.34,.34,.26),materials.coat)
			panel(torso,Vector3(0,.30,-.267),Vector3(.08,.52,.025),ivory)
			panel(torso,Vector3(0,.12,-.27),Vector3(.58,.09,.03),materials.dark)
			panel(torso,Vector3(0,.12,-.29),Vector3(.12,.11,.025),gold)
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
func beard(head: Node3D,ivory: Material) -> void:
	for i in 7:
		var x: float=(i-3)*.036
		oval(head,Vector3(x,-.17+absf(x)*.35,-.125),Vector3(.046,.17-absf(x)*.3,.065),ivory)
func build_sleigh(gold: Material,ivory: Material) -> void:
	var red: Material=materials.coat
	# Model faces -Z locally; the actor rotates this rig by PI.
	panel(self,Vector3(0,.35,.22),Vector3(1.12,.20,1.65),red)
	panel(self,Vector3(0,.65,.91),Vector3(1.12,.60,.16),red)
	for side in [-1,1]:
		panel(self,Vector3(side*.53,.61,.22),Vector3(.12,.42,1.70),red)
		segment(self,Vector3(side*.48,.12,1.12),Vector3(side*.48,.12,-.78),.045,.045,gold)
		segment(self,Vector3(side*.48,.12,-.78),Vector3(side*.48,.30,-1.03),.045,.045,gold)
		segment(self,Vector3(side*.40,.52,-.5),Vector3(side*.55,.60,-3.4),.014,.014,gold)
	oval(self,Vector3(0,.75,.63),Vector3(.40,.36,.28),mat("santa_sack",Color("795032")))
	for row in 2:
		for side in [-1,1]:
			var deer:=Node3D.new(); add_child(deer); deer.position=Vector3(side*.60,.25,-2.15-row*1.75)
			var fur:=mat("reindeer_fur",Color("715039"))
			oval(deer,Vector3(0,.55,0),Vector3(.24,.29,.50),fur)
			segment(deer,Vector3(0,.62,-.28),Vector3(0,.96,-.50),.15,.11,fur)
			oval(deer,Vector3(0,1.02,-.56),Vector3(.14,.16,.25),fur)
			oval(deer,Vector3(0,.98,-.78),Vector3(.07,.06,.04),materials.dark)
			for leg_side in [-1,1]:
				for z in [-.3,.3]:
					var leg:=Node3D.new(); deer.add_child(leg); leg.position=Vector3(leg_side*.16,.43,z); deer_legs.append(leg)
					segment(leg,Vector3.ZERO,Vector3(0,-.42,0),.055,.035,fur)
					oval(leg,Vector3(0,-.43,-.02),Vector3(.05,.045,.07),materials.dark)
				segment(deer,Vector3(leg_side*.10,1.10,-.55),Vector3(leg_side*.27,1.59,-.40),.027,.013,ivory)
				for tine in 3:
					var start:=Vector3(leg_side*(.14+tine*.045),1.23+tine*.12,-.51+tine*.04)
					segment(deer,start,start+Vector3(leg_side*.13,.14,-.09),.015,.005,ivory)
			panel(deer,Vector3(0,.71,-.20),Vector3(.50,.05,.05),gold)
func _process(delta: float) -> void:
	super._process(delta)
	if species=="zombie":
		joints.shoulderL.rotation.x=-1.25+sin(phase*.4)*.12
		joints.shoulderR.rotation.x=-1.15+cos(phase*.4)*.12
		torso.rotation.z=sin(phase*.5)*.06
	if species=="santa":
		for i in deer_legs.size(): deer_legs[i].rotation.x=sin(phase*1.6+i*PI*.5)*.6
