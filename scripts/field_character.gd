extends Node3D
## Fitted Blender clothing and keyed stride with additive in-game actions.
const HUNTER = preload("res://assets/models/hunter.glb")
const SURFACE = preload("res://assets/models/field_cloth.gdshader")
static var _stride := {}
static var _looks := {}
static var _portraits := {}
const FACES = [preload("res://assets/models/hunter_Face_winter.png"),preload("res://assets/models/face_cedar.png"),preload("res://assets/models/face_alder.png")]
var _walk := 0.0
var _activity := 0.0
var _intent:=0.0
var _attack_age:=0.0
var _look_offset:=0.0
var beast:=false
var costume:="ranger"
var player_slot:=0 # Zero leaves non-player costumes unchanged.
var coat_color:=Color("52645a")
var joints: Dictionary={}
var materials: Dictionary={}
var motion:=0.0
var crouched:=false
var aiming:=false
var attacking:=false
var climbing:=false
var phase:=0.0
var torso: Node3D
var _portrait: MeshInstance3D
var _blink_wait:=3.0
var _blink_age:=-1.0
func mat(key: String,color: Color) -> StandardMaterial3D:
	if materials.has(key): return materials[key]
	var m:=StandardMaterial3D.new(); m.albedo_color=color; m.roughness=.94
	if key=="eyes": m.emission_enabled=true; m.emission=color; m.emission_energy_multiplier=2.3
	materials[key]=m; return m
func oval(parent: Node3D,p: Vector3,r: Vector3,m: Material) -> MeshInstance3D:
	var n:=MeshInstance3D.new(); var mesh:=SphereMesh.new()
	mesh.radius=1; mesh.height=2; mesh.radial_segments=18; mesh.rings=9
	n.mesh=mesh; n.position=p; n.scale=r; n.material_override=m; parent.add_child(n); return n
func segment(parent: Node3D,a: Vector3,b: Vector3,r1: float,r2: float,m: Material) -> void:
	var n:=MeshInstance3D.new(); var mesh:=CylinderMesh.new()
	mesh.top_radius=r1; mesh.bottom_radius=r2; mesh.height=a.distance_to(b); mesh.radial_segments=8
	n.mesh=mesh; n.position=(a+b)*.5; n.quaternion=Quaternion(Vector3.UP,(a-b).normalized()); n.material_override=m; parent.add_child(n)
func joint(parent: Node3D,id: String,p: Vector3) -> Node3D:
	var n:=Node3D.new(); n.name=id; n.position=p; parent.add_child(n); joints[id]=n; return n
func _ready() -> void:
	var wool:=mat("coat",Color("342e36") if beast else coat_color)
	var shadow:=mat("shadow",Color("211e26") if beast else coat_color.darkened(.25))
	var leather:=mat("leather",Color("352c26")); var skin:=mat("skin",Color("4b454e") if beast else (Color("bc2425") if costume=="devil" else Color("b28d72")))
	var trim:=mat("trim",Color("716564") if beast else Color("afa18a")); var dark:=mat("dark",Color("191c20"))
	var rig := HUNTER.instantiate()
	torso = rig.get_node("HunterRig/torso")
	add_child(rig)
	# Bring the shoulder span into proportion with the head and boot length.
	torso.scale.x=.865
	joints.torso = torso
	for part in torso.find_children("*", "Node3D", true, false):
		if not part is MeshInstance3D:
			joints[str(part.name)] = part
			part.rotation = Vector3.ZERO
	if _stride.is_empty():
		var player := rig.get_node("AnimationPlayer") as AnimationPlayer
		var clip := player.get_animation(player.get_animation_list()[0])
		for track in clip.get_track_count():
			var path := clip.track_get_path(track)
			var samples := PackedFloat32Array()
			for slot in 64:
				var t := lerpf(1.0 / 30.0, clip.length, slot / 64.0)
				samples.append(clip.rotation_track_interpolate(track, t).get_euler().x)
			_stride[str(path.get_name(path.get_name_count()-1))] = samples
	rig.get_node("AnimationPlayer").free()
	var head: Node3D = joints.head
	head.scale.x=1.0/torso.scale.x
	if beast:
		_beast_details(head,wool,shadow,skin,trim,dark)
	# Finish tinting after subclasses have assigned their costume and skin.
	_fit_material()
	_look_offset=float(get_instance_id()%113)*.285
	_blink_wait=2.7+float(get_instance_id()%41)*.05
	if not beast and costume=="ranger": ranger_details(head,leather,dark,trim)
	if player_slot>0:
		var hat=preload("res://scripts/christmas_hat.gd").new(); hat.player_slot=player_slot
		head.add_child(hat)
		hat.position.y=-.013
	# Batch static detail within each joint; retain the articulated transforms.
	preload("res://scripts/weapon_model_builder.gd").new()._merge_group(self)
