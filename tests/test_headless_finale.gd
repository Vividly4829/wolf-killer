extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	create_timer(150).timeout.connect(func(): quit(2))
	var game=preload("res://scripts/main.gd").new()
	game.progress.transient=true; game.progress.save_path="user://headless_finale_qa.cfg"
	root.add_child(game); game.start_run()
	game.set_process(false); game.player.set_physics_process(false)
	game.campaign.rng.seed=30010
	game.campaign.set_process(false); game.supernatural.set_process(false)
	game.level=30; game.player.position=game.world.exterior_rally_point; game.begin_wave()
	var defense=game.campaign.defense
	for i in range(1,3):
		game.campaign._process(13)
		check(not defense.attackers.is_empty() and defense.attackers.all(func(a): return a.get("species")!="headless_horseman"),"No early boss in wave %d"%i)
		for actor in defense.attackers: actor.damage(100000)
		game.campaign._process(.1)
		await process_frame
	game.campaign._process(13)
	await process_frame
	for actor in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"): actor.set_physics_process(false)
	var bosses: Array=game.nodes_in_group("campaign_threats").filter(func(a): return a.species=="headless_horseman")
	check(bosses.size()==1 and game.wave_total==3 and defense.remaining==13,"third attack includes one Horseman and helpers")
	var boss: Node3D=bosses[0]
	check(boss.get_meta("mission",false) and game.campaign.target_nodes().has(boss),"boss is a required radar target")
	for wolf in game.wolves.duplicate(): wolf.damage(100000)
	for actor in game.nodes_in_group("campaign_threats"):
		if actor!=boss: actor.damage(100000,true)
	await process_frame
	check(game.wave_kills==2 and game.mode=="playing" and not game.campaign.job_ready(),"finale cannot complete while the boss lives")
	var start: Vector3=boss.position
	for tick in 1500:
		preload("res://scripts/route_search.gd").spent=0
		boss._physics_process(.05)
		if boss.position.distance_to(game.player.position)<15: break
	check(start.distance_to(game.player.position)>40 and boss.position.distance_to(game.player.position)<15,"Horseman advances from beyond the crossing into attack range")
	game.shot_review.begin_shot()
	var area: Area3D=boss.find_children("*","Area3D",true,false)[0]
	var hp: float=boss.health
	game.resolve_weapon_hit({"collider":area,"position":boss.position+Vector3(.4,1,0),"normal":Vector3.RIGHT},Vector3.LEFT,game.weapon_spec(),8)
	check(boss.health<hp and game.shot_review.reports.back().species=="headless_horseman","real weapon resolution records mounted boss hit without missing report fields")
	game.shot_review._process(.016)
	check(game.shot_review.wildlife.species=="headless_horseman" and game.shot_review.wildlife.scene.get_child_count()>5,"shot review builds mounted silhouette without a human head")
	game.progress.money=900; game.rituals.boons={"wolf":4,"angel":2}; game.rituals.save_boons()
	boss.damage(100000,true); game.campaign._process(.1); await process_frame
	check(game.mode=="victory" and game.progress.money==0 and game.rituals.boons.is_empty(),"boss kill completes finale and clears run money and powers")
	game.queue_free(); await process_frame; await process_frame
	print("HEADLESS FINALE failures=",failures); quit(1 if failures else 0)
