extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game=preload("res://scripts/main.gd").new()
	game.progress.transient=true
	root.add_child(game)
	game.start_run()
	game.mode="playing"
	game.level=30
	game.intermission=false
	# No friendly decoys in this one-on-one pursuit.
	game.guardians.cats.clear()
	var nav=game.world.wolf_nav
	var start:=Vector3.INF
	# Find a long, open lane on the main island, with a clear lateral exit.
	for cell in nav.reachable:
		var p: Vector3=nav.point(cell)
		if p.distance_to(game.world.exterior_rally_point)>30 or p.z>-5: continue
		if not nav.line_clear(p.x,p.z,p.x+17,p.z) or not nav.line_clear(p.x+2,p.z,p.x+2,p.z+4): continue
		if not game.world.nav.line_clear(p.x,p.z,p.x+17,p.z): continue
		if absf(nav.height_at(p.x+17,p.z)-p.y)>2.0: continue
		start=p
		break
	if not start.is_finite():
		print("FAIL no pursuit lane")
		quit(1)
		return
	var passed:=true
	for sideways in [true,false]:
		game.player.position=nav.move_position(start,4.0,0)
		game.health=100
		var bear=game.campaign.spawn_threat("bear",start,false)
		bear.position=start
		bear.hear(game.player.position)
		bear.warning=0
		var dodged:=false
		var ran:=0.0
		for frame in 120:
			if sideways and bear.committed_swing>0: dodged=true
			var distance: float=game.player.SPRINT_SPEED/60.0
			var step:=Vector3.BACK*distance if dodged else Vector3.RIGHT*distance
			var before: Vector3=game.player.position
			game.player.position=game.world.nav.move_position(before,step.x,step.z)
			ran+=step.normalized().dot(game.player.position-before)
			bear._physics_process(1./60)
			if bear.swing_number>0: break
		print("Dodge ",sideways," sprint m ",ran," swings ",bear.swing_number," HP ",game.health)
		if bear.swing_number!=1 or ran<4 or game.health!=(100 if sideways else 0): passed=false
		bear.queue_free()
	print("PASS sprint pursuit" if passed else "FAIL sprint pursuit")
	quit(0 if passed else 1)
