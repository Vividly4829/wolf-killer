extends Node
## Four-player ENet co-op. The host owns waves, animals and projectile hit tests.
const PORT := 27896
var port := PORT
var internet: Node
const WildlifeActor=preload("res://scripts/wildlife.gd")
const Avatar = preload("res://scripts/coop_avatar.gd")
var game: Node3D
var slots: Dictionary = {}
# Gross rewards received this round; purchases never subtract from this ledger.
var reward_serial:=0
var received_reward_serial:=-1
var finished_generation:=-1
var round_earnings: Dictionary = {1: 0}
var earning_slots: Dictionary = {1: 1}
var local_spawn := Vector3.ZERO
var local_yaw := 0.0
var sheltered_spawns: Array[Vector3]=[]
const SPAWN_SEPARATION := 1.3
var revive_revision := 0
# One entry per fallen hunter, cleared on revival, recovery or departure.
var downed: Dictionary = {}
var generation := 0
var active := false
var avatars: Dictionary = {}
var replicas: Dictionary = {}
var bolt_replicas: Dictionary = {}
var local_area: Area3D
var clock := 0.0
var last_snapshot := 0.0
var last_draw_tick: int = -1
const SnapshotStream = preload("res://scripts/snapshot_stream.gd")
var snapshot_stream := SnapshotStream.new()
var received_snapshot := -1
var last_shot: Dictionary = {}
var coffee_ready: Dictionary = {}
var shooter := 1
var current_serial := -1
var previous_wave := -1
var previous_mode := ""
var status := "Solo"
var join_address := "127.0.0.1"
var awaiting_spawn := false
var paid_revive_pending := false
var join_deadline := 0
var connection_error := ""
var requested_host := false
var internet_host_requested:=false
var backup_host_requested:=false
func _ready() -> void:
	name = "Coop"
	internet=preload("res://scripts/internet_invite.gd").new(); internet.coop=self; add_child(internet)
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_left)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_failed)
# Local seats and online peers share one authoritative roster and four-player budget.
var local_partners: Dictionary = {}
var local_peer_id := 0
var local_sender := 0
var rejected_network_peers: Dictionary = {}
func server() -> bool:
	if local_peer_id>0: return local_peer_id==1
	var peer:=multiplayer.multiplayer_peer
	if peer and peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED: return not active
	return multiplayer.is_server()
func peer_id() -> int:
	if local_peer_id>0: return local_peer_id
	var peer:=multiplayer.multiplayer_peer
	if peer and peer.get_connection_status()==MultiplayerPeer.CONNECTION_DISCONNECTED: return 0 if active else 1
	return multiplayer.get_unique_id()
func sender_id() -> int: return local_sender if local_sender>0 else multiplayer.get_remote_sender_id()
func client() -> bool: return active and not server()
func send_to(id: int,method: String,args: Array = []) -> void:
	var partner = local_partners.get(id)
	if local_partners.has(id):
		if not is_instance_valid(partner) or not partner.active:return
		if method=="state":
			# Local state consumers read the animal records synchronously.
			# They copy retained injuries and severed limbs in apply_animal_life.
			# Isolate other mutable payloads (mission, loot, boats) per seat.
			var local:=args.duplicate()
			for i in local.size():
				if i!=1 and (local[i] is Array or local[i] is Dictionary):
					local[i]=local[i].duplicate(true)
			partner.receive_local(method,local,peer_id())
		else:
			partner.receive_local(method,args.duplicate(true),peer_id())
		return
	if multiplayer.multiplayer_peer is OfflineMultiplayerPeer: return
	callv("rpc_id",[id,method]+args)
func send_all(method: String,args: Array = [],include_self: bool = false) -> void:
	for id in connected_peers(): send_to(id,method,args)
	if include_self: callv(method,args)
func receive_local(method: String,args: Array,source: int) -> void:
	if not active or not local_partners.has(source): return
	var previous:=local_sender
	local_sender=source
	callv(method,args)
	local_sender=previous
func setup_local(partner: Variant,id: int) -> void:
	leave()
	local_peer_id=id; active=true
	var partners: Array = partner if partner is Array else [partner]
	for other in partners:
		if other != self: local_partners[partners.find(other)+1 if partner is Array else (2 if id==1 else 1)] = other
	status="LOCAL CO-OP / FRIENDLY FIRE ON"
	local_area=Avatar.hitbox(game.player,id)
func network_hosting() -> bool:
	return active and server() and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer
func can_accept_network_peer(id: int) -> bool:
	return id!=1 and not local_partners.has(id) and not avatars.has(id) and avatars.size()<3
func direct_addresses() -> String:
	var addresses: Array[String]=[]
	for ip in IP.get_local_addresses():
		if ":" in ip or not ip.is_valid_ip_address(): continue
		var parts:=ip.split(".")
		var second:=int(parts[1])
		if parts[0]=="100" and second>=64 and second<=127:
			addresses.push_front(ip) # Shared address space used by private mesh VPNs.
		elif parts[0]=="10" or ip.begins_with("192.168.") or (parts[0]=="172" and second>=16 and second<=31):
			addresses.append(ip)
	return ", ".join(addresses.slice(0,4))

func update_host_status() -> void:
	if not server(): return
	var local_count:=1+local_partners.size()
	if network_hosting():
		var kind: String="LAN / VPN"
		if internet_host_requested: kind=internet.provider if not internet.provider.is_empty() else "INTERNET"
		var total_limit:=4
		if internet.provider=="BACKUP" and is_instance_valid(internet.backup.tunnel):
			total_limit=mini(4,local_count+internet.backup.tunnel.guest_limit())
		status="%s / %d LOCAL / %d OF %d"%[kind,local_count,avatars.size()+1,total_limit]
		if not internet_host_requested:
			var addresses:=direct_addresses()
			status+="\nFriend enters your LAN or VPN IP in JOIN (UDP %d)."%port
			if not addresses.is_empty(): status+="\n"+addresses
	else: status="LOCAL CO-OP / %d OF 4 / FRIENDLY FIRE ON"%(avatars.size()+1) if local_peer_id>0 else "Solo"
func prepare_host_transport() -> bool:
	if local_peer_id>1:
		game.show_notice("Player 1 opens online hosting from their pause menu.",5); return false
	if network_hosting() or internet.starting:
		game.show_notice("Online hosting is already open or starting.",4); return false
	if local_peer_id==1:
		if local_partners.size()>=3:
			game.show_notice("Four local hunters fill this session. Use two or three local players to invite a friend.",6); return false
	else: leave()
	connection_error=""
	requested_host=true
	return true
func activate_host_transport(peer: MultiplayerPeer) -> void:
	multiplayer.multiplayer_peer=peer
	active=true
	if not is_instance_valid(local_area): local_area=Avatar.hitbox(game.player,1)
	update_host_status()
func finish_host_transport() -> void:
	if local_peer_id==0: game.start_from_menu()
	update_host_status()
	if game.mode=="paused": game.hud.refresh_panel()
func stop_network_host() -> void:
	if internet: internet.stop()
	var remote_ids: Array=[]
	for id in avatars:
		if not local_partners.has(id): remote_ids.append(id)
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	multiplayer.auth_callback=Callable(); multiplayer.server_relay=true; multiplayer.refuse_new_connections=false
	for id in remote_ids: _peer_left(id)
	rejected_network_peers.clear()
	active=local_peer_id>0
	update_host_status()
	if game.mode=="paused": game.hud.refresh_panel()
func host_session() -> void:
	if not prepare_host_transport(): return
	internet_host_requested=false
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_server(port,maxi(1,3-local_partners.size()))
	if result!=OK:
		fail_connection("Could not host on UDP %d: %s. Close another hosted game before retrying." % [port,error_string(result)])
		return
	activate_host_transport(peer)
	finish_host_transport()
func join_session(address: String) -> void:
	if is_instance_valid(game.split_session): return
	leave()
	requested_host=false
	join_address=address.strip_edges()
	if join_address.begins_with("https://") or join_address.begins_with("wss://"):
		internet.join_invite(join_address); return
	if join_address.is_empty():
		fail_connection("Enter the host's IP address before joining.")
		return
	connection_error=""
	status="CONNECTING TO "+join_address
	awaiting_spawn=true
	join_deadline=Time.get_ticks_msec()+30000
	game.set_mode("connecting")
	var peer := ENetMultiplayerPeer.new()
	var result := peer.create_client(join_address,port)
	if result!=OK:
		fail_connection("Could not join %s: %s" % [join_address,error_string(result)])
		return
	multiplayer.multiplayer_peer = peer
	active = true
func leave() -> void:
	snapshot_stream.clear(); received_snapshot=-1
	downed.clear()
	paid_revive_pending=false
	if game.guardians: game.guardians.release_all()
	if game.boats: game.boats.release_all()
	if internet: internet.stop()
	multiplayer.auth_callback=Callable()
	multiplayer.refuse_new_connections=false
	multiplayer.server_relay=true
	local_partners.clear(); local_peer_id=0; local_sender=0; rejected_network_peers.clear()
	active = false
	reward_serial=0; received_reward_serial=-1; finished_generation=-1
	awaiting_spawn=false
	slots.clear()
	generation = 0
	revive_revision = 0
	if multiplayer.multiplayer_peer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for avatar in avatars.values(): avatar.queue_free()
	avatars.clear()
	for animal in replicas.values(): animal.queue_free()
	replicas.clear()
	for bolt in bolt_replicas.values(): bolt.queue_free()
	bolt_replicas.clear()
	if is_instance_valid(local_area): local_area.queue_free()
	status = "Solo"
	previous_wave = -1
func _failed() -> void:
	if join_address.begins_with("https://") or join_address.begins_with("wss://"):
		fail_connection("Internet connection ended. Check the host is still playing and ask for the latest invite.")
		return
	fail_connection("Connection to %s ended. Check that the host is still running and has a free player slot (LAN port %d)." % [join_address,port])
func fail_connection(message: String) -> void:
	if local_peer_id==1 and is_instance_valid(game.split_session):
		stop_network_host()
		connection_error=message; status=message
		game.show_notice(message,10)
		if game.mode=="paused": game.hud.refresh_panel()
		return
	leave()
	connection_error=message
	status=message
	game.set_mode("connection_error")
