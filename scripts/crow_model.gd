extends Node3D
## Original crow silhouette: tapered flight feathers, tail fan and red eyes.
var wings: Array[Node3D] = []
var flight_state := "orbit"
var flight_phase := 0.0
var torso: Node3D
var materials: Dictionary = {}
func material(key: String,color: Color,glow: bool=false) -> StandardMaterial3D:
	if materials.has(key): return materials[key]
	var mat:=StandardMaterial3D.new(); mat.albedo_color=color; mat.roughness=.62
	if glow: mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; mat.emission_enabled=true; mat.emission=color; mat.emission_energy_multiplier=2.5
	materials[key]=mat; return mat
func oval(parent: Node3D,p: Vector3,r: Vector3,mat: Material) -> MeshInstance3D:
	var mesh:=SphereMesh.new(); mesh.radius=1; mesh.height=2; mesh.radial_segments=14; mesh.rings=7
	var node:=MeshInstance3D.new(); node.mesh=mesh; node.position=p; node.scale=r; node.material_override=mat; parent.add_child(node); return node
func segment(parent: Node3D,a: Vector3,b: Vector3,r1: float,r2: float,mat: Material) -> void:
	var mesh:=CylinderMesh.new(); mesh.top_radius=r1; mesh.bottom_radius=r2; mesh.height=a.distance_to(b); mesh.radial_segments=8
	var node:=MeshInstance3D.new(); node.mesh=mesh; node.position=(a+b)*.5; node.quaternion=Quaternion(Vector3.UP,(a-b).normalized()); node.material_override=mat; parent.add_child(node)
func _ready() -> void:
	var black:=material("plumage",Color("10151d"))
	var sheen:=material("feathers",Color("202c3d"))
	var beak:=material("beak",Color("262a30"))
	var eyes:=material("red_eyes",Color("ff1628"),true)
	torso=Node3D.new(); add_child(torso)
	oval(torso,Vector3(0,.30,0),Vector3(.18,.20,.36),black)
	oval(torso,Vector3(0,.46,.29),Vector3(.135,.14,.15),black)
	segment(torso,Vector3(0,.42,.60),Vector3(0,.45,.36),0,.072,beak)
	for side in [-1,1]:
		oval(torso,Vector3(side*.115,.50,.35),Vector3(.027,.027,.025),eyes)
		segment(torso,Vector3(side*.065,.17,-.08),Vector3(side*.065,.07,.02),.016,.012,beak)
		for claw in [-1,0,1]: segment(torso,Vector3(side*.065,.07,.02),Vector3(side*.065+claw*.035,.055,.10),.010,.002,beak)
		var wing:=Node3D.new(); wing.position=Vector3(side*.13,.36,-.035); torso.add_child(wing); wings.append(wing)
		oval(wing,Vector3(side*.22,0,-.035),Vector3(.29,.055,.20),black)
		for i in 7:
			var start:=Vector3(side*(.24+i*.055),0,-.08+i*.025)
			var finish:=Vector3(side*(.58+i*.036),-.012,-.34+i*.055)
			var feather:=oval(wing,(start+finish)*.5,Vector3(.042,.025,start.distance_to(finish)*.55),sheen if i%2==0 else black)
			feather.quaternion=Quaternion(Vector3.BACK,(finish-start).normalized())
	for i in 7:
		var feather:=oval(torso,Vector3((i-3)*.035,.28,-.46),Vector3(.037,.025,.23),sheen if i%2==0 else black)
		feather.rotation.y=(i-3)*.065
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)
func set_motion(_speed: float,_crouch: bool=false,_aim: bool=false,_attack: bool=false) -> void:
	pass
func set_flight_pose(state: String,phase: float) -> void:
	flight_state=state; flight_phase=phase
	animate()
func _process(delta: float) -> void:
	flight_phase+=delta
	animate()
func animate() -> void:
	if wings.size()!=2: return
	for i in 2:
		var side: float=-1 if i==0 else 1
		wings[i].rotation.z=side*(.18+sin(flight_phase*17)*.62)
		if flight_state=="windup": wings[i].rotation.z=side*(.45+sin(flight_phase*25)*.8)
		elif flight_state=="dive": wings[i].rotation.z=side*.10
		elif flight_state=="grounded": wings[i].rotation.z=side*1.35
		torso.rotation.x=.20 if flight_state=="dive" else -.14 if flight_state=="recover" else 0.0
