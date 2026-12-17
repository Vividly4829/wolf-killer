extends SceneTree
## Native renderer contact sheets and close-ups; no game, profiles or audio.
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var baseline:=OS.get_cmdline_user_args().has("--baseline")
	preload("res://scripts/weapon_model_builder.gd").use_authored_art=not baseline
	var prefix:="baseline" if baseline else "finished"
	DirAccess.make_dir_recursive_absolute("res://qa/armory-art")
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(640,400); root.content_scale_size=Vector2i(640,400)
	var studio:=Node3D.new(); root.add_child(studio)
	var env:=WorldEnvironment.new(); studio.add_child(env); env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("232b2c")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("a7beca");env.environment.ambient_light_energy=.35
	var sky:=Sky.new();var sky_mat:=ProceduralSkyMaterial.new();sky.sky_material=sky_mat;env.environment.sky=sky
	sky_mat.sky_top_color=Color("9ab3c9");sky_mat.sky_horizon_color=Color("e5e1d5");sky_mat.ground_bottom_color=Color("303635");sky_mat.ground_horizon_color=Color("949996")
	env.environment.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	for settings in [[Vector3(-35,-30,0),1.25,Color("ffe7c9")],[Vector3(10,140,0),.5,Color("b9d7ee")]]:
		var light:=DirectionalLight3D.new();studio.add_child(light);light.rotation_degrees=settings[0];light.light_energy=settings[1];light.light_color=settings[2]
	var camera:=Camera3D.new();studio.add_child(camera);camera.current=true;camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.position=Vector3(0,0,4)
	var layer:=CanvasLayer.new();root.add_child(layer);var label:=Label.new();layer.add_child(label);label.position=Vector2(18,372);label.add_theme_font_size_override("font_size",16)
	for page in 4:
		var sheet:=Image.create(2560,1200,false,Image.FORMAT_RGBA8);sheet.fill(Color("232b2c"))
		for cell in 12:
			var index:=page*12+cell
			if index>=38:break
			var visual=preload("res://scripts/weapon_visual.gd").new();studio.add_child(visual);visual.build(index);visual.set_inspection_mode(true);visual.set_process(false)
			visual.rotation=Vector3(.1,1.08 if index not in [3,21,22,23] else .58,-.08)
			var box: AABB=visual.transform*visual.get_model_bounds();visual.position=-box.get_center();camera.size=maxf(box.size.y,box.size.x/1.6)*1.25
			label.text="%02d  %s"%[index,preload("res://scripts/weapon_catalog.gd").WEAPONS[index].name]
			await process_frame;await process_frame;await RenderingServer.frame_post_draw
			var shot:=root.get_texture().get_image();sheet.blit_rect(shot,Rect2i(0,0,640,400),Vector2i(cell%4*640,cell/4*400))
			if index in [0,7,21,33]: shot.save_png("res://qa/armory-art/%s-item-%02d.png"%[prefix,index])
			visual.free()
		sheet.save_png("res://qa/armory-art/%s-sheet-%d.png"%[prefix,page])
	root.size=Vector2i(1280,800);root.content_scale_size=Vector2i(1280,800);label.hide()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE;camera.position=Vector3.ZERO;camera.fov=60
	for index in [0,7,21,33]:
		var visual=preload("res://scripts/weapon_visual.gd").new();studio.add_child(visual);visual.build(index);visual.set_process(false)
		visual.position=Vector3(.23,-.22,-.38);visual.rotation=Vector3(.08,-.1,-.08)
		if index==21: visual.position=Vector3(.25,-.18,-.45)
		await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/armory-art/%s-first-person-%02d.png"%[prefix,index]);visual.free()
	print("ARMORY_FINISH_PREVIEW ",prefix);quit()
