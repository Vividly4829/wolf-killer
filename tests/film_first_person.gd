extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=preload("res://scripts/main.gd").new()
	game.progress.transient=true
	root.add_child(game)
	game.start_free_play()
	game.set_process(false)
	game.supernatural.set_process(false)
	game.hud.hide()
	game.world.weather.hour=13
	game.world.weather.condition="clear"
	game.world.weather.apply()
	var player=game.player
	player.set_physics_process(false)
	player.position=game.world.exterior_rally_point
	player.yaw=1.3
	player.pitch=0
	player._update_rotation()
	root.mode=Window.MODE_WINDOWED
	root.size=Vector2i(960,540)
	root.content_scale_size=Vector2i(1280,720)
	for i in [1,7,12,29,35]:
		game.select_weapon(i)
		var gun=player.weapon
		gun.set_process(false)
		var dir:="res://qa/armory-art/north/fp%02d"%i
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		if not FileAccess.file_exists(dir.get_base_dir().path_join(".gdignore")):
			FileAccess.open(dir.get_base_dir().path_join(".gdignore"),FileAccess.WRITE).close()
		var spec:Dictionary=game.weapon_spec()
		for k in 105:
			if k==9:
				player.play_shot()
				gun.set_loaded(false)
			if k==30:
				player.play_reload(spec.reload)
				gun.reload_rounds=0
			if k>=30:player._reload_time=spec.reload*maxf(0.,1.-(k-30.)/68.)
			if k>=98:gun.set_loaded(true)
			player._step_spring(1./30.)
			player._pose_weapon(spec,0.,0.,0.)
			gun._process(1./30.)
			await process_frame
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg(dir.path_join("%03d.jpg"%k),.95)!=OK:
				quit(1)
				return
		print("FIRST_PERSON ",i)
	game.queue_free()
	await process_frame
	quit()
