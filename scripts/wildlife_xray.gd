extends "res://scripts/wolf_xray.gd"
var species := ""
var camera: Camera3D
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	stretch = true
	var viewport := SubViewport.new()
	viewport.size = Vector2i(240,210) if front_view else Vector2i(410,210)
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)
	scene = Node3D.new(); viewport.add_child(scene)
	camera = Camera3D.new(); scene.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	bone = material(Color(.55,.89,1,.9))
func review(reports: Array[Dictionary]) -> void:
	if reports.is_empty(): return
	var shot: Dictionary = reports.back()
	if shot.get("species","")=="snowman":
		review_snowman(shot); return
	if shot.get("species","")=="headless_horseman":
		review_horseman(shot); return
	if shot.get("species","")=="creeper":
		review_creeper(shot); return
	if shot.get("species","") not in ["deer","moose","duck","goose","mink","bear","armoured_polar_bear","rabbit","wererabbit","crow"]: return
	species = shot.species
	for child in scene.get_children():
		if child!=camera: child.free()
	rods.clear()
	var deer := species in ["deer","moose","bear","armoured_polar_bear"]
	var bird := species in ["duck","goose","crow"]
	var height := 1.7 if species=="moose" else .95 if deer else (.28 if bird else .15)
	var length := 1.1 if species=="moose" else 1.0 if species in ["bear","armoured_polar_bear"] else .65 if deer else (.27 if bird else .24)
	var width := .45 if species=="moose" else .36 if species in ["bear","armoured_polar_bear"] else .19 if deer else (.14 if bird else .06)
	if species=="crow": height=.40; length=.36; width=.18
	if species in ["rabbit","wererabbit"]:
		var k:=2.2 if species=="wererabbit" else 1.0
		height=.55*k; length=.51*k; width=.26*k
	var organs: Array = preload("res://scripts/wildlife_anatomy.gd").organs(species)
	var head: Vector3 = organs[1].center
	ellipsoid(Vector3(0,.30,0) if species=="crow" else Vector3(0,height-.10,0),Vector3(.18,.20,.36) if species=="crow" else Vector3(width*1.2,height*.27,length),material(Color(.08,.3,.9,.18)))
	for i in 18:
		var z := lerpf(-length,length*.6,i/17.0)
		ellipsoid(Vector3(0,height,z),Vector3(width*.18,width*.12,length*.05),bone)
	for i in 9:
		var z := lerpf(-length*.5,length*.5,i/8.0)
		for side in [-1,1]:
			var prior := Vector3(0,height,z)
			for k in range(1,9):
				var a := k*PI/8
				var p := Vector3(side*sin(a)*width,height-width+cos(a)*width,z)
				rod(prior,p,.009 if deer else .004); prior=p
	rod(Vector3(0,height,length*.55),head,.035 if deer else .015)
	ellipsoid(head,organs[1].radii*1.45,bone)
	ellipsoid(head+Vector3(0,-.035,.10 if deer else .06),Vector3(.055,.04,.11) if deer else Vector3(.035,.018,.065),bone)
	for side in [-1,1]:
		for z in [-length*.65,length*.55]:
			if species=="crow" and z>0:
				var elbow:=Vector3(side*.48,.36,-.10)
				var tip:=Vector3(side*.92,.30,-.30)
				rod(Vector3(side*.14,.36,.08),elbow,.012); rod(elbow,tip,.008)
				for feather in 6: rod(elbow.lerp(tip,feather/6.0),Vector3(side*(.45+feather*.085),.28,-.48),.004)
			elif bird and z>0:
				rod(Vector3(side*width,height,z),Vector3(side*width*2,height-.06,-length*.3),.009)
				for feather in 5: rod(Vector3(side*width*2,height-.06,-length*.3),Vector3(side*(width*2+feather*.025),height-.1,-length*.9),.003)
			else:
				var hip := Vector3(side*width*.65,height-.05,z)
				var knee := Vector3(hip.x,height*.45,z+.06)
				var foot := Vector3(hip.x,.035,z)
				rod(hip,knee,.022 if deer else .009); rod(knee,foot,.013 if deer else .006)
				ellipsoid(foot,Vector3(.028,.025,.045) if deer else Vector3(.012,.012,.028),bone)
	if species=="moose":
		for side in [-1,1]:
			var palm:=head+Vector3(side*.7,.5,-.15)
			rod(head,palm,.045)
			ellipsoid(palm,Vector3(.45,.045,.28),bone)
			for i in 6: rod(palm+Vector3(side*(i-2)*.13,0,-.2),palm+Vector3(side*(i-2)*.13,.2,-.3),.016)
	if species=="deer":
		for side in [-1,1]:
			var tip := head+Vector3(side*.25,.42,-.12)
			rod(head,tip,.017)
			for tine in 3:
				var start := head.lerp(tip,.35+tine*.2)
				rod(start,start+Vector3(side*.1,.14,.05),.010)
	for pose in rods:
		var part := MeshInstance3D.new(); var mesh := CylinderMesh.new()
		mesh.top_radius=1; mesh.bottom_radius=1; mesh.height=1; mesh.radial_segments=8
		part.mesh=mesh; part.transform=pose; part.material_override=bone; scene.add_child(part)
	for organ in organs: ellipsoid(organ.center,organ.radii,material(Color(1,.1,.15,.8) if shot.organs.has(organ.id) else Color(.1,.4,.8,.25)))
	var beam := MeshInstance3D.new(); var shaft := CylinderMesh.new()
	shaft.top_radius=.016; shaft.bottom_radius=.016; shaft.height=shot.entry.distance_to(shot.end)
	beam.mesh=shaft; beam.position=(shot.entry+shot.end)*.5
	if shot.entry.distance_squared_to(shot.end) > .000001: beam.quaternion=Quaternion(Vector3.UP,(shot.end-shot.entry).normalized())
	else: beam.visible=false
	beam.material_override=material(Color("ffc977")); scene.add_child(beam)
	if not shot.get("unhit",false): ellipsoid(shot.entry,Vector3.ONE*.04,material(Color("ff172e")))
	var middle := .34 if species=="crow" else 1.4 if species=="moose" else .94 if deer else (.40 if species=="goose" else (.26 if species=="duck" else .15))
	camera.size=(2.1 if front_view else 1.1) if species=="crow" else 3.8 if species=="moose" else 3.0 if species in ["bear","armoured_polar_bear"] else 2.15 if deer else (1.0 if species=="goose" else .72)
	camera.position=Vector3(0,middle,3) if front_view else Vector3(3,middle+.10,.2); camera.look_at(Vector3(0,middle,0))
	get_child(0).render_target_update_mode=SubViewport.UPDATE_ONCE

