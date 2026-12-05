extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1440,1000)
	var scene:=Node3D.new(); root.add_child(scene)
	var environment:=WorldEnvironment.new(); environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR; environment.environment.background_color=Color("192d34")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("bbd5e0"); environment.environment.ambient_light_energy=.55; scene.add_child(environment)
	var sun:=DirectionalLight3D.new(); scene.add_child(sun); sun.rotation_degrees=Vector3(-25,-20,0); sun.light_energy=1.6
	var fill:=DirectionalLight3D.new(); scene.add_child(fill); fill.rotation_degrees=Vector3(-15,145,0); fill.light_energy=.75
	var ground:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(200,200); ground.mesh=plane
	var ground_material:=StandardMaterial3D.new(); ground_material.albedo_color=Color("303c32"); ground.material_override=ground_material; scene.add_child(ground)
	for i in 3:
		var actor=preload("res://scripts/creeper_model.gd").new(); scene.add_child(actor)
		actor.position=Vector3((i-1)*1.5,0,0)
		actor.rotation.y=[-.25,.35,-.3][i]
		actor.set_motion(1.9 if i==0 else 0.0)
		actor._process(.15)
		actor.set_fuse("idle" if i==0 else "fusing",0.0 if i==0 else .22 if i==1 else .91)
		actor.set_process(false)
	var camera:=Camera3D.new(); scene.add_child(camera); camera.position=Vector3(.4,2.4,7.8); camera.look_at(Vector3(0,1.05,0)); camera.fov=36
	var label:=Label.new(); label.text="CREEPER  /  APPROACH · HISSING · WHITE FLASH"; label.position=Vector2(40,35); label.add_theme_font_size_override("font_size",28); root.add_child(label)
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://qa/creeper-update")
	root.get_texture().get_image().save_png("res://qa/creeper-update/creeper.png")
	print("Saved qa/creeper-update/creeper.png"); quit()
