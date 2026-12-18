extends SceneTree
## Solo campaign encounter, including the warning, approach, dodge and reward.
const Director = preload("res://scripts/campaign_director.gd")
var game: Node3D
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1

func balls() -> Array:
	return game.nodes_in_group("enemy_bolts").filter(func(b): return b.spec.id=="enemy_snowball" and not b.is_queued_for_deletion())

func run() -> void:
	AudioServer.set_bus_mute(0,true)
	create_timer(150).timeout.connect(func(): print("FAIL snowman timeout"); quit(2))
	check(not Director.encounter_choices(1).has("snowmen") and Director.encounter_choices(2).has("snowmen") and not Director.encounter_choices(30).has("snowmen"), "army enters at level two and leaves the boss finale alone")
	check(Director.snowman_army_size(2,1)==5 and Director.snowman_army_size(10,2)==7 and Director.snowman_army_size(29,4)==10, "army grows with wave and hunters up to ten")
	game=load("res://scripts/main.gd").new()
	game.progress.transient=true
	game.progress.save_path="user://snowmen_%d.cfg"%OS.get_process_id()
	root.add_child(game)
	game.start_run()
	game.set_process(false)
	game.player.set_physics_process(false)
	game.campaign.set_process(false)
	game.supernatural.set_process(false)
	game.guardians.set_physics_process(false)
	game.world.weather.set_process(false)
	game.level=2
	game.player.position=game.world.exterior_rally_point
	game.set_mode("playing")
	var campaign=game.campaign
	campaign.rng.seed=6713
	campaign.begin()
	await process_frame
	for actor in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"):
		actor.set_physics_process(false)
	var quota: int=game.wave_total
	campaign.event="snowmen"
	campaign.event_at=0
	campaign._process(.1)
	campaign._process(5.8)
	check(campaign.warned and not campaign.event_started, "warning precedes the army by six seconds")
	campaign._process(.3)
	var army: Array=game.nodes_in_group("campaign_threats").filter(func(a): return a.species=="snowman")
	check(army.size()==5 and army.all(func(a): return not a.get_meta("mission",true) and not game.world.is_mob_excluded(a.position)), "five optional attackers spawn outside sanctuary")
	if army.size()==5:
		for actor in army: actor.set_physics_process(false)
		var lead=army[0]
		var start: Vector3=lead.position
		# The island's route planner shares a time budget per rendered frame.
		for i in 240:
			await process_frame
			lead._physics_process(.05)
			if lead.position.distance_to(start)>1: break
		check(lead.position.distance_to(start)>.5, "a spawned snowman walks toward the hunters")
		await fight(lead)
		check(game.wave_total==quota and game.wave_kills==0, "optional army does not change mission objectives")
	campaign.clear_round()
	await process_frame
	await process_frame
	check(balls().is_empty() and game.nodes_in_group("campaign_threats").is_empty(), "clearing the round removes the army and snowballs")
	game.queue_free()
	await process_frame
	await process_frame
	print("SNOWMAN_FAILURES=",failures)
	quit(1 if failures else 0)

func fight(actor: Node3D) -> void:
	# Use actual island ground and line of sight for the approach to the player.
	var nav=game.world.wolf_nav
	var clear:=false
	for i in 24:
		var p: Vector3=game.player.position+Vector3.BACK.rotated(Vector3.UP,i*TAU/24)*6
		var cell: int=nav.nearest_reachable(p.x,p.z,1.5)
		if cell<0: continue
		actor.position=nav.point(cell)
		if actor.visible_to(game.player.position):
			clear=true
			break
	check(clear,"found a clear throwing lane on the island")
	if not clear: return
	actor.clear_ground_path()
	actor.think=0
	actor.first_volley=true
	actor.warning=0
	actor.cooldown=0
	for i in 20:
		actor._physics_process(.05)
		if actor.attack_windup>0: break
	var model=actor.model.get_child(0)
	check(model.winding and actor.attack_windup>0 and balls().is_empty(), "AI shows the windup before the first throw")
	var original: Vector3=game.player.position
	var sidestep: Vector3=(original-actor.position).cross(Vector3.UP).normalized()
	game.player.position+=sidestep*3
	model._process(.8)
	var hand: Vector3=model.release_position()
	actor._physics_process(.81)
	check(model.releasing and balls().size()==1 and balls()[0].global_position.is_equal_approx(hand), "one snowball leaves the raised mitten")
	if balls().is_empty(): return
	var ball=balls()[0]
	ball.set_physics_process(false)
	var hp: float=game.health
	ball._physics_process(1.0)
	check(game.health==hp and actor.cooldown>3, "moving after the warning dodges the fixed aim")
	ball.queue_free()
	game.player.position=original
	actor._physics_process(.4)
	check(balls().is_empty() and not model.releasing,"recovery prevents immediate repeat shots")
	actor.cooldown=0
	actor.begin_throw(game.player)
	game.player.position=game.world.bed_wake_position
	actor._physics_process(.9)
	check(balls().is_empty() and not model.winding,"entering the cabin cancels an attempted throw")
	game.player.position=original
	actor.cooldown=0
	actor.begin_throw(game.player)
	model._process(.8)
	actor._physics_process(.81)
	if not balls().is_empty():
		ball=balls()[0]
		ball.set_physics_process(false)
		ball._physics_process(1.0)
	check(game.health==hp-24 and game.player.bleeding_rate==0, "standing still takes one non-bleeding snowball hit")
	var report: Dictionary=actor.receive_ballistic_hit(10,actor.to_global(Vector3(0,1.56,.285)),-actor.global_basis.z,"head",0)
	check(report.species=="snowman" and report.organs.is_empty() and report.damage==15 and report.bleed==0, "review describes packed snow with a head bonus")
	var display=load("res://scripts/wildlife_xray.gd").new()
	game.add_child(display)
	var hits: Array[Dictionary]=[report]
	display.review(hits)
	check(display.species=="snowman" and display.scene.get_child_count()>4, "review renders snowman sections")
	display.queue_free()
	actor.health=5
	actor._physics_process(.1)
	check(game.rituals.eligible(actor) and actor.attack_windup==0, "disabled snowmen offer the Snow Guard power")
	game.rituals.grant("snowman",0)
	check(is_equal_approx(game.rituals.factor("snow_resistance"),.65), "first Snow Guard stack protects against 35 percent of snowball damage")
	var before: int=game.progress.money
	actor.damage(100,true)
	actor.damage(100,true)
	await physics_frame
	await process_frame
	check(actor.dead and not model.is_processing() and game.progress.money==before+35, "one bounty and a frozen pose on defeat")
