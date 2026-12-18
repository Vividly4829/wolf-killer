extends Node3D
## Shared Blender meshes; motion uses articulated joints, never per-hair nodes.
static var scenes: Dictionary={}
static var coat: ShaderMaterial
static var bronze: ShaderMaterial
var joints: Dictionary={}
var anchors: Dictionary={}
var rests: Dictionary={}
var kind: String
var actor: Node3D
var skin: Skeleton3D
var drivers: Array[Node3D]=[]
var motion_phase:=0.0
var last_phase:=0.0
var initialized:=false
var swipe_time:=0.
var swipe_weight:=0.
var swipe_progress:=0.
var remote_speed:=0.
var remote_attack:=false

func _ready() -> void:
	set_process(false)

func track_remote_bear(speed: float,attack: bool) -> void:
	remote_speed=speed
	remote_attack=attack
	set_process(true)

func _process(delta: float) -> void:
	if not is_instance_valid(actor) or actor.dead or actor.reaction.down>0 or not actor.game.is_playing():return
	actor.phase+=delta
	update_motion(remote_speed,actor.phase,false,remote_attack)

const CODES := ["LF","LR","RF","RR"]

func build(owner_actor: Node3D,species: String,variant: int=0) -> void:
	actor=owner_actor; kind=species; name="DetailedAnimalRig"
	var asset: String="polar_bear" if species=="armoured_polar_bear" else ("cat_silver" if variant==0 else "cat_black") if species=="guardian_cat" else species
	if not scenes.has(asset): scenes[asset]=load("res://assets/models/"+asset+"_detailed.glb")
	var source: Node3D=scenes[asset].instantiate(); add_child(source)
	if species=="wererabbit": source.scale=Vector3.ONE*2.2
	# The same named transforms still drive injury anchors and the fall solver.
	# One weighted mesh replaces the rigid pieces for the mammals.
	var skeletons:=source.find_children("*","Skeleton3D",true,false)
	if not skeletons.is_empty():
		skin=skeletons[0]
		for index in skin.get_bone_count():
			var pivot:=Node3D.new()
			pivot.name=skin.get_bone_name(index)
			var parent:=skin.get_bone_parent(index)
			if parent<0: source.add_child(pivot)
			else: drivers[parent].add_child(pivot)
			pivot.transform=skin.get_bone_rest(index)
			drivers.append(pivot)
			pivot.visibility_changed.connect(_limb_visibility.bind(index))
	for node in source.find_children("*","Node3D",true,false):
		if node.name=="Creature" or node.name=="Spine" or node.name=="Head" or node.name=="Neck" or node.name=="Blink" or node.name=="Jaw" or node.name=="Tail" or str(node.name).begins_with("Ear_") or str(node.name).begins_with("UpperLeg_") or str(node.name).begins_with("LowerLeg_") or str(node.name).begins_with("Paw_") or str(node.name).begins_with("Wing_"):
			joints["Root" if node.name=="Creature" else str(node.name)]=node
			rests[str(node.name)]=node.transform
	for mesh in source.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if str(mesh.name).ends_with("Fibres") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for surface in mesh.mesh.get_surface_count():
			var material: Material=mesh.get_active_material(surface)
			if material and material.resource_name=="Antique chased bronze":
				if not bronze:
					bronze=ShaderMaterial.new()
					bronze.shader=preload("res://assets/models/chased_bronze.gdshader")
					bronze.set_shader_parameter("grain",preload("res://assets/models/directional_nap.png"))
				mesh.set_surface_override_material(surface,bronze)
			if material and material.resource_name=="Fieldwork":
				mesh.set_surface_override_material(surface,plumage_material() if species in ["duck","goose"] else coat_material())
	if actor==null or species=="guardian_cat": return
	actor.model.set_meta("detailed_rig",self)
	# Preserve the old damage volumes. The first per-zone node is the original
	# ellipsoid-sized anchor; the complete visible joint follows for severing.
	for code in CODES:
		var bird: bool=species in ["duck","goose"]
		if bird and code.ends_with("R"): continue
		var side: float=-1 if code.begins_with("L") else 1
		var front: bool=code.ends_with("F")
		var zone: String=("left_leg" if side<0 else "right_leg") if bird else ("front" if front else "rear")+("_left_leg" if side<0 else "_right_leg")
		var p: Vector3; var dimensions: Vector3
		if bird: p=Vector3(side*.07,.055,.02); dimensions=Vector3(.045,.027,.09)
		elif species in ["rabbit","wererabbit"]:
			var factor:=2.2 if species=="wererabbit" else 1.0
			p=Vector3(side*.24,.12,.31 if front else -.29)*factor; dimensions=Vector3(.14,.115,.15 if front else .22)*factor
		elif species=="moose": p=Vector3(side*.36,.68,.64 if front else -.7); dimensions=Vector3(.12,.66,.13)
		else: p=Vector3(side*.34 if species=="armoured_polar_bear" else side*.32,.42 if species=="armoured_polar_bear" else .40,.59 if front and species=="armoured_polar_bear" else .60 if front else -.58 if species=="armoured_polar_bear" else -.56); dimensions=Vector3(.18,.43,.21)
		_attach_limb(zone,"UpperLeg_"+code,p,dimensions)
		if species in ["bear","armoured_polar_bear"]: actor.legs.append(joints["UpperLeg_"+code])
	if species in ["duck","goose"]:
		for side in [-1,1]:
			_attach_limb("left_wing" if side<0 else "right_wing","Wing_L" if side<0 else "Wing_R",Vector3(side*.17,.29,-.04),Vector3(.045,.10,.25))

