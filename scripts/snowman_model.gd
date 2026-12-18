extends Node3D
## Original snowball thrower. All decoration is baked into twelve moving meshes.
## +Z is forward; six cached costume variants share geometry between soldiers.
var appearance_seed: int = 0
var motion := 0.0
var winding := false
var releasing := false
var phase := 0.0
var wind_time := 0.0
var release_time := 0.0
var reload_time := 0.0
var body: Node3D
var head: MeshInstance3D
var scarf: MeshInstance3D
var arms: Array[MeshInstance3D] = []
var hands: Array[MeshInstance3D] = []
var feet: Array[MeshInstance3D] = []
var held_snowball: MeshInstance3D
var throw_marker: Marker3D
const ART = preload("res://scripts/festival_art.gd")
var _material: ShaderMaterial
const SCARVES := [Color("ce3948"),Color("168b87"),Color("e29f28"),Color("7862b5"),Color("3478be"),Color("ca597d")]

func _ready() -> void:
	var variant := posmod(appearance_seed,6)
	_material=ART.material(SCARVES[variant])
	body=Node3D.new(); body.name="Waddle"; add_child(body)
	_instance(body,"SnowBody",ART.mesh("SnowBody"))
	head=_instance(body,"CoalFaceAndHat",ART.mesh("CoalHat"+str(variant%3))); head.position.y=1.56
	scarf=_instance(body,"KnittedScarfTails",ART.mesh("Fringe")); scarf.position=Vector3(-.16,1.31,.28)
	for side in [-1,1]:
		arms.append(_instance(body,"UpperTwig%d"%side,ART.mesh("Bough")))
		arms.append(_instance(body,"LowerTwig%d"%side,ART.mesh("Branch")))
		hands.append(_instance(body,"Mitten%d"%side,ART.mesh("Mitten")))
		var foot:=_instance(self,"SnowFoot%d"%side,ART.mesh("SnowBoot"))
		foot.position=Vector3(side*.22,.07,.17); feet.append(foot)
	throw_marker=Marker3D.new(); throw_marker.name="SnowballRelease"; hands[1].add_child(throw_marker)
	throw_marker.position=Vector3(0,.10,.035)
	held_snowball=_instance(throw_marker,"HeldSnowball",ART.mesh("Snowball"))
	phase=float(variant)*.71
	_pose()

func set_motion(speed: float, wind: bool, release: bool, _unused: bool=false) -> void:
	if is_equal_approx(motion,speed) and winding==wind and releasing==release: return
	motion=maxf(0,speed)
	if wind and not winding: wind_time=0.0
	if release and not releasing: release_time=0.0
	if releasing and not release: reload_time=.28
	winding=wind; releasing=release
	# Network snapshots can still arrive after the actor freezes a corpse.
	if is_processing() and is_instance_valid(body): _pose()

func release_position() -> Vector3:
	return throw_marker.global_position if is_instance_valid(throw_marker) else to_global(Vector3(.55,1.83,-.225))

func _process(delta: float) -> void:
	if not is_instance_valid(body) or (motion<=0 and not winding and not releasing and reload_time<=0): return
	phase+=delta*(3.0+minf(motion,5.0)*2.3)
	if winding: wind_time=minf(.8,wind_time+delta)
	if releasing: release_time=minf(.32,release_time+delta)
	reload_time=maxf(0,reload_time-delta)
	_pose()

func _pose() -> void:
	var stride:=clampf(motion/3.0,0,1) if not winding and not releasing else 0.0
	var wave:=sin(phase)
	body.position.y=absf(wave)*.025*stride
	body.rotation=Vector3(0,0,wave*.045*stride)
	head.rotation=Vector3(.017*sin(phase*.7),wave*.045*stride,-wave*.035*stride)
	scarf.rotation=Vector3(wave*.12*stride,0,-.12+cos(phase)*.09*stride)
	for i in 2:
		var step:=sin(phase+(PI if i else 0))
		feet[i].position.y=.07+maxf(0,step)*.065*stride
		feet[i].position.z=.17+step*.08*stride
		feet[i].rotation.y=(-.16 if i==0 else .16)+step*.06*stride
	var amount:=smoothstep(0,.8,wind_time) if winding else (1.0 if releasing else 0.0)
	var follow:=smoothstep(0,.25,release_time) if releasing else 0.0
	body.rotation.y=-.29*amount+.46*follow
	body.rotation.x=-.073*amount+.192*follow
	head.rotation.y-=.83*body.rotation.y
	scarf.rotation.z+=.13*amount-.22*follow
	var elbow:=Vector3(.59,1.05,.02).lerp(Vector3(.62,1.40,-.12),amount)
	var hand:=Vector3(.81,1.09,.20).lerp(Vector3(.55,1.73,-.26),amount)
	elbow=elbow.lerp(Vector3(.50,1.25,.25),follow)
	hand=hand.lerp(Vector3(.40,1.49,.62),follow)
	_arm(1,Vector3(.33,1.17,0),elbow,hand)
	var counter:=amount*(1.0-follow)
	_arm(0,Vector3(-.33,1.17,0),Vector3(-.59,1.03,.01+counter*.12),Vector3(-.78,1.06,.19+counter*.16))
	held_snowball.visible=not releasing and reload_time<=0

func _arm(index: int,shoulder: Vector3,elbow: Vector3,hand: Vector3) -> void:
	_aim(arms[index*2],shoulder,elbow)
	_aim(arms[index*2+1],elbow,hand)
	hands[index].position=hand

func _aim(part: Node3D,a: Vector3,b: Vector3) -> void:
	var delta:=b-a
	part.transform=Transform3D(Basis(Quaternion(Vector3.UP,delta.normalized())).scaled_local(Vector3(1,delta.length(),1)),a)

func _instance(parent: Node3D,label: String,mesh: Mesh) -> MeshInstance3D:
	var instance:=MeshInstance3D.new(); instance.name=label; instance.mesh=mesh
	instance.material_override=_material; instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance); return instance
