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
float hash(vec2 q) {
 vec3 h = fract(q.xyx*vec3(.1031,.11369,.13787));
 h += dot(h,h.yzx + 19.19);
 return fract((h.x+h.y)*h.z);
}
float fibres(vec2 p) {
 vec2 f=fract(p),q=floor(p);
 f=f*f*(3.-2.*f);
 return mix(mix(hash(q),hash(q+vec2(1.,0.)),f.x),mix(hash(q+vec2(0.,1.)),hash(q+1.),f.x),f.y);
}
void fragment(){
 vec2 uv=UV*vec2(4.35,3.125);
 float curl=fibres(uv*6.);
 float clump=fibres(uv*vec2(41.,95.)+curl*2.);
 float grain=fibres(uv*vec2(112.,501.)+clump*1.5);
 float sheen=pow(1.-max(0.,dot(VIEW,NORMAL)),3.);
 float fine=(grain-.5)*(1.-smoothstep(.001,.006,length(fwidth(uv))));
 ALBEDO=COLOR.rgb*(.82+.115*fine+.12*(clump-.5)+.09*(curl-.5));
 ROUGHNESS=.56+.15*fine+.08*clump;
 SPECULAR=.27;
 RIM=.13+.15*sheen; RIM_TINT=.79;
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
	phase+=delta*stride_rate(motion); hurt_left=maxf(0,hurt_left-delta)
	animate_pose()
func motion_frozen() -> bool:
	var ancestor: Node=get_parent()
	for depth in 5:
		if ancestor==null: break
		if ancestor.get("dead")==true or (ancestor.get("reaction")!=null and ancestor.reaction.down>0): return true
		ancestor=ancestor.get_parent()
	return false
var body_rise:=0.0
const LEGS:=["LF","RF","LR","RR"]
const WALK_BEATS:=[.25,.75,0.0,.5]
const RUN_BEATS:=[.44,.55,0.0,.126]

static func stride_rate(speed: float) -> float:
	return TAU*(clampf(.50+speed*.268,.50,2.48)+.92*smoothstep(10.0,32.0,speed))

func stride(i: int,activity: float,gallop: float) -> void:
	var code: String=LEGS[i]
	var fore:=i<2
	var beat:=fposmod(phase/TAU-lerpf(WALK_BEATS[i],RUN_BEATS[i],gallop),1.)
	var stance:=minf(lerpf(.58,.224,gallop),.88*stride_rate(motion)/(TAU*maxf(.1,motion)))
	var extent:=minf(.50,PI*motion*stance/stride_rate(motion))
	var swing:=clampf((beat-stance)/(1.-stance),0.,1.)
	var arc:=sin(PI*swing)
	var reach:=extent*(1.-2.*beat/stance) if beat<stance else -extent*cos(PI*swing)
	# At speed the hoof passes behind the hip before folding underneath.
	reach-=.255*gallop*sin(TAU*swing)
	var lift: float=pow(maxf(arc,0.),1.55)*lerpf(.091,.355 if fore else .269,gallop)*activity
	if windup>0 and i==0:
		lift+=.18*absf(sin(phase*2));reach+=.17
	# Solve both links against the same hoof target. In stance the target
	# moves back at ground speed. Front knees and rear hocks fold oppositely.
	var upper: Vector3=rests["LowerLeg_"+code].origin
	var lower: Vector3=rests["Paw_"+code].origin
	var a:=upper.length();var b:=lower.length()
	var z:=upper.z+lower.z+reach
	var drop:=1.36+body_rise-lift
	var length_to_hoof:=clampf(Vector2(drop,z).length(),.1,a+b)
	var bend:=acos(clampf((length_to_hoof*length_to_hoof-a*a-b*b)/(2.*a*b),-1,1))*(1. if fore else -1.)
	var thigh: float=-atan2(z,drop)-atan2(b*sin(bend),a+b*cos(bend))
	var rest_a: float=-atan2(upper.z,-upper.y)
	var rest_b: float=-atan2(lower.z,-lower.y)
	pose("UpperLeg_"+code,thigh-rest_a)
	pose("LowerLeg_"+code,bend-rest_b+rest_a)
	pose("Paw_"+code,rest_b-thigh-bend+arc*.51*activity)

func animate_pose() -> void:
	if skeleton==null:return
	var activity:=clampf(motion/1.4,0,1)
	var gallop:=smoothstep(2.6,7.5,motion)
	body_rise=activity*lerpf(-.044-.021*cos(phase*4.),-.061+.041*cos(phase+.51),gallop)
	skeleton.set_bone_pose_position(bones.Spine,rests.Spine.origin+Vector3.UP*body_rise)
	for i in 4: stride(i,activity,gallop)
	pose("Spine",sin(phase*2)*.018*activity+sin(hurt_left*28)*hurt_left*.18,Vector3.FORWARD)
	pose("Neck",(.43 if charging else .18 if windup>0 else .094*gallop)+sin(phase*2)*.038*activity+.013*sin(phase*.65)-hurt_left*.3)
	pose("Head",(.30 if charging else .12 if windup>0 else .045)+sin(phase*2+.5)*.022*activity)
	pose("Ear_L",sin(phase*.8)*.043-.13*pow(maxf(0.,sin(phase*.42)),9))
	pose("Ear_R",sin(phase*.7+1)*.051-.18*pow(maxf(0.,cos(phase*.38)),10))
	pose("Mane1",sin(phase*1.15-.3)*(.06+.10*activity),Vector3.FORWARD)
	pose("Mane2",sin(phase*1.15-.9)*(.12+.16*activity),Vector3.FORWARD)
	for i in 4:
		var key: String="Tail" if i==0 else "Tail"+str(i)
		pose(key,sin(phase*.72-i*.55)*(.08+i*.035)+sin(phase*1.7-i*.35)*activity*.045,Vector3.FORWARD)
		if i==0: pose(key,.49*gallop+sin(phase*.8)*.062)
func capture_pose(time_seconds: float,speed: float=7.0,state: String="gallop") -> void:
	preview=true; phase=time_seconds*stride_rate(speed); motion=speed
	windup=1.0 if state=="warning" else 0.0; charging=state=="charge"; hurt_left=.25 if state=="hit" else 0.0
	animate_pose()
