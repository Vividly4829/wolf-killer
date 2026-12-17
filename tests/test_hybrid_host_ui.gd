extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func capture(label: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args(): return
	await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/"+label+".png")
func run() -> void:
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1280,720)
	var first=preload("res://scripts/main.gd").new()
	first.progress.save_path="user://hybrid_ui_host_%d.cfg"%OS.get_process_id(); first.progress.transient=true
	root.add_child(first)
	var buttons: Array=first.hud.overlay.find_children("*","Button",true,false)
	check(buttons.any(func(button): return button.text=="2 LOCAL + ONLINE FRIENDS") and buttons.any(func(button): return button.text=="3 LOCAL + ONLINE FRIEND"),"Main menu offers explicit two- and three-local online hosting")
	await capture("hybrid-main-menu")
	if "--menu-only" in OS.get_cmdline_user_args(): quit(1 if failures else 0); return
	var split=preload("res://scripts/split_session.gd").new(); split.secondary_save_path="user://hybrid_ui_guest_%d.cfg"%OS.get_process_id(); root.add_child(split)
	await split.launch(first,2)
	var host=split.games[0]; var guest=split.games[1]
	for game in split.games:
		game.set_process(false); game.player.set_physics_process(false); game.campaign.set_process(false); game.supernatural.set_process(false); game.coop.set_process(false)
	host.progress.money=1110; guest.progress.money=2220
	host.rituals.give(1,"wolf"); host.rituals.give(2,"bear")
	host.set_mode("paused")
	await capture("hybrid-split-pause")
	check(host.hud.overlay.get_node_or_null("HostOnline")!=null,"Player 1 pause offers hosting without returning to the menu")
	guest.set_mode("paused")
	check(guest.hud.overlay.get_node_or_null("HostOnline")==null,"Secondary local seat cannot replace the shared listener")
	var blocked:=ENetMultiplayerPeer.new(); var port:=0
	for attempt in 20:
		port=randi_range(33000,55000)
		if blocked.create_server(port,1)==OK: break
	check(blocked.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED,"Reserved test listener for bind-failure scenario")
	host.coop.port=port
	var generation: int=host.coop.generation
	host.coop.host_session()
	check(not host.coop.network_hosting() and host.coop.local_peer_id==1 and host.coop.avatars.has(2) and guest.coop.active,"Hosting failure preserves both local seats")
	check(host.progress.money==1110 and guest.progress.money==2220 and guest.rituals.count("bear")==1,"Hosting failure preserves separate money and powers")
	blocked.close()
	host.coop.host_session()
	check(host.coop.network_hosting() and host.coop.generation==generation,"Opening online transport preserves current run generation")
	check(host.coop.connected_peers()==[2] and host.coop.slots[2]==1,"Existing local hunter stays in seat two beside network transport")
	check(host.progress.money==1110 and guest.progress.money==2220 and host.rituals.count("wolf")==1 and host.rituals.count("bear",2)==1,"Opening hosting never restarts or pools local profiles")
	host.coop.award(100)
	check(host.progress.money==1210 and guest.progress.money==2320,"Local rewards continue while online listener is open")
	host.coop.stop_network_host()
	check(not host.coop.network_hosting() and host.coop.avatars.has(2) and guest.coop.active and host.coop.generation==generation,"Closing online access preserves the split session")
	host.coop.host_session(); host.coop.fail_connection("Simulated relay failure")
	check(not host.coop.network_hosting() and host.mode=="paused" and guest.coop.active and host.progress.money==1210 and guest.progress.money==2320,"Relay failure returns to local pause without ending the current run")
	var paths: Array=[]
	for game in split.games: paths.append(game.progress.save_path); game.coop.leave(); set_multiplayer(null,game.get_path())
	split.queue_free(); await process_frame
	for path in paths:
		for suffix in ["",".bak",".tmp"]:
			if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("HYBRID_HOST_UI failures=",failures); quit(1 if failures else 0)
