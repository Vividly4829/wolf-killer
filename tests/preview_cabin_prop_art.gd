extends SceneTree
func _initialize() -> void:call_deferred("run")
func run() -> void:
	DirAccess.make_dir_recursive_absolute("res://qa/armory-art")
	root.size=Vector2i(1200,900);root.content_scale_size=root.size
	var world:=Node3D.new();root.add_child(world)
	var env:=WorldEnvironment.new();world.add_child(env);env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("253137")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color("c2d0dc");env.environment.ambient_light_energy=.5
	for info in [[Vector3(-45,-30,0),1.1],[Vector3(-20,120,0),.45]]:
		var light:=DirectionalLight3D.new();world.add_child(light);light.rotation_degrees=info[0];light.light_energy=info[1]
	var table: Node3D=preload("res://assets/models/props/supply_table.glb").instantiate();world.add_child(table)
	for part in table.find_children("*","MeshInstance3D",true,false):
		for surface in part.mesh.get_surface_count():
			var material: Material=part.mesh.surface_get_material(surface)
			if material is StandardMaterial3D and material.resource_name.begins_with("armory_"):part.mesh.surface_set_material(surface,preload("res://scripts/weapon_model_builder.gd")._finished_material(material))
	var coffee: Node3D=preload("res://assets/models/props/coffee_set.glb").instantiate();world.add_child(coffee);coffee.position=Vector3(.30,.116,.05)
	var item: Dictionary=preload("res://scripts/weapon_model_builder.gd").new().build(18);table.add_child(item.root);item.root.position=Vector3(-.13,.08,.02);item.root.rotation=Vector3(PI/2,.3,0)
	var camera:=Camera3D.new();world.add_child(camera);camera.current=true;camera.position=Vector3(1.15,.73,1.2);camera.look_at(Vector3(0,-.08,0));camera.fov=48
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/armory-art/supply-table.png")
	camera.position=Vector3(.52,.32,.34);camera.look_at(coffee.position);camera.fov=48
	await process_frame;await process_frame;await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/armory-art/coffee-set.png")
	print("CABIN_PROP_PREVIEW_COMPLETE");quit()
