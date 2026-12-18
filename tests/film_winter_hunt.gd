extends SceneTree
## Deterministic native animation showcase using the shipped game rigs and materials.
## Run in a native display with --fixed-fps 30. Pass -- --proof for frame checks.
const SIZE=Vector2i(1280,720)
const FPS=30
const SHOTS=["unicorn","charge","patrol","volley","horseman"]
var view: SubViewport
var stage: Node3D
var camera: Camera3D
var lights: DirectionalLight3D
var env: Environment
var rng:=RandomNumberGenerator.new()
var cast: Array[Node3D]=[]
var flakes: MultiMeshInstance3D
var snowfall: Array[Vector3]=[]
var missiles: Array[MeshInstance3D]=[]
var proof:=false
var output:="res://qa/realism/film"
var selected:=""
var field: ShaderMaterial
var woods: ShaderMaterial

func _initialize() -> void: call_deferred("run")

func run() -> void:
	if DisplayServer.get_name()=="headless": quit(2); return
	for option in OS.get_cmdline_user_args():
		if option=="--proof": proof=true
		if option.begins_with("--shot="): selected=option.trim_prefix("--shot=")
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(720,405)
	OS.low_processor_usage_mode=false
	rng.seed=19881
	view=SubViewport.new()
	view.size=SIZE
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.msaa_3d=Viewport.MSAA_4X
	view.mesh_lod_threshold=.35
	root.add_child(view)
	stage=Node3D.new()
	view.add_child(stage)
	camera=Camera3D.new()
	camera.near=.04
	stage.add_child(camera)
	camera.current=true
	set_scenery()
	for id in SHOTS:
		if selected!="" and id!=selected: continue
		make_cast(id)
		var folder: String =output+"/"+id
		DirAccess.make_dir_recursive_absolute(folder)
		for tick in 90:
			var t:=tick/float(FPS)
			step(id,t)
			if proof and tick not in [8,45,78]: continue
			await process_frame
			await RenderingServer.frame_post_draw
			var path: String =folder.path_join("%03d.png"%tick)
			if view.get_texture().get_image().save_png(path)!=OK: quit(3); return
		print("FILMED ",id," ",SIZE)
		for actor in cast: actor.free()
		cast.clear()
		for ball in missiles: ball.free()
		missiles.clear()
	view.queue_free()
	await process_frame
	quit()

