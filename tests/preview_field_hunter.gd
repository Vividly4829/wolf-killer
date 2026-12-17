extends SceneTree
const Hunter=preload("res://scripts/field_character.gd")
func _initialize() -> void: call_deferred("run")
func run() -> void:
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1440,900)
	root.msaa_3d=Viewport.MSAA_4X
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("314457")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("bbd3de")
	env.ambient_light_energy=.48
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	world.environment=env
	root.add_child(world)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-32,154,0)
	key.light_color=Color("fff0ce")
	key.light_energy=.90
	key.shadow_enabled=true
	root.add_child(key)
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.current=true
	var floor_mesh:=MeshInstance3D.new()
	var panel:=BoxMesh.new()
	panel.size=Vector3(8,.05,5)
	floor_mesh.mesh=panel
	floor_mesh.position.y=-.025
	root.add_child(floor_mesh)
	var models: Array[Node3D]=[]
	for i in 4:
		var character=Hunter.new()
		character.player_slot=i+1
		character.coat_color=[Color("53675d"),Color("815b38"),Color("314968"),Color("7d4540")][i]
		character.position.x=(1.5-i)*1.32
		character.rotation.y=[-.38,.10,-.42,.8][i]
		root.add_child(character)
		character.set_process(false)
		character.set_motion(2.5 if i in [0,2] else 0,i==3,false,false)
		for tick in 16+i*7: character._process(1.0/60)
		models.append(character)
	camera.position=Vector3(0,1.48,-5.1)
	camera.fov=43
	camera.look_at(Vector3(0,1,0))
	await capture("hunters")
	camera.position=Vector3(.75,1.64,-1.2)
	camera.look_at(Vector3(.66,1.51,0))
	camera.fov=34
	await capture("portrait")
	for entry in models: entry.free()
	for i in 4:
		var actor=load("res://scripts/"+["snowman","gringe","pumpkin_man","seasonal_enemy"][i]+"_model.gd").new()
		actor.position.x=(1.5-i)*1.45
		actor.rotation.y=[PI+.18,-.2,.18,.4][i]
		root.add_child(actor)
		actor.set_process(false)
		actor.set_motion(1.4,false,false,false)
		for tick in 14+i*6: actor._process(1.0/60)
	camera.position=Vector3(0,1.36,-5.55)
	camera.look_at(Vector3(0,1,0))
	camera.fov=43
	await capture("festival")
	var held=preload("res://scripts/weapon_visual.gd").new()
	camera.add_child(held)
	held.build(0)
	held.position=Vector3(.26,-.24,-.54)
	held.flash()
	await create_timer(.21).timeout
	await capture("mist")
	quit()
func capture(label:String) -> void:
	DirAccess.make_dir_recursive_absolute("res://qa/overhaul")
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/overhaul/"+label+".png")
