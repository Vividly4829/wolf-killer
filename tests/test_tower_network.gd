extends "res://tests/test_seasonal_network.gd"
## Real ENet coverage for ladder authority, upper-floor movement and revival.
func scenario() -> String: return "TOWER"

func place_guest(id: int, point: Vector3) -> void:
	var avatar=game.coop.avatars[id]
	avatar.position=point; avatar.is_climbing=false; avatar.jump_height=0.0
	game.coop.send_to(id,"correct_position",[point,false,0.0])

func climb_local(direction: float, walk_after_exit: bool=false) -> bool:
	if not game.world.tower_access.interact(game.player): return false
	var deadline:=Time.get_ticks_msec()+7000
	var delayed_exit:=false
	while game.player.is_tower_climbing() and Time.get_ticks_msec()<deadline:
		if walk_after_exit and absf(game.player.position.y-game.world.tower_access.ladder_top.y)<.15:
			delayed_exit=true
			game.coop.set_process(false)
		game.player.tick_tower_climb(direction,.04)
		await create_timer(.04).timeout
	if delayed_exit:
		var step: Vector3=(game.world.tower_access.top_exit-game.world.tower_access.ladder_top).normalized()*.10
		game.player.position=game.player.move_ground(game.player.position,step.x,step.z)
		game.coop.set_process(true)
	return not game.player.is_tower_climbing()

func walk_local(target: Vector3) -> bool:
	var deadline:=Time.get_ticks_msec()+6000
	while game.player.position.distance_to(target)>.04 and Time.get_ticks_msec()<deadline:
		var step: Vector3=(target-game.player.position).limit_length(.10)
		var moved: Vector3=game.player.move_ground(game.player.position,step.x,step.z)
		if moved.distance_to(game.player.position)<.001: return false
		game.player.position=moved
		await create_timer(.04).timeout
	return game.player.position.distance_to(target)<.05

func raw_pose(point: Vector3, climbing: bool, jump: float=0.0, life: int=-1) -> void:
	game.coop.send_to(1,"pose",[point,game.player.yaw,false,.03,game.health,-1,false,game.coop.generation,game.coop.revive_revision if life<0 else life,jump,climbing])

