extends "res://tests/test_flying_ai.gd"
## Isolated fixed-camera rendering workload; never reads or writes a player save.
## Run without --headless for GPU/frame measurements, -- --baseline before edits.
func run() -> void:
	OS.low_processor_usage_mode=false
	root.mode=Window.MODE_WINDOWED
	await process_frame
	await process_frame
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	root.size=Vector2i(1280,720)
	var game:=Game.new(); root.add_child(game)
	var camera:=Camera3D.new(); game.add_child(camera)
	camera.position=Vector3(0,23,48); camera.look_at(Vector3(0,9,0)); camera.current=true
	var light:=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-60,-20,0); game.add_child(light)
	var actors: Array[Node3D]=[]
	var mesh_counts: Dictionary={}
	var builder=preload("res://scripts/weapon_model_builder.gd").new()
	var start_build:=Time.get_ticks_usec()
	for kind in ["angel","santa"]:
		var count:=32 if kind=="angel" else 16
		for i in count:
			var actor=flyer(game,kind,Vector3((i%8-3.5)*5,9 if kind=="angel" else 15,(i/8)*6-10))
			actor.set_meta("seasonal_discovery_announced",true)
			actor.flight_motion_speed=4; actor.update_flight_visual()
			actors.append(actor)
			mesh_counts[kind]=builder._count_meshes(actor.model)
	var build_ms:=(Time.get_ticks_usec()-start_build)/1000.0
	await physics_frame; await physics_frame
	var start:=Time.get_ticks_msec(); var previous:=Time.get_ticks_usec()
	var frames: Array[float]=[]
	while Time.get_ticks_msec()-start<6000:
		await process_frame
		var now:=Time.get_ticks_usec()
		if Time.get_ticks_msec()-start>1500: frames.append((now-previous)/1000.0)
		previous=now
	var draw_calls:=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var cpu_start:=Time.get_ticks_usec()
	for tick in 60:
		for actor in actors: actor._physics_process(1.0/60.0)
	var physics_ms:=(Time.get_ticks_usec()-cpu_start)/1000.0/60.0
	var total:=0.0
	for ms in frames: total+=ms
	frames.sort()
	var result:={"display":DisplayServer.get_name(),"renderer":RenderingServer.get_video_adapter_name(),"angels":32,"santas":16,"mesh_instances_per_actor":mesh_counts,"draw_calls":draw_calls,"build_ms":build_ms,"physics_ms_per_48_actors":physics_ms,"frames":frames.size(),"mean_fps":1000.0/(total/maxi(1,frames.size())),"p95_ms":frames[int(frames.size()*.95)]}
	print(JSON.stringify(result))
	var label:="baseline" if OS.get_cmdline_user_args().has("--baseline") else "optimized"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/flyer-performance"))
	var file:=FileAccess.open("res://qa/flyer-performance/"+label+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"  ")); file.close()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/flyer-performance/"+label+".png")
	game.queue_free(); await process_frame; await process_frame; quit()
