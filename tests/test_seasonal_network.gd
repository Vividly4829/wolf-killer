extends SceneTree
## Real two-process ENet checks. Run via tools/run_seasonal_network.py.
const TYPES := ["sinterklaas","piet","santa","zombie","troll"]
var game: Node3D
var probe: Node
var commands: Array[Dictionary]=[]
var reports: Dictionary={}
var failures:=0
class NetworkProbe extends Node:
	var test: SceneTree
	@rpc("authority","reliable")
	func command(stage: String,data: Dictionary={}) -> void:
		test.commands.append({"stage":stage,"data":data})
	@rpc("any_peer","reliable")
	func report(stage: String,ok: bool,details: Dictionary={}) -> void:
		if multiplayer.is_server(): test.reports[stage]={"ok":ok,"details":details,"peer":multiplayer.get_remote_sender_id()}
func scenario() -> String: return "SEASONAL"
func _initialize() -> void: call_deferred("run")
func check(ok: bool,message: String) -> bool:
	print("PASS " if ok else "FAIL ",message)
	if not ok: failures+=1
	return ok
func wait_for(predicate: Callable,seconds: float=100.0) -> bool:
	var deadline:=Time.get_ticks_msec()+int(seconds*1000)
	while not predicate.call() and Time.get_ticks_msec()<deadline: await create_timer(.05).timeout
	return predicate.call()
func wait_report(stage: String) -> bool:
	if not await wait_for(func():return reports.has(stage)):
		check(false,"timed out waiting for guest "+stage); return false
	return check(reports[stage].ok,"guest confirmed "+stage)
func finish(host: bool) -> void:
	print(scenario(),"_NETWORK_", "HOST" if host else "CLIENT", " failures=",failures)
	game.coop.leave(); quit(1 if failures else 0)
func run() -> void:
	var host:=OS.get_cmdline_user_args().has("--host")
	game=load("res://scripts/main.gd").new()
	game.progress.save_path="user://seasonal_network_%d.cfg"%OS.get_process_id()
	game.progress.transient=true
	if not host: game.progress.ritual_boons={"zombie":1}
	root.add_child(game)
	game.set_process(false); game.player.set_physics_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.rituals.set_process(false)
	probe=NetworkProbe.new(); probe.name="SeasonalNetworkProbe"; probe.test=self; game.add_child(probe)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="): game.coop.port=int(arg.get_slice("=",1))
	if host:
		game.coop.host_session()
		print(scenario(),"_NETWORK_HOST_LISTENING")
		await run_host()
	else:
		game.coop.join_session("127.0.0.1")
		await run_guest()
	finish(host)