func run_host() -> void:
	var access=game.world.tower_access
	game.player.reset_at(access.top_exit)
	if not await wait_report("joined"): return
	var id: int=reports.joined.peer
	var avatar=game.coop.avatars[id]
	if not check(access.enabled,"tower geometry exposes upper floor and ladder metadata"): return
	game.set_mode("playing")
	place_guest(id,access.bottom_exit)
	probe.rpc_id(id,"command","climb_up",{})
	check(await wait_for(func():return avatar.is_climbing and avatar.character.climbing,8),"guest ladder state reaches host climbing animation")
	if not await wait_report("climb_up"): return
	check(await wait_for(func():return not avatar.is_climbing and avatar.position.distance_to(access.top_exit)<.12,5),"host accepts guest at top landing without losing height")

	probe.rpc_id(id,"command","walk_upper",{})
	var stayed_up:=true
	var observed: Array[Vector3]=[]
	var deadline:=Time.get_ticks_msec()+20000
	while not reports.has("walk_upper") and Time.get_ticks_msec()<deadline:
		stayed_up=stayed_up and absf(avatar.position.y-access.upper_height)<.02
		observed.append(avatar.position)
		await create_timer(.05).timeout
	if not await wait_report("walk_upper"): return
	var center: Vector3=Vector3.ZERO
	for vertex: Vector2 in access.interior_outline: center+=Vector3(vertex.x,access.upper_height,vertex.y)
	center/=access.interior_outline.size()
	check(stayed_up and observed.any(func(p):return p.x<center.x-1.0) and observed.any(func(p):return p.z>center.z+1.0),"host observes walking around balcony at constant upper elevation")
	check(await wait_for(func():return avatar.position.distance_to(center)<.12,5),"guest walks through upper doorway into lantern room")

	probe.rpc_id(id,"command","jump_correction",{})
	if not await wait_report("jump_correction"): return
	check(await wait_for(func():return avatar.jump_height==0 and absf(avatar.position.y-access.upper_height)<.02,5),"authoritative correction preserves then settles upper-floor jump")
	probe.rpc_id(id,"command","down_upper",{})
	if not await wait_report("down_upper"): return
	check(await wait_for(func():return avatar.health<=0 and absf(avatar.position.y-access.upper_height)<.02,5),"host keeps downed guest on upper floor")
	game.player.reset_at(center+Vector3(.2,0,0))
	check(game.coop.revive_teammate(1,id),"host can revive guest inside upper room")
	probe.rpc_id(id,"command","revived_upper",{})
	if not await wait_report("revived_upper"): return
	check(avatar.health==10 and avatar.jump_height==0 and not avatar.is_climbing,"revive clears traversal state on authority")

	probe.rpc_id(id,"command","descend",{})
	check(await wait_for(func():return avatar.is_climbing,8),"guest descent replicates ladder state")
	if not await wait_report("descend"): return
	check(await wait_for(func():return avatar.position.distance_to(access.bottom_exit)<.12 and not avatar.is_climbing,5),"guest descends to ground landing on authority")

	game.player.reset_at(access.bottom_exit)
	probe.rpc_id(id,"command","watch_host",{})
	check(await climb_local(-1),"host climbs ladder with normal movement API")
	if not await wait_report("watch_host"): return

	probe.rpc_id(id,"command","start_ladder_death",{})
	if not await wait_report("start_ladder_death"): return
	check(await wait_for(func():return avatar.is_climbing and avatar.position.y>access.ladder_bottom.y+.4,5),"authority sees guest partway up ladder")
	probe.rpc_id(id,"command","down_ladder",{})
	if not await wait_report("down_ladder"): return
	check(await wait_for(func():return avatar.health<=0 and not avatar.is_climbing and avatar.position.distance_to(access.bottom_exit)<.12,5),"ladder death settles authoritative corpse at same bottom landing")
	game.player.reset_at(access.bottom_exit+Vector3(.2,0,0))
	check(game.coop.revive_teammate(1,id),"ladder corpse remains reachable for teammate revive")
	probe.rpc_id(id,"command","revived_ground",{})
	if not await wait_report("revived_ground"): return

	var ground: Vector3=game.world.exterior_rally_point
	place_guest(id,ground)
	probe.rpc_id(id,"command","invalid_claims",{"point":ground})
	if not await wait_report("invalid_claims"): return
	check(avatar.position.distance_to(ground)<.12 and not avatar.is_climbing,"authority rejects remote ladder entry and vertical teleport")

	place_guest(id,access.bottom_exit)
	probe.rpc_id(id,"command","invalid_speed",{})
	if not await wait_report("invalid_speed"): return
	check(avatar.position.y<access.ladder_bottom.y+1.05,"authority rejects instant and cumulative excessive ladder height gains")
	place_guest(id,access.bottom_exit)
	probe.rpc_id(id,"command","stale_life",{})
	if not await wait_report("stale_life"): return
	check(avatar.position.distance_to(access.bottom_exit)<.12 and not avatar.is_climbing,"old life pose cannot restore climbing after revival")
	probe.rpc_id(id,"command","done",{})
	await create_timer(.3).timeout

