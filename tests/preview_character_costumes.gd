extends SceneTree
var stage: Node3D
var camera: Camera3D
var models: Array[Node3D]=[]
func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1700,1100)
	stage=Node3D.new(); root.add_child(stage)
	var environment:=WorldEnvironment.new(); environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR; environment.environment.background_color=Color("25313c")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("c7d4df"); environment.environment.ambient_light_energy=.62
	stage.add_child(environment)
	var sun:=DirectionalLight3D.new(); stage.add_child(sun); sun.rotation_degrees=Vector3(-38,-35,0); sun.light_energy=1.25; sun.shadow_enabled=true
	var fill:=DirectionalLight3D.new(); stage.add_child(fill); fill.rotation_degrees=Vector3(-12,140,0); fill.light_color=Color("91b3d4"); fill.light_energy=.45
	var floor:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(40,40); floor.mesh=plane
	var floor_mat:=StandardMaterial3D.new(); floor_mat.albedo_color=Color("73766e"); floor_mat.roughness=.95; floor.material_override=floor_mat; stage.add_child(floor)
	camera=Camera3D.new(); stage.add_child(camera); camera.current=true
	for batch in 3:
		for item in models:item.free()
		models.clear()
		for i in 4:
			var visual: Node3D
			if batch==0:
				visual=load("res://scripts/"+["field_character","legionary_model","musketeer_model","period_soldier_model"][i]+".gd").new()
				visual.coat_color=[Color("4d6256"),Color("743c35"),Color("243d58"),Color("63695f")][i]
				if i==0:visual.player_slot=1
				if i==3:visual.faction="nazi"
			elif batch==1:
				visual=preload("res://scripts/seasonal_enemy_model.gd").new(); visual.species=["sinterklaas","piet","zombie","troll"][i]
			else:
				visual=load("res://scripts/"+["snowman_model","gringe_model","pumpkin_man_model","creeper_model"][i]+".gd").new()
			visual.position=Vector3((i-1.5)*1.38,0,0); visual.rotation.y=.22
			if batch==2 and i in [0,3]:visual.rotation.y=PI+.22
			stage.add_child(visual); visual.set_process(false); visual.set_motion(0,false,false,false)
			visual._process(.02); models.append(visual)
		camera.position=Vector3(.15,1.75,-6.5); camera.fov=43; camera.look_at(Vector3(0,1.05,0))
		await capture(["military","seasonal","woodland"][batch])
		if batch==0:
			camera.position=models[1].position+Vector3(.8,1.55,-1.7); camera.fov=44; camera.look_at(models[1].position+Vector3(0,1.25,0))
			await capture("roman-detail")
			camera.position=models[0].position+Vector3(.43,1.66,-.95); camera.fov=40; camera.look_at(models[0].position+Vector3(0,1.58,0))
			await capture("portrait-detail")
			models[0]._blink_wait=0;models[0]._tick_blink(.09)
			await capture("portrait-blink")
	for item in models:item.free()
	models.clear()
	var rider:=preload("res://scripts/headless_horseman_model.gd").new();stage.add_child(rider);rider.set_process(false);rider.set_motion(0,false,false,false);rider._process(.02)
	camera.position=Vector3(3.3,2.65,-4.7);camera.fov=43;camera.look_at(Vector3(0,1.55,0))
	await capture("horseman")
	camera.position=Vector3(.95,2.95,-2.05);camera.fov=44;camera.look_at(Vector3(0,2.27,0))
	await capture("horseman-armor")
	print("Saved qa/overhaul/characters/*.png")
	quit()
func capture(label: String) -> void:
	DirAccess.make_dir_recursive_absolute("res://qa/overhaul/characters")
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/overhaul/characters/"+label+".png")
