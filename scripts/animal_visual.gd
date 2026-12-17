extends Node3D
## Shared Blender meshes; motion uses articulated joints, never per-hair nodes.
static var scenes: Dictionary={}
static var coat: ShaderMaterial
var joints: Dictionary={}
var anchors: Dictionary={}
var rests: Dictionary={}
var kind: String
var actor: Node3D
var motion_phase:=0.0
var last_phase:=0.0
var initialized:=false
const CODES := ["LF","LR","RF","RR"]

func build(owner_actor: Node3D,species: String,variant: int=0) -> void:
	actor=owner_actor; kind=species; name="DetailedAnimalRig"
	var asset: String="polar_bear" if species=="armoured_polar_bear" else ("cat_silver" if variant==0 else "cat_black") if species=="guardian_cat" else species
	if not scenes.has(asset): scenes[asset]=load("res://assets/models/"+asset+"_detailed.glb")
	var source: Node3D=scenes[asset].instantiate(); add_child(source)
	if species=="wererabbit": source.scale=Vector3.ONE*2.2
	for node in source.find_children("*","Node3D",true,false):
		if node.name=="Creature" or node.name=="Spine" or node.name=="Head" or node.name=="Neck" or node.name=="Jaw" or node.name=="Tail" or str(node.name).begins_with("Ear_") or str(node.name).begins_with("UpperLeg_") or str(node.name).begins_with("LowerLeg_") or str(node.name).begins_with("Paw_") or str(node.name).begins_with("Wing_"):
			joints["Root" if node.name=="Creature" else str(node.name)]=node
			rests[str(node.name)]=node.transform
	for mesh in source.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if str(mesh.name).ends_with("Fibres") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for surface in mesh.mesh.get_surface_count():
			var material: Material=mesh.get_active_material(surface)
			if material and material.resource_name=="Fieldwork": mesh.set_surface_override_material(surface,coat_material())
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

static func coat_material() -> ShaderMaterial:
	if coat: return coat
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
varying vec3 coat_position;
void vertex(){coat_position=VERTEX;}
void fragment(){
 vec3 p=coat_position*280.0;
 float fine=sin(p.y*1.7+sin(p.x*.41)+p.z*.35)*sin(p.z*1.1+p.x*.23);
 float mottling=sin(p.x*.035+p.y*.024)*sin(p.z*.042-p.x*.027);
 ALBEDO=COLOR.rgb*(.97+.035*fine+.025*mottling);
 ROUGHNESS=.93;
 SPECULAR=.24;
}
"""
	coat=ShaderMaterial.new(); coat.shader=shader
	return coat

func update_motion(speed: float,phase: float,aquatic: bool=false,attack: bool=false,airborne: bool=false) -> void:
	if actor and (actor.get("dead")==true or (actor.get("reaction")!=null and actor.reaction.down>0)): return
	var dt: float=clampf(phase-last_phase,0,.15) if initialized else 0.0
	last_phase=phase; initialized=true
	var moving:=clampf(speed*.35,0,1)
	var rabbit: bool=kind in ["rabbit","wererabbit"]
	var bird: bool=kind in ["duck","goose"]
	motion_phase+=dt*(5.0+minf(speed,8)*1.35)
	var breathing: float=sin(phase*2.4)*.008
	if joints.has("Spine"):
		joints.Spine.position.y=breathing+absf(sin(motion_phase))*moving*(.025 if rabbit else .010)
		joints.Spine.rotation.x=sin(motion_phase*2)*moving*(.045 if rabbit else .012)
	if joints.has("Head"):
		joints.Head.rotation.x=sin(motion_phase)*moving*.035+sin(phase*.8)*.012
		joints.Head.rotation.y=sin(phase*.65)*.035*(1-moving)
		if attack: joints.Head.rotation.x-=.12
	if joints.has("Neck"): joints.Neck.rotation.x=sin(motion_phase)*moving*.045
	for code in CODES:
		var joint_name: String="UpperLeg_"+code
		if not joints.has(joint_name): continue
		var front: bool=code.ends_with("F")
		var offset: float=(0.0 if front else PI*.65) if rabbit else (0.0 if code in ["LF","RR"] else PI)
		var cycle: float=sin(motion_phase+offset)
		var lift: float=maxf(0,cos(motion_phase+offset))
		var amplitude: float=(.44 if rabbit else .38 if bird else .46)*moving
		joints[joint_name].rotation.x=cycle*amplitude
		if airborne: joints[joint_name].rotation.x=.55 if front else -.45
		if joints.has("LowerLeg_"+code): joints["LowerLeg_"+code].rotation.x=-maxf(0,cycle)*amplitude*.85-lift*amplitude*.35
		if joints.has("Paw_"+code): joints["Paw_"+code].rotation.x=-cycle*amplitude*.3
		var zone: String=("left_leg" if code.begins_with("L") else "right_leg") if bird else ("front" if front else "rear")+("_left_leg" if code.begins_with("L") else "_right_leg")
		if anchors.has(zone): anchors[zone].rotation.x=cycle*moving*(.35 if rabbit else .5 if kind=="moose" else .24)
		if aquatic and bird: joints[joint_name].rotation.x=sin(motion_phase+offset)*.22
	if joints.has("Tail"):
		joints.Tail.rotation.y=sin(phase*1.6)*(.18 if kind=="guardian_cat" else .06)
		joints.Tail.rotation.x=sin(motion_phase)*moving*.04
	for side in ["L","R"]:
		if joints.has("Ear_"+side): joints["Ear_"+side].rotation.x=sin(phase*1.1+(0 if side=="L" else 2))*.04
		if joints.has("Wing_"+side): joints["Wing_"+side].rotation.z=sin(motion_phase*.7)*.015*(1 if side=="L" else -1)
	if attack and joints.has("UpperLeg_LF"): joints.UpperLeg_LF.rotation.x-=.5
