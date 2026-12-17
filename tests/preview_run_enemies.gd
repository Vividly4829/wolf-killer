extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1280,900)
	var scene:=Node3D.new(); root.add_child(scene)
	var environment:=WorldEnvironment.new(); environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR; environment.environment.background_color=Color("17252a")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("bbd5e0"); environment.environment.ambient_light_energy=.55; scene.add_child(environment)
	var sun:=DirectionalLight3D.new(); scene.add_child(sun); sun.rotation_degrees=Vector3(-25,-20,0); sun.light_energy=1.6
	var fill:=DirectionalLight3D.new(); scene.add_child(fill); fill.rotation_degrees=Vector3(-15,145,0); fill.light_energy=.75
	var ground:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(200,200); ground.mesh=plane
	var ground_material:=StandardMaterial3D.new(); ground_material.albedo_color=Color("303c32"); ground.material_override=ground_material; scene.add_child(ground)
	var rider=preload("res://scripts/headless_horseman_model.gd").new(); scene.add_child(rider)
	rider.position=Vector3(-1.1,0,0); rider.rotation.y=PI+.65
	rider.set_motion(0,false,false,true); rider._process(.05); rider.set_process(false)
	var gringe=preload("res://scripts/gringe_model.gd").new(); scene.add_child(gringe)
	gringe.position=Vector3(1.4,0,.2); gringe.rotation.y=PI-.20
	gringe.set_motion(0,false,false,false); gringe._process(.05); gringe.set_process(false)
	var camera:=Camera3D.new(); scene.add_child(camera); camera.position=Vector3(.2,3.2,8.3); camera.look_at(Vector3(0,1.4,0)); camera.fov=39
	var label:=Label.new(); label.text="HEADLESS HORSEMAN  /  GRINGE ARMY"; label.position=Vector2(40,35); label.add_theme_font_size_override("font_size",28); root.add_child(label)
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://qa/run-update")
	root.get_texture().get_image().save_png("res://qa/run-update/new-enemies.png")
	print("Saved qa/run-update/new-enemies.png"); quit()