func retry_connection() -> void:
	if requested_host:
		if not internet_host_requested: host_session()
		elif backup_host_requested: internet.host_backup()
		else: internet.host()
	else: join_session(join_address)
func _connected() -> void:
	status = "CONNECTED / WAITING FOR HOST SPAWN"
	game.start_from_menu()
	game.set_mode("connecting")
	local_area = Avatar.hitbox(game.player,peer_id())
	send_to(1,"ready_player",[])
func _peer_connected(id: int) -> void:
	if not server(): return
	# Local seats are created before opening the listener. An online ID must not replace one.
	if avatars.has(id) or (network_hosting() and local_partners.has(id)):
		rejected_network_peers[id]=true; multiplayer.disconnect_peer(id); return
	if game.mode=="victory":
		send_to(id,"expedition_closed",[]); return
	if avatars.size()>=3:
		rejected_network_peers[id]=true; multiplayer.disconnect_peer(id); return
	var avatar = Avatar.new()
	avatar.peer_id = id
	var slot := 1
	while slots.values().has(slot): slot += 1
	slots[id] = slot
	avatar.player_slot=slot+1
	round_earnings[id] = 0
	earning_slots[id] = slot+1
	avatar.position = spawn_point(id)
	game.add_child(avatar)
	avatars[id] = avatar
	update_host_status()
func _peer_left(id: int) -> void:
	snapshot_stream.forget(id)
	if rejected_network_peers.has(id):
		rejected_network_peers.erase(id); return
	downed.erase(id)
	if avatars.has(id): release_remote_maul(id)
	if avatars.has(id): avatars[id].queue_free(); avatars.erase(id)
	last_shot.erase(id)
	slots.erase(id)
	round_earnings.erase(id)
	earning_slots.erase(id)
	update_host_status()
	check_team_wipe()
@rpc("any_peer","reliable")
func ready_player() -> void:
	if not server(): return
	var id := sender_id()
	if game.mode=="victory":
		send_to(id,"expedition_closed",[]); return
	if not avatars.has(id) or avatars[id].has_meta("join_ready"): return
	# One handshake per connected avatar. Round recovery and run resets use wake_remote directly.
	avatars[id].set_meta("join_ready",true)
	avatars[id].position = spawn_point(id); avatars[id].is_climbing=false; avatars[id].jump_height=0.0
	wake_remote(id,false)
@rpc("authority","reliable")
func expedition_closed() -> void:
	fail_connection("The host has finished this expedition. Ask the host to start a new game, then reconnect.")
@rpc("any_peer","reliable")
func restore_saved_boons(entries: Dictionary,epoch: int) -> void:
	if not server() or epoch!=generation: return
	var id:=sender_id()
	if not avatars.has(id) or int(avatars[id].get_meta("accept_saved_boons",-1))!=epoch: return
	avatars[id].remove_meta("accept_saved_boons")
	var restored: Dictionary={}
	for species in game.rituals.BOONS:
		var count: Variant=entries.get(species,0)
		if count is int and count>0: restored[species]=clampi(count,1,100000)
	avatars[id].set_meta("ritual_boons",restored)
	avatars[id].health=avatar_maximum(avatars[id]) # Non-recovery wake restores both peers to the same full health.
@rpc("authority","reliable")
func starting_wallet(amount: int) -> void:
	game.progress.money=maxi(game.progress.money,clampi(amount,0,2000000000))
	game.progress.save_progress()

func spawn_point(id: int) -> Vector3:
	if sheltered_spawns.is_empty(): build_sheltered_spawns()
	return sheltered_spawns[clampi(int(slots.get(id,0)),0,sheltered_spawns.size()-1)]
func build_sheltered_spawns() -> void:
	# Snapping a line beside the bed previously put P1/P2 only 25 cm apart.
	# Reserve separate body-clear floor cells for all four stable seat slots.
	var nav: RefCounted=game.world.nav
	for anchor: Vector3 in [game.world.bed_wake_position,game.world.spawn_position]:
		for radius in [0.0,1.5,2.0,2.8,3.6,4.5,6.0]:
			for step in 24:
				var sample: Vector3=anchor+Vector3(cos(step*TAU/24.0),0,sin(step*TAU/24.0))*radius
				var cell: int=nav.nearest(sample.x,sample.z,.65)
				if cell<0 or nav.distances[cell]<0: continue
				var point: Vector3=nav.point(cell)
				if not game.world.is_safe_position(point): continue
				if sheltered_spawns.any(func(existing): return Vector2(existing.x,existing.z).distance_to(Vector2(point.x,point.z))<SPAWN_SEPARATION): continue
				if not spawn_body_clear(point): continue
				sheltered_spawns.append(point)
				if sheltered_spawns.size()==4: return
	# Authored cabin has ample clear floor; retain a safe fallback if an asset is missing.
	if sheltered_spawns.is_empty(): sheltered_spawns.append(game.world.spawn_position)
	push_warning("Sheltered spawn search found only %d clear seats"%sheltered_spawns.size())
func spawn_body_clear(point: Vector3) -> bool:
	var shape:=CapsuleShape3D.new(); shape.radius=.3; shape.height=1.9
	var query:=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=1
	query.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*.98)
	return game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
func paid_spawn_point(id: int) -> Vector3:
	# Paid revival always returns to reachable outdoor terrain, even before first exit.
	var anchor: Vector3=game.world.exterior_rally_point
	var offset: float=float(slots.get(id,0))*.7
	for radius in [0.0,1.0,2.0,3.0,5.0,8.0]:
		for step in 12:
			var sample: Vector3=anchor+Vector3(cos(step*TAU/12.0+offset),0,sin(step*TAU/12.0+offset))*radius
			var cell: int=game.world.nav.nearest(sample.x,sample.z,1.0)
			if cell<0 or game.world.nav.distances[cell]<0: continue
			var point: Vector3=game.world.nav.point(cell)
			if game.world.is_safe_position(point): continue
			var shape:=CapsuleShape3D.new(); shape.radius=.28; shape.height=1.8
			var query:=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=1
			query.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*.94)
			if game.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty(): return point
	return anchor
func spawn_yaw(_id: int) -> float:
	return game.world.bed_wake_yaw
func wake_remote(id: int,recovery: bool,reset_resources: bool = true) -> void:
	if avatars.has(id):
		if not recovery:
			avatars[id].remove_meta("accept_saved_boons")
			if reset_resources: avatars[id].set_meta("ritual_boons",{})
			else: avatars[id].set_meta("accept_saved_boons",generation)
			avatars[id].health=avatar_maximum(avatars[id])
		avatars[id].remove_meta("psychedelic")
		avatars[id].set_meta("cabin_exited",false)
	send_to(id,"wake_player",[game.level,game.world.weather.season,game.world.weather.hour,game.world.weather.blood_moon,spawn_point(id),spawn_yaw(id),generation,recovery,reset_resources,maxi(0,game.session_start_money)])
	if game.kill_board: send_to(id,"ledger_state",[game.kill_board.rows,game.kill_board.revision])
@rpc("authority","reliable")
func wake_player(wave: int,season: int,hour: int,blood: bool,spawn: Vector3,yaw: float,epoch: int,recovery: bool = false,reset_resources: bool = true,credits: int = 0) -> void:
	if epoch<generation: return
	awaiting_spawn=false
	status="LOCAL CO-OP / FRIENDLY FIRE ON" if local_peer_id>0 else "CONNECTED / FRIENDLY FIRE ON"
	generation = epoch
	local_spawn = spawn
	local_yaw = yaw
	game.level = wave
	game.progress.resume_level=wave
	game.progress.resume_players=game.split_session.player_count if is_instance_valid(game.split_session) else 1
	downed.erase(peer_id())
	game.affliction.psychedelic = false
	game.player.cabin_exited=false
	if not recovery:
		game.kill_board.clear()
		game.affliction.infected_wave = -1
		game.supernatural.reset_run()
		if reset_resources: game.progress.begin_expedition(credits)
		game.rituals.restore_boons()
		if not reset_resources: send_to(1,"restore_saved_boons",[game.rituals.boons,generation])
	game.health = game.maximum_health()
	game.weapon_loss_applied=false
	game.player.clear_injuries()
	game.player.reset_at(spawn)
	game.player.yaw = yaw
	game.player._update_rotation()
	game._replenish_ammunition()
	game.bandages = 2
	game.progress.resume_level=wave
	game.progress.resume_players=game.split_session.player_count if is_instance_valid(game.split_session) else 1
	game.progress.best_level = maxi(game.progress.best_level,wave)
	game.progress.save_progress()
	if recovery: game.begin_rest()
	game.world.weather.season = season
	game.world.weather.hour = hour
	game.world.weather.blood_moon = blood
	game.world.weather.apply()
	if is_instance_valid(local_area): local_area.collision_layer = 2
	game.player.cabin_exited=false
	if not recovery:
		game.kill_board.clear()
		game.affliction.infected_wave = -1
		game.set_mode("playing")

func nearest_hunter(point: Vector3) -> Node3D:
	var best: Node3D
	var distance:=INF
	for hunter in [game.player]+avatars.values():
		var hp: float=game.health if hunter==game.player else hunter.health
		if hp<=0 or game.world.is_mob_excluded(hunter.position): continue
		var candidate_distance:=point.distance_squared_to(hunter.position)
		if candidate_distance<distance: best=hunter; distance=candidate_distance
	return best

# Change the snapshot epoch before moving anyone so in-flight poses,
# damage reports and revive requests cannot undo a between-wave respawn.
func regroup_defense() -> void:
	if client() or not any_living(): return
	for peer in game.rituals.tasks.keys(): game.rituals.cancel(peer)
	for id in avatars:
		release_remote_maul(id)
		var avatar=avatars[id]
		avatar.health=avatar_maximum(avatar)
		avatar.is_climbing=false
		avatar.jump_height=0
		avatar.is_crouching=false
		avatar.set_meta("cabin_exited",false)
		avatar.set_meta("sprinting",false)
		avatar.set_network_pose(spawn_point(id),spawn_yaw(id))
		avatar.area.collision_layer=2
	var epoch:=generation+1
	defense_respawn(spawn_point(1),spawn_yaw(1),epoch)
	for id in avatars:
		send_to(id,"defense_respawn",[spawn_point(id),spawn_yaw(id),epoch])