func review_snowman(shot: Dictionary) -> void:
	species="snowman"
	for child in scene.get_children():
		if child!=camera: child.free()
	rods.clear()
	var snow:=material(Color(.38,.82,1,.28))
	for section: Vector2 in preload("res://scripts/snowman.gd").SECTIONS:
		ellipsoid(Vector3.UP*section.x,Vector3.ONE*section.y,snow)
	for side in [-1,1]:
		ellipsoid(Vector3(side*.092,1.61,.26),Vector3.ONE*.034,bone)
	ellipsoid(Vector3(0,1.54,.33),Vector3(.045,.045,.125),material(Color("f18c32")))
	for y in [.87,1.02,1.17]:
		ellipsoid(Vector3(0,y,.34),Vector3.ONE*.034,bone)
	_review_trace(shot)

func review_creeper(shot: Dictionary) -> void:
	# Four-legged block anatomy matches the enemy, not the humanoid overlay.
	species="creeper"
	for child in scene.get_children():
		if child!=camera: child.free()
	rods.clear()
	var skin:=material(Color(.10,.42,.65,.16))
	creeper_box(Vector3(0,1.54,0),Vector3.ONE*.62,skin)
	creeper_box(Vector3(0,.84,0),Vector3(.42,.86,.38),skin)
	creeper_box(Vector3(0,1.54,0),Vector3.ONE*.38,material(Color(.55,.89,1,.25)))
	creeper_box(Vector3(0,.88,0),Vector3(.06,.85,.06),bone)
	for side in [-1,1]:
		for front in [-1,1]:
			creeper_box(Vector3(side*.16,.21,front*.18),Vector3(.20,.42,.24),skin)
			creeper_box(Vector3(side*.16,.23,front*.18),Vector3(.055,.36,.055),bone)
	for organ in preload("res://scripts/wildlife_anatomy.gd").organs("creeper"):
		ellipsoid(organ.center,organ.radii,material(Color(1,.1,.15,.8) if shot.organs.has(organ.id) else Color(.1,.4,.8,.25)))
	_review_trace(shot)

