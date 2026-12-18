extends "res://tests/test_dark_ritual.gd"
# Exercise the real species scripts, including their own death and payout handlers.
func create_actor(kind: String,point: Vector3) -> Node3D:
	if kind in ["wolf","werewolf"]:
		var wolf=spawn(kind,point)
		game.wolves.append(wolf)
		return wolf
	var script_name:=kind
	match kind:
		"deer","moose","rabbit","mink","duck","goose": script_name="wildlife"
		"wererabbit": script_name="were_rabbit"
		"bear","raider": script_name="campaign_threat"
		"angel","devil": script_name="supernatural_actor"
		"sinterklaas","piet","santa","zombie","troll": script_name="seasonal_enemy"
		"crow","creeper": script_name+="_enemy"
		"confederate","nazi": script_name="period_soldier"
	var actor: Node3D=load("res://scripts/"+script_name+".gd").new()
	actor.game=game
	actor.species=kind
	game.add_child(actor)
	actor.set_physics_process(false)
	actor.position=point
	return actor

func run() -> void:
	game=preload("res://scripts/main.gd").new()
	game.progress.transient=true
	root.add_child(game)
	game.start_run()
	game.set_process(false)
	game.player.set_physics_process(false)
	game.campaign.set_process(false)
	game.supernatural.set_process(false)
	game.rituals.set_process(false)
	var kinds:=["wolf","werewolf","deer","moose","rabbit","wererabbit","duck","goose","mink","bear","raider","legionary","musketeer","confederate","nazi","angel","devil","sinterklaas","piet","santa","zombie","troll","gringe","pumpkin_man","snowman","crow","creeper","unicorn","armoured_polar_bear","headless_horseman"]
	for kind in kinds:
		var point:=Vector3(140,80,140)
		var actor:=create_actor(kind,point)
		actor.health=actor.max_health*.05
		actor.reaction.hold_incapacitated()
		game.player.position=point+Vector3.BACK*2
		game.supernatural.sacrifices.clear()
		await physics_frame
		await physics_frame
		var boon: String=game.rituals.kind(actor)
		var stacks: int=game.rituals.count(boon)
		var funds: int=game.progress.money
		check(game.rituals.nearest()==actor and game.rituals.start(1,actor.get_instance_id()),kind+" available for sacrifice")
		game.rituals._process(4.1)
		check(actor.dead and game.rituals.count(boon)==stacks+1 and game.progress.money>funds,kind+" grants credits and exactly one stack")
		check(not game.rituals.eligible(actor),kind+" cannot pay twice")
		actor.queue_free()
		await process_frame
	game.queue_free()
	await process_frame
	print("ALL_OFFERINGS failures=",failures)
	quit(1 if failures else 0)