@rpc("authority","reliable")
func defense_respawn(point: Vector3,heading: float,epoch: int) -> void:
	if epoch<=generation: return
	generation=epoch
	downed.clear()
	paid_revive_pending=false
	local_spawn=point
	local_yaw=heading
	game.end_wolf_struggle(false)
	game.fast_travel.close_menu()
	game._clear_projectiles()
	for bolt in game.nodes_in_group("enemy_bolts"): bolt.queue_free()
	game.health=game.maximum_health()
	game.weapon_loss_applied=false
	game.bandage_left=0
	game.reload_left=0
	game.player.cabin_exited=false
	game.player.clear_injuries()
	game.player.reset_at(point)
	game.player.yaw=heading
	game.player.pitch=-.04
	game.player._update_rotation()
	game.player.weapon.visible=not game.progress.owned.is_empty()
	if is_instance_valid(local_area): local_area.collision_layer=2
	if game.mode=="waiting": game.set_mode("playing")

func host_started() -> void:
	downed.clear()
	finished_generation=-1
	if not active or client(): return
	generation += 1
	previous_wave = game.level
	local_spawn = spawn_point(1)
	local_yaw = spawn_yaw(1)
	game.player.reset_at(local_spawn)
	game.player.yaw = local_yaw
	game.player._update_rotation()
	if is_instance_valid(local_area): local_area.collision_layer = 2
	for id in avatars:
		if not game.get_meta("resuming_run",false): avatars[id].set_meta("ritual_boons",{})
		# Only Continue restores saved boons; a fresh run resets every participant.
		avatars[id].remove_meta("soul_cost")
		avatars[id].remove_meta("infected_wave")
		avatars[id].set_beast(false)
		avatars[id].remove_meta("psychedelic")
		avatars[id].health = avatar_maximum(avatars[id])
		avatars[id].mauling = 0
		avatars[id].position = spawn_point(id); avatars[id].is_climbing=false; avatars[id].jump_height=0.0
		wake_remote(id,false,not game.get_meta("resuming_run",false))
@rpc("any_peer","reliable")
func restart_run() -> void:
	if server() and avatars.has(sender_id()) and game.mode in ["dead","victory"]: game.start_run()
@rpc("any_peer","reliable")
func treated() -> void:
	if not server(): return
	var id := sender_id()
	if avatars.has(id) and game.world.services.near_store(avatars[id].position): avatars[id].health = avatar_maximum(avatars[id])

@rpc("any_peer","reliable")
func request_coffee(cabin: int) -> void:
	if server(): serve_coffee(sender_id(),cabin)
func serve_coffee(peer: int,cabin: int) -> void:
	if cabin<0 or cabin>=game.world.services.cabins.size(): return
	if peer!=1 and not avatars.has(peer): return
	var hunter: Node3D=game.player if peer==1 else avatars[peer]
	var hp: float=game.health if peer==1 else hunter.health
	if hp<=0 or game.world.services.nearby_coffee(hunter.position)!=cabin: return
	if (peer==1 and game.is_struggling()) or (peer!=1 and hunter.mauling!=0): return
	var key: String="%d:%d"%[peer,cabin]
	var now:=Time.get_ticks_msec()/1000.0
	var wait_left:=maxf(0,float(coffee_ready.get(key,0))-now)
	var maximum: float=game.maximum_health() if peer==1 else avatar_maximum(hunter)
	var gained:=0.0
	if wait_left<=0 and hp<maximum:
		gained=minf(30,maximum-hp)
		hp+=gained
		coffee_ready[key]=now+20
	if peer==1: coffee_result(hp,gained,wait_left)
	else:
		hunter.health=hp
		send_to(peer,"coffee_result",[hp,gained,wait_left])
@rpc("authority","reliable")
func coffee_result(hp: float,gained: float,wait_left: float) -> void:
	game.health=clampf(hp,0,game.maximum_health())
	game.show_notice("Warm coffee / +%d HP"%roundi(gained) if gained>0 else ("Coffee brewing / %d seconds"%ceili(wait_left) if wait_left>0 else "Already at full health."),3)
func anyone_outside() -> bool:
	for avatar in avatars.values():
		if avatar.health>0 and not game.world.is_safe_position(avatar.position) and avatar.position.distance_to(spawn_point(avatar.peer_id))>5: return true
	return false
func _process(delta: float) -> void:
	if awaiting_spawn and Time.get_ticks_msec()>join_deadline:
		fail_connection("The host did not finish joining. Ask for a fresh invite or check the LAN / VPN address and free slots (UDP %d)." % port)
		return
	if not active: return
	if is_instance_valid(local_area):
		local_area.collision_layer = 2 if game.health>0 else 0
		local_area.position.y=0.0
		local_area.scale.y=.75 if game.player.is_crouching else 1.0
	clock += delta
	# Small movement inputs travel independently of the full roster rate.
	# At high refresh, place the full roster on a draw between physics
	# ticks when possible. Never defer a due update or slow remote clients.
	var tick:=Engine.get_physics_frames()
	var spare_draw:=tick==last_draw_tick
	last_draw_tick=tick
	var interval:=.032 if client() else .08
	if interval==.08 and spare_draw and not local_partners.is_empty():
		interval-=minf(.009,delta)
	if clock-last_snapshot<interval: return
	last_snapshot = clock
	if client():
		if not awaiting_spawn and (local_peer_id>0 or multiplayer.multiplayer_peer.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED):
			send_to(1,"pose",[game.player.position,game.player.yaw,game.player.is_crouching,game.player.get_noise_level(),game.health,game.current_weapon if not game.progress.owned.is_empty() else -1,game.player.is_sprinting,generation,revive_revision,game.player._jump_height,game.player.is_tower_climbing()])
		return
	check_team_wipe()
	if game.health<=0: game.player.settle_downed()
	for avatar in avatars.values():
		if avatar.mauling!=0:
			var attacker=instance_from_id(avatar.mauling) if is_instance_id_valid(avatar.mauling) else null
			if not is_instance_valid(attacker) or attacker.dead or attacker.behavior!="maul" or attacker.reaction.down>0 or attacker.reaction.incapacitated() or avatar.health<=0 or game.world.is_safe_position(avatar.position): release_remote_maul(avatar.peer_id)
		if avatar.health<=0: avatar.settle_downed()
	send_snapshot()
	if game.level!=previous_wave and game.mode=="resting":
		generation += 1
		for id in avatars:
			avatars[id].remove_meta("psychedelic")
			downed.erase(id)
			avatars[id].health = avatar_maximum(avatars[id])
			avatars[id].position = spawn_point(id); avatars[id].is_climbing=false; avatars[id].jump_height=0.0
			avatars[id].mauling = 0
		for id in avatars: wake_remote(id,true)
		previous_wave = game.level
# Build once for all local and online seats. Local seats keep direct calls;
# Internet and ENet peers share one compressed payload without a backlog of
# superseded full world states. Reliable gameplay RPCs keep their own channel.
func send_snapshot() -> void:
	var recipients: Array[int] = []
	for id in connected_peers():
		if local_partners.has(id) or snapshot_stream.available(id): recipients.append(id)
	if recipients.is_empty(): return
	var arguments := build_snapshot()
	var packet := PackedByteArray()
	snapshot_stream.sequence += 1
	var serial: int = snapshot_stream.sequence
	for id in recipients:
		if local_partners.has(id):
			send_to(id,"state",arguments)
			continue
		if packet.is_empty(): packet=SnapshotStream.encode(arguments)
		if packet.is_empty(): continue
		if not snapshot_stream.available(id,packet.size()): continue
		snapshot_stream.sent(id,serial,packet.size())
		send_to(id,"compressed_state",[serial,packet])

func build_snapshot() -> Array:
	var hunters: Array = [{"id":1,"p":game.player.position,"yaw":game.player.yaw,"health":game.health,"weapon":game.current_weapon if not game.progress.owned.is_empty() else -1,"earned":round_earnings.get(1,0),"slot":1,"crouch":game.player.is_crouching,"jump":game.player._jump_height,"climbing":game.player.is_tower_climbing(),"speed":game.player._actual_speed,"beast":game.affliction.transformed()}]
	for id in avatars:
		var avatar = avatars[id]
		hunters.append({"id":id,"p":avatar.position,"yaw":avatar.rotation.y,"health":avatar.health,"weapon":avatar.weapon_index,"earned":round_earnings.get(id,0),"slot":int(slots.get(id,1))+1,"crouch":avatar.is_crouching,"jump":avatar.jump_height,"climbing":avatar.is_climbing,"speed":avatar._actual_speed,"beast":avatar.has_meta("infected_wave")})
	var animals: Array = []
	for wolf in game.wolves+game.nodes_in_group("wolf_corpses"):
		animals.append({"id":wolf.get_instance_id(),"limbs":wolf.limbs.snapshot() if wolf.limbs else {},"p":wolf.position,"yaw":wolf.rotation.y,"health":wolf.health,"seed":int(wolf.profile.profile_seed),"boss":wolf.werewolf,"mission":wolf.get_meta("mission",false),"type":"wolf","move":wolf._velocity.length(),"max_health":wolf.max_health,"behavior":wolf.behavior,"injuries":wolf.leg_injuries,"severed":wolf.severed_legs,"side":wolf.reaction.side if wolf.reaction else 1.0,"alerted":wolf.alerted,"dead":wolf.dead,"down":wolf.reaction.down if wolf.reaction else 0.0,"flinch":wolf.reaction.flinch if wolf.reaction else 0.0})
	for animal in game.nodes_in_group("wildlife"):
		animals.append({"id":animal.get_instance_id(),"limbs":animal.limbs.snapshot(),"max_health":animal.max_health,"p":animal.position,"yaw":animal.rotation.y,"health":animal.health,"appearance":animal.appearance_seed,"type":animal.species,"bleed":animal.bleeding_rate,"fear":animal.fear_left,"alerted":animal.alerted,"move":animal.velocity.length(),"aquatic":animal.aquatic,"dead":animal.dead,"down":animal.reaction.down,"flinch":animal.reaction.flinch,"side":animal.reaction.side})
	for actor in game.nodes_in_group("campaign_threats"):
		var record: Dictionary={"id":actor.get_instance_id(),"limbs":actor.limbs.snapshot() if actor.limbs else {},"p":actor.position,"yaw":actor.rotation.y,"health":actor.health,"max_health":actor.max_health,"appearance":actor.appearance_seed,"type":actor.species,"weapon":actor.raider_weapon,"dead":actor.dead,"mission":actor.get_meta("mission",false),"down":actor.reaction.down,"flinch":actor.reaction.flinch,"side":actor.reaction.side,"move":2.8 if not actor.route.is_empty() else 0.0,"alerted":actor.alerted,"reload":actor.cooldown>1.0,"attack":(actor.get("attack_windup")!=null and float(actor.get("attack_windup"))>0) or (actor.species=="legionary" and actor.cooldown>.85)}
		if actor.get("ground_motion_speed")!=null: record.move=actor.ground_motion_speed
		if actor.get("committed_swing")!=null and actor.committed_swing>0: record.attack=true
		if actor.species=="snowman":
			record.windup=actor.attack_windup
			record.release=actor.release_left
		if actor.species in ["santa","angel"]:
			record.move=actor.flight_motion_speed
			record.flight_state=actor.flight_state
			record.flight_phase=actor.flight_phase
			record.attack=actor.flight_state in ["windup","attack","dive"]
		if actor.species=="creeper":
			record.move=actor.current_motion_speed
			record.creeper_state=actor.creeper_state
			record.fuse_progress=actor.fuse_progress
		if actor.species in ["pumpkin_man","headless_horseman","unicorn"]:
			record.move=actor.current_motion_speed
			record.attack=actor.attack_windup>0 or actor.rush_left>0
		if actor.species=="unicorn":
			record.windup=actor.attack_windup; record.charge=actor.rush_left; record.recovery=actor.recovery_left
		if actor.species=="crow":
			record.crow_state=actor.flight_state
			record.crow_phase=actor.flight_phase
			record.crow_heading=actor.rotation
		animals.append(record)
	var projectiles: Array = []
	for bolt in game.nodes_in_group("player_bolts")+game.nodes_in_group("enemy_bolts"):
		projectiles.append({"id":bolt.get_instance_id(),"p":bolt.position,"v":bolt.velocity,"type":bolt.spec.id,"armed":bolt.spec.get("remote_detonation",false) and bolt.trigger_left<0,"fuse":bolt.trigger_left if bolt.spec.get("remote_detonation",false) and bolt.trigger_left>=0 else maxf(0,float(bolt.spec.get("fuse",0))-float(bolt.get("age"))) if bolt.spec.get("explosive",false) and not bolt.spec.get("launcher",false) else -1.0})
	return [hunters,animals,game.level,game.mode,game.intermission,game.pending_spawns,game.wave_total,projectiles,game.world.houses.drops,game.wave_kills,generation,game.campaign.snapshot(),game.boats.snapshot(),game.guardians.snapshot()]

