extends "res://tests/test_snowman_network.gd"
func scenario() -> String: return "UNICORN"
func run_host() -> void:
	if not await wait_report("joined"): return
	var peer: int=reports.joined.peer; var lane:=open_lane()
	if not check(not lane.is_empty(),"fixture finds an exposed clear charging lane"): return
	game.set_mode("playing"); game.health=100; game.player.reset_at(lane.observer)
	var victim=game.coop.avatars[peer]; victim.position=lane.victim; victim.health=100
	game.coop.send_to(peer,"correct_position",[lane.victim,false,0.0])
	probe.rpc_id(peer,"command","position",{"position":lane.victim})
	if not await wait_report("position"): return
	var quota: int=game.wave_total
	var actor=game.campaign.spawn_threat("unicorn",lane.start,false); actor.set_physics_process(false)
	check(not actor.get_meta("mission",false) and game.wave_total==quota,"optional unicorn spawn preserves mission quota")
	check(actor.begin_charge(victim),"host starts a warned charge targeting the real online hunter")
	probe.rpc_id(peer,"command","warning",{"id":actor.get_instance_id(),"p":actor.position,"seed":actor.appearance_seed})
	if not await wait_report("warning"): return
	check(actor.health==680 and victim.health==100 and game.health==100,"client attack and damage attempts cannot modify authority")
	actor._physics_process(.96); actor.advance_rush(.01)
	probe.rpc_id(peer,"command","gallop",{"id":actor.get_instance_id()})
	if not await wait_report("gallop"): return
	for tick in 25:
		if actor.rush_left<=0: break
		actor.advance_rush(.04)
	check(victim.health==0 and game.health==100,"authoritative charge damages only the intended remote hunter for 102 damage")
	probe.rpc_id(peer,"command","hit",{"id":actor.get_instance_id()})
	if not await wait_report("hit"): return
	actor.damage(10000,true)
	probe.rpc_id(peer,"command","death",{"id":actor.get_instance_id()})
	if not await wait_report("death"): return
	var id: int=actor.get_instance_id(); actor.queue_free(); await process_frame
	probe.rpc_id(peer,"command","cleanup",{"id":id})
	if not await wait_report("cleanup"): return
	game.coop.set_process(false); probe.rpc_id(peer,"command","done",{})
	if not await wait_report("done"): return
	probe.rpc_id(peer,"command","release",{})
	check(await wait_for(func():return not game.coop.avatars.has(peer),8),"guest disconnects before host cleanup")
func run_guest() -> void:
	if not check(await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)),"guest joins a real loopback ENet host"): return
	probe.rpc_id(1,"report","joined",game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,{})
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front(); var before:=failures
		match request.stage:
			"position":
				check(await wait_for(func():return game.mode=="playing" and game.player.position.distance_to(request.data.position)<.05,8),"guest reaches the outdoor charge lane")
			"warning":
				if not check(await wait_for(func():return game.coop.replicas.has(request.data.id),12),"unicorn actor arrives through real snapshots"): return
				var actor=game.coop.replicas[request.data.id]; var rig=actor.model.get_child(0)
				check(actor.species=="unicorn" and actor.health==680 and actor.appearance_seed==request.data.seed and actor.position.distance_to(request.data.p)<.05,"replica preserves unicorn identity, health, seed and pose")
				check(actor.limbs.parts.size()==4 and rig.bones.has("Mane2") and rig.skeleton.get_bone_count()==25,"guest loads the complete skinned model and all four wound zones")
				check(await wait_for(func():return actor.attack_windup>.9 and rig.windup>.9,8),"exact windup reaches the guest visual")
				actor.damage(99999,true); check(not actor.begin_charge(game.player) and actor.health==680,"replica cannot author damage or initiate a new charge")
			"gallop":
				var actor=game.coop.replicas[request.data.id];var rig=actor.model.get_child(0)
				check(await wait_for(func():return actor.rush_left<18 and actor.rush_left>17 and actor.current_motion_speed==32 and rig.charging and rig.motion==32,8),"charge distance, speed and lowered-horn state replicate")
			"hit":
				check(await wait_for(func():return game.health==0,8),"only host-authorized horn impact removes guest health")
				check(game.coop.avatars[1].health==100,"host observer remains unharmed on the client")
			"death":
				check(await wait_for(func():return game.coop.replicas[request.data.id].dead,8),"authoritative death reaches the unicorn replica")
			"cleanup":
				check(await wait_for(func():return not game.coop.replicas.has(request.data.id),8),"removed unicorn replica is cleaned up")
			"done": probe.rpc_id(1,"report","done",failures==0,{}); continue
			"release": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
