extends SceneTree
## A repeatable two-seat game plus replicated mob workload. Disposable profiles.
func _initialize() -> void: call_deferred("run")
func run() -> void:
	OS.low_processor_usage_mode=false
	root.mode=Window.MODE_WINDOWED
	await process_frame
	await process_frame
	seed(88888)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	root.size=Vector2i(3840,2160) if "--4k" in OS.get_cmdline_user_args() else Vector2i(1920,1080)
	var game:=preload("res://scripts/main.gd").new()
	game.progress.transient=true
	root.add_child(game)
	var session:=preload("res://scripts/split_session.gd").new()
	session.secondary_save_path="user://benchmark_seat_%d.cfg"%OS.get_process_id()
	root.add_child(session)
	await session.launch(game)
	var host=session.games[0]
	var finale := "--finale" in OS.get_cmdline_user_args()
	# Place both players and the authoritative avatar together. Sending only
	# a local move would be corrected by the host's travel limit.
	var center: Vector3=host.world.exterior_rally_point
	var buddy: Vector3=host.world.nav.move_position(center,1,0)
	host.coop.avatars[2].position=buddy
	host.world.weather.hour=13
	host.world.weather.condition="clear"
	host.world.weather.season=2
	host.world.weather.revision+=1
	host.world.weather.apply()
	for i in 2:
		var seat=session.games[i]
		seat.progress.transient=true
		seat.player.set_physics_process(false)
		seat.set_mode("playing")
		seat.player.reset_at(center if i==0 else buddy)
		seat.player.cabin_exited=true
		seat.player.yaw=0.0
		seat.player.pitch=-.08
		seat.player._update_rotation()
	host.campaign.event="none"
	var count:=0
	if finale:
		host.level=30
		host.campaign.rng.seed=88888
		host.intermission=true
		host.begin_wave()
		host.campaign.event="none"
		host.frighten_wildlife(host.player.position,100)
		for wolf in host.wolves: wolf.hear_gunshot(host.player.position)
		count=host.wolves.size()+host.nodes_in_group("campaign_threats").size()
		# Bring the boss into view immediately. The campaign normally places it
		# 65+ metres away, too far to see a charge during a nine-second sample.
		var nav=host.world.wolf_nav
		var cell: int=nav.nearest_reachable(center.x+12,center.z+7,8)
		assert(cell>=0)
		var target: Vector3=nav.point(cell)
		for mob in host.nodes_in_group("campaign_threats"):
			if mob.species=="headless_horseman":
				mob.position=target
				mob.hear(center)
		for seat in session.games:
			var offset: Vector3=seat.player.position-target
			seat.player.yaw=atan2(offset.x,offset.z)
			seat.player._update_rotation()
	for i in (0 if finale else 16):
		var kind: String=["snowman","gringe","angel","santa"][i%4]
		var point:=center+Vector3((i%8-3.5)*2.2,0,-11-(i/8)*6)
		var mob: Node3D
		if kind=="angel":
			mob=preload("res://scripts/supernatural_actor.gd").new()
			mob.game=host; mob.species=kind
			host.add_child(mob)
			mob.position=point+Vector3.UP*5
			mob.home=mob.position
		else:
			mob=host.campaign.spawn_threat(kind,point,false)
		if is_instance_valid(mob): count+=1
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var frames: Array[float]=[]
	var physics: Array[float]=[]
	var start:=Time.get_ticks_usec()
	var previous:=start
	while Time.get_ticks_usec()-start<9000000:
		await process_frame
		for seat in session.games:
			seat.health=seat.maximum_health()
			if seat.mode=="paused": seat.set_mode("playing")
		var now:=Time.get_ticks_usec()
		if now-start>2700000:
			frames.append((now-previous)*.001)
			physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
		previous=now
	frames.sort()
	var result:={"views":session.views.size(),"pixels_per_view":str(session.views[0].size),"spawned":count,"replicas":session.games[1].coop.replicas.size(),"renderer":RenderingServer.get_video_adapter_name(),"frames":frames.size(),"fps":1000*frames.size()/frames.reduce(func(a,b):return a+b,0.),"p95_ms":frames[floori(frames.size()*.95)]}
	result.wave=host.level
	physics.sort()
	result.physics_p95_ms=physics[floori(physics.size()*.95)]
	result.draw_calls=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	print("SPLIT_BENCHMARK ",JSON.stringify(result))
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute("res://qa/overhaul")
	root.get_texture().get_image().save_png("res://qa/overhaul/split-finale.png" if finale else "res://qa/overhaul/split.png")
	for seat in session.games:
		seat.coop.leave()
		set_multiplayer(null,seat.get_path())
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(session.secondary_save_path+suffix))
	session.queue_free()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	quit(0 if result.views==2 and result.replicas>0 else 1)