@rpc("authority","call_remote","reliable",1)
func compressed_state(serial: int,packet: PackedByteArray) -> void:
	if not client(): return
	# ACK even a frame from an old generation: wake/revive use another channel
	# and can overtake it. Such a frame must not occupy credit forever.
	if serial > received_snapshot:
		var arguments := SnapshotStream.decode(packet)
		if not arguments.is_empty():
			received_snapshot=serial
			callv("state",arguments)
	send_to(1,"snapshot_ack",[serial])

@rpc("any_peer","call_remote","reliable",2)
func snapshot_ack(serial: int) -> void:
	if server(): snapshot_stream.acknowledge(sender_id(),serial)

@rpc("any_peer","unreliable_ordered")
func pose(p: Vector3,yaw: float,crouch: bool,noise: float,hp: float,weapon: int,sprinting: bool = false,epoch: int = 0,life: int = 0,jump_height: float = 0.0,climbing: bool = false) -> void:
	if epoch!=generation: return
	if not server() or not p.is_finite() or not is_finite(yaw) or not is_finite(hp): return
	var id := sender_id()
	if not avatars.has(id): return
	var avatar = avatars[id]
	if life!=int(avatar.get_meta("revive_revision",0)): return
	if not game.world.is_safe_position(p): avatar.set_meta("cabin_exited",true)
	var offset: Vector3 = p-avatar.position
	var aboard: bool = game.boats.occupied(id)>=0 or game.guardians.occupied(id)>=0
	if aboard: p=avatar.position; offset=Vector3.ZERO
	if offset.length()>3.0: send_to(id,"correct_position",[avatar.position,avatar.is_climbing,avatar.jump_height]); return
	var elapsed:=clampf(clock-float(avatar.get_meta("last_pose_clock",clock-.033)),.016,.30)
	if not aboard and avatar.health>0:
		if climbing or avatar.is_climbing:
			var result: Dictionary=game.world.tower_access.validate_ladder_motion(avatar.position,p,avatar.is_climbing,climbing,elapsed)
			if not result.accepted or not allow_ladder_travel(avatar,result.position):
				send_to(id,"correct_position",[avatar.position,avatar.is_climbing,avatar.jump_height]); return
			avatar.position=result.position; avatar.is_climbing=result.climbing; avatar.jump_height=0.0
		else:
			var base: Vector3=avatar.position-Vector3.UP*avatar.jump_height
			var ground: Vector3=game.player.move_ground(base,offset.x,offset.z)
			var next_jump:=clampf(jump_height,0,3.5) if is_finite(jump_height) else 0.0
			var resolved:=ground+Vector3.UP*next_jump
			if absf(resolved.y-p.y)>.65:
				send_to(id,"correct_position",[avatar.position,false,avatar.jump_height]); return
			avatar.set_network_pose(resolved,yaw); avatar.jump_height=next_jump
	else: avatar.is_climbing=false
	avatar.set_meta("last_pose_clock",clock)
	avatar.rotation.y = yaw
	avatar.equip(weapon)
	avatar.set_meta("sprinting",sprinting and not avatar.is_climbing)
	avatar.is_crouching = crouch and not avatar.is_climbing
	avatar.noise = clampf(noise,0,1)
	avatar.visibility_factor = (.48 if crouch else 1.0)*game.world.weather.visibility_multiplier()
	avatar._actual_speed = absf(offset.y)/elapsed if avatar.is_climbing else Vector2(offset.x,offset.z).length()/elapsed
	avatar.health = minf(avatar.health,clampf(hp,0,avatar_maximum(avatar)))
	if avatar.health<=0:
		avatar.mauling = 0
		avatar.settle_downed()
	avatar.visible = true
	avatar.area.collision_layer = 2 if avatar.health>0 else 0
	check_team_wipe()
func allow_ladder_travel(avatar: Node3D,point: Vector3) -> bool:
	# Packet tolerance must not add free vertical distance on every pose update.
	var credit:=.25
	if avatar.is_climbing:
		var elapsed:=maxf(0,clock-float(avatar.get_meta("ladder_credit_clock",clock)))
		credit=minf(.60,float(avatar.get_meta("ladder_credit",.25))+elapsed*game.world.tower_access.CLIMB_SPEED)
	avatar.set_meta("ladder_credit_clock",clock)
	var cost:=absf(point.y-avatar.position.y)
	if cost>credit+.001:
		avatar.set_meta("ladder_credit",credit)
		return false
	avatar.set_meta("ladder_credit",credit-cost)
	return true
