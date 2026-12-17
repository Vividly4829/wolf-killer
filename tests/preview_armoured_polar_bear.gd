extends "res://tests/test_pumpkin_man.gd"
func run() -> void:
	if DisplayServer.get_name()=="headless": quit(2); return
	var game:=Game.new(); root.add_child(game)
	var environment:=WorldEnvironment.new(); var settings:=Environment.new()
	settings.background_mode=Environment.BG_COLOR; settings.background_color=Color("203345")
	settings.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; settings.ambient_light_color=Color("b9cfe1"); settings.ambient_light_energy=.75
	environment.environment=settings; game.add_child(environment)
	var light:=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-38,-35,0); light.light_energy=2.2; game.add_child(light)
	var floor:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(20,20)
	floor.mesh=plane; var ground:=StandardMaterial3D.new(); ground.albedo_color=Color("8399a6"); ground.roughness=.9
	floor.material_override=ground; game.add_child(floor)
	var actor=preload("res://scripts/armoured_polar_bear.gd").new(); actor.game=game; game.add_child(actor)
	actor.set_physics_process(false)
	var camera:=Camera3D.new(); game.add_child(camera); camera.position=Vector3(4.2,2.65,4.8)
	camera.look_at(Vector3(0,1,.2)); camera.fov=42; camera.current=true
	var layer:=CanvasLayer.new(); root.add_child(layer)
	var title:=Label.new(); title.text="ARMOURED POLAR BEAR"; title.position=Vector2(35,30); title.add_theme_font_size_override("font_size",32); layer.add_child(title)
	var caption:=Label.new(); caption.text="White fur • steel body plates • exposed head, legs and rear"; caption.position=Vector2(35,76); caption.add_theme_font_size_override("font_size",19); layer.add_child(caption)
	await process_frame; await process_frame; await create_timer(.3).timeout; await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/run-update"))
	root.get_texture().get_image().save_png("res://qa/run-update/armoured-polar-bear.png")
	print("POLAR_PREVIEW saved qa/run-update/armoured-polar-bear.png")
	game.queue_free(); layer.queue_free(); await process_frame; quit()