func _attach_limb(zone: String,joint_name: String,p: Vector3,dimensions: Vector3) -> void:
	var anchor:=Node3D.new(); anchor.name="LimbAnchor_"+zone
	anchor.position=p; anchor.scale=dimensions; anchor.set_meta("limb",zone)
	actor.model.add_child(anchor); anchors[zone]=anchor
	var joint: Node3D=joints[joint_name]
	joint.reparent(actor.model,true); joint.set_meta("limb",zone)
	rests[joint_name]=joint.transform

func get_ragdoll_joints() -> Dictionary:
	return joints

static func prepare_imported(root: Node3D) -> void:
	for mesh in root.find_children("*","MeshInstance3D",true,false):
		if str(mesh.name).ends_with("FurSilhouette"): mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _limb_visibility(index: int) -> void:
	if is_instance_valid(skin) and is_instance_valid(drivers[index]):
		skin.set_bone_pose_scale(index,Vector3.ONE if drivers[index].visible else Vector3.ONE*.001)

func sync_skin() -> void:
	if not skin:return
	for i in drivers.size():
		var pivot:=drivers[i]
		if not is_instance_valid(pivot):continue
		skin.set_bone_pose_rotation(i,pivot.quaternion)
		if pivot.name==&"Blink":skin.set_bone_pose_scale(i,pivot.scale)
		if pivot.name in [&"Creature",&"Spine",&"Head"]:
			skin.set_bone_pose_position(i,pivot.position)

static func coat_material() -> ShaderMaterial:
	if not coat:
		coat=ShaderMaterial.new()
		coat.shader=preload("res://assets/models/pelage.gdshader")
		coat.set_shader_parameter("nap",preload("res://assets/models/directional_nap.png"))
	return coat

static func plumage_material() -> ShaderMaterial:
	return preload("res://scripts/crow_model.gd").feather_material()