@rpc("authority","reliable")
func correct_position(p: Vector3,climbing: bool=false,jump_height: float=0.0) -> void: game.player.apply_tower_correction(p,climbing,jump_height)
@rpc("authority","call_remote","reliable",1)
func state(hunters: Array,animals: Array,wave: int,mode: String,waiting: bool,pending: int,total: int,projectiles: Array,loot: Array,hunted: int,epoch: int,mission: Dictionary = {},boats: Array = [],cats: Array = []) -> void:
	if not client() or epoch!=generation: return
	game.boats.apply_snapshot(boats)
	game.guardians.apply_snapshot(cats)
	game.campaign.apply_snapshot(mission)
	if mode=="victory" and game.mode!="victory": game.set_mode("victory")
	game.wave_kills = hunted
	game.world.houses.apply_drops(loot)
	game.level = wave
	game.intermission = waiting
	game.pending_spawns = pending
	game.wave_total = total
	if mode=="dead" and game.mode!="dead": team_failed()
	round_earnings.clear(); earning_slots.clear()
	var seen: Dictionary = {}
	for hunter: Dictionary in hunters:
		var id: int = hunter.id
		round_earnings[id] = int(hunter.get("earned",0))
		earning_slots[id] = int(hunter.get("slot",1))
		if hunter.health<=0:
			downed[id]=true
		else: downed.erase(id)
		if id==peer_id(): continue
		seen[id]=true
		if not avatars.has(id):
			var avatar = Avatar.new()
			avatar.peer_id = id
			avatar.player_slot=int(hunter.get("slot",1))
			game.add_child(avatar)
			avatars[id] = avatar
		avatars[id].set_player_slot(int(hunter.get("slot",1)))
		avatars[id].set_network_pose(hunter.p,hunter.yaw)
		avatars[id].is_crouching=bool(hunter.get("crouch",false))
		avatars[id].jump_height=float(hunter.get("jump",0))
		avatars[id].is_climbing=bool(hunter.get("climbing",false)) and hunter.health>0
		avatars[id]._actual_speed=float(hunter.get("speed",0))
		avatars[id].rotation.y = hunter.yaw
		avatars[id].health = hunter.health
		avatars[id].visible = true
		avatars[id].area.collision_layer = 2 if hunter.health>0 else 0
		avatars[id].equip(int(hunter.weapon))
		avatars[id].set_beast(hunter.get("beast",false))
	for id in avatars.keys():
		if not seen.has(id): avatars[id].queue_free(); avatars.erase(id)
	seen.clear()
	game.wolves.clear()
	for animal: Dictionary in animals:
		var id: int = animal.id
		seen[id]=true
		if not replicas.has(id):
			var node: Node3D
			if animal.type=="wolf":
				node = preload("res://scripts/wolf.gd").new()
				node.configure(game,game.world.wolf_nav,mini(wave,12),int(animal.seed))
			elif animal.type=="creeper":
				node=preload("res://scripts/creeper_enemy.gd").new(); node.game=game
			elif animal.type=="crow":
				node=preload("res://scripts/crow_enemy.gd").new(); node.game=game
			elif animal.type=="unicorn":
				node=preload("res://scripts/unicorn.gd").new(); node.game=game
			elif animal.type=="snowman":
				node=preload("res://scripts/snowman.gd").new(); node.game=game
			elif animal.type in ["armoured_polar_bear","bear","raider","legionary","musketeer","confederate","nazi","angel","devil","sinterklaas","piet","santa","zombie","troll","pumpkin_man","gringe","headless_horseman"]:
				node=preload("res://scripts/armoured_polar_bear.gd").new() if animal.type=="armoured_polar_bear" else preload("res://scripts/headless_horseman.gd").new() if animal.type=="headless_horseman" else preload("res://scripts/gringe.gd").new() if animal.type=="gringe" else preload("res://scripts/pumpkin_man.gd").new() if animal.type=="pumpkin_man" else preload("res://scripts/seasonal_enemy.gd").new() if animal.type in ["sinterklaas","piet","santa","zombie","troll","pumpkin_man","gringe","headless_horseman"] else preload("res://scripts/supernatural_actor.gd").new() if animal.type in ["angel","devil"] else preload("res://scripts/period_soldier.gd").new() if animal.type in ["confederate","nazi"] else preload("res://scripts/musketeer.gd").new() if animal.type=="musketeer" else preload("res://scripts/legionary.gd").new() if animal.type=="legionary" else preload("res://scripts/campaign_threat.gd").new()
				node.game=game; node.species=animal.type
				node.raider_weapon=int(animal.get("weapon",21))
			else:
				node = preload("res://scripts/were_rabbit.gd").new() if animal.type=="wererabbit" else preload("res://scripts/wildlife.gd").new()
				node.game = game
				node.species = animal.type
			if animal.type!="wolf": node.appearance_seed=int(animal.get("appearance",1))
			game.add_child(node)
			node.set_physics_process(false)
			if animal.type=="wolf" and animal.boss: node.make_werewolf()
			replicas[id] = node
		var node: Node3D = replicas[id]
		if not node.has_meta("mission") or node.get_meta("mission")!=animal.get("mission",false):node.set_meta("mission",animal.get("mission",false))
		if node.has_method("set_network_pose"): node.set_network_pose(animal.p,animal.yaw)
		else:
			node.position = animal.p
			node.rotation.y = animal.yaw
		apply_animal_life(node,animal)
		# The two largest replica groups have no campaign attack state.
		# Dispatch once instead of scanning every species list for each one.
		if node is IslandWolf:
			if node.werewolf:node.model.set_process(not node.dead)
			if not node.dead: game.wolves.append(node)
			node.alerted = animal.get("alerted",false)
			node.replica_speed=float(animal.move)
			continue
		if node is WildlifeActor:
			node.aquatic = animal.get("aquatic",false)
			if animal.get("bleed",0)>0 and not node.aquatic and clock-float(node.get_meta("last_trail",-10))>.55:
				game.gore.blood_pool(node.position,.13)
				node.set_meta("last_trail",clock)
			node.replica_speed=float(animal.get("move",0))
			if not node.model.has_meta("detailed_rig"):node.update_animation(node.replica_speed)
			continue
		if animal.type=="snowman":
			node.ground_motion_speed=float(animal.move)
			node.attack_windup=float(animal.get("windup",0))
			node.release_left=float(animal.get("release",0))
			node.update_motion()
		if animal.type=="unicorn": node.apply_network_motion(float(animal.get("move",0)),float(animal.get("windup",0)),float(animal.get("charge",0)),float(animal.get("recovery",0)))
		if animal.type in ["bear","armoured_polar_bear"] and not node.dead and node.reaction.down<=0:
			if node.model.has_meta("detailed_rig"):
				node.model.get_meta("detailed_rig").track_remote_bear(float(animal.get("move",0)),animal.get("attack",false))
		if animal.type=="creeper":
			node.apply_network_fuse(str(animal.get("creeper_state","idle")),float(animal.get("fuse_progress",0)))
			node.model.get_child(0).set_motion(float(animal.get("move",0)),false,false,false)
		if animal.type=="crow": node.apply_network_flight(str(animal.get("crow_state","orbit")),float(animal.get("crow_phase",0)),animal.get("crow_heading",Vector3(0,animal.yaw,0)))
		if animal.type in ["raider","legionary","musketeer","confederate","nazi","devil","sinterklaas","piet","santa","zombie","troll","pumpkin_man","gringe","headless_horseman"]:
			node.model.get_child(0).set_motion(float(animal.get("move",0)),false,animal.get("alerted",false),animal.get("attack",false))
			node.model.get_child(0).set_process(not node.dead)
		if animal.type in ["santa","angel"]:
			node.flight_motion_speed=float(animal.get("move",0))
			node.apply_network_flight(str(animal.get("flight_state","approach")),float(animal.get("flight_phase",0)))
			node.model.get_child(0).set_process(not node.dead)
		if animal.type=="musketeer": node.model.get_child(0).reloading=animal.get("reload",false)
	for id in replicas.keys():
		if not seen.has(id):
			if game.struggle_wolf==replicas[id]: game.end_wolf_struggle(true)
			replicas[id].queue_free()
			replicas.erase(id)
	seen.clear()
	for projectile: Dictionary in projectiles:
		var id: int = projectile.id
		seen[id]=true
		if not bolt_replicas.has(id):
			var visual := Node3D.new()
			game.add_child(visual)
			var catalog = preload("res://scripts/weapon_catalog.gd")
			var field_id: int={"throwing_knife":18,"throwing_axe":19,"hunting_spear":20,"iron_grenade":24,"dynamite":25}.get(projectile.type,-1)
			if projectile.type=="enemy_snowball":
				visual.set_meta("snowball",true)
				visual.add_child(preload("res://scripts/snowball_projectile.gd").make_visual())
			elif projectile.type=="enemy_present":
				visual.add_child(preload("res://scripts/present_projectile.gd").make_visual())
			elif field_id>=0:
				var model: Dictionary = preload("res://scripts/weapon_model_builder.gd").new().build(field_id)
				visual.add_child(model.root)
			else:
				var shape: String="MortarShell" if projectile.type=="grenade_mortar_1889" else "Bodkin"
				var dart:=preload("res://scripts/harbour_art.gd").attach(visual,shape,Vector3.ZERO)
				if projectile.type=="enemy_arrow": dart.scale.z=1.38
			bolt_replicas[id] = visual
		bolt_replicas[id].position = projectile.p
		if float(projectile.get("fuse",-1))>=0 or projectile.get("armed",false):
			var label=bolt_replicas[id].get_node_or_null("Fuse")
			if not label:
				label=Label3D.new(); label.name="Fuse"; label.position.y=.35; label.font_size=42; label.pixel_size=.006; label.billboard=BaseMaterial3D.BILLBOARD_ENABLED; label.modulate=Color("ffb25b"); bolt_replicas[id].add_child(label)
			label.text="ARMED / CLICK TO DETONATE" if projectile.get("armed",false) else "%.1f s"%float(projectile.fuse)
		if projectile.v.length_squared()>.001:
			var up:=Vector3.FORWARD if absf(projectile.v.normalized().dot(Vector3.UP))>.98 else Vector3.UP
			bolt_replicas[id].look_at(projectile.p+projectile.v,up)
	for id in bolt_replicas.keys():
		if seen.has(id): continue
		var bolt: Node3D=bolt_replicas[id]
		if bolt.has_meta("snowball") and game.is_playing():
			preload("res://scripts/snowball_projectile.gd").puff(game,bolt.global_position)
		bolt.queue_free()
		bolt_replicas.erase(id)
func submit_shot(origin: Vector3,direction: Vector3,weapon: int,serial: int,secondary: bool = false) -> void:
	send_to(1,"shoot",[origin,direction,weapon,serial,secondary])
@rpc("any_peer","reliable")
func shoot(origin: Vector3,direction: Vector3,weapon: int,serial: int,secondary: bool = false) -> void:
	if not server(): return
	var id := sender_id()
	if not avatars.has(id) or weapon<0 or weapon>=game.WEAPONS.size() or not origin.is_finite() or not direction.is_finite(): return
	var avatar = avatars[id]
	if avatar.is_climbing or avatar.weapon_index<0 or avatar.get_meta("sprinting",false) or avatar.health<=0 or not game.world.firing_allowed(avatar.position) or origin.distance_to(avatar.position)>2.3 or direction.length()<.9: return
	var spec: Dictionary = preload("res://scripts/weapon_catalog.gd").secondary_weapon() if weapon==9 and secondary else preload("res://scripts/weapon_catalog.gd").weapon(weapon)
	if clock-float(last_shot.get(id,-100)) < float(spec.interval)*.9: return
	if game.rituals.tasks.has(id): return
	spec.damage *= game.rituals.factor("damage",id)
	spec.flat_damage=game.rituals.flat_damage(id)
	spec.spread *= game.rituals.factor("accuracy",id)
	last_shot[id] = clock
	shooter = id
	current_serial = serial
	broadcast_gunshot(str(spec.sound),origin,id)
	game.frighten_wildlife(origin,float(spec.noise_radius))
	for wolf in game.wolves:
		if wolf.position.distance_to(origin)<float(spec.noise_radius): wolf.hear_gunshot(origin)
	if avatar.get_meta("sprinting",false): spec.spread = maxf(float(spec.spread)*4,.085)
	for pellet in int(spec.pellets):
		var dir := (direction.normalized()+Vector3(randf_range(-spec.spread,spec.spread),randf_range(-spec.spread,spec.spread),randf_range(-spec.spread,spec.spread))).normalized()
		if spec.get("flame",false): dir=direction.normalized()
		if float(spec.projectile_speed)>0:
			var bolt := preload("res://scripts/crossbow_bolt.gd").new()
			game.add_child(bolt)
			bolt.launch(game,origin,dir,spec)
			bolt.shooter_peer = id
			bolt.review_serial = serial
		else:
			var excluded: Array[RID]=[avatar.area.get_rid()]
			game.fire_ballistic(origin,dir,spec,serial,id,excluded)
	shooter = 1
	current_serial = -1
func explosion_hit(id: int,amount: float) -> float:
	if client() or not game.is_playing() or not is_finite(amount) or amount<=0: return 0.0
	return impact_hit(id,amount*game.rituals.factor("blast_resistance",id))