func _fit_material() -> void:
	var color: Color = materials.coat.albedo_color
	var complexion := Color.WHITE
	if costume=="devil": complexion = Color("f8494a")
	elif costume=="horseman": complexion = Color("08090d")
	elif get("species")=="zombie": complexion = Color("aacf8d")
	elif get("species")=="troll": complexion = Color("99bd78")
	var face_id := maxi(player_slot-1,0)%FACES.size()
	if player_slot==0 and get_parent()!=null and get_parent().get_parent()!=null:
		var seed_value = get_parent().get_parent().get("appearance_seed")
		if seed_value is int: face_id=posmod(seed_value,FACES.size())
	var variant := str(face_id)+complexion.to_html()
	if not _portraits.has(variant):
		var face := StandardMaterial3D.new()
		face.albedo_texture=FACES[face_id]
		face.albedo_color=complexion
		face.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		face.roughness=.68
		_portraits[variant]=face
	var key := color.to_html() + complexion.to_html()
	if not _looks.has(key):
		var surface := ShaderMaterial.new()
		surface.shader = SURFACE
		surface.set_shader_parameter("coat",color)
		surface.set_shader_parameter("complexion",complexion)
		preload("res://scripts/festival_art.gd").finish_material(surface)
		_looks[key] = surface
	for mesh: MeshInstance3D in torso.find_children("*","MeshInstance3D",true,false):
		if mesh.name=="Portrait":
			_portrait=mesh
			mesh.set_surface_override_material(0,_portraits[variant])
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif mesh.mesh is ArrayMesh and mesh.material_override==null:
			mesh.set_surface_override_material(0,_looks[key])
			# Main body meshes give grounded players
			# contact with the terrain without casting separate accessory shadows.
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if player_slot>0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _beast_details(head:Node3D,wool:Material,shadow:Material,skin:Material,trim:Material,dark:Material) -> void:
	head.scale=Vector3(1.35,1.15,1.35)
	oval(torso,Vector3(0,.49,.08),Vector3(.38,.28,.25),wool)
	oval(torso,Vector3(0,.34,-.15),Vector3(.23,.25,.08),shadow)
	oval(head,Vector3.ZERO,Vector3(.145,.175,.145),skin)
	oval(head,Vector3(0,-.032,-.18),Vector3(.085,.065,.14),shadow)
	oval(head,Vector3(0,-.005,-.285),Vector3(.060,.035,.025),dark)
	for side in [-1,1]:
		var arm:Node3D=joints["elbowL" if side<0 else "elbowR"]
		segment(head,Vector3(side*.105,.30,.015),Vector3(side*.10,.10,0),0,.07,wool)
		oval(head,Vector3(side*.056,.03,-.135),Vector3(.021,.014,.015),mat("eyes",Color("f36a35")))
		for tooth in 3: segment(head,Vector3(side*(.025+tooth*.021),-.105,-.23),Vector3(side*(.025+tooth*.021),-.058,-.21),0,.012,trim)
		for tuft in 7: segment(torso,Vector3(side*(.38+tuft*.018),.69-tuft*.085,.10),Vector3(side*.20,.49-tuft*.035,0),0,.085,wool)
		for tuft in 4: segment(head,Vector3(side*(.16+tuft*.016),-.04-tuft*.035,.01),Vector3(side*.10,.04,-.03),0,.045,wool)
		for finger in 4: segment(arm,Vector3((finger-1.5)*.026,-.37,-.045),Vector3((finger-1.5)*.026,-.49,-.11),.010,0,trim)

