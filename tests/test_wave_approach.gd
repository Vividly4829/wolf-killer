extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = preload("res://scripts/main.gd").new()
	game.progress.transient=true
	root.add_child(game)
	game.start_run()
	game.set_process(false)
	game.player.set_physics_process(false)
	var director=game.campaign
	director.set_process(false)
	game.level=25
	game.player.position=game.world.exterior_rally_point
	director.job=director.preview()
	director.rng.seed=480
	var guest=preload("res://scripts/coop_avatar.gd").new()
	guest.peer_id=2
	game.add_child(guest)
	game.coop.avatars[2]=guest
	var checked:=0
	var failed:=false
	var nav=game.world.wolf_nav
	var island:=PackedVector2Array()
	for v in game.world.world_data.islandOutline: island.append(Vector2(v[0],v[1]))
	for wave in director.encounter_choices(25):
		director.approach.reserved.clear()
		director.event=wave
		director.round_wolves_spawned=0
		guest.position=game.player.position
		director.event_origin=director.encounter_point()
		guest.position=director.event_origin
		var before: int=game.get_child_count()
		director.launch_event()
		var count:=0
		for i in range(before,game.get_child_count()):
			var actor=game.get_child(i)
			if not (actor in game.wolves or actor.is_in_group("campaign_threats") or actor.is_in_group("wildlife")): continue
			var p: Vector3=actor.position
			var cell: int=nav.at(p.x,p.z)
			var flat:=Vector2(p.x,p.z)
			var shore:=Rect2()
			for v in game.world.world_data.islandOutline: shore=shore.expand(Vector2(v[0],v[1]))
			if shore.grow(20).has_point(flat) or flat.distance_to(Vector2(guest.position.x,guest.position.z))<40 or flat.distance_to(Vector2(game.player.position.x,game.player.position.z))<40 or not nav.valid(cell) or nav.distances[cell]<0 or nav.deck_at(p.x,p.z)>=0:
				print("FAIL ",wave," ",p)
				failed=true
			count+=1
		print(wave," ",director.approach.crossing," ",count," ",director.event_origin)
		if count==0: failed=true
		checked+=count
	game.coop.avatars.erase(2)
	game.mode="playing"
	game.intermission=false
	director.approach.reserved.clear()
	var inland: Array=director.approach.inland_fronts(game)
	if inland.size()<2: failed=true
	for route in inland:
		director.approach.slots=route.slots
		for i in 14:
			if not director.approach.allows(game,director.approach.take(route.center)): failed=true
	director.approach.reserved.clear()
	for bank in director.approach.banks:
		var start: Vector3=director.approach.choose(game,director.rng,bank.end)
		var scout=director.spawn_threat("gringe",start,false,true)
		director.advance(scout)
		var crossed:=false
		for tick in 1400:
			# Each manual physics tick gets a fresh planning budget.
			preload("res://scripts/route_search.gd").spent=0
			scout._physics_process(.05)
			if nav.deck_at(scout.position.x,scout.position.z)>=0:
				crossed=true
			if crossed and Geometry2D.is_point_in_polygon(Vector2(scout.position.x,scout.position.z),island) and nav.deck_at(scout.position.x,scout.position.z)<0: break
		print("crossing ",bank.name," ",start," -> ",scout.position," ",crossed)
		if not crossed or not Geometry2D.is_point_in_polygon(Vector2(scout.position.x,scout.position.z),island) or nav.deck_at(scout.position.x,scout.position.z)>=0: failed=true
		scout.queue_free()
	print("banks ",director.approach.banks.size()," actors ",checked)
	print("FAIL wave approach" if failed else "PASS wave approach")
	quit(1 if failed else 0)
