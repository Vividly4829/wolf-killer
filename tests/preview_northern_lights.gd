extends SceneTree
## Deterministic OpenGL sky review; full-world integration has a separate fixture.
class PreviewWorld extends Node3D:
	var sun: DirectionalLight3D
	var leaf_batches: Array=[]
	func is_safe_position(_point: Vector3) -> bool: return false
class PreviewGame extends Node3D:
	var player: Node3D

func _initialize() -> void: call_deferred("run")

func run() -> void:
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(1280,720); root.content_scale_size=Vector2i(1280,720)
	var game:=PreviewGame.new(); root.add_child(game)
	game.player=Node3D.new(); game.add_child(game.player)
	var world:=PreviewWorld.new(); game.add_child(world)
	var atmosphere:=WorldEnvironment.new(); atmosphere.name="CoastalAtmosphere"
	var env:=Environment.new(); atmosphere.environment=env
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	var material:=ShaderMaterial.new(); material.shader=load("res://assets/environment/autumn_sky.gdshader")
	env.sky.sky_material=material
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	world.add_child(atmosphere)
	world.sun=DirectionalLight3D.new(); world.add_child(world.sun)
	var weather=load("res://scripts/wake_weather.gd").new(); weather.world=world; world.add_child(weather)
	weather.set_process(false); weather.condition="aurora"; weather.hour=22; weather.blood_moon=false
	var camera:=Camera3D.new(); world.add_child(camera)
	camera.current=true; camera.fov=90; camera.position=Vector3(0,3,0)
	camera.look_at(camera.position+Vector3(0,.35,-1))
	DirAccess.make_dir_recursive_absolute("res://qa/northern-lights")
	for phase in [0.0,1.25]:
		weather.aurora_phase=phase; weather.apply()
		await process_frame; await process_frame; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/northern-lights/sky-%.2f.png"%phase)
	print("NORTHERN_LIGHTS_PREVIEW_COMPLETE")
	game.queue_free(); await process_frame
	quit()