func set_scenery() -> void:
	var atmosphere:=WorldEnvironment.new()
	env=Environment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var sky:=PanoramaSkyMaterial.new()
	sky.panorama=load("res://assets/environment/nature/coastal_sky.hdr")
	env.sky.sky_material=sky
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=.78
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bdcfe7")
	env.ambient_light_energy=.44
	env.fog_enabled=true
	env.fog_light_color=Color("9eb2ba")
	env.fog_light_energy=.72
	env.fog_density=.043
	atmosphere.environment=env
	stage.add_child(atmosphere)
	lights=DirectionalLight3D.new()
	lights.rotation_degrees=Vector3(-27,-62,0)
	lights.light_color=Color("ffdda4");lights.light_energy=1.05
	lights.shadow_enabled=true
	lights.directional_shadow_max_distance=30
	lights.shadow_normal_bias=.32
	lights.shadow_bias=.034
	stage.add_child(lights)
	var fill:=DirectionalLight3D.new()
	fill.light_color=Color("a9c8eb")
	fill.rotation_degrees=Vector3(-17,146,0)
	fill.light_energy=.23;stage.add_child(fill)
	var ground:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(155,155)
	ground.mesh=plane
	field=ShaderMaterial.new()
	field.shader=preload("res://assets/environment/photographic_ground.gdshader")
	for surface in ["grass","forest","rock","snow"]:
		for channel in ["albedo","normal","roughness"]:
			field.set_shader_parameter(surface+"_"+channel,load("res://assets/environment/nature/%s_%s.jpg"%[surface,channel]))
	field.set_shader_parameter("season",3)
	ground.material_override=field
	stage.add_child(ground)
	woods=preload("res://scripts/natural_forest.gd").make_material()
	woods.set_shader_parameter("season",3)
	var trees:=preload("res://assets/foliage/tree-library.glb").instantiate()
	for kind in 4:
		var poses:Array[Transform3D]=[]
		for i in 134:
			var x:=rng.randf_range(-45,45)
			var z:=rng.randf_range(-48,43)
			if (x> -5.0 and x<8.0 and z> -17.0) or (absf(x)<5 and z>-26): continue
			var sc:=rng.randf_range(2.0,4.3)
			var width:=sc*rng.randf_range(.54,.91)
			poses.append(Transform3D(Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3(width,sc,width)),Vector3(x,-.24,z)))
		var mesh: Mesh=trees.get_node(["Spruce0","Spruce1","Birch0","Birch1"][kind]).mesh
		batch(mesh,poses,woods)
	trees.free()
	var brush:=preload("res://assets/foliage/shrub-library.glb").instantiate()
	var brush_material:=woods
	var shrubs:Array[Transform3D]=[]
	for i in 640:
		var x:=rng.randf_range(-16,16)
		if absf(x)<2.4:continue
		var z:=rng.randf_range(-25,22)
		var scale_factor:=rng.randf_range(.12,.48) * clampf((absf(x)-2.4)*.42,.27,1.7)
		shrubs.append(Transform3D(Basis(Vector3.UP,i*2.39996).scaled(Vector3.ONE*scale_factor),Vector3(x,scale_factor*.65,z)))
	batch(brush.get_node("Vaccinium").mesh,shrubs,brush_material)
	brush.free()
	var flake:=SphereMesh.new()
	flake.radial_segments=5;flake.rings=2;flake.radius=.008;flake.height=.016
	var white:=StandardMaterial3D.new()
	white.albedo_color=Color("e2ecf0")
	white.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var snow_poses:Array[Transform3D]=[]
	for i in 1100:
		var point:=Vector3(rng.randf_range(-6,5),rng.randf_range(0,7),rng.randf_range(-20,22))
		snowfall.append(point)
		snow_poses.append(Transform3D(Basis.IDENTITY,point))
	flakes=batch(flake,snow_poses,white)
	flakes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func batch(mesh: Mesh,poses: Array[Transform3D],mat: Material) -> MultiMeshInstance3D:
	var node:=MultiMeshInstance3D.new()
	node.multimesh=MultiMesh.new()
	node.multimesh.transform_format=MultiMesh.TRANSFORM_3D
	node.multimesh.mesh=mesh;node.multimesh.instance_count=poses.size()
	for i in poses.size():node.multimesh.set_instance_transform(i,poses[i])
	node.material_override=mat;stage.add_child(node)
	return node

func add_actor(rig: Node3D) -> void:
	stage.add_child(rig)
	rig.set_process(false)
	for mesh in rig.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cast.append(rig)

func make_cast(id: String) -> void:
	match id:
		"unicorn","charge":
			add_actor(preload("res://scripts/unicorn_model.gd").new())
		"horseman":
			add_actor(preload("res://scripts/headless_horseman_model.gd").new())
			for j in 4: add_actor(preload("res://scripts/crow_model.gd").new())
		"patrol":
			var bear=preload("res://scripts/animal_visual.gd").new()
			bear.build(null,"armoured_polar_bear")
			add_actor(bear)
			for i in 2:
				add_actor(preload("res://scripts/gringe_model.gd").new() if i==0 else preload("res://scripts/pumpkin_man_model.gd").new())
		"volley":
			for i in 3:
				var actor:=preload("res://scripts/snowman_model.gd").new()
				actor.appearance_seed=[4,0,2][i]
				add_actor(actor)
				var ball:=preload("res://scripts/festival_art.gd").attach(stage,"Snowball")
				ball.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				missiles.append(ball)
	var dark:=id=="horseman"
	env.fog_light_color=Color("8386a2") if dark else Color("98acbc")
	env.fog_density=.029 if dark else .020
	env.ambient_light_energy=.43 if dark else .30
	lights.light_energy=.88 if dark else .72
	lights.light_color=Color("ff9666") if dark else Color("ffe0b4")
	lights.rotation_degrees=Vector3(-38,24,0) if id in ["unicorn","charge"] else Vector3(-31,-38,0)

