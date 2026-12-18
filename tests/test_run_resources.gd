extends SceneTree
var failures:=0
var paths: Array[String]=[]
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func freeze(game: Node) -> void:
	game.set_process(false); game.player.set_physics_process(false); game.coop.set_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.rituals.set_process(false)
func seed_resources(game: Node,host: Node,peer: int,entries: Dictionary) -> void:
	game.rituals.boons=entries.duplicate(true); game.rituals.save_boons()
	game.progress.money=5000; game.progress.save_progress()
	if peer>1: host.coop.avatars[peer].set_meta("ritual_boons",entries.duplicate(true))
func check_saved(game: Node,credits: int,entries: Dictionary,label: String) -> void:
	var saved=preload("res://scripts/progress_store.gd").new(); saved.save_path=game.progress.save_path; saved.load_progress()
	check(saved.money==credits and saved.ritual_boons==entries,label+" primary save")
	var backup:=ConfigFile.new(); backup.load(saved.save_path+".bak")
	check(backup.get_value("progress","ritual_boons",{})==entries and backup.get_value("progress","money",-1)==credits,label+" recovery save")
func run() -> void:
	create_timer(240).timeout.connect(func(): print("RUN_RESOURCES timeout"); quit(2))
	var rituals=preload("res://scripts/dark_ritual.gd")
	check(is_equal_approx(rituals.stack_weight(1),1) and is_equal_approx(rituals.stack_weight(2),1.75) and is_equal_approx(rituals.stack_weight(3),2.3125),"Power stacks contribute 100%, 75%, then 56.25%")
	check(rituals.surviving_boons({"wolf":1}).is_empty(),"Single remaining power is lost on death")
	check(rituals.surviving_boons({"wolf":3,"bear":1,"angel":1})=={"wolf":2},"Odd total loses half rounded up without discarding every odd stack")
	check(rituals.surviving_boons({"wolf":1,"bear":1,"angel":1,"crow":1}).size()==2,"Four different single powers retain exactly two")
	var first=preload("res://scripts/main.gd").new()
	first.progress.save_path="user://run_resources_host_%d.cfg"%OS.get_process_id()
	first.progress.money=5000; first.progress.ritual_boons={"wolf":5}; first.progress.save_progress()
	root.add_child(first)
	var session=preload("res://scripts/split_session.gd").new()
	session.secondary_save_path="user://run_resources_guest_%d.cfg"%OS.get_process_id()
	root.add_child(session)
	await session.launch(first,4)
	var host=session.games[0]
	for game in session.games:
		freeze(game); paths.append(game.progress.save_path)
		check(game.progress.money==(5000 if game==host else 0) and game.rituals.boons.is_empty(),"Every seat keeps its own balance and clears powers")
	await physics_frame; await physics_frame
	check(host.coop.sheltered_spawns.size()==4,"All four seats have a reserved clear sheltered spawn")
	for index in session.games.size():
		var point: Vector3=session.games[index].player.position
		check(host.coop.spawn_body_clear(point) and host.world.is_safe_position(point),"Each default spawn has body clearance inside shelter")
		for other in range(index):
			check(point.distance_to(session.games[other].player.position)>=host.coop.SPAWN_SEPARATION,"Default seats cannot overlap bodies, cameras or hats")
	for index in session.games.size(): seed_resources(session.games[index],host,index+1,{"wolf":3,"bear":1,"angel":1})
	var guest=session.games[1]
	guest._apply_health_damage(100000)
	check(guest.rituals.boons=={"wolf":2} and host.rituals.count("wolf",2)==2,"Guest death halves total powers on client and authority")
	check(guest.progress.money==5000,"Death keeps money available for same-run resurrection")
	host.coop.receive_local("report_down",[host.coop.generation,guest.coop.revive_revision],2)
	check(guest.rituals.boons=={"wolf":2},"Duplicate death report cannot take powers twice")
	guest.paid_revive()
	check(guest.health==10 and guest.rituals.boons=={"wolf":2} and guest.progress.money==4000,"Paid resurrection preserves the reduced powers")
	guest._apply_health_damage(100000)
	check(guest.rituals.boons=={"wolf":1},"Dying after resurrection halves the remainder again")
	guest.paid_revive()
	# Test a teammate rescue at an unobstructed, shared point.
	var point: Vector3=host.world.exterior_rally_point
	host.player.position=point; guest.player.position=point+Vector3(1,0,0); host.coop.avatars[2].position=guest.player.position
	guest._apply_health_damage(100000)
	check(host.coop.revive_teammate(1,2) and guest.rituals.boons.is_empty(),"Free teammate rescue also keeps the death penalty")
	for game in session.games: game._apply_health_damage(100000)
	check(session.games.all(func(game): return game.mode=="dead"),"All four players enter team wipe")
	host.start_run()
	for game in session.games:
		var expected:=3000 if game==guest else 5000
		check(game.progress.money==expected and game.rituals.boons.is_empty() and game.level==1,"Wipe retry preserves individual balances after purchases")
		check_saved(game,expected,{},"Wipe retry")
	for id in host.coop.avatars: check(host.rituals.count("wolf",id)==0,"Authority has no stale guest power metadata")
	host.coop.receive_local("restore_saved_boons",[{"wolf":999},host.coop.generation],2)
	check(host.rituals.count("wolf",2)==0,"Delayed old-profile power upload cannot undo reset")
	for index in session.games.size(): seed_resources(session.games[index],host,index+1,{"wolf":4,"angel":2})
	host.set_mode("victory"); host.coop.finish_expedition_for_all()
	for game in session.games:
		check(game.progress.money==0 and game.rituals.boons.is_empty(),"Completion clears wallet and powers for all four players")
		check_saved(game,0,{},"Completion")
	guest.coop.ritual_boon("wolf",0)
	check(guest.rituals.boons.is_empty(),"Late reward cannot restore powers after completion")
	host.start_run()
	host.menu_start_money=850; host.menu_start_level=5; host.start_run(false,true)
	for game in session.games: check(game.progress.money==850 and game.rituals.boons.is_empty(),"Explicit starting credit override applies equally to all players")
	for index in session.games.size(): seed_resources(session.games[index],host,index+1,{"wolf":2})
	host.start_run(false,false,5)
	for game in session.games: check(game.progress.money==5000 and game.rituals.boons=={"wolf":2},"Continue retains current-run money and powers")
	# Joining keeps personal credits and resets old powers.
	host.coop.wake_remote(2,false)
	check(guest.progress.money==5000 and guest.rituals.boons.is_empty() and host.rituals.count("wolf",2)==0,"Joining hunter keeps money but clears old powers")
	for game in session.games: game.coop.leave(); set_multiplayer(null,game.get_path())
	session.queue_free(); await process_frame
	for path in paths:
		for suffix in ["",".bak",".tmp"]:
			if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("RUN_RESOURCES failures=",failures); quit(1 if failures else 0)