func _swing(name_key:String) -> float:
	var values:PackedFloat32Array = _stride[name_key]
	var sample := _walk*64.0
	var i := int(sample)
	return lerpf(values[i%64],values[(i+1)%64],sample-i)

var seated := false
var airborne := false
func set_motion(speed: float,crouch: bool=false,aim: bool=false,attack: bool=false) -> void:
	if attack and not attacking:_attack_age=0
	motion=speed; crouched=crouch; aiming=aim; attacking=attack
func _process(delta: float) -> void:
	if not is_instance_valid(torso): return
	_tick_blink(delta)
	_attack_age+=delta
	_intent=lerpf(_intent,1. if attacking else 0.,1.-exp(-delta*(18. if attacking else 10.)))
	phase+=delta*(absf(motion)*5.0 if climbing else (3+minf(motion,10)*2.2))
	_activity=lerpf(_activity,clampf(motion/2.0,0,1),1-exp(-delta*12))
	var activity:=0.0 if airborne or seated else _activity
	_walk=fposmod(_walk+delta*minf(motion/1.79,2.35),1.0)
	var step_phase := TAU * _walk
	var run := clampf((motion-3.0)/3.0,0,1)
	torso.rotation.y=sin(step_phase)*activity*(.085 if not aiming else .024)
	torso.rotation.z=cos(step_phase)*activity*.045+.013*sin(phase*.47+_look_offset)*(1.-activity)
	torso.position.x=cos(step_phase)*activity*.036
	torso.position.y=lerpf(torso.position.y,(.625 if crouched else .65 if seated else .84)+(absf(sin(step_phase))*.041-.018)*activity+sin(phase*.68)*.0035,1-exp(-delta*12))
	torso.rotation.x=-(.16+.13*activity if beast else .08*activity)-(.28 if crouched else 0)
	joints.head.rotation.y=(sin(phase*.54+_look_offset)*.081+.066*sin(phase*.21+_look_offset))*(1-activity)-torso.rotation.y*.76
	joints.head.rotation.z=-torso.rotation.z*.68
	joints.head.rotation.x=-torso.rotation.x*.65+sin(phase*.6)*.012
	if not beast and costume=="ranger":
		for side in [-1,1]: joints["coat_tail_%d"%side].rotation.x=sin(phase+side)*activity*.16
	for side in [-1,1]:
		var suffix:="L" if side<0 else "R"
		var swing:=sin(phase+(0 if side<0 else PI))*activity
		joints["hip"+suffix].rotation.x=1.05 if seated else swing*.19+1.40 if crouched else _swing("hip"+suffix)*activity*(1+.28*run)
		joints["hip"+suffix].rotation.z=side*.45 if seated else 0.0
		joints["knee"+suffix].rotation.x=-1.1 if seated else -1.69 if crouched else _swing("knee"+suffix)*activity*(1+.22*run)-(.18 if beast else .07)*(1-activity)
		joints["shoulder"+suffix].rotation.x=(_swing("shoulder"+suffix)*activity*(1+.3*run)) if not aiming else (.95 if side<0 else .70)
		joints["elbow"+suffix].rotation.x=lerpf(.18,_swing("elbow"+suffix)+run*.55,activity) if not aiming else (.45 if side<0 else .70)
		if airborne and not seated:
			joints["hip"+suffix].rotation.x=.4 if side<0 else -.2
			joints["knee"+suffix].rotation.x=-.8 if side<0 else -.45
		if _intent>.001:
			var reach_pose:=1.27+sin(_attack_age*6.3+side)*.45
			var arm: Node3D=joints["shoulder"+suffix]
			arm.rotation.x=lerpf(arm.rotation.x,reach_pose,_intent)
			joints["elbow"+suffix].rotation.x=lerpf(joints["elbow"+suffix].rotation.x,.45,_intent)
		if climbing:
			# Opposite hand and foot reach for alternating ladder rungs.
			var reach:=sin(phase+(0 if side<0 else PI))
			joints["shoulder"+suffix].rotation.x=2.5+reach*.45
			joints["elbow"+suffix].rotation.x=.55-reach*.2
			joints["hip"+suffix].rotation.x=.55-reach*.35
			joints["knee"+suffix].rotation.x=-.8+reach*.35
	if climbing: torso.rotation.x=.12
	elif costume=="angel":
		joints.hipL.rotation.x=.37+.11*sin(phase*.66)
		joints.hipR.rotation.x=-.19+.13*sin(phase*.66+.58)
		joints.kneeL.rotation.x=-.61
		joints.kneeR.rotation.x=-.35
		joints.shoulderR.rotation.x=.87+1.51*_intent
		joints.shoulderL.rotation.z=-.42-.18*cos(phase*.76)
		torso.rotation.x=.19*_intent
	elif costume=="devil":
		torso.rotation.y+=.19
		joints.head.rotation.y-=.17
		joints.shoulderL.rotation.x=1.16+.032*sin(phase)
		joints.elbowL.rotation.x=.41
		joints.shoulderR.rotation.x=.15+.08*sin(phase)
		joints.elbowR.rotation.x=.49
	elif aiming and not seated and not beast and costume=="ranger":
		joints.shoulderL.rotation.z=.17
		joints.shoulderR.rotation.z=-.55
		joints.elbowR.rotation.z=-.37
		joints.head.rotation.z-=.097
	else:
		joints.shoulderL.rotation.z=0.
		joints.shoulderR.rotation.z=0.
		joints.elbowR.rotation.z=0.

