extends SceneTree
var stage: Node3D
var camera: Camera3D
func _initialize() -> void: call_deferred("run")
func text_at(point: Vector3,text: String) -> void:
	var label:=Label3D.new(); label.text=text; label.position=point; label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size=42; label.pixel_size=.006; label.outline_size=8; label.modulate=Color("f6e5c7"); stage.add_child(label)
func run() -> void:
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1600,900)
	stage=Node3D.new(); root.add_child(stage)
	var atmosphere:=WorldEnvironment.new(); atmosphere.environment=Environment.new()
	atmosphere.environment.background_mode=Environment.BG_COLOR; atmosphere.environment.background_color=Color("19232e")
	atmosphere.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.environment.ambient_light_color=Color("c6d9e5"); atmosphere.environment.ambient_light_energy=.75; stage.add_child(atmosphere)
	var sun:=DirectionalLight3D.new(); stage.add_child(sun); sun.rotation_degrees=Vector3(-45,-30,0); sun.light_energy=2; sun.shadow_enabled=true
	var fill:=DirectionalLight3D.new(); stage.add_child(fill); fill.rotation_degrees=Vector3(-25,130,0); fill.light_energy=.75
	var ground:=MeshInstance3D.new(); var plane:=PlaneMesh.new(); plane.size=Vector2(80,80); ground.mesh=plane
	var mat:=StandardMaterial3D.new(); mat.albedo_color=Color("384d4d"); mat.roughness=1; ground.material_override=mat; stage.add_child(ground)
	camera=Camera3D.new(); stage.add_child(camera); camera.current=true; camera.fov=37
	var figures: Array[Node3D]=[]
	for i in 4:
		var species: String=["sinterklaas","piet","zombie","troll"][i]
		var visual=preload("res://scripts/seasonal_enemy_model.gd").new(); visual.species=species; stage.add_child(visual)
		visual.position=Vector3(-4.5+i*3,0,0); visual.rotation_degrees.y=-12
		if species=="troll": visual.scale=Vector3.ONE*1.45
		visual.set_motion(0,false,false,false); figures.append(visual)
		text_at(visual.position+Vector3(0,3.0,0),species.to_upper())
	camera.position=Vector3(2.0,3.6,-16); camera.look_at(Vector3(0,1.15,0))
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://qa/seasonal-update")
	root.get_texture().get_image().save_png("res://qa/seasonal-update/enemy-lineup.png")
	for visual in figures: visual.queue_free()
	for label in stage.find_children("*","Label3D",true,false): label.queue_free()
	var santa=preload("res://scripts/seasonal_enemy_model.gd").new(); santa.species="santa"; stage.add_child(santa); santa.position.y=1.1
	santa.set_motion(2,false,true,false)
	camera.position=Vector3(6,4.6,-9); camera.look_at(Vector3(0,1.8,-1.5)); camera.fov=42
	text_at(Vector3(0,.35,-1.5),"SANTA'S FLYING SLEIGH")
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/seasonal-update/santa-sleigh.png")
	print("Saved qa/seasonal-update/enemy-lineup.png and santa-sleigh.png")
	quit()