func _review_trace(shot: Dictionary) -> void:
	var beam:=MeshInstance3D.new(); var shaft:=CylinderMesh.new()
	shaft.top_radius=.016; shaft.bottom_radius=.016; shaft.height=shot.entry.distance_to(shot.end)
	beam.mesh=shaft; beam.position=(shot.entry+shot.end)*.5
	if shot.entry.distance_squared_to(shot.end)>.000001: beam.quaternion=Quaternion(Vector3.UP,(shot.end-shot.entry).normalized())
	else: beam.visible=false
	beam.material_override=material(Color("ffc977")); scene.add_child(beam)
	if not shot.get("unhit",false): ellipsoid(shot.entry,Vector3.ONE*.04,material(Color("ff172e")))
	camera.size=2.15
	camera.position=Vector3(0,.94,3) if front_view else Vector3(3,.94,.2)
	camera.look_at(Vector3(0,.94,0))
	get_child(0).render_target_update_mode=SubViewport.UPDATE_ONCE

func creeper_box(center: Vector3,size: Vector3,mat: Material) -> void:
	var node:=MeshInstance3D.new(); var box:=BoxMesh.new(); box.size=size
	node.mesh=box; node.position=center; node.material_override=mat; scene.add_child(node)

func review_horseman(shot: Dictionary) -> void:
	# The cursed mount has no human vital targets. Show the mounted silhouette
	# and actual penetration instead of inventing a skull above the empty collar.
	species="headless_horseman"
	for child in scene.get_children():
		if child!=camera: child.free()
	rods.clear()
	var skin:=material(Color(.12,.48,.72,.22))
	ellipsoid(Vector3(0,1.05,0),Vector3(.43,.48,.98),skin)
	ellipsoid(Vector3(0,1.56,.80),Vector3(.25,.52,.25),skin)
	ellipsoid(Vector3(0,1.90,1.2),Vector3(.23,.28,.40),skin)
	creeper_box(Vector3(0,2.12,0),Vector3(.48,.73,.35),skin)
	for side in [-1,1]:
		for z in [-.62,.65]: creeper_box(Vector3(side*.29,.54,z),Vector3(.12,.88,.13),bone)
		creeper_box(Vector3(side*.30,1.95,0),Vector3(.12,.62,.12),bone)
	var beam:=MeshInstance3D.new(); var shaft:=CylinderMesh.new()
	shaft.top_radius=.02; shaft.bottom_radius=.02; shaft.height=shot.entry.distance_to(shot.end)
	beam.mesh=shaft; beam.position=(shot.entry+shot.end)*.5
	if shot.entry.distance_squared_to(shot.end)>.000001: beam.quaternion=Quaternion(Vector3.UP,(shot.end-shot.entry).normalized())
	else: beam.visible=false
	beam.material_override=material(Color("ffc977")); scene.add_child(beam)
	if not shot.get("unhit",false): ellipsoid(shot.entry,Vector3.ONE*.055,material(Color("ff172e")))
	camera.size=3.5; camera.position=Vector3(0,1.4,4) if front_view else Vector3(4,1.5,.2)
	camera.look_at(Vector3(0,1.4,0)); get_child(0).render_target_update_mode=SubViewport.UPDATE_ONCE
