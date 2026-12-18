extends SceneTree
var game: Node3D
var failures := 0
var checks := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,caption: String) -> void:
	checks+=1
	if not ok: failures+=1; print("FAIL / ",caption)
func start(number: int) -> void:
	game.level=number; game.intermission=true; game.set_mode("playing")
	game.player.position=game.world.exterior_rally_point
	game.health=100; game.world.weather.wake(number); game.begin_wave()
func run() -> void:
	create_timer(300).timeout.connect(func(): print("FAIL campaign timeout"); quit(2))
	game=preload("res://scripts/main.gd").new()
	game.progress.save_path="user://campaign_test_%d.cfg"%OS.get_process_id()
	root.add_child(game); game.set_process(false); game.player.set_physics_process(false)
	game.start_run()
	var c=game.campaign
	var catalog=preload("res://scripts/campaign_catalog.gd")
	check(not catalog.wave(17,1).get("defense",false) and catalog.wave(17,2).get("defense",false),"Mixed co-op hunt crosses threshold")
	check(not catalog.wave(4,3).get("defense",false) and catalog.wave(4,4).get("defense",false),"Count required kills, exclude spare wolves")
	c.rng.seed=1730
	for hunters in range(1,5):
		var prev:=Vector2i.ZERO
		for level in range(4,31):
			var size: Vector2i=c.defense.formation(level,hunters)
			check(size.x>=prev.x and size.y>=prev.y and size.x<=26,"Formation scales with level")
			prev=size
	check(c.defense.formation(30,1)==Vector2i(20,9),"Final solo guard has nine heavy attackers")
	check(c.defense.formation(30,4)==Vector2i(26,12),"Full party gets twelve heavy attackers")
	c.set_process(false)
	for number in range(1,31):
		start(number)
		await process_frame
		for a in game.nodes_in_group("wildlife")+game.wolves+game.nodes_in_group("campaign_threats"): a.set_physics_process(false)
		check(c.running and c.job.number==number,"Starts wave %d"%number)
		check(game.wave_total>0,"Has objective %d"%number)
		check(game.world.weather.blood_moon==(number%5==0),"Moon schedule %d"%number)
		check(game.wolves.size()>=int(c.job.wolves)+int(c.job.bosses),"Enough wolves, with optional extra packs %d"%number)
		check(c.items.is_empty(),"No pack or cabin search objectives")
		for item in c.items:
			check(game.world.wolf_nav.reachable.has(game.world.wolf_nav.at(item.position.x,item.position.z)),"Reachable mission item %d"%number)
		check(bool(c.job.get("defense",false))==(number in [14,19,22,23,26,28,30]),"Correct defense schedule %d"%number)
		if not c.job.get("defense",false):
			var air=game.nodes_in_group("campaign_threats").filter(func(a): return a.get_meta("round_angel",false) and not a.is_queued_for_deletion())
			check(air.size()==1 and not air[0].get_meta("mission"),"One optional angel per ordinary level")
		if c.job.get("defense",false):
			var defense=c.defense
			check(defense.wave==1 and game.wave_total==1 and defense.countdown==6,"One assault with advance warning")
			check(defense.roster[0]!=defense.roster[1] and defense.roster[1]!=defense.roster[2] and defense.roster[0]!=defense.roster[2],"Three distinct common enemies")
			c._process(defense.countdown-.1)
			check(defense.attackers.is_empty(),"No early attack")
			c._process(.2)
			check(defense.attackers.size()==defense.formation(number,1).x+1+int(number==30),"Bounded formation")
			var entries: Dictionary={}
			var posts: Dictionary={}
			var bosses:=0
			var angels:=0
			for actor in defense.attackers:
				actor.set_physics_process(false)
				if actor.get_meta("round_angel",false):
					angels+=1
					check(actor.get_meta("mission") and c.approach.allows(game,actor.position),"Required airborne attacker starts offshore")
					continue
				entries[actor.get_meta("entry_crossing")]=true
				posts[actor.get_meta("defense_rally")]=true
				if actor.get("species")=="headless_horseman": bosses+=1
				check(c.approach.allows(game,actor.position),"Off-island attacker")
			var bears=defense.attackers.filter(func(a):return a.get("species")=="armoured_polar_bear")
			check(bears.is_empty() or (number>=18 and bears.size()==c.polar_bear_patrol_size(number,1) and bears.all(func(a):return a.pack_members==bears)),"Defense bears deploy as a complete pack")
			check(entries.size()==4,"Four attack routes %d"%number)
			check(posts.size()==entries.size(),"Each column approaches a different side of the house")
			check(angels==1,"Exactly one angel per defense wave")
			check(bosses==(1 if number==30 else 0),"Only final wave includes Horseman")
			var copy=preload("res://scripts/island_defense.gd").new()
			copy.apply_snapshot(bytes_to_var(var_to_bytes(c.snapshot().defense)))
			check(copy.status()==defense.status(),"Co-op wave status")
			for i in defense.attackers.size():
				if i==defense.attackers.size()-1:
					c._process(.2)
					check(defense.remaining==1 and not c.job_ready(),"Last attacker required")
				defense.attackers[i].damage(100000)
			c._process(.2)
			check(game.wave_kills==1,"One wave cleared")
			check(c.job_ready() and defense.countdown==0 and defense.attackers.is_empty(),"No second formation")
		# Complete the actual kill objectives (using vital hits for the new actors).
		for wolf in game.wolves.duplicate():
			if wolf.get_meta("mission",false): wolf.damage(100000)
		for actor in game.nodes_in_group("campaign_threats"):
			if not actor.dead and actor.get_meta("mission",false):
				if actor.species in ["troll","headless_horseman"]:
					# The finale includes high-HP enemies that survive a single vital hit.
					actor.damage(actor.health,true)
					check(actor.dead,"Defeated required "+actor.species)
					continue
				var organs=preload("res://scripts/human_xray.gd").ORGANS if actor.species=="raider" else preload("res://scripts/wildlife_anatomy.gd").organs("bear")
				var report=actor.receive_ballistic_hit(.1,actor.to_global(organs[0].center-Vector3.RIGHT*.35),actor.global_basis*Vector3.RIGHT,"body",0,1,1.15)
				check(actor.dead and report.instant_fatal,"Vital heart hit is fatal when penetration reaches it")
		# Required hunts count at death without creating a retrieval item.
		if not c.job.hunt.is_empty():
			# This test freezes the director. Advance the regular population
			# check, which supplies the fourth rabbit on Winter Provisions.
			c._process(c.repair_timer+.01)
		for key in c.job.hunt:
			var animals=game.nodes_in_group("wildlife").filter(func(a): return not a.dead and c.species_key(a.species)==key)
			check(animals.size()>=int(c.job.hunt[key]),"Enough animals for %d %s"%[number,key])
			for i in mini(animals.size(),int(c.job.hunt[key])):
				animals[i].damage(1000)
				check(game.level==number,"Finish is deferred until damage resolves")
		check(c.items.size()==int(c.job.sites)+int(c.job.search),"Hunts create no retrieval items")
		if number==26: check(c.items.is_empty() and c.job.hunt.is_empty(),"Defense replaces provision hunt")
		# Searches count onsite; no home or destination interaction is needed.
		for item in c.items.duplicate():
			game.player.position=item.position
			var previous: int=game.wave_kills
			check(c.interact(1),"Interact with mission item %d"%number)
			check(item.taken and game.wave_kills==previous+1,"Search counts immediately")
		check(c.job_ready(),"All goals ready %d"%number)
		await process_frame
		check(game.mode==("victory" if number==30 else "resting"),"Round completion mode %d"%number)
		check(game.level==(30 if number==30 else number+1),"Correct next wave %d"%number)
		print("WAVE ",number," checked")
	# Optional encounters never enter quotas; every event dispatch path executes.
	for event in ["snowmen","wolves","carcass_pack","scent_pack","migration","crossfire","patrol","scout","pursuit","bear","bear_claim","fog","rain","wind","fever"]:
		start(17); await process_frame
		var total: int=game.wave_total
		c.event=event; c.warn_event(); c.launch_event()
		check(c.event_started and game.wave_total==total,"Optional event preserves job: "+event)
		if event=="fever": check(c.fever,"Fever applies")
		if event=="fog": check(game.world.get_node("CoastalAtmosphere").environment.fog_density>.02,"Fog applies")
	# Explosives satisfy hunts just like bullets; exercise the actual blast path.
	for weapon_id in [24,25,34]:
		start(1); await process_frame
		var deer=game.nodes_in_group("wildlife").filter(func(a): return a.species=="deer" and not a.dead)[0]
		deer.set_physics_process(false); deer.position=Vector3(200,80,200)
		game.player.position=Vector3(220,80,200)
		game.shot_review.begin_shot(true)
		var explosive=preload("res://scripts/crossbow_bolt.gd").new()
		game.add_child(explosive)
		explosive.launch(game,deer.position+Vector3.UP*.5,Vector3.FORWARD,game.WeaponCatalog.weapon(weapon_id))
		explosive.set_physics_process(false)
		explosive.detonate()
		check(deer.dead and game.wave_kills==1,"Explosive deer kill counts: weapon %d"%weapon_id)
		c.animal_killed(deer)
		check(game.wave_kills==1,"Blast victim counted only once")
		await process_frame
		check(game.level==2 and game.mode=="resting","Explosive kill completes hunt: weapon %d"%weapon_id)
	# Legacy blast flags cannot permanently disqualify surviving animals.
	start(2); await process_frame
	var old_blast_victim=game.nodes_in_group("wildlife").filter(func(a): return a.species=="deer" and not a.dead)[0]
	old_blast_victim.set_meta("ruined_meat",true); old_blast_victim.damage(1000)
	check(game.wave_kills==1,"Previously blast-hit deer still counts toward hunt")
	start(12); await process_frame
	var raider=game.nodes_in_group("campaign_threats")[0]
	var report=raider.receive_ballistic_hit(.1,raider.to_global(Vector3(-.15,1.65,0)),raider.global_basis*Vector3.RIGHT,"head",0,1,.42)
	check(raider.dead and report.instant_fatal and report.species=="raider","Raider brain fatal / human xray")
	# Round data can be serialised without objects.
	var state: Dictionary=c.snapshot()
	check(bytes_to_var(var_to_bytes(state))==state,"Mission snapshot serialises")
	start(7); await process_frame
	check(c.items.is_empty() and not c.interact(1),"Removed search cannot produce progress")
	await process_frame
	check(game.level==7 and game.mode=="playing","Only hunt objective advances former mixed-search wave")
	start(2); await process_frame
	var prey=game.nodes_in_group("wildlife").filter(func(a): return a.species=="deer")
	prey[0].damage(1000,false)
	check(game.wave_kills==0,"Predation cannot satisfy a hunt")
	prey[1].damage(1000); c.animal_killed(prey[1])
	await process_frame
	check(game.wave_kills==1 and game.level==2,"Duplicate kill cannot finish quota early")
	start(1); await process_frame
	game.nodes_in_group("wildlife").filter(func(a): return a.species=="deer")[0].damage(1000)
	start(2)
	await process_frame
	check(game.level==2 and game.mode=="playing" and game.wave_kills==0,"Old completion cannot finish new round")
	start(1); await process_frame
	game.nodes_in_group("wildlife").filter(func(a): return a.species=="deer")[0].damage(1000)
	game.progress.money=1234; game.progress.owned.assign([0,1]); game.damage_player(10000)
	await process_frame
	check(game.level==1 and game.progress.money==1234 and game.progress.owned==[0],"Same-frame death removes half the weapons immediately")
	check(game.mode=="dead" and game.health==0,"Queued completion cannot revive a same-frame death")
	game.start_run()
	check(game.progress.money==1234 and game.progress.owned==[0] and game.rituals.boons.is_empty(),"Next run keeps money, clears powers and retains the already-reduced inventory")
	for suffix in ["",".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(game.progress.save_path+suffix))
	print("CAMPAIGN / ",checks," checks / ",failures," failures")
	game.queue_free(); await process_frame; quit(1 if failures else 0)
