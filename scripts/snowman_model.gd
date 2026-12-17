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
static var _variants: Dictionary = {}
static var _material: StandardMaterial3D
static var _sphere: SphereMesh
static var _detail_sphere: SphereMesh
static var _cube: BoxMesh
static var _rod: CylinderMesh
var _batch: SurfaceTool
const SNOW := Color("e9f3f5")
const COAL := Color("18242b")
const WOOD := Color("69452e")
const CREAM := Color("fff0ce")
const SCARVES := [Color("ce3948"),Color("168b87"),Color("e29f28"),Color("7862b5"),Color("3478be"),Color("ca597d")]

func _ready() -> void:
	var variant := posmod(appearance_seed,6)
	if not _variants.has(variant): _variants[variant]=_build_variant(variant)
	var meshes: Dictionary=_variants[variant]
	body=Node3D.new(); body.name="Waddle"; add_child(body)
	_instance(body,"SnowBody",meshes.body)
	head=_instance(body,"CoalFaceAndHat",meshes.head); head.position.y=1.56
	scarf=_instance(body,"KnittedScarfTails",meshes.scarf); scarf.position=Vector3(-.16,1.31,.28)
	for side in [-1,1]:
		arms.append(_instance(body,"UpperTwig%d"%side,meshes.upper))
		arms.append(_instance(body,"LowerTwig%d"%side,meshes.lower))
		hands.append(_instance(body,"Mitten%d"%side,meshes.hand))
		var foot:=_instance(self,"SnowFoot%d"%side,meshes.foot)
		foot.position=Vector3(side*.22,.07,.17); feet.append(foot)
	throw_marker=Marker3D.new(); throw_marker.name="SnowballRelease"; hands[1].add_child(throw_marker)
	throw_marker.position=Vector3(0,.10,.035)
	held_snowball=_instance(throw_marker,"HeldSnowball",meshes.ball)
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
	head.rotation=Vector3(0,wave*.045*stride,-wave*.035*stride)
	scarf.rotation=Vector3(wave*.12*stride,0,-.12+cos(phase)*.09*stride)
	for i in 2:
		var step:=sin(phase+(PI if i else 0))
		feet[i].position.y=.07+maxf(0,step)*.065*stride
		feet[i].position.z=.17+step*.08*stride
		feet[i].rotation.y=(-.16 if i==0 else .16)+step*.06*stride
	var amount:=smoothstep(0,.8,wind_time) if winding else (1.0 if releasing else 0.0)
	var follow:=smoothstep(0,.25,release_time) if releasing else 0.0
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

func _begin() -> void:
	_batch=SurfaceTool.new(); _batch.begin(Mesh.PRIMITIVE_TRIANGLES)

func _finish() -> ArrayMesh:
	_batch.index(); return _batch.commit()

func _stamp(mesh: Mesh,transform: Transform3D,color: Color) -> void:
	var arrays:=mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var normal_basis:=transform.basis.inverse().transposed()
	for tri in range(0,indices.size(),3):
		var a: Vector3=transform*vertices[indices[tri]]
		var b: Vector3=transform*vertices[indices[tri+1]]
		var c: Vector3=transform*vertices[indices[tri+2]]
		var normal: Vector3=(b-a).cross(c-a).normalized()
		if normal.dot(normal_basis*normals[indices[tri]])<0: normal=-normal
		var tint:=color.darkened(.025 if tri%9==0 else 0.0)
		for point in [a,b,c]:
			_batch.set_color(tint); _batch.set_normal(normal); _batch.add_vertex(point)

func _ball(p: Vector3,r: Vector3,color: Color) -> void:
	_stamp(_detail_sphere if maxf(r.x,maxf(r.y,r.z))<=.12 else _sphere,Transform3D(Basis.IDENTITY.scaled(r),p),color)

func _box(p: Vector3,size: Vector3,color: Color,tilt: float=0) -> void:
	_stamp(_cube,Transform3D(Basis(Vector3.FORWARD,tilt).scaled_local(size),p),color)

func _stick(a: Vector3,b: Vector3,r: float,color: Color) -> void:
	var span:=b-a
	_stamp(_rod,Transform3D(Basis(Quaternion(Vector3.UP,span.normalized())).scaled_local(Vector3(r,span.length(),r)),(a+b)*.5),color)

func _cone(a: Vector3,b: Vector3,r1: float,r2: float,color: Color) -> void:
	var mesh:=CylinderMesh.new(); mesh.radial_segments=10; mesh.height=a.distance_to(b); mesh.bottom_radius=r1; mesh.top_radius=r2
	_stamp(mesh,Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())),(a+b)*.5),color)

