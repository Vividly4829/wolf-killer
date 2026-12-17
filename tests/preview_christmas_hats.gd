extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1280,800)
	var stage:=Node3D.new(); root.add_child(stage)
	var env:=WorldEnvironment.new(); env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR; env.environment.background_color=Color("182b32")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color=Color("d0dbe2"); env.environment.ambient_light_energy=.65; stage.add_child(env)
	var light:=DirectionalLight3D.new(); stage.add_child(light); light.rotation_degrees=Vector3(-30,-35,0); light.light_energy=1.3
	for slot in range(1,5):
		var model=preload("res://scripts/field_character.gd").new(); model.player_slot=slot
		model.beast=slot==4; model.coat_color=Color("52675c") if slot%2 else Color("876449")
		stage.add_child(model); model.position.x=(slot-2.5)*1.05; model.rotation.y=PI
		model.set_process(false)
		var label:=Label3D.new(); label.text="P%d / %s"%[slot,preload("res://scripts/christmas_hat.gd").COLOR_NAMES[slot-1]]
		label.position=Vector3(model.position.x,-.15,0); label.font_size=40; label.pixel_size=.003; label.billboard=BaseMaterial3D.BILLBOARD_ENABLED; stage.add_child(label)
	var camera:=Camera3D.new(); stage.add_child(camera); camera.position=Vector3(0,1.3,6.8); camera.look_at(Vector3(0,1.05,0)); camera.fov=36
	var title:=Label.new(); title.text="PLAYER CHRISTMAS HATS  /  LOCAL + ONLINE"; title.position=Vector2(35,30); title.add_theme_font_size_override("font_size",26); root.add_child(title)
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://qa/holiday-coop")
	root.get_texture().get_image().save_png("res://qa/holiday-coop/christmas-hats.png")
	quit()
