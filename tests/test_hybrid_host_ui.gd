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
func bound_to(button: Node,target: Object,method: String) -> bool:
	if not is_instance_valid(button): return false
	return button.pressed.get_connections().any(func(connection): return connection.callable.get_object()==target and connection.callable.get_method()==method)
func buttons_fit(hud: Node) -> bool:
	var controls: Array=hud.overlay.find_children("*","Button",true,false)
	for i in controls.size():
		var rect: Rect2=controls[i].get_rect()
		if not Rect2(0,0,1280,720).encloses(rect): return false
		for j in range(i+1,controls.size()):
			if rect.intersects(controls[j].get_rect()): return false
	return true
func run() -> void:
	AudioServer.set_bus_mute(0,true)
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1280,720)
	var first=preload("res://scripts/main.gd").new()
	first.progress.save_path="user://hybrid_ui_host_%d.cfg"%OS.get_process_id(); first.progress.transient=true
	root.add_child(first)
	var buttons: Array=first.hud.overlay.find_children("*","Button",true,false)
	check(buttons.any(func(button): return button.text=="2 LOCAL + ONLINE FRIENDS") and buttons.any(func(button): return button.text=="3 LOCAL + ONLINE FRIEND"),"Main menu offers explicit two- and three-local online hosting")
	check(bound_to(first.hud.overlay.get_node_or_null("HostBackup"),first.coop.internet,"host_backup"),"Solo main menu offers an immediate backup relay action")
	check(buttons_fit(first.hud),"Main menu host options fit without overlapping buttons")
	await capture("hybrid-main-menu")
	if "--menu-only" in OS.get_cmdline_user_args(): quit(1 if failures else 0); return
	first.coop.requested_host=true
	first.coop.status="Cloudflare address pending / 12:34 elapsed / 30:00 limit. You can cancel and retry later."
	first.set_mode("connecting")
	check(bound_to(first.hud.overlay.get_node_or_null("HostBackup"),first.coop.internet,"host_backup") and buttons_fit(first.hud),"Solo connecting host can choose backup immediately")
	check(first.hud.overlay.get_node("ConnectionDetail").size.x<=680.1,"Long solo host status wraps within its message column")
	await capture("hybrid-solo-connecting")
	first.coop.connection_error="The internet relay could not connect. Use the backup relay or retry hosting."
	first.set_mode("connection_error")
	check(bound_to(first.hud.overlay.get_node_or_null("HostBackup"),first.coop.internet,"host_backup") and buttons_fit(first.hud),"Solo host failure retains a separate backup action")
	await capture("hybrid-solo-host-failure")
	first.coop.requested_host=false; first.set_mode("connecting")
	check(first.hud.overlay.get_node_or_null("HostBackup")==null,"A joining player is not offered a host replacement action")
	first.coop.internet.invite="https://example.invalid#fixture"
	first.set_mode("paused")
	check(bound_to(first.hud.overlay.get_node_or_null("CopyInvite"),first.coop.internet,"copy_invite") and first.hud.overlay.get_node_or_null("CloseOnline")==null and first.hud.overlay.get_node_or_null("HostBackup")==null,"Active solo host keeps copy without a destructive stop-and-reopen action")
	first.coop.internet.invite=""; first.coop.connection_error=""; first.coop.status="Solo"; first.set_mode("menu")
	var split=preload("res://scripts/split_session.gd").new(); split.secondary_save_path="user://hybrid_ui_guest_%d.cfg"%OS.get_process_id(); root.add_child(split)
	await split.launch(first,2)
	var host=split.games[0]; var guest=split.games[1]
	for game in split.games:
		game.set_process(false); game.player.set_physics_process(false); game.campaign.set_process(false); game.supernatural.set_process(false); game.coop.set_process(false); game.coop.internet.set_process(false)
	host.progress.money=1110; guest.progress.money=2220
	host.rituals.give(1,"wolf"); host.rituals.give(2,"bear")
	host.set_mode("paused")
	await capture("hybrid-split-pause")
	check(host.hud.overlay.get_node_or_null("HostOnline")!=null,"Player 1 pause offers hosting without returning to the menu")
	check(bound_to(host.hud.overlay.get_node_or_null("HostBackup"),host.coop.internet,"host_backup") and bound_to(host.hud.overlay.get_node_or_null("HostLAN"),host.coop,"host_session"),"Idle split host offers backup relay and direct LAN or VPN")
	check(buttons_fit(host.hud),"Split hosting controls fit within their pause panel")
	host.coop.internet.starting=true
	host.coop.status="Cloudflare address pending / 12:34 elapsed / 30:00 limit. Keep playing locally or close online access."
	host.hud.refresh_panel()
	check(not host.hud.overlay.get_node("HostBackup").disabled and host.hud.overlay.get_node("HostOnline").disabled and host.hud.overlay.get_node_or_null("HostLAN")==null and bound_to(host.hud.overlay.get_node_or_null("CloseOnline"),host.coop,"stop_network_host"),"Pending invite allows immediate backup and cancellation but hides LAN hosting")
	check("RESUME to keep playing" in host.hud.overlay.get_node("HostOnlineHelp").text and buttons_fit(host.hud),"Pending split host explains continued local play with separate status space")
	check(host.hud.overlay.get_node("HostOnlineStatus").size.x<=340.1 and host.hud.overlay.get_node("HostOnlineHelp").size.x<=340.1,"Long split host status and guidance wrap within the right column")
	await capture("hybrid-split-pending")
	host.coop.status="Backup relay connecting / 0:03 elapsed..."; host.hud._process(.016)
	check(host.hud.overlay.get_node("HostOnlineStatus").text==host.coop.status,"Pause status updates as the relay stage changes")
	host.coop.internet.starting=false; host.coop.internet.invite="https://example.invalid#fixture"; host.hud.refresh_panel()
	check(bound_to(host.hud.overlay.get_node_or_null("CopyInvite"),host.coop.internet,"copy_invite") and host.hud.overlay.get_node_or_null("HostBackup")==null,"Ready invite replaces startup actions with its copy action")
	# Clear the synthetic invite; real listener/close behavior is checked below.
	host.coop.internet.invite=""; host.coop.local_partners[3]=guest.coop; host.hud.refresh_panel()
	check(host.hud.overlay.get_node_or_null("HostBackup")!=null and host.hud.overlay.get_node_or_null("HostLAN")!=null,"Three-local roster can open its one remaining online slot")
	host.coop.local_partners[4]=guest.coop; host.hud.refresh_panel()
	check(host.hud.overlay.get_node("HostOnline").disabled and host.hud.overlay.get_node_or_null("HostBackup")==null and host.hud.overlay.get_node_or_null("HostLAN")==null,"Four-local roster cannot open backup or LAN hosting")
	host.coop.local_partners.erase(3); host.coop.local_partners.erase(4); host.coop.status="LOCAL CO-OP / 2 OF 4"; host.hud.refresh_panel()
	guest.set_mode("paused")
	check(guest.hud.overlay.get_node_or_null("HostOnline")==null and guest.hud.overlay.get_node_or_null("HostBackup")==null and guest.hud.overlay.get_node_or_null("HostLAN")==null,"Secondary local seat cannot replace the shared listener")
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
	host.coop.internet.invite="https://example.invalid#fixture"; host.hud.refresh_panel()
	check(bound_to(host.hud.overlay.get_node_or_null("CopyInvite"),host.coop.internet,"copy_invite") and bound_to(host.hud.overlay.get_node_or_null("CloseOnline"),host.coop,"stop_network_host") and buttons_fit(host.hud),"Active split host exposes both copy and close without overlapping controls")
	await capture("hybrid-split-ready")
	host.coop.stop_network_host()
	check(host.hud.overlay.get_node_or_null("HostBackup")!=null and host.hud.overlay.get_node_or_null("HostLAN")!=null,"Closing online access restores immediate backup and LAN choices")
	check(not host.coop.network_hosting() and host.coop.avatars.has(2) and guest.coop.active and host.coop.generation==generation,"Closing online access preserves the split session")
	host.coop.host_session(); host.coop.fail_connection("Simulated relay failure")
	check(not host.coop.network_hosting() and host.mode=="paused" and guest.coop.active and host.progress.money==1210 and guest.progress.money==2320,"Relay failure returns to local pause without ending the current run")
	check(host.hud.overlay.get_node("HostOnlineStatus").text=="Simulated relay failure" and host.hud.overlay.get_node_or_null("HostBackup")!=null and buttons_fit(host.hud),"Split host failure keeps its message and recovery controls readable")
	await capture("hybrid-split-host-failure")
	var paths: Array=[]
	for game in split.games: paths.append(game.progress.save_path); game.coop.leave(); set_multiplayer(null,game.get_path())
	split.queue_free(); await process_frame
	for path in paths:
		for suffix in ["",".bak",".tmp"]:
			if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("HYBRID_HOST_UI failures=",failures); quit(1 if failures else 0)