func _build_variant(variant: int) -> Dictionary:
	if not _material:
		_material=StandardMaterial3D.new(); _material.vertex_color_use_as_albedo=true; _material.roughness=.96
		_sphere=SphereMesh.new(); _sphere.radius=1; _sphere.height=2; _sphere.radial_segments=12; _sphere.rings=6
		_detail_sphere=SphereMesh.new(); _detail_sphere.radius=1; _detail_sphere.height=2; _detail_sphere.radial_segments=8; _detail_sphere.rings=3
		_cube=BoxMesh.new(); _cube.size=Vector3.ONE
		_rod=CylinderMesh.new(); _rod.height=1; _rod.top_radius=1; _rod.bottom_radius=1; _rod.radial_segments=6
	var wool: Color=SCARVES[variant]
	var meshes: Dictionary={}
	_begin()
	_ball(Vector3(0,.43,0),Vector3(.46,.43,.46),SNOW)
	_ball(Vector3(0,1.04,0),Vector3(.36,.36,.35),SNOW)
	for point in [Vector3(0,.50,.451),Vector3(0,.74,.310),Vector3(0,.91,.332),Vector3(0,1.12,.342)]:
		_ball(point,Vector3(.032,.036,.023),COAL)
	_ball(Vector3(0,1.325,0),Vector3(.318,.105,.30),wool)
	for i in 18:
		var angle:=i*TAU/18.0
		var center:=Vector3(cos(angle)*.304,1.33,sin(angle)*.291)
		_stick(center+Vector3(-.008,-.045,0),center+Vector3(.008,.045,0),.010,wool.lightened(.16))
	meshes.body=_finish()
	_begin()
	_ball(Vector3.ZERO,Vector3(.285,.285,.275),SNOW)
	for side in [-1,1]:
		_ball(Vector3(side*.092,.054,.252),Vector3(.033,.037 if side<0 or variant%2==0 else .026,.023),COAL)
		_ball(Vector3(side*.092-.007,.064,.274),Vector3(.008,.008,.004),CREAM)
		_stick(Vector3(side*.052,.111,.257),Vector3(side*.129,.127+(.018 if side>0 else 0),.226),.013,COAL)
		_ball(Vector3(side*.158,-.028,.222),Vector3(.034,.023,.012),Color("e9bdba"))
	for i in 7:
		var x: float=(i-3)*.039
		var y: float=-.105-.035*(1.0-pow(x/.13,2))
		var z:=sqrt(maxf(.001,.275*.275-x*x-y*y))+.008
		_ball(Vector3(x,y,z),Vector3(.016,.015,.012),COAL)
	_cone(Vector3(0,.006,.260),Vector3(.018,-.026,.520),.049,.002,Color("ee8b27"))
	for i in 3: _stick(Vector3(-.025+i*.006,.012-i*.006,.305+i*.048),Vector3(.029-i*.006,.008-i*.006,.305+i*.048),.003,Color("b85b21"))
	match variant%3:
		0:
			_ball(Vector3(0,.235,-.016),Vector3(.275,.155,.27),wool)
			_ball(Vector3(0,.167,0),Vector3(.290,.057,.282),wool.darkened(.13))
			for i in 14:
				var angle:=i*TAU/14.0
				_stick(Vector3(cos(angle)*.275,.139,sin(angle)*.267),Vector3(cos(angle)*.278,.190,sin(angle)*.27),.009,wool.lightened(.27))
			_ball(Vector3(.025,.393,-.02),Vector3(.073,.075,.073),CREAM)
		1:
			_cone(Vector3(0,.187,0),Vector3(-.018,.455,-.01),.194,.211,Color("263c48"))
			_ball(Vector3(0,.185,0),Vector3(.31,.032,.29),Color("263c48"))
			_cone(Vector3(-.002,.215,-.001),Vector3(-.006,.265,-.003),.197,.201,wool)
			_ball(Vector3(.16,.263,.115),Vector3(.07,.022,.04),Color("44774b"))
			for i in 3: _ball(Vector3(.13+i*.023,.26,.149),Vector3.ONE*.016,Color("e25c4c"))
		2:
			_cone(Vector3(0,.165,0),Vector3(.03,.43,-.02),.246,.07,wool)
			_cone(Vector3(.03,.43,-.02),Vector3(.20,.35,-.03),.072,.016,wool)
			_ball(Vector3(0,.165,0),Vector3(.271,.049,.26),CREAM)
			_ball(Vector3(.21,.34,-.03),Vector3.ONE*.067,CREAM)
	meshes.head=_finish()
	_begin()
	_box(Vector3(0,-.25,.012),Vector3(.155,.49,.047),wool,-.10)
	_box(Vector3(.15,-.15,-.035),Vector3(.125,.31,.045),wool,.16)
	for row in 3:
		_box(Vector3(-.012,-.36+row*.055,.043),Vector3(.147,.018,.012),CREAM,-.10)
		_box(Vector3(.16,-.245+row*.045,-.003),Vector3(.115,.014,.01),CREAM,.16)
	for i in 5: _stick(Vector3((i-2)*.028-.025,-.482,.02),Vector3((i-2)*.030-.035,-.555,.025),.009,wool)
	meshes.scarf=_finish()
	_begin()
	_stick(Vector3.ZERO,Vector3.UP,.033,WOOD)
	_stick(Vector3(0,.53,0),Vector3(.095,.74,.025),.013,WOOD.lightened(.12))
	_ball(Vector3(0,.90,0),Vector3(.042,.048,.042),WOOD.darkened(.15))
	meshes.upper=_finish()
	_begin()
	_stick(Vector3.ZERO,Vector3.UP,.026,WOOD)
	_stick(Vector3(0,.4,0),Vector3(-.07,.64,-.03),.012,WOOD.lightened(.16))
	meshes.lower=_finish()
	_begin()
	_ball(Vector3(0,.018,0),Vector3(.087,.105,.07),wool)
	_ball(Vector3(-.063,.010,.043),Vector3(.041,.055,.040),wool)
	_ball(Vector3(0,-.065,0),Vector3(.087,.025,.071),CREAM)
	meshes.hand=_finish()
	_begin(); _ball(Vector3.ZERO,Vector3(.19,.07,.25),SNOW); meshes.foot=_finish()
	_begin(); _ball(Vector3.ZERO,Vector3.ONE*.135,SNOW); meshes.ball=_finish()
	return meshes
