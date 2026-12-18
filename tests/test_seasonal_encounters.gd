extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	var Director=preload("res://scripts/campaign_director.gd")
	for kind in ["sinterklaas","santa","zombies"]:
		check(Director.encounter_choices(1).has(kind),kind+" can occur in opening hunt")
	var finale: Dictionary=preload("res://scripts/campaign_catalog.gd").wave(30,4)
	check(finale.kill.get("troll")==10 and not finale.kill.has("vampire"),"finale requires exactly ten trolls even for four players")
	var game=preload("res://scripts/main.gd").new()
	game.progress.transient=true; root.add_child(game); game.start_run()
	game.set_process(false); game.player.set_physics_process(false); game.campaign.set_process(false)
	game.player.position=game.world.exterior_rally_point; game.set_mode("playing")
	for actor in game.nodes_in_group("campaign_threats"): actor.queue_free()
	await process_frame
	game.level=1; game.campaign.event="sinterklaas"; game.campaign.event_origin=game.campaign.encounter_point(); game.campaign.launch_event()
	var actors=game.nodes_in_group("campaign_threats")
	check(actors.filter(func(a): return a.species=="sinterklaas").size()==1,"Sinterklaas encounter has leader")
	check(actors.filter(func(a): return a.species=="piet").size()==2,"opening Sinterklaas gang has two helpers")
	check(actors.all(func(a): return not a.get_meta("mission",false)),"optional gang leaves mission quota unchanged")
	for actor in actors: actor.set_physics_process(false)
	game.campaign.event="santa"; game.campaign.launch_event()
	var santa=game.nodes_in_group("campaign_threats").filter(func(a): return a.species=="santa")[0]
	santa.set_physics_process(false)
	check(santa.position.y>santa.home.y+12 and santa.model.get_child(0).deer_legs.size()==16,"Santa flies with four articulated reindeer")
	check(game.sounds.samples.has("santa_hoho") and game.sounds.samples.santa_hoho.get_length()>1.8,"Santa has audible ho-ho-ho recording")
	santa.position=game.player.position+Vector3(0,13,14); santa.target=game.player; santa.throw_present()
	var gift=game.nodes_in_group("enemy_bolts").filter(func(a): return a.spec.id=="enemy_present")[0]
	gift.set_physics_process(false)
	check(is_equal_approx(gift.velocity.length(),8.0),"gift travels at dodgeable eight metres per second")
	var original: Vector3=gift.velocity
	game.player.position+=Vector3(5,0,0); gift._physics_process(.01)
	check(gift.velocity.is_equal_approx(original),"gift does not home after hunter moves")
	santa.health=santa.max_health*.06; santa.reaction.hold_incapacitated()
	var original_height: float=santa.position.y; santa._physics_process(.25)
	check(santa.position.y<original_height and game.rituals.eligible(santa),"incapacitated Santa descends and can be sacrificed")
	game.campaign.event="zombies"; game.campaign.launch_event()
	var zombies=game.nodes_in_group("campaign_threats").filter(func(a): return a.species=="zombie")
	check(zombies.size()==4,"early zombie wave has four slow zombies")
	for actor in zombies: actor.set_physics_process(false)
	var troll=game.campaign.spawn_threat("troll",game.player.position+Vector3(0,0,2),true)
	troll.set_physics_process(false)
	check(troll.health==1000 and troll.max_health==1000,"troll has exactly 1000 HP")
	for kind in ["sinterklaas","piet","santa","zombie","troll"]:
		check(game.rituals.BOONS.has(kind),kind+" has its own ritual perk")
	var zombie=zombies[0]
	zombie.position=game.player.position+Vector3(0,0,1.4); zombie.cooldown=0; zombie.warning=0; zombie.alerted=true; zombie.think=20
	var hp: float=game.health
	zombie._physics_process(.02)
	check(game.health==hp and zombie.attack_windup>0,"zombie attack has visible windup")
	zombie._physics_process(zombie.attack_windup+.01)
	check(game.health<hp,"zombie deals damage after windup")
	var guest=preload("res://scripts/main.gd").new(); guest.progress.transient=true; root.add_child(guest)
	game.coop.setup_local(guest.coop,1); guest.coop.setup_local(game.coop,2); game.coop._peer_connected(2)
	game.coop.clock+=1; game.coop._process(.2)
	for actor in game.nodes_in_group("campaign_threats"):
		check(guest.coop.replicas.has(actor.get_instance_id()) and guest.coop.replicas[actor.get_instance_id()].species==actor.species,actor.species+" replicates to co-op")
	check(guest.coop.bolt_replicas.has(gift.get_instance_id()),"wrapped present visual replicates to co-op")
	for local in [game,guest]: local.coop.leave(); local.queue_free()
	await process_frame; await process_frame
	print("SEASONAL ENCOUNTERS failures=",failures); quit(1 if failures else 0)
