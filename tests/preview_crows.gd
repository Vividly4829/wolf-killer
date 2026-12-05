extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1440,900)
	var scene:=Node3D.new(); root.add_child(scene)
	var environment:=WorldEnvironment.new(); environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR; environment.environment.background_color=Color("728993")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("bdd4e7"); environment.environment.ambient_light_energy=.65; scene.add_child(environment)
	var sun:=DirectionalLight3D.new(); scene.add_child(sun); sun.rotation_degrees=Vector3(-30,-40,0); sun.light_energy=2
	var fill:=DirectionalLight3D.new(); scene.add_child(fill); fill.rotation_degrees=Vector3(-15,145,0); fill.light_energy=1.0
	for i in 5:
		var crow=preload("res://scripts/crow_model.gd").new(); scene.add_child(crow)
		crow.position=[Vector3(0,0,1),Vector3(-1.7,1.0,-1.7),Vector3(1.9,.7,-1.5),Vector3(-2,.2,-3.3),Vector3(.7,1.8,-3.2)][i]
		crow.rotation_degrees.y=-15+i*8
		crow.set_flight_pose("windup" if i==0 else "orbit",i*.09)
		crow.set_process(false)
	var camera:=Camera3D.new(); scene.add_child(camera); camera.position=Vector3(1.4,2.5,7.5); camera.look_at(Vector3(0,.85,-.6)); camera.fov=43
	var label:=Label.new(); label.text="RED-EYED CROW FLOCK"; label.position=Vector2(40,35); label.add_theme_font_size_override("font_size",30); root.add_child(label)
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://qa/crow-update")
	root.get_texture().get_image().save_png("res://qa/crow-update/crow-flock.png")
	print("Saved qa/crow-update/crow-flock.png"); quit()
