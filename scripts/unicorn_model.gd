extends Node3D
## A compact Blender skin: real leg joints and secondary mane/tail motion.
var asset_path: String="res://assets/models/unicorn_detailed.glb"
var skeleton: Skeleton3D
var bones: Dictionary={}
var rests: Dictionary={}
var motion:=0.0
var phase:=0.0
var windup:=0.0
var charging:=false
var attacking:=false
var hurt_left:=0.0
var recovery:=0.0
var preview:=false
static var coat: ShaderMaterial
func _ready() -> void:
	var source: Node3D=load(asset_path).instantiate(); add_child(source)
	skeleton=source.find_children("*","Skeleton3D",true,false)[0]
	for index in skeleton.get_bone_count():
		var key:=skeleton.get_bone_name(index); bones[key]=index; rests[key]=skeleton.get_bone_pose(index)
	for mesh in source.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var material: Material=mesh.get_active_material(surface)
			if material and material.resource_name=="EquineCoat": mesh.set_surface_override_material(surface,coat_material())
static func coat_material() -> ShaderMaterial:
	if coat: return coat
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
 float fibre_phase=p.y*1100.0+sin(p.z*100.0)*1.2+p.x*180.0;
 float strand=sin(fibre_phase)*(1.0-smoothstep(.5,3.0,fwidth(fibre_phase)));
 float dapple=sin(p.x*38.0+sin(p.y*13.0))*sin(p.z*32.0+sin(p.y*18.0));
 ALBEDO=COLOR.rgb*(.78+.006*strand+.010*dapple);
 ROUGHNESS=.59+.07*strand; SPECULAR=.34;
}
"""
	coat=ShaderMaterial.new(); coat.shader=shader; return coat
func set_motion(speed: float,_crouch: bool=false,_aim: bool=false,attack: bool=false) -> void:
	motion=maxf(0,speed); attacking=attack
func set_charge_state(warning: float,rushing: bool,recovering: float=0) -> void:
	windup=warning; charging=rushing; recovery=recovering; attacking=warning>0 or rushing
func hit_reaction(strength: float=1.0) -> void:
	hurt_left=maxf(hurt_left,clampf(strength,.15,1)*.45)
func pose(key: String,angle: float,axis: Vector3=Vector3.RIGHT) -> void:
	if bones.has(key): skeleton.set_bone_pose_rotation(bones[key],rests[key].basis.get_rotation_quaternion()*Quaternion(axis,angle))
func _process(delta: float) -> void:
	if not preview and motion_frozen(): return
	phase+=delta*(1.8+motion*.60); hurt_left=maxf(0,hurt_left-delta)
	animate_pose()
func motion_frozen() -> bool:
	var ancestor: Node=get_parent()
	for depth in 5:
		if ancestor==null: break
		if ancestor.get("dead")==true or (ancestor.get("reaction")!=null and ancestor.reaction.down>0): return true
		ancestor=ancestor.get_parent()
	return false
func animate_pose() -> void:
	if skeleton==null: return
	var activity:=clampf(motion/3.0,0,1)
	var gallop:=smoothstep(4,9,motion)
	for code in ["LF","RF","LR","RR"]:
		var front: bool=code.ends_with("F")
		var walk_offset: float={"LF":0.0,"RR":PI*.5,"RF":PI,"LR":PI*1.5}[code]
		var run_offset: float={"LF":.26,"RF":0.0,"LR":PI+.35,"RR":PI}[code]
		var cycle:=sin(phase+lerpf(walk_offset,run_offset,gallop))
		var lift:=maxf(0,-cos(phase+lerpf(walk_offset,run_offset,gallop)))
		pose("UpperLeg_"+code,cycle*lerpf(.36,.69,gallop)*activity)
		pose("LowerLeg_"+code,lift*lerpf(.43,.91,gallop)*activity*(1 if front else -1))
		pose("Paw_"+code,-cycle*.19*activity-lift*.24*activity)
		if windup>0 and code=="LF":
			pose("UpperLeg_"+code,-.32-absf(sin(phase*2))*.10); pose("LowerLeg_"+code,.63)
	var breath:=sin(phase*.65)*.008
	skeleton.set_bone_pose_position(bones.Spine,rests.Spine.origin+Vector3.UP*(breath+absf(sin(phase*2))*.045*gallop))
	pose("Spine",sin(phase*2)*.018*activity+sin(hurt_left*28)*hurt_left*.18,Vector3.FORWARD)
	pose("Neck",(.38 if charging else .18 if windup>0 else 0.0)+sin(phase*2)*.035*activity-hurt_left*.3)
	pose("Head",(.25 if charging else .10 if windup>0 else 0.0)+sin(phase*2+.5)*.022*activity)
	pose("Ear_L",sin(phase*.8)*.04); pose("Ear_R",sin(phase*.7+1)*.05)
	pose("Mane1",sin(phase*1.15-.3)*(.06+.10*activity),Vector3.FORWARD)
	pose("Mane2",sin(phase*1.15-.9)*(.12+.16*activity),Vector3.FORWARD)
	for i in 4:
		var key: String="Tail" if i==0 else "Tail"+str(i)
		pose(key,sin(phase*.72-i*.55)*(.08+i*.035)+sin(phase*1.7-i*.35)*activity*.045,Vector3.FORWARD)
		if i==0: pose(key,-.15*gallop+sin(phase*.8)*.05)
func capture_pose(time_seconds: float,speed: float=7.0,state: String="gallop") -> void:
	preview=true; phase=time_seconds*(1.8+speed*.6); motion=speed
	windup=1.0 if state=="warning" else 0.0; charging=state=="charge"; hurt_left=.25 if state=="hit" else 0.0
	animate_pose()
