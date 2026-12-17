extends RefCounted
## White fur, elongated polar-bear muzzle, and articulated steel barding.
func build(actor: Node3D) -> void:
	var white:=Color("eee9d9"); var shaded:=Color("c9cbbb")
	actor.ellipsoid(Vector3(0,.92,-.06),Vector3(.51,.55,1.01),white)
	actor.ellipsoid(Vector3(0,1.12,.43),Vector3(.42,.40,.61),white)
	actor.ellipsoid(Vector3(0,1.08,.99),Vector3(.30,.30,.39),white)
	actor.ellipsoid(Vector3(0,.97,1.32),Vector3(.20,.16,.32),white)
	actor.ellipsoid(Vector3(0,1.00,1.60),Vector3(.12,.08,.055),Color("172022"))
	actor.ellipsoid(Vector3(0,.87,1.34),Vector3(.16,.038,.25),shaded)
	actor.ellipsoid(Vector3(0,.96,-1.03),Vector3(.11,.12,.12),white)
	for side in [-1,1]:
		actor.ellipsoid(Vector3(side*.22,1.32,.88),Vector3(.085,.09,.07),white)
		actor.ellipsoid(Vector3(side*.22,1.33,.93),Vector3(.045,.045,.012),Color("6c726c"))
		actor.ellipsoid(Vector3(side*.21,1.15,1.20),Vector3(.026,.025,.018),Color("121b1e"))
		for z in [-.58,.59]:
			var zone: String=("front" if z>0 else "rear")+("_left_leg" if side<0 else "_right_leg")
			var leg=actor.ellipsoid(Vector3(side*.34,.42,z),Vector3(.18,.43,.21),white)
			leg.set_meta("limb",zone); actor.legs.append(leg)
			actor.ellipsoid(Vector3(side*.34,.13,z+.13),Vector3(.21,.13,.29),white).set_meta("limb",zone)
			for claw in 4:
				actor.ellipsoid(Vector3(side*.34+(claw-1.5)*.075,.11,z+.37),Vector3(.021,.025,.075),Color("383f3c")).set_meta("limb",zone)
	var steel:=StandardMaterial3D.new(); steel.albedo_color=Color("667d8b"); steel.metallic=.8; steel.roughness=.34
	var edges:=StandardMaterial3D.new(); edges.albedo_color=Color("a7b3b9"); edges.metallic=.85; edges.roughness=.3
	var straps:=StandardMaterial3D.new(); straps.albedo_color=Color("40392e"); straps.roughness=.9
	for side in [-1,1]:
		for i in 4:
			var z:=-.72+i*.40
			box(actor.model,Vector3(side*.53,1.02,z),Vector3(.13,.68,.37),steel)
			box(actor.model,Vector3(side*.603,1.02,z),Vector3(.015,.60,.30),edges)
			for y in [.79,1.25]:
				var rivet=actor.ellipsoid(Vector3(side*.62,y,z),Vector3(.022,.025,.025),Color("bec5bf"))
				rivet.material_override=edges
		for z in [-.62,.48]:
			box(actor.model,Vector3(side*.545,.59,z),Vector3(.065,.18,.11),straps)
	for i in 4:
		box(actor.model,Vector3(0,1.48,-.72+i*.40),Vector3(.91,.13,.37),steel)
		box(actor.model,Vector3(0,1.555,-.72+i*.40),Vector3(.12,.025,.31),edges)
	box(actor.model,Vector3(0,.76,1.01),Vector3(.72,.43,.15),steel)
	box(actor.model,Vector3(0,.76,1.095),Vector3(.60,.32,.02),edges)
	# Keep the limb nodes independent so injury/severing still matches hitboxes.
	var fixed:=Node3D.new(); actor.model.add_child(fixed)
	for node in actor.model.get_children():
		if node!=fixed and not node.has_meta("limb"): node.reparent(fixed)
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(fixed)

func box(parent: Node3D,position: Vector3,size: Vector3,material: Material) -> void:
	var node:=MeshInstance3D.new(); var shape:=BoxMesh.new(); shape.size=size
	node.mesh=shape; node.position=position; node.material_override=material; parent.add_child(node)