func _tick_blink(delta: float) -> void:
	if not is_instance_valid(_portrait) or not _portrait.mesh is ArrayMesh or _portrait.mesh.get_blend_shape_count()==0: return
	if _blink_age<0:
		_blink_wait-=delta
		if _blink_wait>0: return
		_blink_age=0.0
	_blink_age+=delta
	_portrait.set_blend_shape_value(0,sin(clampf(_blink_age/.18,0,1)*PI))
	if _blink_age>=.18:
		_blink_age=-1.0; _blink_wait=3.1+float(get_instance_id()%31)*.07

func panel(parent: Node3D,p: Vector3,dimensions: Vector3,material: Material) -> void:
	var mesh:=MeshInstance3D.new(); var box:=BoxMesh.new(); box.size=dimensions
	mesh.mesh=box; mesh.position=p; mesh.material_override=material; parent.add_child(mesh)
func ranger_details(head: Node3D,leather: Material,dark: Material,trim: Material) -> void:
	var duster:=mat("duster",coat_color.lerp(Color("725740"),.65))
	var pack:=preload("res://scripts/christmas_hat.gd").garment("Daypack")
	pack.set_surface_override_material(0,torso.get_node("Jacket").get_surface_override_material(0))
	torso.add_child(pack)
	if player_slot<=0:preload("res://scripts/festival_art.gd").attach(head,"SmokedGoggles")
	if player_slot<=0: preload("res://scripts/festival_art.gd").attach(head,"RangerHat")
	for side in [-1,1]:
		var tail:=joint(torso,"coat_tail_%d"%side,Vector3(side*.17,.03,.055))
		tail.position.z=.08
