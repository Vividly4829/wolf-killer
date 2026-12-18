extends Node
## A repeatable two-seat game plus replicated mob workload. Disposable profiles.
# The engine's Performance monitors are sampled periodically. For a slow
# frame we need actual boundaries on the main thread, in microseconds.
var _tracing:=false
var _process_end:=0
var _physics_begin:=0
var _physics_us:=0
var _ticks:=0

func _process(_delta:float) -> void:
	_process_end=Time.get_ticks_usec()

func _physics_process(_delta:float) -> void:
	_physics_us+=Time.get_ticks_usec()-_physics_begin
	_ticks+=1

func _begin_tick() -> void:
	_physics_begin=Time.get_ticks_usec()

func run(game: Node) -> void:
	_tracing="--trace" in OS.get_cmdline_user_args()
	set_process(_tracing)
	set_physics_process(_tracing)
	if _tracing:
		process_priority=10000
		process_physics_priority=10000
		get_tree().physics_frame.connect(_begin_tick)
	var root:=get_tree().root
	OS.low_processor_usage_mode=false
	root.mode=Window.MODE_WINDOWED
	await get_tree().process_frame
	await get_tree().process_frame
	seed(88888)
	if DisplayServer.window_get_vsync_mode()!=DisplayServer.VSYNC_DISABLED:DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# Respect the same explicit frame cap as a launched game. The project defaults to uncapped.
	root.size=Vector2i(3840,2160) if "--4k" in OS.get_cmdline_user_args() else Vector2i(1920,1080)
	var session:=preload("res://scripts/split_session.gd").new()
	session.secondary_save_path="user://benchmark_seat_%d.cfg"%OS.get_process_id()
	root.add_child(session)
	await session.launch(game)
	var host=session.games[0]
	for seat in session.games:
		if "--noshadows" in OS.get_cmdline_user_args():seat.world.sun.shadow_enabled=false
		if "--low" in OS.get_cmdline_user_args():seat.world.set_quality(false)
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--scale="):seat.get_viewport().scaling_3d_scale=float(arg.trim_prefix("--scale="))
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
	var guns:bool="--guns" in OS.get_cmdline_user_args()
	for i in 2:
		var seat=session.games[i]
		seat.progress.transient=true
		seat.player.set_physics_process(false)
		seat.set_mode("playing")
		seat.player.reset_at(center if i==0 else buddy)
		if guns:
			var index:=1 if i==0 else 7
			seat.progress.owned.append(index)
			seat._ensure_copy_magazines()
			seat._equip_slot(seat.progress.owned.size()-1)
			assert(seat.player.weapon_index==index)
		seat.player.cabin_exited=true
		seat.player.yaw=0.0
		seat.player.pitch=-.08
		seat.player._update_rotation()
	host.campaign.event="none"
	var count:=0
	var boss:Node3D
	var follow:=finale and "--follow-boss" in OS.get_cmdline_user_args()
	if finale:
		host.level=30
		host.campaign.rng.seed=88888
		host.intermission=true
		host.begin_wave()
		# Jump directly to the last formation for the boss benchmark.
		host.campaign.defense.wave=host.campaign.defense.WAVES-1
		host.campaign.defense.prepare(host.campaign)
		host.campaign._process(13)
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
				boss=mob
				mob.position=target
				mob.hear(center)
		for seat in session.games:
			var offset: Vector3=seat.player.position-target
			seat.player.yaw=atan2(offset.x,offset.z)
			seat.player._update_rotation()
	# A separate close-range stress scene keeps the default and finale baselines intact.
	var predators: bool=not finale and "--predators" in OS.get_cmdline_user_args()
	var lineup: Array[Node3D]=[]
	var forward:=Vector3(.55,0,.835).normalized()
	var right:=forward.cross(Vector3.UP)
	if predators:
		host.intermission=true
		host.wave_countdown=60.
		host.pending_spawns=10
		for seat in session.games:
			seat.player.yaw=atan2(-forward.x,-forward.z)
			seat.player._update_rotation()
	for i in (0 if finale else 16):
		var kind: String=["snowman","gringe","angel","santa"][i%4]
		var point:=center+Vector3((i%8-3.5)*2.2,0,-11-(i/8)*6)
		var mob: Node3D
		if predators:
			if i>=6:
				point=center+forward*(10.+(i%2)*2.)+right*((i-10.5)*1.65)
				host._add_wolf_at(point,651+i)
				var wolf: Node3D=host.wolves.back()
				wolf.set_physics_process(false)
				wolf.rotation.y=atan2(center.x-point.x,center.z-point.z)
				lineup.append(wolf)
				count+=1
				continue
			kind="armoured_polar_bear" if i%2==0 else "bear"
			point=center+forward*7.+right*((i-2.5)*1.97)
		if kind=="angel":
			mob=preload("res://scripts/supernatural_actor.gd").new()
			mob.game=host; mob.species=kind
			host.add_child(mob)
			mob.position=point+Vector3.UP*5
			mob.home=mob.position
		else:
			mob=host.campaign.spawn_threat(kind,point,false)
		if is_instance_valid(mob):
			count+=1
			if predators:
				mob.set_physics_process(false)
				mob.position=point
				lineup.append(mob)
				mob.rotation.y=atan2(center.x-mob.position.x,center.z-mob.position.z)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var warmup_frames:=0
	var warmup_misses:=0
	var warmup_max:=0
	var trace:Array=[]
	var frames: Array[float]=[]
	var physics: Array[float]=[]
	var duration_us:=9000000
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seconds="):duration_us=clampi(int(arg.trim_prefix("--seconds=")),9,300)*1000000
	var start:=Time.get_ticks_usec()
	var previous:=start
	var shot:=-1
	while Time.get_ticks_usec()-start<duration_us:
		await get_tree().process_frame
		# Render-only lineup on a plane at eye-level terrain height, independent
		# of navigation, combat or the descent from the cabin to the shoreline.
		for actor in lineup:
			var elapsed:=float(Time.get_ticks_usec()-start)*.000001
			if actor.has_method("_animate"):
				actor._time=elapsed
				actor._animate(4.,false)
			else:
				actor.model.get_meta("detailed_rig").update_motion(2.8,elapsed,false,fmod(elapsed,2.)<.5)
		for seat in session.games:
			if follow and is_instance_valid(boss):
				var toward:Vector3=boss.global_position+Vector3.UP*1.35-seat.player.camera.global_position
				seat.player.yaw=atan2(-toward.x,-toward.z)
				seat.player.pitch=atan2(toward.y,Vector2(toward.x,toward.z).length())
				seat.player._update_rotation()
			seat.health=seat.maximum_health()
			if seat.mode=="paused": seat.set_mode("playing")
		var now:=Time.get_ticks_usec()
		if _tracing:
			if now-start>2700000:
				trace.append([now-start,now-previous,_process_end-previous,now-_process_end-_physics_us,_ticks,_physics_us])
			_physics_us=0
			_ticks=0
		if guns:
			# Exercise the view models without killing the benchmark targets.
			var cycle:=int((now-start)/2000000)
			var phase:=fmod((now-start)*.000001,2.)
			for seat in session.games:
				var actor=seat.player
				if cycle!=shot:
					var pitch:float=actor.pitch
					actor.play_shot()
					actor.pitch=pitch
				actor._step_spring((now-previous)*.000001)
				actor._reload_duration=1.4
				actor._reload_time=1.88-phase if phase>=.48 and phase<1.88 else 0.
				actor._pose_weapon(seat.weapon_spec(),0.,0.,0.)
			shot=cycle
		if now-start>2700000:
			frames.append((now-previous)*.001)
			physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0)
		else:
			warmup_frames+=1
			warmup_max=maxi(warmup_max,now-previous)
			if (now-previous)*90>1000000:warmup_misses+=1
		previous=now
	frames.sort()
	var result:={"views":session.views.size(),"pixels_per_view":str(session.views[0].size),"spawned":count,"replicas":session.games[1].coop.replicas.size(),"renderer":RenderingServer.get_video_adapter_name(),"frames":frames.size(),"fps":1000*frames.size()/frames.reduce(func(a,b):return a+b,0.),"p95_ms":frames[floori(frames.size()*.95)]}
	result.p99_ms=frames[floori(frames.size()*.99)]
	result.max_ms=frames.back()
	result.over_budget=frames.filter(func(ms):return ms>1000./90.).size()
	result.warmup_frames=warmup_frames
	result.warmup_over_budget=warmup_misses
	result.warmup_max_ms=warmup_max*.001
	result.scale=session.views[0].scaling_3d_scale
	result.frame_cap=Engine.max_fps
	result.shadows=host.world.sun.shadow_enabled
	result.wave=host.level
	result.follow_boss=follow
	result.boss_present=is_instance_valid(boss)
	result.renderer_method=RenderingServer.get_current_rendering_method()
	result.guns=guns
	result.predators=predators
	physics.sort()
	result.physics_p95_ms=physics[floori(physics.size()*.95)]
	result.draw_calls=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	if _tracing:
		var file:=FileAccess.open("user://split-trace.csv",FileAccess.WRITE)
		if file:
			file.store_line("elapsed_us,frame_us,process_us,engine_and_wait_us,ticks,physics_us")
			for row in trace:file.store_line(",".join(PackedStringArray(row)))
			file.close()
			print("SPLIT_TRACE ",ProjectSettings.globalize_path("user://split-trace.csv"))
	print("SPLIT_BENCHMARK ",JSON.stringify(result))
	await RenderingServer.frame_post_draw
	var dir:="res://qa/overhaul" if OS.has_feature("editor") else "user://benchmarks"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	root.get_texture().get_image().save_png(dir.path_join("split-finale.png" if finale else "split.png"))
	for seat in session.games:
		seat.coop.leave()
		get_tree().set_multiplayer(null,seat.get_path())
	for suffix in ["",".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(session.secondary_save_path+suffix))
	session.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var valid:bool=result.views==2 and result.replicas>0 and (not finale or result.boss_present)
	if "--strict90" in OS.get_cmdline_user_args():
		valid=valid and result.over_budget==0 and warmup_misses==0
	get_tree().quit(0 if valid else 1)