func run_host() -> void:
	if not await wait_report("joined"): return
	var id: int=reports.joined.peer
	if not check(game.coop.avatars.has(id),"real ENet peer has authority avatar"): return
	if not await wait_for(func():return game.rituals.count("zombie",id)==1):
		check(false,"saved zombie perk RPC reached host"); return
	check(is_equal_approx(game.coop.avatar_maximum(game.coop.avatars[id]),120.0) and is_equal_approx(game.coop.avatars[id].health,120.0),"saved health perk agrees with host authority")
	var point: Vector3=game.world.exterior_rally_point+Vector3(15,0,15)
	var ids: Dictionary={}
	var enemies: Array=[]
	for index in TYPES.size():
		var enemy=game.campaign.spawn_threat(TYPES[index],point+Vector3(index*4,0,0),false)
		enemy.set_physics_process(false); enemies.append(enemy); ids[TYPES[index]]=enemy.get_instance_id()
	var troll: Node3D=enemies.back(); troll.attack_windup=.7
	var present=load("res://scripts/present_projectile.gd").new(); present.game=game; present.attacker=enemies[2]
	game.add_child(present); present.position=point+Vector3.UP*12; present.velocity=Vector3.DOWN*8; present.set_physics_process(false)
	game.world.weather.season=3; game.world.weather.hour=22; game.world.weather.blood_moon=false
	game.world.weather.condition="snow"; game.world.weather.encounter_weather=""; game.world.weather.revision=77; game.world.weather.apply()
	var expected: Dictionary={"ids":ids,"present":present.get_instance_id(),"weather":game.world.weather.snapshot()}
	probe.rpc_id(id,"command","replication",expected)
	if not await wait_report("replication"): return
	game.rituals.give(id,"troll")
	probe.rpc_id(id,"command","perk",{})
	if not await wait_report("perk"): return
	check(game.rituals.count("troll",id)==1 and is_equal_approx(game.rituals.factor("resistance",id),.9),"new troll perk modifies remote authority damage resistance")
	troll.damage(10000,true)
	probe.rpc_id(id,"command","death",{"id":ids.troll})
	if not await wait_report("death"): return
	game.progress.money=1250; game.coop.award(375)
	probe.rpc_id(id,"command","paid",{})
	if not await wait_report("paid"): return
	game.set_mode("victory"); game.coop.finish_expedition_for_all()
	# Same reliable RPC channel: this deliberately late award must be ignored.
	game.coop.send_to(id,"grant_money",[500,game.coop.reward_serial+1])
	probe.rpc_id(id,"command","victory",{})
	if not await wait_report("victory"): return
	check(game.progress.money==0,"host wallet is zero after complete expedition")
	probe.rpc_id(id,"command","done",{})
	await create_timer(.3).timeout
func run_guest() -> void:
	if not await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)):
		check(false,"guest ENet join completed"); return
	var joined:=check(game.coop.local_peer_id==0 and game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,"guest uses a real ENet network peer")
	joined=check(is_equal_approx(game.health,120.0) and game.rituals.count("zombie")==1,"guest starts with saved zombie health perk") and joined
	probe.rpc_id(1,"report","joined",joined,{})
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front()
		var before:=failures
		match request.stage:
			"replication":
				var expected: Dictionary=request.data
				if not await wait_for(func():return expected.ids.values().all(func(id):return game.coop.replicas.has(id)) and game.coop.bolt_replicas.has(expected.present) and game.world.weather.snapshot()==expected.weather):
					check(false,"all actors, present and weather arrive over ENet")
				else:
					for species in TYPES:
						var actor=game.coop.replicas[expected.ids[species]]
						check(actor.species==species and actor.model.get_child(0).has_method("set_motion"),species+" model replicated over ENet")
					var troll=game.coop.replicas[expected.ids.troll]
					check(troll.health==1000 and troll.max_health==1000 and troll.scale.is_equal_approx(Vector3.ONE*1.45),"troll1000HP and visual/anatomy scale replicated")
					check(troll.model.get_child(0).attacking,"troll attack warning animation replicated")
					check(game.coop.bolt_replicas[expected.present].get_child(0).get_child_count()==3,"Santa wrapped present replicated")
					check(game.world.weather.snapshot()==expected.weather and game.world.weather.active_condition()=="snow" and game.world.weather.visibility_multiplier()<.5,"full night/snow weather and visibility state replicated")
			"perk":
				if not await wait_for(func():return game.rituals.count("troll")==1): check(false,"new troll perk received")
				check(is_equal_approx(game.rituals.factor("resistance"),.9) and game.progress.ritual_boons.get("troll",0)==1,"new perk affects client and persistent profile")
			"death":
				check(await wait_for(func():return game.coop.replicas.has(request.data.id) and game.coop.replicas[request.data.id].dead),"troll death reaches guest")
			"paid":
				check(await wait_for(func():return game.progress.money>=375),"ordinary money reward reaches guest before victory")
			"victory":
				check(await wait_for(func():return game.mode=="victory"),"victory arrives reliably")
				await create_timer(.3).timeout
				check(game.progress.money==0,"guest wallet remains zero after deliberate late award")
			"done": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