# The existing blast_hurt message applies ordinary health damage without
# causing bleeding. Apply source-specific resistance only on the host.
func impact_hit(id: int,amount: float) -> float:
	if client() or not game.is_playing() or not is_finite(amount) or amount<=0: return 0.0
	if id==1:
		var before: float=game.health
		game.damage_player(amount)
		return before-game.health
	if avatars.has(id) and avatars[id].health>0 and not game.world.is_safe_position(avatars[id].position):
		var before: float=avatars[id].health
		avatars[id].health=maxf(0,before-amount*game.rituals.factor("resistance",id))
		send_to(id,"blast_hurt",[amount])
		return before-avatars[id].health
	return 0.0
@rpc("authority","reliable")
func blast_hurt(amount: float) -> void: game.damage_player(amount)
func friendly_hit(id: int,amount: float) -> float:
	if not active or client() or id==shooter: return 0
	if id==1:
		var before: float = game.health
		game.receive_gunshot(amount)
		return before-game.health
	elif avatars.has(id) and not game.world.is_safe_position(avatars[id].position):
		var before: float = avatars[id].health
		avatars[id].health = maxf(0,avatars[id].health-amount*game.rituals.factor("resistance",id))
		send_to(id,"hurt",[amount])
		return before-avatars[id].health
	return 0
@rpc("authority","reliable")
func hurt(amount: float) -> void: game.receive_gunshot(amount)
func deliver_report(report: Dictionary,serial: int) -> void:
	send_to(shooter,"shot_result",[report,serial])
@rpc("authority","reliable")
func shot_result(report: Dictionary,serial: int) -> void:
	game.shot_review.record(report,serial)
func deliver_path(peer: int,serial: int,path: Dictionary) -> void:
	if peer==1: game.shot_review.record_path(path,serial)
	elif active: send_to(peer,"shot_path_result",[path,serial])
@rpc("authority","reliable")
func shot_path_result(path: Dictionary,serial: int) -> void:
	game.shot_review.record_path(path,serial)
func projectile_finished(peer: int,serial: int) -> void:
	if active and peer!=1: send_to(peer,"shot_miss",[serial])
@rpc("authority","reliable")
func shot_miss(serial: int) -> void:
	if game.shot_review.serial==serial and game.shot_review.reports.is_empty() and game.shot_review.trajectories.is_empty():
		game.shot_review.caption = "MISS — NO ANIMAL HIT"
		if not game.shot_review.dismissed: game.shot_review.remaining = game.shot_review.DISPLAY_SECONDS
		game.shot_review.queue_redraw()
func reset_round_earnings() -> void:
	round_earnings = {1: 0}; earning_slots = {1: 1}
	if not client():
		for id in avatars:
			round_earnings[id] = 0
			earning_slots[id] = int(slots.get(id,1))+1
func earnings_text() -> String:
	var ids: Array = round_earnings.keys()
	ids.sort_custom(func(a,b): return int(earning_slots.get(a,1)) < int(earning_slots.get(b,1)))
	var parts: PackedStringArray = []
	for id in ids:
		parts.append("P%d +%d" % [int(earning_slots.get(id,1)),int(round_earnings[id])])
	return "ROUND CR  /  " + " · ".join(parts)
func award(amount: int) -> void:
	if client() or amount<=0 or game.mode=="victory" or generation==finished_generation: return
	reward_serial+=1
	_pay(1,amount,false)
	for id in connected_peers(): _pay(id,amount,false)

# A missing or disconnected killer must never redirect a bounty to the host.
func award_kill(amount: int,id: int) -> int:
	if client() or id<=0 or amount<=0 or game.mode=="victory" or generation==finished_generation: return 0
	if id!=1 and not connected_peers().has(id): return 0
	reward_serial+=1
	return _pay(id,amount,true)

func _pay(id: int,base: int,kill: bool) -> int:
	var amount:=reward_amount(base,id)
	round_earnings[id]=int(round_earnings.get(id,0))+amount
	if id==1: _credit_wallet(amount,kill)
	else: send_to(id,"grant_money",[amount,reward_serial,kill])
	return amount

func _credit_wallet(amount: int,kill: bool) -> void:
	if kill:
		game.progress.earn(amount)
	else:
		game.progress.money=mini(2000000000,game.progress.money+amount)
		game.progress.save_progress()

func reward_amount(amount: int,peer: int=1) -> int:
	return roundi(amount*game.rituals.factor("earnings",peer))
@rpc("authority","reliable")
func grant_money(amount: int,serial: int=-1,kill: bool=false) -> void:
	if not client() or amount<=0 or game.mode=="victory" or generation==finished_generation: return
	if serial>=0 and serial<=received_reward_serial: return
	received_reward_serial=maxi(received_reward_serial,serial)
	_credit_wallet(amount,kill)
func finish_expedition_for_all() -> void:
	if client(): return
	finished_generation=generation
	if active: send_all("finish_expedition",[generation,reward_serial])
@rpc("authority","reliable")
func finish_expedition(epoch: int,serial: int) -> void:
	if not client() or epoch!=generation: return
	finished_generation=epoch
	received_reward_serial=maxi(received_reward_serial,serial)
	game.set_mode("victory")
func begin_remote_maul(wolf: Node3D,avatar: Node3D) -> bool:
	if avatar.mauling!=0: return false
	if game.guardians and game.guardians.occupied(avatar.peer_id)>=0: game.guardians.dismount(game.guardians.cats[game.guardians.occupied(avatar.peer_id)])
	if wolf.werewolf and not avatar.has_meta("infected_wave"):
		avatar.set_meta("infected_wave",game.level); avatar.set_beast(true)
	avatar.mauling = wolf.get_instance_id()
	send_to(avatar.peer_id,"maul",[wolf.get_instance_id()])
	return avatar.mauling==wolf.get_instance_id()
@rpc("authority","reliable")
func maul(id: int) -> void:
	if not replicas.has(id) or not game.start_wolf_struggle(replicas[id]): send_to(1,"escape",[])
@rpc("any_peer","reliable")
func escape() -> void:
	if not server(): return
	var id := sender_id()
	if not avatars.has(id): return
	release_remote_maul(id)

func release_remote_maul(id: int) -> void:
	if not avatars.has(id): return
	var wolf_id: int=avatars[id].mauling
	avatars[id].mauling=0
	if wolf_id==0: return
	if is_instance_id_valid(wolf_id): instance_from_id(wolf_id).end_struggle(true)
	send_to(id,"release_maul",[])

@rpc("authority","reliable")
func release_maul() -> void:
	game.end_wolf_struggle(true)

func broadcast_gunshot(kind: String,point: Vector3,source: int) -> void:
	if not active or client() or (not game.sounds.Gunshots.SAMPLES.has(kind) and kind != "flame"): return
	# The shooter has immediate local audio; everyone else hears its world position.
	if source!=1: game.sounds.play_at(kind,point,-8)
	for id in connected_peers():
		if id!=source: send_to(id,"animal_voice",[kind,point,-8,1.0])

func broadcast_voice(kind: String,p: Vector3,volume: float,pitch: float) -> void:
	if active and not client():
		for id in connected_peers(): send_to(id,"animal_voice",[kind,p,volume,pitch])
func broadcast_seasonal_discovery(enemy_id: int,species: String,point: Vector3) -> void:
	if client(): return
	preload("res://scripts/seasonal_discovery_audio.gd").receive(game,enemy_id,species,point,generation)
	if active: send_all("seasonal_discovery",[enemy_id,species,point,generation])
@rpc("authority","call_remote","reliable")
func seasonal_discovery(enemy_id: int,species: String,point: Vector3,epoch: int) -> void:
	preload("res://scripts/seasonal_discovery_audio.gd").receive(game,enemy_id,species,point,epoch)
@rpc("authority","unreliable")
func animal_voice(kind: String,p: Vector3,volume: float,pitch: float) -> void:
	game.sounds.play_at(kind,p,volume,pitch)


func connected_peers() -> Array[int]:
	var result: Array[int]=[]
	if not active: return result
	for id in local_partners:
		if is_instance_valid(local_partners[id]) and local_partners[id].active: result.append(id)
	var transport := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	for id in multiplayer.get_peers():
		if result.has(id) or rejected_network_peers.has(id): continue
		if transport:
			var peer:=transport.get_peer(id)
			if not peer or peer.get_state()!=ENetPacketPeer.STATE_CONNECTED: continue
		result.append(id)
	return result

@rpc("any_peer","reliable")
func take_loot(index: int) -> void:
	if not server(): return
	var id := sender_id()
	if not avatars.has(id) or game.world.houses.nearby(avatars[id].position)!=index: return
	var weapon: int = game.world.houses.drops[index]
	var changed: Array = game.world.houses.drops.duplicate()
	changed[index] = -1
	game.world.houses.apply_drops(changed)
	send_to(id,"grant_loot",[weapon])
@rpc("authority","reliable")
func grant_loot(weapon: int) -> void:
	preload("res://scripts/loot_houses.gd").grant(game,weapon)

func avatar_maximum(avatar: Node3D) -> float:
	var wave: int = avatar.get_meta("infected_wave",-1)
	return (200.0 if wave>=0 and game.level>(floori(wave/5.0)+1)*5 else 100.0) * (.7 if avatar.get_meta("psychedelic",false) else 1.0) * game.rituals.factor("health",avatar.peer_id)*pow(.5,int(avatar.get_meta("soul_cost",0)))

func any_living() -> bool:
	if game.health>0: return true
	for avatar in avatars.values():
		if avatar.health>0: return true
	return false
func local_down() -> void:
	mark_down(peer_id())
	if is_instance_valid(local_area): local_area.collision_layer = 0
	if client(): send_to(1,"report_down",[generation,revive_revision])
	else: check_team_wipe()
@rpc("any_peer","reliable")
func report_down(epoch: int,life: int=0) -> void:
	if not server() or epoch!=generation: return
	var id := sender_id()
	if avatars.has(id):
		if life!=int(avatars[id].get_meta("revive_revision",0)): return
		mark_down(id)
		avatars[id].health = 0
		avatars[id].settle_downed()
		avatars[id].mauling = 0
	check_team_wipe()
func check_team_wipe() -> void:
	if active and not client():
		if game.health<=0: mark_down(1)
		for id in avatars:
			if avatars[id].health<=0: mark_down(id)
	if active and not client() and game.mode in ["playing","waiting","paused","shop"] and not any_living(): send_all("team_failed",[],true)
@rpc("authority","call_local","reliable")
func team_failed() -> void:
	game.death_level = game.level
	game.level = 1
	game.progress.resume_level=0; game.progress.save_progress()
	game.end_wolf_struggle(false)
	game.set_mode("dead")

