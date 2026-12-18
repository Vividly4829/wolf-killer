extends "res://scripts/field_character.gd"
## Articulated straw scarecrow with a carved, ember-lit pumpkin head.
var lantern: StandardMaterial3D
var glow: OmniLight3D
func _ready() -> void:
	costume="scarecrow"; coat_color=Color("514834")
	super._ready()
	var head: Node3D=joints.head
	for child in head.get_children(): head.remove_child(child); child.queue_free()
	var stem:=mat("stem",Color("42602a"))
	var straw:=mat("straw",Color("c7a651"))
	var bark:=mat("bark",Color("58412b"))
	var rope:=mat("rope",Color("a28d5d"))
	var patches:=mat("patches",Color("7a4432"))
	preload("res://scripts/festival_art.gd").attach(head,"RibbedLantern")
	lantern=mat("lantern",Color("ffd96a")); lantern.emission_enabled=true
	lantern.emission=Color("ff9d24"); lantern.emission_energy_multiplier=2.2
	# Actual Blender cut-outs expose a recessed ember surface inside the rind.
	lantern.cull_mode=BaseMaterial3D.CULL_DISABLED
	var embers:=preload("res://scripts/festival_art.gd").attach(head,"LanternEmbers")
	embers.material_override=lantern
	glow=OmniLight3D.new(); glow.position=Vector3(0,-.03,-.35)
	glow.light_color=Color("ff9b32"); glow.light_energy=.45; glow.omni_range=1.5; glow.shadow_enabled=false; head.add_child(glow)
	# Sculpted worn canvas, sewn patches, rope, and split straw move with the rig.
	var art=preload("res://scripts/festival_art.gd")
	art.attach(torso,"ScarecrowPatches")
	art.attach(torso,"TatteredHem").set_surface_override_material(0,art.material(coat_color))
	for side in [-1,1]:
		var suffix:="L" if side<0 else "R"
		art.attach(joints["elbow"+suffix],"CuffStraw")
		art.attach(joints["knee"+suffix],"BootStraw")
		joints["shoulder"+suffix].rotation.z=side*.16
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
	torso.rotation.y+=_intent*sin(phase)*.13
	joints.head.rotation.z+=sin(phase*.78)*.084
	lantern.emission_energy_multiplier=4.5+sin(phase*5)*.8 if attacking else 2.2
	glow.light_energy=.85 if attacking else .45
