extends Control
## Two-to-four local seats; the first seat can also host online hunters, four total.
var games: Array[Node] = []
var views: Array[SubViewport] = []
var screens: Array[TextureRect] = []
var closing := false
var _planning_jobs:Array=[]
var _herd_jobs:Array[WeakRef]=[]
var _last_tick:=-1
var _last_planning_tick:=-1
var prior_vsync:=-1

func _exit_tree() -> void:
	if prior_vsync>0:
		DisplayServer.window_set_vsync_mode(prior_vsync)
const Profiles=preload("res://scripts/progress_store.gd")
var secondary_save_path := Profiles.profile_path("user://progress_local_controller.cfg"):
	set(value): secondary_save_path=Profiles.profile_path(value)
const HUD_SIZE := Vector2i(1280,360)
var player_count := 2
var devices: Array[int] = []
func launch(original: Node,count: int = 2,resume: bool = false,host_online: bool = false) -> void:
	player_count=clampi(count,2,4)
	devices.assign(Input.get_connected_joypads().slice(0,player_count-1))
	while devices.size()<player_count-1:
		var unused := 0
		while unused in devices: unused+=1
		devices.append(unused)
	name="SplitSession"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	original.hud.commit_start_options()
	var profile = original.progress
	var start_level: int=original.menu_start_level
	var start_money: int=-1 if resume else original.menu_start_money
	var unlocked: bool=original.start_options_unlocked
	var saved_level: int=profile.resume_level if resume else 0
	original.coop.leave()
	get_tree().set_multiplayer(null,original.get_path())
	# Let Compatibility retire the menu sky's incremental radiance textures
	# before replacing this world with the independent seats.
	if DisplayServer.get_name()!="headless":
		# A 60 Hz desktop must not cap a high-refresh split session.
		prior_vsync=DisplayServer.window_get_vsync_mode()
		if prior_vsync>0:DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		original.world.weather.set_process(false)
		original.world.get_node("CoastalAtmosphere").environment.sky.sky_material=null
		await RenderingServer.frame_post_draw
	original.queue_free()
	await get_tree().process_frame
	for index in player_count:
		var viewport := SubViewport.new()
		viewport.name="View%d"%index
		viewport.size=HUD_SIZE
		viewport.size_2d_override=logical_size(index)
		viewport.size_2d_override_stretch=true
		viewport.scaling_3d_scale=1.0
		# Keep native camera resolution. Distant meshes in the short view
		# can simplify earlier and foliage benefits more from mipmaps than MSAA.
		viewport.msaa_3d=Viewport.MSAA_DISABLED
		viewport.mesh_lod_threshold=1.8
		viewport.own_world_3d=true
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		viewport.handle_input_locally=true
		viewport.audio_listener_enable_3d=index==0
		add_child(viewport); views.append(viewport)
		var screen := TextureRect.new()
		screen.texture=viewport.get_texture(); screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
		screen.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; screen.stretch_mode=TextureRect.STRETCH_SCALE
		add_child(screen); screens.append(screen)
		var game = load("res://scripts/main.gd").new()
		game.controller_device=-1 if index==0 else devices[index-1]
		game.split_session=self
		game.mode="loading"
		game.menu_start_level=start_level; game.menu_start_money=start_money
		game.start_options_unlocked=unlocked
		if index==0: game.progress=profile
		else: game.progress.save_path=secondary_save_path if index==1 else secondary_save_path.get_basename()+"_p%d.cfg"%(index+1)
		viewport.add_child(game); games.append(game)
		# Native pixels for every seat; reduce repeated shadow passes instead.
		game.world.wolf_nav.set_meta("split_budget",true)
		game.world.wolf_nav.set_meta("planning_queue",_planning_jobs)
		game.world.wolf_nav.set_meta("herd_queue",_herd_jobs)
		game.world.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
		game.world.sun.directional_shadow_max_distance=27.0
		var menu_scale := float(logical_size(index).y)/720.0
		game.hud.scale=Vector2.ONE*menu_scale; game.hud.position=Vector2((1280-1280*menu_scale)*.5,0)
		var canvas:=CanvasLayer.new(); game.add_child(canvas)
		var compact=load("res://scripts/split_hud.gd").new(); compact.game=game; compact.tick=.05*index/player_count; canvas.add_child(compact)
		game.shot_review.reparent(compact); game.shot_review.scale=Vector2.ONE*.65; game.shot_review.position=Vector2(1005,125)
	var peers: Array = games.map(func(game): return game.coop)
	for index in player_count: games[index].coop.setup_local(peers,index+1)
	for index in range(1,player_count):
		games[0].coop._peer_connected(index+1)
		games[index].start_run(false,not resume,saved_level)
	games[0].start_run(false,not resume,saved_level)
	games[0].coop._process(.1)
	_process(0) # Establish view rectangles before accepting the first mouse event.
	views[0].notify_mouse_entered()
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if host_online: games[0].coop.internet.host.call_deferred()
func _process(_delta: float) -> void:
	if closing: return
	var area:=get_viewport_rect().size
	# Canvas coordinates stay at the UI design size. The camera textures must
	# use real framebuffer pixels, otherwise 4K just enlarges two 1280x360 views.
	var pixels:=Vector2i((get_viewport().get_stretch_transform()*Rect2(Vector2.ZERO,area)).size)
	if pixels!=_previous_pixels or area!=_previous_area or screens.size()!=_previous_count:
		_previous_pixels=pixels
		_previous_area=area
		_previous_count=screens.size()
		_resize_views(area,pixels)
	_update_controls()
	# Prefer the draw between simulation ticks, but keep pathfinding moving
	# at 60 Hz and below. Bound work independently of the number of animals.
	var tick:=Engine.get_physics_frames()
	if (not _planning_jobs.is_empty() or not _herd_jobs.is_empty()) and games[0].is_playing():
		var spare:=tick==_last_tick
		if spare or tick-_last_planning_tick>=2 or _delta>=.011 or _planning_jobs.size()>20:
			_last_planning_tick=tick
			var started:=Time.get_ticks_usec()
			if not _herd_jobs.is_empty():
				var animal=_herd_jobs.pop_front().get_ref()
				if is_instance_valid(animal):animal.finish_land_plan()
			var remaining:=(1000 if spare else 420)-(Time.get_ticks_usec()-started)
			if not _planning_jobs.is_empty():
				preload("res://scripts/route_search.gd").pump(_planning_jobs,maxi(remaining,100))
	_last_tick=tick

