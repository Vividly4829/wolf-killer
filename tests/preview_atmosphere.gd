extends SceneTree
## Native static-world atmosphere review. No game, soundscape or save profile.
const World = preload("res://scripts/island_world.gd")
const CASES := [
	{"name":"11_winter_dusk","season":3,"hour":17,"weather":"clear","eye":Vector3(9,5.5,11),"target":Vector3(-6,5.8,2)},
	{"name":"12_autumn_inlet","season":2,"hour":7,"weather":"clear","eye":Vector3(0,4,17),"target":Vector3(-60,11,23)},
	{"name":"01_autumn_day","season":2,"hour":12,"weather":"clear","eye":Vector3(0,4,17),"target":Vector3(-64,8,24)},
	{"name":"02_winter_day","season":3,"hour":12,"weather":"clear","eye":Vector3(9,5.5,11),"target":Vector3(-6,5.8,2)},
	{"name":"03_winter_night","season":3,"hour":0,"weather":"clear","eye":Vector3(9,5.5,11),"target":Vector3(-6,5.8,2)},
	{"name":"04_northern_lights","season":3,"hour":0,"weather":"aurora","eye":Vector3(6,5,-25),"target":Vector3(6,25,-160)},
	{"name":"05_summer_coast","season":1,"hour":12,"weather":"clear","eye":Vector3(12,14,-56),"target":Vector3(11,14,-174)},
	{"name":"06_overcast_coast","season":2,"hour":14,"weather":"overcast","eye":Vector3(12,14,-56),"target":Vector3(11,14,-174)},
]
class PreviewGame extends Node3D:
	var player: Node3D
	var mode:="preview"
var directory:="res://qa/atmosphere/before"
var trees_only:=false
var old_crowns:=false
var rally_only:=false
var no_canopies:=false
func _initialize() -> void: call_deferred("run")
func run() -> void:
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_args().has("--fixed-fps"):
		push_error("Atmosphere capture requires native rendering and real time"); quit(1); return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="): directory=arg.trim_prefix("--output=")
		if arg=="--trees": trees_only=true
		if arg=="--old-crowns": old_crowns=true
		if arg=="--rally": rally_only=true
		if arg=="--no-canopies": no_canopies=true
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1280,720); root.content_scale_size=root.size
	root.title="Wolf Island — atmosphere review"
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0; OS.low_processor_usage_mode=false
	var game:=PreviewGame.new(); root.add_child(game)
	game.player=Node3D.new(); game.add_child(game.player)
	var world:=World.new(); game.add_child(world)
	if old_crowns:
		# Read the pre-build QA copy directly: never swap production assets while
		# another test/game is using them, and no import of QA files is required.
		var document:=GLTFDocument.new(); var state:=GLTFState.new()
		var error:=document.append_from_file(ProjectSettings.globalize_path("res://qa/landscape/surroundings-before.glb"),state)
		if error!=OK: push_error("Missing pre-build foliage capture"); quit(1); return
		world.surroundings.queue_free()
		var original: Node3D=document.generate_scene(state)
		world._prepare_surroundings(original,world._surface_material(true),world._surface_material(false))
		world.add_child(original); world.surroundings=original
	var camera:=Camera3D.new(); camera.fov=78; camera.far=900; camera.near=.035
	game.add_child(camera); camera.current=true
	world.weather.set_process(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory))
	var results: Dictionary={"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"native_resolution":[1280,720],"vsync":false,"scene_only":true,"views":[]}
	var scenes: Array=CASES if not trees_only else [{"name":"07_forest_close","season":1,"hour":12,"weather":"clear","eye":Vector3(-28,4,35),"target":Vector3(-41,8,23)}]
	if rally_only:
		var eye: Vector3=world.exterior_rally_point+Vector3.UP*1.65
		scenes=[{"name":"08_rally_autumn","season":2,"hour":12,"weather":"clear","eye":eye,"target":eye+Vector3(10,0,-5)}, {"name":"09_rally_summer","season":1,"hour":12,"weather":"clear","eye":eye,"target":eye+Vector3(10,0,-5)}, {"name":"10_rally_winter","season":3,"hour":12,"weather":"clear","eye":eye,"target":eye+Vector3(10,0,-5)}]
	var subjects: Array[Node3D]=[]
	if "--predators" in OS.get_cmdline_user_args():
		var origin: Vector3=world.exterior_rally_point
		var eye:=origin+Vector3.UP*1.22+Vector3(3.27,0,2.18)
		var target:=origin+Vector3.UP*1.03
		scenes=[{"name":"13_wolf","season":3,"hour":17,"weather":"clear","eye":eye,"target":target},{"name":"14_bear","season":3,"hour":12,"weather":"clear","eye":eye,"target":target}]
		var wolf:=preload("res://scripts/wolf.gd").new()
		wolf.process_mode=Node.PROCESS_MODE_DISABLED
		game.add_child(wolf);wolf.configure(game,world.wolf_nav,1,451)
		wolf._time=.4;wolf._animate(0.,false)
		var bear:=preload("res://scripts/animal_visual.gd").new()
		game.add_child(bear);bear.build(null,"armoured_polar_bear")
		for frame in 12:bear.update_motion(0.,frame/30.,false,true)
		subjects.assign([wolf,bear])
		for actor in subjects:
			actor.position=origin;actor.rotation.y=.44
		camera.fov=43.
	for scene: Dictionary in scenes:
		for index in subjects.size():subjects[index].visible=scene==scenes[index]
		camera.position=scene.eye; camera.look_at(scene.target); game.player.position=camera.position
		world.weather.season=scene.season; world.weather.hour=scene.hour; world.weather.condition=scene.weather
		world.weather.encounter_weather=""; world.weather.blood_moon=false; world.weather.aurora_phase=1.25; world.weather.apply()
		if no_canopies:
			for batch in world.leaf_batches: batch.visible=false
		await create_timer(.65).timeout
		await RenderingServer.frame_post_draw
		var path:=directory.path_join(scene.name+".png")
		var status:=root.get_texture().get_image().save_png(ProjectSettings.globalize_path(path))
		if status!=OK: push_error("Cannot save "+path); quit(1); return
		var samples: Array[float]=[]
		var start:=Time.get_ticks_usec(); var previous:=start
		while Time.get_ticks_usec()-start<2000000:
			await process_frame
			var now:=Time.get_ticks_usec(); samples.append((now-previous)/1000.0); previous=now
		var duration:=float(previous-start)/1000000.0
		samples.sort()
		results.views.append({"name":scene.name,"fps":samples.size()/duration,"p50_ms":samples[samples.size()/2],"p95_ms":samples[int(samples.size()*.95)],"p99_ms":samples[int(samples.size()*.99)],"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"primitives":Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),"image":path})
		print("ATMOSPHERE_VIEW ",scene.name," fps=",samples.size()/duration)
	var output:=FileAccess.open(directory.path_join("metrics.json"),FileAccess.WRITE)
	output.store_string(JSON.stringify(results,"\t")); output.close()
	game.queue_free(); await process_frame
	print("ATMOSPHERE_COMPLETE ",directory)
	quit()
