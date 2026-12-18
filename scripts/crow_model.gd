extends Node3D
## Shared Blender anatomy and separately articulated primary flight feathers.
const SCENE=preload("res://assets/models/crow_detailed.glb")
var wings: Array[Node3D]=[]
var tips: Array[Node3D]=[]
var flight_state:="orbit"
var flight_phase:=0.0
var torso: Node3D
static var plumage: ShaderMaterial
func _ready() -> void:
	var source: Node3D=SCENE.instantiate(); add_child(source)
	torso=source.find_child("Spine",true,false)
	var actor:=get_parent().get_parent()
	if actor and actor.get("species")=="crow": get_parent().set_meta("detailed_rig",self)
	for side in ["L","R"]:
		wings.append(source.find_child("Wing_"+side,true,false))
		tips.append(source.find_child("WingTip_"+side,true,false))
	for mesh in source.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.set_surface_override_material(0,feather_material())
static func feather_material() -> ShaderMaterial:
	if plumage: return plumage
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
uniform sampler2D nap:filter_linear_mipmap,repeat_enable;
varying vec3 feather_position;
void vertex(){feather_position=VERTEX;}
void fragment(){
 vec2 q=vec2(feather_position.z+feather_position.x*.48,feather_position.y+feather_position.x*.32);
 vec3 vane=texture(nap,q*vec2(3.6,1.75)).rgb-.5;
 float ridge=vane.r+.4*vane.g;
 float sheen=pow(1.0-clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0),3.0);
 vec3 dye=OUTPUT_IS_SRGB?pow(max(vec3(.00001),COLOR.rgb),vec3(.4545)):COLOR.rgb;
 ALBEDO=dye*(.76+.37*ridge)+vec3(.035,.057,.097)*sheen;
 NORMAL=normalize(NORMAL+vec3(.18*vane.b,.08*vane.b,0.));
 ROUGHNESS=.49+.035*ridge; SPECULAR=.43;
}
"""
	plumage=ShaderMaterial.new();plumage.shader=shader;plumage.set_shader_parameter("nap",preload("res://assets/models/directional_nap.png"));return plumage
func get_ragdoll_joints() -> Dictionary:
	return {"Wing_L":wings[0],"Wing_R":wings[1]} if wings.size()==2 else {}
func set_motion(_speed: float,_crouch: bool=false,_aim: bool=false,_attack: bool=false) -> void: pass
func set_flight_pose(state: String,phase: float) -> void:
	flight_state=state; flight_phase=phase; animate()
func _process(delta: float) -> void:
	flight_phase+=delta; animate()
func animate() -> void:
	var actor:=get_parent().get_parent()
	if actor and (actor.get("dead")==true or (actor.get("reaction")!=null and actor.reaction.down>0)): return
	if wings.size()!=2: return
	for i in 2:
		var side: float=-1 if i==0 else 1
		var glide:=smoothstep(.48,.89,sin(flight_phase*2.35)) if flight_state in ["orbit","approach"] else 0.0
		var beat:=flight_phase*17
		wings[i].rotation.z=side*(.18+(sin(beat)+.18*sin(2*beat))*.62*(1-glide))
		wings[i].rotation.x=.17*cos(beat)*(1-glide) if flight_state!="grounded" else 0.0
		tips[i].rotation.z=side*sin(beat-.65)*.32*(1-glide)
		tips[i].rotation.x=-.21*sin(beat-.9)*(1-glide) if flight_state!="grounded" else 0.
		tips[i].rotation.y=side*(.11+.17*cos(beat-.34))*(1-glide) if flight_state=="orbit" else 0.
		if flight_state=="windup":
			wings[i].rotation.z=side*(.45+sin(flight_phase*25)*.8)
			tips[i].rotation.z=side*sin(flight_phase*25-.65)*.32
		elif flight_state=="dive":
			wings[i].rotation.z=side*.10; tips[i].rotation.z=-.17*side; tips[i].rotation.y=side*.18
		elif flight_state=="grounded":
			wings[i].rotation.z=side*1.35; tips[i].rotation.z=-side*.55
		torso.rotation.z=.09*sin(flight_phase*2.35) if flight_state=="orbit" else 0.0
	torso.rotation.x=.20 if flight_state=="dive" else -.14 if flight_state=="recover" else sin(flight_phase*17-.67)*.034