var _previous_pixels:=Vector2i.ZERO
var _previous_area:=Vector2.ZERO
var _previous_count:=-1

func _resize_views(area:Vector2,pixels:Vector2i) -> void:
	for i in screens.size():
		var rect := view_rect(i)
		screens[i].position=rect.position*area
		screens[i].size=rect.size*area
		var render_size:=Vector2i(Vector2(pixels)*rect.size)
		if views[i].size!=render_size: views[i].size=render_size

func _update_controls() -> void:
	for game in games:
		if is_instance_valid(game.hud): game.hud.visible=game.mode!="playing"
	var connected := Input.get_connected_joypads()
	for i in range(1,games.size()):
		if devices[i-1] not in connected:
			for device in connected:
				if device not in devices: devices[i-1]=device; break
		games[i].player.use_input_device(devices[i-1])
func logical_size(index: int) -> Vector2i:
	return Vector2i(1280,360) if player_count==2 or (player_count==3 and index==0) else Vector2i(1280,720)
func view_rect(index: int) -> Rect2:
	if player_count==2: return Rect2(0,index*.5,1,.5)
	if player_count==3:
		return Rect2(0,0,1,.5) if index==0 else Rect2((index-1)*.5,.5,.5,.5)
	return Rect2((index%2)*.5,floori(index/2.0)*.5,.5,.5)
func _input(event: InputEvent) -> void:
	if views.is_empty() or closing: return
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		for i in range(1,views.size()):
			if event.device==devices[i-1]: views[i].push_input(event.duplicate(),true)
		get_viewport().set_input_as_handled()
		return
	var forwarded:=event.duplicate()
	if forwarded is InputEventMouse:
		# Keyboard/mouse belong exclusively to the upper player, including their menus.
		forwarded.position=forwarded.position/screens[0].size*Vector2(views[0].size_2d_override)
		if forwarded is InputEventMouseMotion: forwarded.relative=event.relative
	views[0].push_input(forwarded,true)
	get_viewport().set_input_as_handled()
func close() -> void:
	if closing: return
	closing=true
	for game in games:
		game.save_checkpoint(); game.coop.leave()
		get_tree().set_multiplayer(null,game.get_path())
	var menu=load("res://scripts/main.gd").new()
	if not games.is_empty(): menu.progress=games[0].progress
	get_tree().root.add_child(menu)
	queue_free()
