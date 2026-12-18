extends "res://tests/film_winter_hunt.gd"
## Native rendered turn and tracking passes on the in-game equine skeletons.
func run() -> void:
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(960,540)
	rng.seed=19881
	view=SubViewport.new()
	view.size=Vector2i(960,540)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	view.msaa_3d=Viewport.MSAA_4X
	view.mesh_lod_threshold=.6
	root.add_child(view)
	stage=Node3D.new()
	view.add_child(stage)
	camera=Camera3D.new()
	stage.add_child(camera)
	camera.current=true
	set_scenery()
	env.fog_density=.026
	lights.rotation_degrees=Vector3(-35,40,0)
	lights.light_energy=.74
	lights.directional_shadow_max_distance=13
	for batch_node in stage.get_children():
		if batch_node is MultiMeshInstance3D: batch_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var args:=OS.get_cmdline_user_args()
	for kind in ["horse","unicorn"]:
		var actor=preload("res://scripts/horse_model.gd").new() if kind=="horse" else preload("res://scripts/unicorn_model.gd").new()
		add_actor(actor)
		var folder: String="res://qa/realism/steeds/"+kind
		DirAccess.make_dir_recursive_absolute(folder)
		var mesh: Mesh=actor.find_children("*","MeshInstance3D",true,false)[0].mesh
		var tris:=0
		for i in mesh.get_surface_count(): tris+=mesh.surface_get_array_index_len(i)/3
		print(kind," faces ",tris," rest ",actor.rests.UpperLeg_LF)
		for tick in 120:
			if "--proof" in args and tick not in [0,20,45,60,80,106]: continue
			var time:=tick/30.0
			var running:=tick>=60
			var speed:=8.4 if running else 1.65
			var z:=speed*(fmod(time,2.)-1.)
			actor.position.z=z
			actor.capture_pose(time,speed,"gallop" if running else "walk")
			var angle: float=1.58-.39*(time-2.) if running else .65+.49*time
			frame(Vector3(sin(angle)*6.5,1.34,z+cos(angle)*6.5),Vector3(0,1.43,z),30.)
			if "--proof" in args and tick==20:
				frame(Vector3(2.76,2.35,z+2.79),Vector3(0,2.28,z+1.12),30.)
			await process_frame
			await RenderingServer.frame_post_draw
			if view.get_texture().get_image().save_png(folder.path_join("%03d.png"%tick))!=OK: quit(1);return
		actor.free()
		cast.clear()
	view.queue_free()
	await process_frame
	quit()