func run_guest() -> void:
	if not await wait_for(func():return game.coop.client() and not game.coop.awaiting_spawn and game.coop.avatars.has(1)):
		check(false,"guest ENet join completed"); return
	var access=game.world.tower_access
	check(await wait_for(func():return game.coop.avatars[1].position.distance_to(access.top_exit)<.12,6),"late joining guest receives host upper-floor position")
	probe.rpc_id(1,"report","joined",failures==0 and game.coop.multiplayer.multiplayer_peer is ENetMultiplayerPeer,{})
	while true:
		if not await wait_for(func():return not commands.is_empty()): check(false,"host command timeout"); return
		var request: Dictionary=commands.pop_front(); var before:=failures
		match request.stage:
			"climb_up":
				check(await wait_for(func():return game.player.position.distance_to(access.bottom_exit)<.05,5),"guest receives bottom ladder setup")
				check(await climb_local(-1,true),"guest climbs then walks after dismount before next pose packet")
				check(game.player.position.distance_to(access.top_exit)<.12,"guest exits ladder at upper landing")
			"walk_upper":
				var center:=Vector3.ZERO
				for vertex: Vector2 in access.upper_outline: center+=Vector3(vertex.x,access.upper_height,vertex.y)
				center/=access.upper_outline.size()
				# Start at the entry-facing vertex and circle outside the lantern walls.
				var ring: Array[Vector3]=[]
				for vertex: Vector2 in access.upper_outline: ring.append(center.lerp(Vector3(vertex.x,access.upper_height,vertex.y),.78))
				var walked:=true
				for index in [7,0,1,2,3,4,5,6,7]: walked=await walk_local(ring[index]) and walked
				walked=await walk_local(access.top_exit) and walked
				check(walked,"guest can walk the full upper balcony circuit")
				check(await walk_local(center) and access.is_upper_interior(game.player.position),"guest walks through upper doorway into room")
			"jump_correction":
				var base: Vector3=game.player.position
				game.player._jump_height=.4; game.player.position=base+Vector3.UP*.4
				await create_timer(.3).timeout
				raw_pose(game.player.position+Vector3(5,0,0),false,.4)
				await create_timer(.4).timeout
				check(is_equal_approx(game.player._jump_height,.4) and game.player.position.distance_to(base+Vector3.UP*.4)<.1,"rejected pose correction preserves current upper jump height")
				game.player.position=base; game.player._jump_height=0
				await create_timer(.2).timeout
			"down_upper":
				game.health=0; game.player.settle_downed(); game.coop.local_down()
				await create_timer(.3).timeout
				check(absf(game.player.position.y-access.upper_height)<.02,"local downed body stays upstairs")
			"revived_upper":
				check(await wait_for(func():return game.health==10,5),"upper-floor revive arrives over reliable RPC")
				check(absf(game.player.position.y-access.upper_height)<.02 and not game.player.is_tower_climbing(),"revive preserves upstairs floor without stale climbing")
			"descend":
				check(await walk_local(access.top_exit),"guest returns through upper doorway to ladder")
				check(await climb_local(1),"guest climbs down to lower landing")
				check(game.player.position.distance_to(access.bottom_exit)<.05,"guest dismounts at ground landing")
			"watch_host":
				var host=game.coop.avatars[1]
				check(await wait_for(func():return host.is_climbing and host.character.climbing,6),"guest sees host climbing animation")
				check(await wait_for(func():return not host.is_climbing and host.position.distance_to(access.top_exit)<.12,7),"guest sees host reach upper floor")
			"start_ladder_death":
				check(access.interact(game.player),"guest begins second ladder ascent")
				for index in 16:
					game.player.tick_tower_climb(-1,.04)
					await create_timer(.04).timeout
			"down_ladder":
				game.health=0; game.player.settle_downed(); game.coop.local_down()
				await create_timer(.3).timeout
				check(not game.player.is_tower_climbing() and game.player.position.distance_to(access.bottom_exit)<.05,"local ladder death settles at bottom landing")
			"revived_ground":
				check(await wait_for(func():return game.health==10,5),"ladder corpse revive reaches guest")
				check(not game.player.is_tower_climbing() and game.player._jump_height==0,"revive clears local ladder and jump state")
			"invalid_claims":
				var point: Vector3=request.data.point
				check(await wait_for(func():return game.player.position.distance_to(point)<.05,5),"invalid-claim test starts away from ladder")
				game.player._tower_climbing=true
				raw_pose(point,true)
				check(await wait_for(func():return not game.player.is_tower_climbing(),4),"host rejects ladder claim far from both entry points")
				game.player.position=point+Vector3.UP*2
				raw_pose(game.player.position,false)
				check(await wait_for(func():return game.player.position.distance_to(point)<.05,4),"host corrects unsupported vertical teleport")
			"invalid_speed":
				check(await wait_for(func():return game.player.position.distance_to(access.bottom_exit)<.05,5),"speed test starts at bottom landing")
				check(access.interact(game.player),"speed test enters real ladder")
				await create_timer(.25).timeout
				raw_pose(access.ladder_position(.55),true)
				await create_timer(.3).timeout
				check(game.player.position.y<access.ladder_bottom.y+.45,"large ladder step is corrected rather than accepted")
				# Each .15m claim fits packet tolerance, but the burst exceeds real climb speed.
				game.coop.set_process(false)
				for index in range(1,11):
					var progress: float=(index*.15)/(access.ladder_top.y-access.ladder_bottom.y)
					raw_pose(access.ladder_position(progress),true)
					await create_timer(.02).timeout
				await create_timer(.15).timeout
				check(game.player.position.y<access.ladder_bottom.y+1.05,"repeated small pose claims cannot accumulate unlimited climb tolerance")
				game.coop.set_process(true)
			"stale_life":
				check(await wait_for(func():return not game.player.is_tower_climbing(),4),"authority reset clears active ladder state")
				raw_pose(access.ladder_position(.05),true,0,game.coop.revive_revision-1)
				await create_timer(.3).timeout
			"done": return
		probe.rpc_id(1,"report",request.stage,failures==before,{})
