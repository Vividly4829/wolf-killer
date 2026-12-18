extends Node
const ANGEL_DISTANCE := 200.0
const ANGEL_MESSAGE := "Heaven has reviewed your rituals. Your punishment is out for delivery."
var game: Node3D
var sacrifices: Dictionary={}
var soul_cost:=0
var checked_wave:=-1
var angel_arrivals:=0
var pending_angels: Array[Dictionary]=[]
var angel_batch_left:=0.0
const ANGEL_BATCH_SIZE:=12
const ANGEL_BATCH_INTERVAL:=.25
func reset_run() -> void:
	sacrifices.clear(); soul_cost=0; checked_wave=-1
	angel_arrivals=0; pending_angels.clear(); angel_batch_left=0
func sacrifice_completed(peer: int) -> void:
	sacrifices[peer]=int(sacrifices.get(peer,0))+1
	if int(sacrifices[peer])%5!=0: return
	var hunter: Node3D=game.player if peer==1 else game.coop.avatars.get(peer)
	if not is_instance_valid(hunter): return
	var message:=ANGEL_MESSAGE
	game.show_notice(message,10)
	game.sounds.play_angel_arrival()
	if game.coop.active: game.coop.send_all("supernatural_notice",[message])
	# This counter belongs to the shared host session, not the triggering hunter.
	var quantity:=3*(1 << angel_arrivals)
	angel_arrivals+=1
	var arrival: Dictionary={"quantity":quantity,"spawned":0,"angle":randf()*TAU,"origin":hunter.position,"peer":peer,"wave":game.level}
	spawn_angel_batch(arrival,quantity if quantity<=24 else ANGEL_BATCH_SIZE)
	if int(arrival.spawned)<quantity: pending_angels.append(arrival)

func round_angel(required: bool) -> Node3D:
	# One host-owned flier per attack, independent of ritual retaliation.
	# Approach across open water without consuming a ground formation slot.
	var angle: float=game.campaign.rng.randf()*TAU
	var center: Vector3=game.world.exterior_rally_point
	for i in 32:
		var point:=center+Vector3(cos(angle)*110,17,sin(angle)*110)
		angle+=TAU/32
		if not game.campaign.approach.allows(game,point): continue
		var angel:=spawn("angel",point)
		if angel.is_queued_for_deletion(): continue
		angel.marked_peer=0
		angel.home=center+Vector3.UP*14
		angel.set_meta("round_angel",true)
		angel.set_meta("mission",required)
		return angel
	return null

func spawn_angel_batch(arrival: Dictionary,limit: int) -> void:
	var quantity:=int(arrival.quantity)
	var end:=mini(quantity,int(arrival.spawned)+limit)
	for i in range(int(arrival.spawned),end):
		var angle:=float(arrival.angle)+(i-(quantity-1)*.5)*.10
		var distance:=ANGEL_DISTANCE+floori(i/63.0)*4.0
		var origin: Vector3=arrival.origin
		var point:=origin+Vector3(cos(angle)*distance,18,sin(angle)*distance)
		for attempt in 32:
			if game.campaign.approach.allows(game,point): break
			angle+=0.2
			point=origin+Vector3(cos(angle)*distance,18,sin(angle)*distance)
		var angel=spawn("angel",point)
		angel.marked_peer=int(arrival.peer)
	arrival.spawned=end

func process_angel_arrivals(delta: float) -> void:
	if pending_angels.is_empty(): return
	angel_batch_left=maxf(0,angel_batch_left-delta)
	if angel_batch_left>0: return
	# Expensive later arrivals keep their full doubled count, spread over frames.
	# A completed round clears its encounter; session escalation still persists.
	while not pending_angels.is_empty() and int(pending_angels[0].wave)!=game.level: pending_angels.pop_front()
	if pending_angels.is_empty(): return
	spawn_angel_batch(pending_angels[0],ANGEL_BATCH_SIZE)
	if int(pending_angels[0].spawned)>=int(pending_angels[0].quantity): pending_angels.pop_front()
	angel_batch_left=ANGEL_BATCH_INTERVAL

func spawn(species: String,point: Vector3) -> Node3D:
	var actor=preload("res://scripts/supernatural_actor.gd").new()
	actor.game=game; actor.species=species; game.add_child(actor); actor.position=point; actor.home=point
	if species=="angel":
		if actor.place_in_clear_air(point): actor.home=actor.position
		else:
			actor.set_physics_process(false); actor.hide(); actor.queue_free()
	return actor
func _process(delta: float) -> void:
	if game.coop.client() or not game.is_playing() or game.intermission: return
	process_angel_arrivals(delta)
	if checked_wave==game.level: return
	checked_wave=game.level
	if randf()>.22 or game.free_play: return
	var nav=game.world.wolf_nav
	var point: Vector3=game.player.position+Vector3(randf_range(-40,40),0,randf_range(-40,40))
	var cell: int=nav.nearest(point.x,point.z,30)
	if cell>=0 and not game.world.is_safe_position(nav.point(cell)) and nav.point(cell).distance_to(game.player.position)>12: spawn("devil",nav.point(cell))
func nearby() -> Node3D:
	var actors: Array=game.nodes_in_group("campaign_threats")
	if game.coop.client(): actors.append_array(game.coop.replicas.values())
	for actor in actors:
		if actor.get("species")=="devil" and not actor.dead and not actor.reaction.incapacitated() and not actor.alerted and actor.position.distance_to(game.player.position)<3:
			return actor
	return null
func deal(peer: int) -> bool:
	if game.coop.client() or not game.is_playing(): return false
	var hunter: Node3D=game.player if peer==1 else game.coop.avatars.get(peer)
	if not is_instance_valid(hunter) or (game.health if peer==1 else hunter.health)<=0: return false
	for devil in game.nodes_in_group("campaign_threats"):
		if devil.species!="devil" or devil.dead or devil.reaction.incapacitated() or devil.alerted or devil.position.distance_to(hunter.position)>3 or devil.dealt.has(peer): continue
		if not devil.visible_to(hunter.position): continue
		devil.dealt.append(peer)
		if peer==1:
			soul_cost+=1; game.health=minf(game.health,game.maximum_health())
		else:
			var cost:=int(hunter.get_meta("soul_cost",0))+1
			hunter.set_meta("soul_cost",cost); hunter.health=minf(hunter.health,game.coop.avatar_maximum(hunter))
			game.coop.send_to(peer,"soul_changed",[cost])
		var choices: Array=game.rituals.BOONS.keys(); choices.erase("angel"); choices.erase("devil")
		for i in 3: game.rituals.give(peer,choices.pick_random())
		game.rituals.visual(devil.position,-peer)
		return true
	return false
