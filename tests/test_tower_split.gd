extends SceneTree
## Exercise routed keyboard/controller input in two independent split physics worlds.
var failures := 0
var host: Node
var guest: Node
var session: Node
var controller_id := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func key(code: Key,down: bool) -> void:
	var event:=InputEventKey.new(); event.physical_keycode=code; event.pressed=down
	Input.parse_input_event(event); Input.flush_buffered_events()
func tap_key(code: Key) -> void:
	key(code,true); key(code,false)
func tap_pad(button: int) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new(); event.device=controller_id; event.button_index=button; event.pressed=down
		Input.parse_input_event(event); Input.flush_buffered_events()
func stick(value: float) -> void:
	var event:=InputEventJoypadMotion.new(); event.device=controller_id; event.axis=JOY_AXIS_LEFT_Y; event.axis_value=value
	Input.parse_input_event(event); Input.flush_buffered_events()
func freeze(game: Node) -> void:
	game.set_process(false); game.player.set_physics_process(false); game.coop.set_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.rituals.set_process(false)
	for actor in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"):
		actor.set_physics_process(false)
func ticks(count: int) -> void:
	for i in count:
		host.player._physics_process(.05); guest.player._physics_process(.05)
		host.coop._process(.05); guest.coop._process(.05)
func place_guest(point: Vector3) -> void:
	guest.player.reset_at(point)
	host.coop.avatars[2].position=point; host.coop.avatars[2].is_climbing=false; host.coop.avatars[2].jump_height=0.0
func walk_direction(player: Node3D) -> Vector3:
	for i in 16:
		var direction:=Vector3(cos(i*TAU/16),0,sin(i*TAU/16))
		var point: Vector3=player.move_ground(player.position,direction.x*.45,direction.z*.45)
		if Vector2(point.x-player.position.x,point.z-player.position.z).length()>.35 and absf(point.y-player.position.y)<.2: return direction
	return Vector3.ZERO
