extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	AudioServer.set_bus_mute(0,true)
	var game=preload("res://scripts/main.gd").new()
	game.progress.transient=true
	game.progress.save_path="user://locked_bite_host_%d.cfg"%OS.get_process_id()
	root.add_child(game)
	var split=preload("res://scripts/split_session.gd").new(); split.secondary_save_path="user://locked_bite_guest_%d.cfg"%OS.get_process_id()
	root.add_child(split); await split.launch(game)
	var host=split.games[0]; var guest=split.games[1]
	for local in split.games:
		local.set_process(false); local.player.set_physics_process(false); local.campaign.set_process(false)
	var wolf=host.WolfScript.new(); wolf.configure(host,host.world.wolf_nav,5,73); host.add_child(wolf); wolf.set_physics_process(false)
	var avatar=host.coop.avatars[2]
	host.wolves.append(wolf)
	wolf._ensure_reaction()
	host.player.position=host.world.exterior_rally_point
	wolf.position=host.player.position+Vector3.FORWARD
	host.health=500 # Survive repeated triple-damage bites for the duration of this test.
	check(host.start_wolf_struggle(wolf),"ordinary wolf starts a pinned struggle")
	for i in 10: host._update_struggle(.5)
	check(host.is_struggling() and host.run_bites>1 and host.struggle_prompt().contains("STAB"),"no timed release and repeated biting")
	wolf.damage(wolf.health-wolf.max_health*.04)
	check(wolf.locked_bite() and host.is_struggling() and wolf.reaction.down==0 and not wolf.reaction.incapacitated(),"nonfatal hit and low health cannot break bite")
	host.player.controller_device=0
	var trigger:=InputEventJoypadMotion.new()
	trigger.device=0; trigger.axis=JOY_AXIS_TRIGGER_RIGHT; trigger.axis_value=1
	Input.parse_input_event(trigger); Input.flush_buffered_events()
	host._update_struggle(.1)
	check(wolf.dead and not host.is_struggling() and is_instance_valid(host.player.struggle_knife),"RT stab kills the wolf and releases hunter")
	trigger.axis_value=0; Input.parse_input_event(trigger.duplicate()); Input.flush_buffered_events()
	host.player.controller_device=-1
	wolf=host.WolfScript.new(); wolf.configure(host,host.world.wolf_nav,5,75); host.add_child(wolf); wolf.set_physics_process(false)
	host.wolves.append(wolf)
	wolf._ensure_reaction()
	avatar.position=host.world.exterior_rally_point; guest.player.position=avatar.position
	wolf.position=avatar.position+Vector3.FORWARD
	wolf.hunted_hunter=avatar
	host.coop.clock+=1; host.coop._process(.1)
	wolf._enter_state("maul",99)
	check(host.coop.begin_remote_maul(wolf,avatar) and guest.is_struggling(),"guest is grabbed")
	wolf.damage(wolf.health-wolf.max_health*.04)
	host.coop.clock+=1; host.coop._process(.1)
	check(avatar.mauling!=0 and guest.is_struggling(),"guest stays pinned after a nonfatal rescue shot")
	wolf.damage(1000)
	host.coop.clock+=1; host.coop._process(.1)
	check(avatar.mauling==0 and not guest.is_struggling(),"teammate killing wolf releases guest")
	host.struggle_grace=0
	host.health=500 # Survive repeated triple-damage bites for the duration of this test.
	wolf=host.WolfScript.new(); wolf.configure(host,host.world.wolf_nav,5,72); host.add_child(wolf); wolf.set_physics_process(false)
	wolf.position=host.player.position+Vector3.FORWARD
	host.wolves.append(wolf)
	wolf.max_health=200; wolf.health=200
	check(host.start_wolf_struggle(wolf),"sustained stab fixture")
	trigger.axis_value=1; Input.parse_input_event(trigger.duplicate()); Input.flush_buffered_events()
	host.player.controller_device=0
	for i in 10: host._update_struggle(.5)
	check(host.is_struggling() and wolf.health==100 and wolf.locked_bite(),"five seconds of stabbing cannot shake a living wolf loose")
	trigger.axis_value=0; Input.parse_input_event(trigger.duplicate()); Input.flush_buffered_events()
	host.health=1; host.struggle_tick=0
	host._update_struggle(.1)
	check(host.health==0 and not host.is_struggling() and not wolf.locked_bite(),"hunter death releases a surviving wolf")
	for local in split.games:
		local.coop.leave(); set_multiplayer(null,local.get_path())
		if local.progress.save_path==split.secondary_save_path:
			for suffix in ["",".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(split.secondary_save_path+suffix))
	split.queue_free()
	for i in 6: await process_frame
	print("LOCKED_BITE failures=",failures); quit(1 if failures else 0)