func frame(eye: Vector3,aim: Vector3,fov: float) -> void:
	camera.position=eye
	camera.look_at(aim,Vector3.UP)
	camera.fov=fov

func step(id: String,t: float) -> void:
	var u:=t/3.
	var actor=cast[0]
	var z:=0.
	match id:
		"unicorn":
			actor.capture_pose(t,0.,"warning" if t>2.3 else "idle")
			var a:=.19+1.02*u
			frame(Vector3(sin(a)*3.47,2.0+u*.31,1.04+cos(a)*3.47),Vector3(0,2.25,1.02),31.)
		"charge":
			z=(t-1.5)*6.1
			actor.position.z=z
			actor.capture_pose(t,9.8,"charge")
			var a:=1.26-.61*u
			frame(Vector3(6.75*sin(a),1.16+.19*u,z+6.75*cos(a)),Vector3(0,1.46,z+.12),30.)
		"horseman":
			z=(t-1.5)*4.9;actor.position.z=z
			actor.rotation.y=PI
			actor.set_motion(6.6,false,false,t>1.43 and t<2.28)
			actor._process(1./FPS)
			for i in 4:
				var bird=cast[i+1]
				var side: float=-1 if i%2==0 else 1
				bird.position=Vector3((2.15+.45*sin(t*2.4+i))*side,2.12+.5*sin(i*2+t*1.2),z-3.96+t*1.42-i*.53)
				bird.rotation.z=.36*sin(t*1.1+i)
				bird.set_flight_pose("orbit",t+i*.182)
			frame(Vector3(4.6-2.1*u,1.34,z+8.4),Vector3(.13,1.9,z+.34),29.6)
		"patrol":
			z=(t-1.5)*2.24;actor.position=Vector3(0,-.045,z)
			actor.update_motion(2.55,t,false,false)
			for i in 2:
				var scout=cast[i+1]
				scout.position=Vector3(1.52 if i==0 else -1.95,-.028,z-.42-.3*i)
				scout.rotation.y=PI
				scout.set_motion(2.8,false,false,false);scout._process(1./FPS)
			frame(Vector3(4.15-3.96*u,.86,z+6.5+u*.8),Vector3(0,1.05,z),25.8)
		"volley":
			for i in 3:
				var thrower=cast[i]
				var side: int=[0,-1,1][i]
				var timer: float =t-[.60,1.14,1.58][i]
				thrower.position=Vector3(side*1.81,0,-abs(side)*1.63)
				thrower.set_motion(0 if timer>=0 else 2.25,timer>=0 and timer<.82,timer>=.82 and timer<1.14)
				thrower._process(1./FPS)
				var flight:=timer-.82
				var ball:=missiles[i]
				ball.visible=flight>=0 and flight<.71
				if ball.visible:
					if not ball.has_meta("release"): ball.set_meta("release",thrower.release_position())
					var start: Vector3=ball.get_meta("release")
					var aim:=Vector3(-.4+.85*i,1.3,6.65)
					var velocity: Vector3=(aim-start).normalized()*13.5+Vector3.UP*1.42
					ball.position=start+velocity*flight+Vector3.DOWN*4.9*flight*flight
			frame(Vector3(-.42+u*.8,1.21,6.55-.92*u),Vector3(.02,1.08,0),28.6)
	for i in snowfall.size():
		var p:=snowfall[i]
		p.y=fposmod(p.y-t*(.75+.31*sin(i*2.4)),7)
		p.x+=t*.17+sin(i+t*1.14)*.25
		flakes.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(.52+.4*absf(sin(i*1.23)))),p))
