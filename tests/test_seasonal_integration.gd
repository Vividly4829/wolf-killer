extends SceneTree
var failures:=0
const TYPES := ["sinterklaas","piet","santa","zombie","troll","snowman"]
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func freeze(game: Node) -> void:
	game.set_process(false); game.player.set_physics_process(false); game.coop.set_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.rituals.set_process(false)
	for animal in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"): animal.set_physics_process(false)
func run() -> void:
	create_timer(180).timeout.connect(func():print("SEASONAL_INTEGRATION timeout");quit(2))
	var original=load("res://scripts/main.gd").new()
	original.progress.save_path="user://seasonal_host_%d.cfg"%OS.get_process_id()
	root.add_child(original)
	var session=load("res://scripts/split_session.gd").new()
	session.secondary_save_path="user://seasonal_guest_%d.cfg"%OS.get_process_id(); root.add_child(session)
	await session.launch(original,2)
	var host=session.games[0]; var guest=session.games[1]
	for game in session.games: freeze(game)
	host.rituals.clear(); guest.rituals.clear()
	var names: Dictionary={}
	for species in TYPES:
		var boon: Dictionary=host.rituals.BOONS[species]
		names[boon.name]=true
		check(not is_equal_approx(float(boon.factor),1.0),species+" perk changes a consumed stat")
		host.rituals.grant(species,0)
		check(not is_equal_approx(host.rituals.factor(boon.effect),1.0),species+" perk affects its live modifier")
	check(names.size()==TYPES.size(),"all seasonal enemies grant distinct named perks")
	host.rituals.boons={"angel":3,"wolf":2,"bear":2,"troll":1}
	check(is_equal_approx(host.rituals.flat_damage(),46.25),"Angel Destroyer retains +20 and diminishing stack returns")
	check(is_equal_approx(host.rituals.factor("damage"),1.4375),"second stack contributes 75% of its initial bonus")
	check(is_equal_approx(host.rituals.factor("resistance"),pow(.8,1.75)*.9),"new and existing defensive perks both contribute")
	for species in TYPES: guest.rituals.grant(species,0)
	var saved=load("res://scripts/progress_store.gd").new(); saved.save_path=guest.progress.save_path; saved.load_progress()
	check(TYPES.all(func(kind):return int(saved.ritual_boons.get(kind,0))==1),"new perks persist to this hunter's save")
	host.coop.wake_remote(2,false,false)
	check(TYPES.all(func(kind):return host.rituals.count(kind,2)==1),"host restores returning hunter's saved perks")
	var health_before: float=host.coop.avatar_maximum(host.coop.avatars[2])
	check(health_before>100 and is_equal_approx(host.coop.avatars[2].health,guest.health) and is_equal_approx(guest.health,health_before),"restored zombie health perk agrees on both current and maximum health")
	var point: Vector3=host.world.exterior_rally_point+Vector3(12,0,12)
	var enemies: Array=[]
	for index in TYPES.size():
		var enemy=host.campaign.spawn_threat(TYPES[index],point+Vector3(index*4,0,0),false)
		enemy.set_physics_process(false); enemies.append(enemy)
		enemy.health=enemy.max_health*.05
		check(host.rituals.eligible(enemy),TYPES[index]+" can grant its boon through sacrifice")
		enemy.health=enemy.max_health; enemy.reaction.down=0
	host.coop.clock+=1; host.coop._process(.1)
	for enemy in enemies:
		var copy=guest.coop.replicas.get(enemy.get_instance_id())
		check(is_instance_valid(copy) and copy.species==enemy.species and is_equal_approx(copy.health,enemy.health),enemy.species+" type and HP reach guest")
		check(is_instance_valid(copy) and copy.model.get_child(0).has_method("set_motion"),enemy.species+" has replicated animated model")
	var troll=enemies[TYPES.find("troll")]
	troll.attack_windup=.6
	host.coop.clock+=1; host.coop._process(.1)
	check(guest.coop.replicas[troll.get_instance_id()].model.get_child(0).attacking,"guest receives the troll attack warning animation")
	# Keep the contact test in reach and clear of scenery even if the spawn
	# search moved an enemy to a different shore.
	point=host.world.exterior_rally_point
	troll.position=point+Vector3.BACK*.75
	guest.player.position=point; host.coop.avatars[2].position=point
	var before_hit: float=guest.health
	troll.strike(host.coop.avatars[2],10.0)
	check(guest.health<before_hit and is_equal_approx(guest.health,host.coop.avatars[2].health),"first hit after restoring health perk stays synchronized")
	check(troll.max_health==1000 and troll.scale.is_equal_approx(Vector3.ONE*1.45),"troll has requested1000HP and scaled anatomy")
	var report: Dictionary=troll.receive_ballistic_hit(30,troll.to_global(Vector3(0,1.65,.28)),troll.global_basis*Vector3.FORWARD,"body",0,1,.8)
	check(report.organs.has("brain") and report.species=="troll" and troll.health>0,"troll precision shot uses scaled humanoid anatomy")
	var present=load("res://scripts/present_projectile.gd").new(); present.game=host; present.attacker=enemies[2]
	host.add_child(present); present.position=point+Vector3.UP*12; present.velocity=Vector3.DOWN*8; present.set_physics_process(false)
	host.coop.clock+=1; host.coop._process(.1)
	check(guest.coop.bolt_replicas.has(present.get_instance_id()) and guest.coop.bolt_replicas[present.get_instance_id()].get_child(0).get_child_count()==3,"guest sees the wrapped present projectile")
	var snowman=enemies[TYPES.find("snowman")]
	snowman.attack_windup=.7
	host.coop._process(.1)
	check(guest.coop.replicas[snowman.get_instance_id()].model.get_child(0).winding,"second screen shows the raised snowball")
	var ball=load("res://scripts/snowball_projectile.gd").new()
	ball.game=host; ball.attacker=snowman; host.add_child(ball)
	ball.position=point+Vector3.UP*3; ball.set_physics_process(false)
	host.coop._process(.1)
	check(guest.coop.bolt_replicas[ball.get_instance_id()].has_meta("snowball"),"second screen shows the flying snowball")
	var before_snow: float=guest.health
	var p1_hp: float=host.health
	snowman.apply_projectile_hit(host.coop.avatars[2],8.0)
	# The saved guest has one stack each of Snow Guard and Stoneblood.
	check(is_equal_approx(guest.health,before_snow-24.0*.65*.9) and is_equal_approx(guest.health,host.coop.avatars[2].health) and host.health==p1_hp,"second hunter's Snow Guard and Stoneblood stack once on both screens without hurting P1")
	troll.damage(10000,true)
	host.coop.clock+=1; host.coop._process(.1)
	check(guest.coop.replicas[troll.get_instance_id()].dead,"troll death synchronizes")
	host.progress.money=1250; guest.progress.money=2375
	host.set_mode("victory"); host.coop.finish_expedition_for_all()
	check(host.progress.money==0 and guest.progress.money==0 and guest.mode=="victory","full expedition resets every hunter wallet")
	guest.coop.grant_money(500,host.coop.reward_serial+100)
	host.coop.award(500)
	check(host.progress.money==0 and guest.progress.money==0,"late rewards cannot refill finished expedition wallets")
	saved.load_progress(); check(saved.money==0,"victory wallet reset is saved")
	# A later join is not a participant in the completed expedition.
	host.coop._peer_left(2)
	guest.coop.setup_local(host.coop,2); guest.set_mode("connecting")
	guest.progress.money=777; guest.progress.save_progress()
	host.coop._peer_connected(2)
	check(guest.mode=="connection_error" and guest.progress.money==777 and not host.coop.avatars.has(2),"joining a completed expedition preserves an uninvolved hunter's wallet")
	var paths: Array=[]
	for game in session.games: paths.append(game.progress.save_path); game.coop.leave()
	session.queue_free(); await process_frame
	for path in paths:
		for suffix in ["",".bak",".tmp"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("SEASONAL_INTEGRATION failures=",failures); quit(1 if failures else 0)
