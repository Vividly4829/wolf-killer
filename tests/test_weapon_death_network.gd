extends "res://tests/test_snowman_network.gd"
## Reuses its muted, transient-profile, real ENet runner and orderly teardown.
func scenario() -> String: return "WEAPON_DEATH"
func seed_inventory() -> void:
	game.progress.owned.assign([0,9,35,9,1,37]); game.progress.stowed.assign([9,37])
	game.current_slot=0; game.current_weapon=0; game._replenish_ammunition()
	game.progress.stowed.erase(37); game._equip_slot(5); game.progress.stowed.append(37)
	game.progress.money=5000; game.health=100; game.weapon_loss_applied=false
func run_host() -> void:
	if not await wait_report("joined"): return
	var peer: int=reports.joined.peer
	seed_inventory()
	probe.rpc_id(peer,"command","death",{})
	if not await wait_report("death"): return
	check(game.progress.owned.size()==6 and game.coop.avatars[peer].health==0 and game.coop.avatars[peer].weapon_index==0,"guest death leaves host inventory intact and synchronizes surviving weapon")
	game.coop.send_to(peer,"weapon_death_loss",[game.coop.generation,0])
	probe.rpc_id(peer,"command","duplicate",{})
	if not await wait_report("duplicate"): return
	probe.rpc_id(peer,"command","paid",{})
	if not await wait_report("paid"): return
	check(game.coop.avatars[peer].health==10 and game.coop.avatars[peer].weapon_index==0,"host retains correct weapon after online paid revival")
	game.coop.send_to(peer,"weapon_death_loss",[game.coop.generation,0])
	game.coop.send_to(peer,"weapon_death_loss",[game.coop.generation-1,1])
	probe.rpc_id(peer,"command","stale",{})
	if not await wait_report("stale"): return
	var point: Vector3=game.world.exterior_rally_point
	game.player.position=point; game.coop.avatars[peer].position=point+Vector3(1,0,0)
	game.coop.send_to(peer,"correct_position",[game.coop.avatars[peer].position,false,0.0])
	probe.rpc_id(peer,"command","position",{"p":game.coop.avatars[peer].position})
	if not await wait_report("position"): return
	# Authority may learn about death before the guest's local damage event.
	for i in 4: game.rituals.give(peer,"wolf")
	game.coop.avatars[peer].health=0; game.coop.mark_down(peer)
	probe.rpc_id(peer,"command","second_death",{})
	if not await wait_report("second_death"): return
	check(game.coop.revive_teammate(1,peer),"host can perform a real free teammate revive after second death")
	probe.rpc_id(peer,"command","free",{})
	if not await wait_report("free"): return
	game._apply_health_damage(100000)
	check(game.progress.owned==[0,9,35] and game.mode=="waiting","online host death applies the same half-inventory penalty")
	probe.rpc_id(peer,"command","revive_host",{})
	if not await wait_report("revive_host"): return
	check(game.health==10 and game.progress.owned==[0,9,35,9,1,37] and game.progress.money==5000 and game.current_weapon==37,"online guest rescue restores host inventory and keeps money")
	game._apply_health_damage(100000)
	check(game.progress.owned==[0,9,35],"next death halves the restored inventory")
	game.coop.set_process(false)
	probe.rpc_id(peer,"command","done",{})
	if not await wait_report("done"): return
	probe.rpc_id(peer,"command","release",{})
	check(await wait_for(func():return not game.coop.avatars.has(peer),8),"weapon regression disconnects guest before ending host")
func run_guest() -> void:
	if not check(await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)),"weapon test guest joins real ENet transport"): return
	probe.rpc_id(1,"report","joined",game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,{})
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"weapon test host command timeout"); return
		var request: Dictionary=commands.pop_front(); var before:=failures
		match request.stage:
			"death":
				seed_inventory(); game._apply_health_damage(100000)
				check(game.progress.owned==[0,9,35] and game.progress.stowed==[9] and game.copy_magazines.size()==3,"online guest immediately loses half including duplicates and stored equipment")
				check(game.current_weapon==0 and game.current_slot==0 and game.ammo[37]==0 and game.reserve_ammo[37]==0,"online guest unequips removed gun and clears its ammo")
				game.coop.send_to(1,"report_down",[game.coop.generation,game.coop.revive_revision])
				await create_timer(.2).timeout
			"duplicate":
				check(game.progress.owned==[0,9,35],"duplicate authority loss and client down messages cannot halve twice")
			"paid":
				game.paid_revive()
				check(await wait_for(func():return game.health==10 and game.mode=="playing",8),"online guest paid revival is acknowledged")
				check(game.progress.owned==[0,9,35] and game.progress.money==4000 and game.copy_magazines.size()==3,"paid online revival preserves all three surviving copies")
			"stale":
				check(game.progress.owned.size()==3 and not game.weapon_loss_applied,"old life/epoch penalty packets cannot affect current life")
			"position":
				check(await wait_for(func():return game.player.position.distance_to(request.data.p)<.05,8),"online hunters share a clear teammate revival location")
			"second_death":
				check(game.progress.owned==[0] and game.weapon_loss_applied,"authority-first death immediately removes half of the remainder")
				game._apply_health_damage(100000)
				check(game.progress.owned==[0] and game.health==0,"later local damage processing cannot charge that death again")
			"free":
				check(await wait_for(func():return game.health==10 and game.mode=="playing",8) and game.progress.owned==[0,9,35] and game.progress.money==4000,"online teammate rescue returns the full pre-down inventory and wallet")
				check(game.rituals.count("wolf")==2,"authority-first rescue removes half the powers once")
			"revive_host":
				check(await wait_for(func():return game.coop.avatars[1].health==0,8),"guest observes host death")
				game.coop.send_to(1,"request_revive",[1,game.coop.generation])
				check(await wait_for(func():return game.coop.avatars[1].health==10,8),"guest revive request restores host through authority")
				check(game.progress.owned==[0,9,35],"host death and revival never charge the guest inventory")
			"done": game.coop.set_process(false)
			"release": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