func update_motion(speed: float,phase: float,aquatic: bool=false,attack: bool=false,airborne: bool=false) -> void:
	if actor and (actor.get("dead")==true or (actor.get("reaction")!=null and actor.reaction.down>0)): return
	var dt: float=clampf(phase-last_phase,0,.15) if initialized else 0.0
	last_phase=phase; initialized=true
	var moving:=clampf(speed*.35,0,1)
	var rabbit: bool=kind in ["rabbit","wererabbit"]
	var bird: bool=kind in ["duck","goose"]
	var ursine:=kind in ["bear","armoured_polar_bear"]
	if ursine:
		swipe_time=swipe_time+dt if attack else 0.
		swipe_weight=move_toward(swipe_weight,1. if attack else 0.,dt*7.)
		if attack:swipe_progress=smoothstep(.16,.55 if kind=="armoured_polar_bear" else .41,swipe_time)
	var sweep:=swipe_progress*swipe_weight
	var feline:=kind=="guardian_cat"
	var cadence:=12.7 if rabbit else 4.3 if kind=="moose" else 8.2 if feline else 5.3 if ursine else 7.3
	var rhythm:=cadence+minf(speed,8)*1.25
	if ursine:rhythm=TAU*speed/lerpf(1.51,2.89,smoothstep(1.6,6.,speed))
	motion_phase+=dt*rhythm
	var gallop:=smoothstep(2.7,5.65,speed)
	var step:=sin(motion_phase)
	var weight:=moving*(.022 if ursine else .012)
	var breathing: float=sin(phase*(3.7 if rabbit else 2.15))*(.009 if ursine else .004)
	if joints.has("Spine"):
		joints.Spine.position.y=breathing+absf(sin(motion_phase))*moving*(.025 if rabbit else .010)
		joints.Spine.rotation.x=sin(motion_phase*2)*moving*(.045 if rabbit else .012)
		joints.Spine.rotation.z=step*weight*(1.7 if ursine else 1.0)
		joints.Spine.rotation.y=cos(motion_phase)*weight*1.6
		if bird:
			joints.Spine.rotation.z=step*moving*(.034 if aquatic else .095)
			joints.Spine.position.y=breathing+(.012*sin(phase*3.35) if aquatic else .017*absf(step)*moving)
		if rabbit:
			joints.Spine.rotation.x=sin(motion_phase-.7)*moving*.12
		if ursine:
			joints.Spine.position.y+=.031*moving*sin(2.*motion_phase-.73)+.041*swipe_weight
			joints.Spine.rotation.x+=.039*moving*sin(2.*motion_phase-.21)-.084*swipe_weight+.14*sweep
			joints.Spine.rotation.z+=-.108*swipe_weight+.17*sweep
			joints.Spine.rotation.y+=.15*swipe_weight-.32*sweep
	if joints.has("Head"):
		joints.Head.rotation.x=sin(motion_phase)*moving*.035+sin(phase*.8)*.012
		joints.Head.rotation.y=sin(phase*.65)*.035*(1-moving)
		if attack and not ursine: joints.Head.rotation.x+=.34 if kind=="moose" else -.12
		if rabbit:
			joints.Head.rotation.y+=.095*sin(phase*1.7)*(1.-moving)
			joints.Head.rotation.x+=.033*sin(phase*12.4)
		elif ursine:
			var roar:=swipe_weight*(1.-.42*swipe_progress)
			var pant:=.5+.5*sin(phase*6.7+.57*sin(phase*2.2))
			joints.Jaw.rotation.x=.008+(.043+.093*moving)*pant+roar*.89
			joints.Head.rotation.x+=-.195*roar+.087*sweep+.019*pant
			joints.Head.rotation.y+=.021*sin(phase*22.)*roar
			var blink:=pow(maxf(0.,cos(phase*1.83+.49*sin(.93*phase))),220.)
			joints.Blink.scale.y=1.-.95*blink-.12*roar*(1.-blink)
			joints.Head.rotation.y+=.048*step*moving+.12*sweep
			joints.Head.rotation.z=-.024*step*moving
			joints.Head.rotation.x+=.065*absf(step)*moving
		elif kind=="moose":
			joints.Head.rotation.x+=.17*pow(maxf(0.,sin(phase*.67)),3)*(1.-moving)-.082*gallop
		elif feline:
			joints.Head.rotation.z=-.051*sin(phase*1.8)
		if bird: joints.Head.rotation.x+=.073*sin(phase*2.65+.45)

	if joints.has("Neck"): joints.Neck.rotation.x=sin(motion_phase)*moving*.045
	for code in CODES:
		var joint_name: String="UpperLeg_"+code
		if not joints.has(joint_name): continue
		var front: bool=code.ends_with("F")
		var offset: float=(0.0 if front else PI*.65) if rabbit else (0.0 if code in ["LF","RR"] else PI)
		if not rabbit and not bird:
			var contact: float={"LF":.0,"RF":.5,"LR":.73,"RR":.23}[code] if ursine or feline else {"LF":.0,"RF":.5,"LR":.5,"RR":.0}[code]
			var lead: float={"LF":.0,"RF":.13,"LR":.59,"RR":.46}[code]
			offset=TAU*lerpf(contact,lead,gallop)
		var cycle: float=sin(motion_phase+offset)
		var lift: float=maxf(0,cos(motion_phase+offset))
		var amplitude: float=(.44 if rabbit else .38 if bird else .46)*moving
		joints[joint_name].rotation.x=cycle*amplitude
		if airborne: joints[joint_name].rotation.x=.55 if front else -.45
		if joints.has("LowerLeg_"+code):
			var bend:=amplitude*(.19+.99*lift)
			var sign_knee:=1. if front else -1.
			joints[joint_name].rotation.x-=sign_knee*bend*.48
			joints["LowerLeg_"+code].rotation.x=sign_knee*bend
			if rabbit and not front:
				joints[joint_name].rotation.x+=.45*maxf(0,-step)*moving
				joints["LowerLeg_"+code].rotation.x-=.72*maxf(0,-step)*moving
		if joints.has("Paw_"+code): joints["Paw_"+code].rotation.x=-cycle*amplitude*.3
		if ursine:
			# The foot sweeps backwards under load, then flexes and clears the ground.
			var swing:=maxf(0.,-cos(motion_phase+offset))*moving
			var reach:=cycle*moving*lerpf(.49,.78,gallop)*(1.-.61*swipe_weight)
			var compression:=moving*(.055+.135*maxf(0.,cos(motion_phase+offset)))
			var flex:=(compression+swing*.81)*(1.-.61*swipe_weight)*(1. if front else -1.)
			if code=="LF":
				# Brace the opposite shoulder even when the swing starts mid-stride.
				reach=lerpf(reach,-.11,swipe_weight)
				flex=lerpf(flex,.094,swipe_weight)
			var rake:=swipe_weight if code=="RF" else 0.
			var strike:=sweep if code=="RF" else 0.
			joints[joint_name].rotation.x=reach-.49*flex-1.32*rake+.91*strike
			joints[joint_name].rotation.z=.53*rake-.82*strike
			joints["LowerLeg_"+code].rotation.x=flex+.65*rake-.93*strike
			joints["Paw_"+code].rotation.x=-reach-.48*flex+.36*swing*(1.-swipe_weight)+.54*rake-.62*strike
		var zone: String=("left_leg" if code.begins_with("L") else "right_leg") if bird else ("front" if front else "rear")+("_left_leg" if code.begins_with("L") else "_right_leg")
		if anchors.has(zone): anchors[zone].rotation.x=cycle*moving*(.35 if rabbit else .5 if kind=="moose" else .24)
		if aquatic and bird: joints[joint_name].rotation.x=sin(motion_phase+offset)*.22
	if joints.has("Tail"):
		joints.Tail.rotation.y=sin(phase*1.6)*(.18 if kind=="guardian_cat" else .06)
		joints.Tail.rotation.x=sin(motion_phase)*moving*.04
	for side in ["L","R"]:
		if joints.has("Ear_"+side): joints["Ear_"+side].rotation.x=sin(phase*1.1+(0 if side=="L" else 2))*.04+(.47*moving if rabbit else .0)+.23*pow(maxf(.0,sin(phase*1.79+(1.4 if side=="L" else 0.))),17)
		if joints.has("Wing_"+side): joints["Wing_"+side].rotation.z=(sin(motion_phase*.7)*.015+pow(maxf(0.,sin(phase*1.08)),10)*.32)*(1 if side=="L" else -1)
	sync_skin()
