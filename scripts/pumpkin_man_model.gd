extends "res://scripts/field_character.gd"
## Articulated straw scarecrow with a carved, ember-lit pumpkin head.
var lantern: StandardMaterial3D
var glow: OmniLight3D
func _ready() -> void:
	costume="scarecrow"; coat_color=Color("514834")
	super._ready()
	var head: Node3D=joints.head
	for child in head.get_children(): head.remove_child(child); child.queue_free()
	var rind:=mat("pumpkin",Color("d96612"))
	var ridges:=mat("ridges",Color("b94b0b"))
	var stem:=mat("stem",Color("42602a"))
	var straw:=mat("straw",Color("c7a651"))
	var bark:=mat("bark",Color("58412b"))
	var rope:=mat("rope",Color("a28d5d"))
	var patches:=mat("patches",Color("7a4432"))
	oval(head,Vector3(0,0,.005),Vector3(.302,.271,.267),rind)
	for i in 10:
		var angle:=TAU*i/10.0
		oval(head,Vector3(sin(angle)*.18,0,cos(angle)*.16),Vector3(.135,.258,.128),ridges if i%3==0 else rind)
	segment(head,Vector3(.035,.38,.015),Vector3(0,.23,0),.035,.056,stem)
	segment(head,Vector3(.08,.39,.01),Vector3(.035,.36,.015),.018,.035,stem)
	leaf(head,Vector3(-.055,.265,-.015),Vector3(-.17,.29,.02),stem)
	lantern=mat("lantern",Color("ffd96a")); lantern.emission_enabled=true
	lantern.emission=Color("ff9d24"); lantern.emission_energy_multiplier=2.2
	var carved:=mat("carved",Color("331208")); carved.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in [-1,1]:
		var eye:=PackedVector2Array([Vector2(side*.055,.045),Vector2(side*.205,.035),Vector2(side*.135,.157)])
		face(head,eye,carved,.022)
		var inner:=PackedVector2Array()
		var center:=Vector2(side*.132,.079)
		for p in eye: inner.append(center+(p-center)*.73)
		face(head,inner,lantern,.031)
	face(head,PackedVector2Array([Vector2(-.031,-.018),Vector2(.031,-.018),Vector2(0,.027)]),carved,.028)
	face(head,PackedVector2Array([Vector2(-.020,-.015),Vector2(.020,-.015),Vector2(0,.015)]),lantern,.036)
	var mouth:=PackedVector2Array([Vector2(-.218,-.044),Vector2(-.14,-.066),Vector2(-.105,-.038),Vector2(-.06,-.078),Vector2(0,-.045),Vector2(.045,-.080),Vector2(.105,-.045),Vector2(.15,-.065),Vector2(.218,-.04),Vector2(.16,-.145),Vector2(.085,-.184),Vector2(.05,-.142),Vector2(-.01,-.184),Vector2(-.065,-.145),Vector2(-.12,-.17),Vector2(-.177,-.117)])
	face(head,mouth,carved,.024)
	var inner_mouth:=PackedVector2Array()
	for p in mouth: inner_mouth.append(Vector2(0,-.11)+(p-Vector2(0,-.11))*.84)
	face(head,inner_mouth,lantern,.034)
	glow=OmniLight3D.new(); glow.position=Vector3(0,-.03,-.35)
	glow.light_color=Color("ff9b32"); glow.light_energy=.45; glow.omni_range=1.5; glow.shadow_enabled=false; head.add_child(glow)
	# Worn patches, rope ties, a ragged hem, and straw projecting from cuffs.
	panel(torso,Vector3(-.13,.37,-.185),Vector3(.13,.16,.025),patches)
	panel(torso,Vector3(.14,.20,-.18),Vector3(.11,.12,.028),mat("patch_green",Color("68754d")))
	for side in [-1,1]:
		segment(torso,Vector3(side*.22,.08,-.115),Vector3(0,.08,-.205),.018,.018,rope)
		segment(torso,Vector3(side*.22,.08,.115),Vector3(side*.22,.08,-.115),.018,.018,rope)
		var suffix:="L" if side<0 else "R"
		var elbow: Node3D=joints["elbow"+suffix]
		for finger in 4:
			var p:=Vector3((finger-1.5)*.032,-.34,-.03)
			segment(elbow,p,p+Vector3((finger-1.5)*.022,-.13,-.055),.013,.005,bark)
		for i in 6:
			var spread:=(i-2.5)*.022
			segment(elbow,Vector3(spread,-.26,-.045),Vector3(spread*1.9,-.38-absf(spread)*.3,-.08),.006,.002,straw)
			segment(joints["knee"+suffix],Vector3(spread,-.28,-.06),Vector3(spread*1.7,-.39,-.08),.006,.002,straw)
		for i in 4:
			segment(torso,Vector3(side*.16,.66,-.02+i*.026),Vector3(side*(.24+i*.025),.72+i*.012,-.06+i*.04),.009,.002,straw)
		joints["shoulder"+suffix].rotation.z=side*.16
	for i in 7:
		var x:=(i-3)*.07
		leaf(torso,Vector3(x,.05,-.16),Vector3(x+.015,-.17-absf(x)*.25,-.11),materials.shadow)
	segment(torso,Vector3(0,.08,-.215),Vector3(.07,-.10,-.23),.014,.009,rope)
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)
func leaf(parent: Node3D,a: Vector3,b: Vector3,material: Material) -> void:
	var surface:=SurfaceTool.new(); surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in [a+Vector3(.045,0,0),a-Vector3(.045,0,0),b]: surface.add_vertex(p)
	surface.generate_normals()
	var mesh:=MeshInstance3D.new(); mesh.mesh=surface.commit(); mesh.material_override=material; parent.add_child(mesh)
func face(parent: Node3D,polygon: PackedVector2Array,material: Material,depth: float) -> void:
	var indices:=Geometry2D.triangulate_polygon(polygon)
	var surface:=SurfaceTool.new(); surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in indices:
		var p:=polygon[index]
		# A gently curved face stays in front of the pumpkin rind.
		var z:=-sqrt(maxf(.05,1-p.x*p.x/(.34*.34)-p.y*p.y/(.32*.32)))*.282-depth
		surface.set_normal(Vector3.FORWARD); surface.add_vertex(Vector3(p.x,p.y,z))
	var mesh:=MeshInstance3D.new(); mesh.mesh=surface.commit(); mesh.material_override=material; parent.add_child(mesh)
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
func _process(delta: float) -> void:
	super._process(delta)
	if not is_instance_valid(torso): return
	if attacking:
		torso.rotation.x=.22 if motion>0 else -.10
		for side in [-1,1]:
			var suffix:="L" if side<0 else "R"
			joints["shoulder"+suffix].rotation.x=1.32 if motion>0 else 2.05
			joints["shoulder"+suffix].rotation.z=side*.48
			joints["elbow"+suffix].rotation.x=.20
	else:
		for side in [-1,1]: joints["shoulderL" if side<0 else "shoulderR"].rotation.z=side*.18
	lantern.emission_energy_multiplier=4.5+sin(phase*5)*.8 if attacking else 2.2
	glow.light_energy=.85 if attacking else .45
