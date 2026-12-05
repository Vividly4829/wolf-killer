extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	var original=load("res://scripts/main.gd").new(); original.progress.transient=true; root.add_child(original)
	var session=load("res://scripts/split_session.gd").new(); session.secondary_save_path="user://boat_retirement_%d.cfg"%OS.get_process_id(); root.add_child(session)
	await session.launch(original)
	var host=session.games[0]; var guest=session.games[1]
	for game in session.games:
		game.progress.transient=true; game.set_process(false); game.player.set_physics_process(false); game.coop.set_process(false); game.campaign.set_process(false)
	check(host.boats.fleet.is_empty() and guest.boats.fleet.is_empty(),"Host and guest spawn no boats")
	var before: Vector3=guest.player.position
	guest.coop.send_to(1,"boat_interact",[])
	guest.coop.send_to(1,"boat_control",[Vector2(0,-1),false])
	host.coop.send_all("boat_state",[[{"p":Vector3(180,0,130),"yaw":0,"speed":9,"riders":[2],"shore":Vector3.ZERO}]])
	check(host.boats.occupied(2)<0 and guest.boats.occupied(2)<0,"Legacy network requests cannot board or recreate a boat")
	check(guest.player.position==before,"Network boat packets cannot move a hunter")
	host.coop.clock+=1; host.coop._process(.2)
	check(guest.boats.snapshot().is_empty(),"Regular multiplayer snapshots keep the fleet empty")
	for game in session.games:
		game.coop.leave()
		for suffix in ["",".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(game.progress.save_path+suffix))
	print("BOAT_REMOVAL_COOP failures=",failures)
	quit(1 if failures else 0)