@rpc("authority","call_remote","reliable")
func explosion_effect(point: Vector3,radius: float) -> void:
	var blast:=Node3D.new(); game.add_child(blast); blast.position=point
	blast.name="Explosion"; blast.add_to_group("explosion_effects")
	var lamp:=OmniLight3D.new(); blast.add_child(lamp)
	lamp.light_color=Color("ffb86c"); lamp.omni_range=radius*3; lamp.light_energy=5
	var tween:=blast.create_tween(); tween.tween_property(lamp,"light_energy",0,.35)
	for i in 16:
		var puff:=MeshInstance3D.new(); var sphere:=SphereMesh.new()
		sphere.radius=.55; sphere.height=1.1; sphere.radial_segments=8; sphere.rings=4; puff.mesh=sphere
		var material:=StandardMaterial3D.new(); material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color=Color(1,.42,.06,.9); material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		puff.material_override=material; blast.add_child(puff)
		var direction:=Vector3(randf_range(-1,1),randf_range(.3,1.3),randf_range(-1,1)).normalized()
		var motion:=puff.create_tween().set_parallel(true)
		motion.tween_property(puff,"position",direction*radius*.75,1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		motion.tween_property(puff,"scale",Vector3.ONE*randf_range(3,6),.65)
		motion.tween_property(material,"albedo_color",Color(.14,.13,.12,0),2.8)
	game.sounds.play_at("explosion",point,0,.9)
	var distance: float=game.player.position.distance_to(point)
	if distance<radius*5: game.player._damage_kick=maxf(game.player._damage_kick,1-distance/(radius*5))
	blast.get_tree().create_timer(3.0).timeout.connect(blast.queue_free)
@rpc("authority","call_remote","unreliable")
func laser_effect(a: Vector3,b: Vector3,color: Color=Color(1,.035,.015)) -> void: game.beam_effect(a,b,color)

@rpc("any_peer","reliable")
func mission_interact() -> void:
	if not server(): return
	var id:=sender_id()
	if not avatars.has(id): return
	game.campaign.interact(id)
@rpc("authority","reliable")
func angel_dive_warning(epoch: int) -> void:
	if epoch==generation and game.health>0 and not game.is_player_safe():
		game.show_notice("ANGEL DIVING / Sidestep now!",.75)

@rpc("authority","reliable")
func campaign_notice(message: String) -> void:
	game.show_notice(message,9)

func apply_animal_life(node: Node3D, data: Dictionary) -> void:
	if not is_instance_valid(node.reaction):
		node.reaction=preload("res://scripts/animal_reaction.gd").new()
		node.reaction.animal=node; node.add_child(node.reaction)
	var prior_health: float=node.health
	node.health=maxf(0,float(data.health))
	if node.health<prior_health-.1: node.reaction.call_deferred("show_health")
	if node.get("max_health")!=null: node.max_health=float(data.get("max_health",node.max_health))
	var died: bool=bool(data.get("dead",false)) or node.health<=0
	if died and not node.dead:
		node.dead=true; node.health=0
		node.reaction.die()
		for area in node.find_children("*","Area3D",true,false): area.collision_layer=0
		if node is IslandWolf:
			node.behavior="dead"; node.detection_state="dead"; node._hurt_label.visible=false
			node.remove_from_group("wolves")
	if node.get("limbs")!=null: node.limbs.apply_snapshot(data.get("limbs",{}))
	if node is IslandWolf:
		if node.leg_injuries!=data.get("injuries",{}):node.leg_injuries=data.get("injuries",{}).duplicate()
		if node.severed_legs!=data.get("severed",[]):node.severed_legs.assign(data.get("severed",[]))
		for zone in node.severed_legs:
			var bone_name: String=node.LEG_BONES[zone]
			if node._skeleton and node._joints.has(bone_name): node._skeleton.set_bone_pose_scale(int(node._joints[bone_name][0]),Vector3.ONE*.008)
	if node.dead: return
	node.reaction.down=float(data.get("down",0))
	node.reaction.flinch=float(data.get("flinch",0))
	node.reaction.side=float(data.get("side",1))
	if node is IslandWolf:
		node.behavior=str(data.get("behavior","observe"))
	else:
		if node.get("fear_left")!=null: node.fear_left=float(data.get("fear",0))
		if node.get("alerted")!=null: node.alerted=bool(data.get("alerted",false))

var last_quick_throw: Dictionary={}
@rpc("any_peer","reliable")
func quick_throw_shot(origin: Vector3,direction: Vector3,weapon: int,serial: int) -> void:
	if not server() or weapon not in [18,19,20] or not origin.is_finite() or not direction.is_finite() or direction.length()<.9: return
	var id:=sender_id()
	if not avatars.has(id) or avatars[id].health<=0 or game.world.is_safe_position(avatars[id].position): return
	if avatars[id].is_climbing or avatars[id].get_meta("sprinting",false): return
	if origin.distance_to(avatars[id].position)>3 or clock-float(last_quick_throw.get(id,-100))<.22: return
	if game.rituals.tasks.has(id): return
	last_quick_throw[id]=clock
	var bolt=preload("res://scripts/crossbow_bolt.gd").new(); game.add_child(bolt)
	var spec: Dictionary=preload("res://scripts/weapon_catalog.gd").weapon(weapon); spec.damage*=game.rituals.factor("damage",id); spec.flat_damage=game.rituals.flat_damage(id)
	bolt.launch(game,origin+direction.normalized()*.24,direction.normalized(),spec)
	bolt.shooter_peer=id; bolt.review_serial=serial

@rpc("authority","call_remote","unreliable")
func ballistic_effect(points: PackedVector3Array,token: String,source: int) -> void:
	if game.combat_fx.ballistic(points,token) and source>=0 and source!=peer_id():
		game.combat_fx.muzzle(points[0],(points[1]-points[0]).normalized())
@rpc("authority","call_remote","unreliable")
func surface_impact(point: Vector3,normal: Vector3,kind: String) -> void:
	game.combat_fx.impact(point,normal,kind)

@rpc("authority","call_remote","unreliable")
func enemy_muzzle(point: Vector3,direction: Vector3,kind: String="musket") -> void:
	game.combat_fx.muzzle(point,direction)
	game.sounds.play_at("pepperbox" if kind=="pepperbox" else "musket",point,-7)

@rpc("any_peer","reliable")
func eat_mushroom(index: int) -> void:
	if client(): return
	var id: int = maxi(1,sender_id()) if active else 1
	var hunter: Node3D = game.player if id == 1 else avatars.get(id)
	if not is_instance_valid(hunter) or game.mode not in ["playing","shop"]: return
	if (game.health if id == 1 else hunter.health) <= 0: return
	if not game.mushrooms.can_consume(index,id,hunter.position): return
	game.mushrooms.mark(index,id)
	if id == 1: game.mushrooms.apply(index)
	else:
		hunter.set_meta("psychedelic",true); hunter.health=minf(hunter.health,avatar_maximum(hunter))
		send_to(id,"mushroom_taken",[index])
@rpc("authority","reliable")
func mushroom_taken(index: int) -> void: game.mushrooms.apply(index)
@rpc("authority","unreliable")
func flame_effect(a: Vector3,b: Vector3) -> void:
	if a.distance_squared_to(b)<.001: return
	var fx: Node3D = game.combat_fx.effect("FlameJet",.4)
	var particles := CPUParticles3D.new(); fx.add_child(particles); particles.global_position=a
	particles.amount=36; particles.lifetime=.35; particles.one_shot=true; particles.explosiveness=.1
	particles.direction=(b-a).normalized(); particles.spread=28; particles.gravity=Vector3(0,1,0)
	particles.initial_velocity_min=a.distance_to(b)/.35; particles.initial_velocity_max=particles.initial_velocity_min
	particles.scale_amount_min=.13; particles.scale_amount_max=.36
	var mesh := SphereMesh.new(); mesh.radius=.65; mesh.height=1.3; mesh.radial_segments=6; mesh.rings=3
	particles.mesh=mesh
	var gradient := Gradient.new(); gradient.set_color(0,Color(1,.8,.1,.9)); gradient.set_color(1,Color(.4,.07,.02,0)); particles.color_ramp=gradient
	particles.material_override=game.combat_fx.material(Color(1,.6,.1,.7),true)
	particles.emitting=true

@rpc("any_peer","reliable")
func ritual_request(id: int) -> void:
	if server(): game.rituals.start(maxi(1,sender_id()),id)
@rpc("any_peer","reliable")
func ritual_cancel() -> void:
	if server(): game.rituals.cancel(maxi(1,sender_id()))
@rpc("authority","reliable")
func ritual_started(species: String) -> void: game.rituals.started(species)
@rpc("authority","reliable")
func ritual_ended(success: bool) -> void: game.rituals.ended(success)
@rpc("authority","reliable")
func ritual_boon(species: String,expiry: int) -> void:
	if game.mode!="victory" and generation!=finished_generation: game.rituals.grant(species,expiry)
@rpc("authority","reliable")
func ritual_visual(point: Vector3,peer: int) -> void: game.rituals.visual(point,peer)
@rpc("authority","reliable")
func ritual_visual_end(peer: int) -> void: game.rituals.stop_visual(peer)

@rpc("any_peer","reliable")
func struggle_stab() -> void:
	if not server(): return
	var id:=sender_id()
	if not avatars.has(id): return
	var hunter: Node3D=avatars[id]
	if hunter.health<=0 or hunter.mauling==0 or clock-float(hunter.get_meta("last_stab",-100))<.45: return
	if not is_instance_id_valid(hunter.mauling): return
	var victim=instance_from_id(hunter.mauling)
	if not is_instance_valid(victim) or victim.dead or victim.position.distance_to(hunter.position)>4: return
	hunter.set_meta("last_stab",clock)
	game.kill_board.mark(victim,"KNIFE",id)
	victim.damage(game.struggle_stab_damage(victim,id))
	game.gore.blood_burst(victim.position+Vector3.UP*.8,Vector3.UP,.45)
	if victim.dead or victim.reaction.incapacitated(): release_remote_maul(id)

@rpc("any_peer","reliable")
func travel_request(destination: int) -> void:
	if server(): game.fast_travel.travel(sender_id(),destination)
@rpc("authority","reliable")
func travel_arrived(destination: int) -> void: game.fast_travel.arrived(destination)

@rpc("any_peer","reliable")
func devil_deal() -> void:
	if server(): game.supernatural.deal(sender_id())
@rpc("authority","reliable")
func soul_changed(cost: int) -> void:
	game.supernatural.soul_cost=cost
	game.health=minf(game.health,game.maximum_health())
@rpc("authority","reliable")
func supernatural_notice(message: String) -> void:
	game.show_notice(message,10)
	game.sounds.play_angel_arrival()

@rpc("any_peer","reliable")
func boat_interact() -> void:
	if server(): game.boats.request(sender_id())
@rpc("any_peer","unreliable_ordered")
func boat_control(axis: Vector2,brake: bool) -> void:
	if server(): game.boats.control(sender_id(),axis,brake)
@rpc("authority","reliable")
func boat_state(data: Array) -> void: game.boats.apply_snapshot(data)
@rpc("authority","reliable")
func boat_exit(_point: Vector3) -> void:
	pass # Retired boats cannot move players, including delayed authority packets.

## A revive is validated by the host; old down/pose packets cannot undo it.
func mark_down(id: int) -> void:
	if downed.has(id): return
	downed[id]=true
	if id==peer_id(): game.lose_half_weapons_on_death()
	if active and not client() and id!=1 and avatars.has(id):
		var remaining: Dictionary=game.rituals.surviving_boons(avatars[id].get_meta("ritual_boons",{}))
		avatars[id].set_meta("ritual_boons",remaining)
		game.rituals.cancel(id)
		send_to(id,"remaining_powers",[remaining,generation,int(avatars[id].get_meta("revive_revision",0))])
		send_to(id,"weapon_death_loss",[generation,int(avatars[id].get_meta("revive_revision",0))])
	if active and not client(): send_all("downed_window",[id,generation])
@rpc("authority","reliable")
func weapon_death_loss(epoch: int,life: int) -> void:
	if epoch!=generation or life!=revive_revision: return
	game.lose_half_weapons_on_death()
@rpc("any_peer","reliable")
func death_weapon(weapon: int,epoch: int,life: int,original: int) -> void:
	if not server() or epoch!=generation or weapon<0 or weapon>=game.WEAPONS.size(): return
	var avatar=avatars.get(sender_id())
	if not is_instance_valid(avatar) or life!=int(avatar.get_meta("revive_revision",0)): return
	if original<0 or original>=game.WEAPONS.size(): return
	avatar.set_meta("rescue_weapon",original)
	avatar.set_meta("death_weapon",weapon)
	avatar.equip(weapon)
@rpc("authority","reliable")
func remaining_powers(entries: Dictionary,epoch: int,life: int) -> void:
	if epoch!=generation or life!=revive_revision: return
	game.rituals.boons=entries.duplicate(true)
	game.rituals.save_boons()

@rpc("authority","reliable")
func downed_window(id: int,epoch: int) -> void:
	if client() and epoch==generation and not downed.has(id): downed[id]=true
func revive_target() -> int:
	if not active or not game.is_playing() or game.health<=0 or game.is_struggling() or game.rituals.channeling(): return 0
	var best:=2.5
	var found:=0
	for id in avatars:
		var victim=avatars[id]
		var distance: float=game.player.position.distance_to(victim.position)
		if victim.health<=0 and downed.has(id) and distance<=best and revive_visible(game.player,victim): best=distance; found=id
	return found
func revive_visible(rescuer: Node3D,victim: Node3D) -> bool:
	var ray:=PhysicsRayQueryParameters3D.create(rescuer.position+Vector3.UP*.8,victim.position+Vector3.UP*.4,1)
	return game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
@rpc("any_peer","reliable")
func request_revive(victim_id: int,epoch: int) -> void:
	if not server() or epoch!=generation: return
	revive_teammate(sender_id(),victim_id)
func revive_teammate(rescuer_id: int,victim_id: int) -> bool:
	if not active or client() or not game.is_playing() or rescuer_id==victim_id: return false
	var rescuer: Node3D=game.player if rescuer_id==1 else avatars.get(rescuer_id)
	var victim: Node3D=game.player if victim_id==1 else avatars.get(victim_id)
	if not is_instance_valid(rescuer) or not is_instance_valid(victim): return false
	var rescuer_hp: float=game.health if rescuer_id==1 else rescuer.health
	var victim_hp: float=game.health if victim_id==1 else victim.health
	if not downed.has(victim_id): return false
	if rescuer_hp<=0 or victim_hp>0 or rescuer.position.distance_to(victim.position)>2.5 or not revive_visible(rescuer,victim): return false
	if (game.is_struggling() or game.rituals.channeling()) if rescuer_id==1 else (rescuer.mauling!=0 or game.rituals.tasks.has(rescuer_id)): return false
	downed.erase(victim_id)
	if victim_id==1:
		revived(game.player.position,generation,revive_revision+1)
	else:
		release_remote_maul(victim_id)
		var revision:=int(victim.get_meta("revive_revision",0))+1
		victim.set_meta("revive_revision",revision)
		victim.equip(int(victim.get_meta("rescue_weapon",victim.weapon_index)))
		victim.health=10; victim.is_climbing=false; victim.jump_height=0.0; victim.visible=true; victim.area.collision_layer=2
		send_to(victim_id,"revived",[victim.position,generation,revision])
	return true
@rpc("authority","reliable")
func revived(point: Vector3,epoch: int,revision: int) -> void:
	if epoch!=generation or revision<=revive_revision or game.mode not in ["waiting","playing"]: return
	revive_revision=revision
	paid_revive_pending=false
	downed.erase(peer_id())
	game.end_wolf_struggle(false)
	game.player.reset_at(point)
	game.restore_rescue_loadout()
	game.player.stop_bleeding()
	game.health=10; game.bandage_left=0; game.reload_left=0
	game.struggle_grace=2.0
	if is_instance_valid(local_area): local_area.collision_layer=2
	game.set_mode("playing")
	game.show_notice("Revived / 10 HP / weapons and credits kept",3)

@rpc("any_peer","reliable")
func cat_interact() -> void:
	if server(): game.guardians.request(sender_id())
@rpc("any_peer","unreliable_ordered")
func cat_control(axis: Vector2,heading: float) -> void:
	if server(): game.guardians.control(sender_id(),axis,heading)
@rpc("authority","reliable")
func cat_state(data: Array) -> void: game.guardians.apply_snapshot(data)
@rpc("authority","reliable")
func cat_exit(point: Vector3) -> void: game.guardians.settle_rider(point)

func buy_revive() -> void:
	if paid_revive_pending or game.progress.money<1000 or game.health>0 or game.mode not in ["dead","waiting"]: return
	if not client():
		game.progress.money-=1000
		revive_revision+=1
		resume_paid_team(game.death_level if game.mode=="dead" else game.level)
		downed.erase(1)
		game.finish_paid_revive(paid_spawn_point(1))
		if is_instance_valid(local_area): local_area.collision_layer=2
	else:
		paid_revive_pending=true
		send_to(1,"request_paid_revive",[generation,revive_revision])

func resume_paid_team(wave: int) -> void:
	if active: send_all("paid_team_resumed",[wave],true)

@rpc("authority","call_local","reliable")
func paid_team_resumed(wave: int) -> void:
	if game.mode=="dead":
		game.level=wave; game.set_mode("waiting")

@rpc("any_peer","reliable")
func request_paid_revive(epoch: int,life: int) -> void:
	if not server(): return
	var id:=sender_id()
	var avatar: Node3D=avatars.get(id)
	if epoch!=generation or not is_instance_valid(avatar) or avatar.health>0 or life!=int(avatar.get_meta("revive_revision",0)) or game.mode not in ["dead","waiting","playing","paused","shop"]:
		send_to(id,"paid_revive_declined",[]); return
	resume_paid_team(game.death_level if game.mode=="dead" else game.level)
	release_remote_maul(id)
	var revision:=life+1
	avatar.set_meta("revive_revision",revision); avatar.health=10
	downed.erase(id)
	avatar.equip(int(avatar.get_meta("death_weapon",0)))
	avatar.set_meta("cabin_exited",true)
	avatar.position=paid_spawn_point(id); avatar.is_climbing=false; avatar.jump_height=0.0; avatar.visible=true; avatar.area.collision_layer=2
	send_to(id,"paid_revive_accepted",[avatar.position,epoch,revision])

@rpc("authority","reliable")
func paid_revive_declined() -> void:
	paid_revive_pending=false

@rpc("authority","reliable")
func paid_revive_accepted(point: Vector3,epoch: int,revision: int) -> void:
	if not paid_revive_pending or epoch!=generation or revision<=revive_revision: return
	paid_revive_pending=false
	game.progress.money=maxi(0,game.progress.money-1000)
	downed.erase(peer_id())
	revive_revision=revision
	game.finish_paid_revive(point)
	if is_instance_valid(local_area): local_area.collision_layer=2

@rpc("authority","reliable")
func beast_infection() -> void: game.affliction.infect()

@rpc("any_peer","reliable")
func trigger_dynamite(epoch: int) -> void:
	if server() and epoch==generation and avatars.has(sender_id()) and avatars[sender_id()].health>0:
		detonate_charges(sender_id())
func detonate_charges(peer: int) -> void:
	for charge in game.nodes_in_group("player_bolts"):
		if charge.shooter_peer==peer and charge.spec.get("remote_detonation",false): charge.trigger_detonation()

@rpc("authority","reliable")
func kill_update(rows: Dictionary,event: Dictionary,revision: int) -> void:
	game.kill_board.receive(rows,event,revision)

@rpc("authority","reliable")
func ledger_state(rows: Dictionary,revision: int) -> void:
	if revision<game.kill_board.seen_revision: return
	game.kill_board.rows=rows.duplicate(true); game.kill_board.seen_revision=revision; game.kill_board.queue_redraw()

@rpc("any_peer","call_remote","reliable")
func cat_jump() -> void:
	if server(): game.guardians.jump_rider(sender_id())

@rpc("authority","call_remote","reliable")
func range_feedback(index: int,amount: float,point: Vector3,direction: Vector3) -> void:
	var targets: Array=game.world.shooting_range.targets
	if index>=0 and index<targets.size(): targets[index].receive_ballistic_hit(amount,point,direction,"target",0)
