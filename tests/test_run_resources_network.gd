extends "res://tests/test_seasonal_network.gd"
func scenario() -> String: return "RUN_RESOURCES"
func run_host() -> void:
	if not await wait_report("joined"): return
	var id: int=reports.joined.peer
	check(game.rituals.count("zombie",id)==0,"Authority rejects saved powers on online join")
	for i in 8: game.rituals.give(id,"wolf")
	for i in 3: game.rituals.give(id,"angel")
	game.coop.award(5000)
	probe.rpc_id(id,"command","death",{})
	if not await wait_report("death"): return
	check(game.rituals.count("wolf",id)==4 and game.rituals.count("angel",id)==1,"Host keeps exactly five of eleven guest power stacks")
	probe.rpc_id(id,"command","resurrect",{})
	if not await wait_report("resurrect"): return
	check(game.coop.avatars[id].health==10 and game.rituals.count("wolf",id)==4,"Paid resurrection retains reduced powers on authority")
	probe.rpc_id(id,"command","second_death",{})
	if not await wait_report("second_death"): return
	check(game.rituals.count("wolf",id)==2 and game.rituals.count("angel",id)==0,"Second death removes half the remaining stacks")
	game._apply_health_damage(100000)
	check(game.mode=="dead","Online party reaches team wipe")
	game.start_run()
	probe.rpc_id(id,"command","restart",{})
	if not await wait_report("restart"): return
	check(game.progress.money==5000 and game.rituals.boons.is_empty() and game.rituals.count("wolf",id)==0,"Host retains earnings and clears powers")
	game.rituals.give(id,"wolf"); game.rituals.give(1,"wolf"); game.coop.award(800)
	probe.rpc_id(id,"command","earned",{})
	if not await wait_report("earned"): return
	game.level=14
	game.campaign.rng.seed=30010
	game.intermission=true
	game.player.position=game.world.exterior_rally_point
	game.begin_wave()
	game.campaign._process(7)
	game._apply_health_damage(10000)
	check(game.mode=="waiting","Guest can finish the defense with the host down")
	for mob in game.campaign.defense.attackers:
		if mob is IslandWolf: mob.damage(100000)
		else: mob.damage(100000,true)
	game.campaign._process(.1)
	check(game.is_player_safe() and game.health==game.maximum_health() and game.mode=="playing","Clearing a wave revives the host at home")
	probe.rpc_id(id,"command","regroup",{"epoch":game.coop.generation})
	if not await wait_report("regroup"): return
	check(not game.kill_board.rows.is_empty(),"Final hits recorded before wave cleanup")
	game.set_mode("victory"); game.coop.finish_expedition_for_all()
	game.coop.send_to(id,"ritual_boon",["wolf",0])
	game.coop.send_to(id,"grant_money",[500,game.coop.reward_serial+1])
	probe.rpc_id(id,"command","victory",{})
	if not await wait_report("victory"): return
	check(game.progress.money==0 and game.rituals.boons.is_empty(),"Online completion clears host resources")
	probe.rpc_id(id,"command","done",{})
	await create_timer(.3).timeout
func run_guest() -> void:
	if not await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)):
		check(false,"ENet join completed"); return
	var joined:=check(game.health==100 and game.progress.money==0 and game.rituals.boons.is_empty(),"Online guest starts with zero money and powers")
	probe.rpc_id(1,"report","joined",joined,{})
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front()
		var before:=failures
		match request.stage:
			"death":
				check(await wait_for(func():return game.rituals.count("wolf")==8 and game.rituals.count("angel")==3 and game.progress.money==5000),"Guest earned eleven powers and funds this run")
				game._apply_health_damage(100000)
				check(await wait_for(func():return game.mode=="waiting" and game.rituals.boons=={"wolf":4,"angel":1}),"Online death halves powers immediately")
				game.coop.send_to(1,"report_down",[game.coop.generation,game.coop.revive_revision])
				await create_timer(.3).timeout
				check(game.rituals.boons=={"wolf":4,"angel":1},"Repeated down RPC cannot charge power loss twice")
			"resurrect":
				game.paid_revive()
				check(await wait_for(func():return game.health==10 and game.progress.money==4000 and game.mode=="playing"),"Online paid revive restores same run")
				check(game.rituals.boons=={"wolf":4,"angel":1},"Resurrection cannot restore removed powers")
			"second_death":
				game._apply_health_damage(100000)
				await create_timer(.4).timeout
				check(game.rituals.boons=={"wolf":2},"Death after resurrection halves powers again")
			"restart":
				check(await wait_for(func():return game.mode=="playing" and game.health==100 and game.progress.money==4000 and game.rituals.boons.is_empty()),"Wipe retry keeps guest balance after paid revive over ENet")
			"earned":
				check(await wait_for(func():return game.progress.money==4800 and game.rituals.count("wolf")==1),"New run can earn fresh money and powers")
			"regroup":
				check(await wait_for(func():return game.coop.generation>=request.data.epoch and game.health==game.maximum_health()),"Guest receives defense respawn and epoch")
				check(game.is_player_safe() and game.health==game.maximum_health() and game.progress.money>=4800 and game.rituals.count("wolf")==1,"Online survivor regroups without losing money or powers")
			"victory":
				check(await wait_for(func():return game.mode=="victory"),"Online victory arrives reliably")
				await create_timer(.3).timeout
				check(game.progress.money==0 and game.rituals.boons.is_empty() and game.progress.ritual_boons.is_empty(),"Online completion clears all resources and ignores late rewards")
			"done": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
