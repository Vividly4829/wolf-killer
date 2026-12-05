extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	var game=load("res://scripts/main.gd").new()
	game.progress.transient=true
	root.add_child(game)
	game.start_run(true)
	game.player.enabled=false
	await physics_frame
	await physics_frame
	check(game.boats.fleet.is_empty(),"No boats or minimap entries spawn")
	check(game.boats.get_child_count()==0,"No boat visuals or collision bodies remain")
	check(not game.boats.is_physics_processing(),"Removed boat subsystem has no simulation cost")
	var before: Vector3=game.player.position
	check(game.boats.prompt().is_empty() and not game.boats.interact(),"No boarding prompt or interaction")
	check(not game.boats.request(1) and game.boats.occupied(1)==-1,"Boarding is unavailable")
	game.boats.control(1,Vector2(0,-1),false)
	game.boats.place_riders()
	game.boats.apply_snapshot([{"p":Vector3(180,0,130),"yaw":0,"speed":9,"riders":[1],"shore":Vector3.ZERO}])
	game.boats.release_all()
	check(game.player.position==before,"Obsolete controls and snapshots cannot relocate the player")
	check(game.boats.fleet.is_empty() and game.boats.snapshot().is_empty(),"Old snapshots cannot reconstruct retired boats")
	check(not game.world.exploration_data.bridges.is_empty(),"Land crossings remain available")
	var details=game.world.get_node("PhotoCoastalDetails")
	check(details.detail_count>500,"Coastal landmarks remain intact")
	game.queue_free(); await process_frame
	print("BOAT_REMOVAL failures=",failures)
	quit(1 if failures else 0)