func run() -> void:
	create_timer(240).timeout.connect(func(): print("TOWER_SPLIT timeout"); quit(2))
	var original=load("res://scripts/main.gd").new(); original.progress.save_path="user://tower_split_host_%d.cfg"%OS.get_process_id()
	root.add_child(original)
	session=load("res://scripts/split_session.gd").new(); session.secondary_save_path="user://tower_split_guest_%d.cfg"%OS.get_process_id(); root.add_child(session)
	await session.launch(original,2)
	host=session.games[0]; guest=session.games[1]; controller_id=guest.controller_device
	for game in session.games: freeze(game)
	session.set_process(false)
	await process_frame; await physics_frame
	var lower=host.world.tower_access
	var upper=guest.world.tower_access
	for game in session.games:
		var decor := game.world.get_node_or_null("ApprovedTowerHouse/ChristmasDecor") as Node3D
		var sewing:=decor.get_node_or_null("HouseInterior/Embroidery") as MeshInstance3D if decor else null
		check(sewing != null and sewing.mesh != null and sewing.get_meta("stars",0)>0 and decor.has_node("TowerExterior/Lights"),
			"split player sees Christmas trim on the house and tower")
	check(lower.enabled and upper.enabled,"both local worlds load the exported upper floor and ladder")
	if not lower.enabled or not upper.enabled:
		await cleanup(); finish(); return
	check(lower!=upper and host.get_world_3d()!=guest.get_world_3d(),"split hunters have separate access modules and physics worlds")
	check(host.player.controller_device==-1 and guest.player.controller_device==controller_id,"keyboard and controller remain assigned to distinct hunters")
	host.player.reset_at(host.world.shop_position)
	place_guest(upper.bottom_exit)
	var lower_y: float=host.player.position.y
	var host_position: Vector3=host.player.position
	check(guest.interaction_prompt().contains("Y") and guest.interaction_prompt().contains("ladder"),"controller sees the tower ladder prompt at the lower landing")
	tap_pad(JOY_BUTTON_Y)
	check(guest.player.is_tower_climbing() and not host.player.is_tower_climbing(),"controller Y starts only the controller hunter climbing")
	check(guest.mode=="playing" and host.mode=="playing","ladder interaction does not open either armory menu")
	stick(-1); ticks(18)
	check(guest.player.is_tower_climbing() and guest.player.position.y>upper.ladder_bottom.y+.8,"left stick advances the controller hunter upward")
	check(host.player.position.distance_to(host_position)<.20 and absf(host.player.position.y-lower_y)<.2,"keyboard hunter stays on the lower armory floor while teammate climbs")
	check(host.coop.avatars[2].is_climbing and absf(host.coop.avatars[2].position.y-guest.player.position.y)<.20,"local replication preserves the remote hunter's intermediate ladder height")
	var mid_climb: Vector3=guest.player.position
	tap_pad(JOY_BUTTON_START)
	check(guest.mode=="paused" and host.mode=="playing","controller pause affects only that hunter")
	var direction:=walk_direction(host.player)
	check(direction!=Vector3.ZERO,"lower armory provides an ordinary walking route")
	host.player.yaw=atan2(-direction.x,-direction.z); host.player._update_rotation()
	key(KEY_W,true); ticks(8); key(KEY_W,false)
	check(guest.player.position.distance_to(mid_climb)<.001 and guest.player.is_tower_climbing(),"paused hunter holds the same ladder position despite held stick")
	check(host.player.position.distance_to(host_position)>.08 and absf(host.player.position.y-lower_y)<.2,"keyboard hunter can walk downstairs while teammate is paused on ladder")
	tap_pad(JOY_BUTTON_START)
	check(guest.mode=="playing" and guest.player.position.distance_to(mid_climb)<.001,"resume preserves that hunter's climb progress")
	for i in 100:
		if not guest.player.is_tower_climbing(): break
		ticks(1)
	stick(0); ticks(3)
	check(not guest.player.is_tower_climbing() and absf(guest.player.position.y-upper.upper_height)<.02,"controller reaches the upper landing and exits climbing")
	check(absf(host.player.position.y-lower_y)<.2 and not host.player.is_tower_climbing(),"finishing a climb does not snap the downstairs hunter upstairs")
	check(not host.coop.avatars[2].is_climbing and absf(host.coop.avatars[2].position.y-upper.upper_height)<.05,"host accepts the upper landing instead of correcting to ground")
	var upstairs_position: Vector3=guest.player.position
	direction=walk_direction(guest.player)
	check(direction!=Vector3.ZERO,"upper balcony provides a walking route after ladder exit")
	guest.player.yaw=atan2(-direction.x,-direction.z); guest.player._update_rotation()
	stick(-1); ticks(7); stick(0); ticks(3)
	check(guest.player.position.distance_to(upstairs_position)>.08 and absf(guest.player.position.y-upper.upper_height)<.02,"controller walks the upper surface without falling to lower navigation")
	check(absf(host.coop.avatars[2].position.y-upper.upper_height)<.05,"split host validation preserves upper-floor walking")
	tap_pad(JOY_BUTTON_START); var paused_top: Vector3=guest.player.position; ticks(4)
	check(guest.mode=="paused" and guest.player.position.is_equal_approx(paused_top),"pausing upstairs keeps the correct support floor")
	tap_pad(JOY_BUTTON_START)
	place_guest(upper.top_exit); tap_pad(JOY_BUTTON_Y)
	check(guest.player.is_tower_climbing() and guest.player._tower_progress>.99,"controller Y attaches at the upper ladder end")
	stick(1)
	for i in 100:
		if not guest.player.is_tower_climbing(): break
		ticks(1)
	stick(0); ticks(3)
	check(not guest.player.is_tower_climbing() and guest.player.position.distance_to(upper.bottom_exit)<.20,"controller stick down returns to the lower landing")
	check(absf(host.player.position.y-lower_y)<.2,"teammate descent leaves the lower hunter on their own floor")
	# Opposing simultaneous climbs prove progress is stored per hunter.
	host.player.reset_at(lower.bottom_exit); place_guest(upper.top_exit)
	tap_key(KEY_E); tap_pad(JOY_BUTTON_Y)
	check(host.player.is_tower_climbing() and guest.player.is_tower_climbing(),"keyboard E and controller Y attach separate hunters at opposite ends")
	key(KEY_W,true); stick(1); ticks(14); key(KEY_W,false); stick(0)
	check(host.player.position.y>lower.ladder_bottom.y+.65 and guest.player.position.y<upper.ladder_top.y-.65,"keyboard and controller travel in opposite ladder directions independently")
	check(absf(host.player._tower_progress-guest.player._tower_progress)>.1,"opposing hunters do not share climb progress")
	var guest_before_reset: Vector3=guest.player.position
	host.player.reset_at(host.world.shop_position)
	check(not host.player.is_tower_climbing() and guest.player.is_tower_climbing() and guest.player.position.is_equal_approx(guest_before_reset),"resetting keyboard hunter clears only that hunter's climb state")
	stick(1); ticks(4); stick(0)
	check(guest.player.position.y<guest_before_reset.y-.15 and not host.player.is_tower_climbing(),"controller can continue descending after teammate reset")
	var host_before_reset: Vector3=host.player.position
	place_guest(upper.bottom_exit); ticks(3)
	check(not guest.player.is_tower_climbing() and not host.coop.avatars[2].is_climbing and guest.player.position.distance_to(upper.bottom_exit)<.2,"controller reset clears local and replicated ladder state without snapping back")
	check(host.player.position.distance_to(host_before_reset)<.2,"controller reset leaves keyboard hunter's floor and position unchanged")
	await cleanup()
	finish()
func cleanup() -> void:
	stick(0); key(KEY_W,false)
	var paths: Array=[]
	for game in session.games: paths.append(game.progress.save_path); game.coop.leave()
	session.queue_free(); await process_frame; await process_frame
	for path in paths:
		for suffix in ["",".bak",".tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
func finish() -> void:
	print("TOWER_SPLIT failures=",failures); quit(1 if failures else 0)
