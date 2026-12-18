extends RefCounted

const COMMON := ["wolf","zombie","gringe","snowman","pumpkin_man","raider","creeper"]
const HEAVY := ["bear","werewolf","troll","armoured_polar_bear","unicorn"]
var wave := 0
var countdown := 0.0
var remaining := 0
var roster: Array[String] = []
var attackers: Array[Node3D] = []
var rally_timer := 0.0
var crossing := ""

func reset() -> void:
	wave=0
	countdown=0
	remaining=0
	roster.clear()
	attackers.clear()
	crossing=""

func snapshot() -> Dictionary:
	return {"wave":wave,"seconds":ceili(countdown),"left":remaining,"crossing":crossing}

func apply_snapshot(data: Dictionary) -> void:
	wave=data.get("wave",0)
	countdown=data.get("seconds",0)
	remaining=data.get("left",0)
	crossing=data.get("crossing","")

func status() -> String:
	if countdown>0: return "Assault in %ds"%ceili(countdown)
	return "Island assault · %d left"%remaining

# One simultaneous force, with at least three attackers per crossing under normal conditions.
static func formation(level: int,hunters: int) -> Vector2i:
	var progress:=clampf((level-4)/26.0,0,1)
	var count:=12+roundi(8*progress)+2*clampi(hunters-1,0,3)
	return Vector2i(count,roundi(count*lerpf(.20,.45,progress)))

func plan_fronts(d,center: Vector3) -> Array[Dictionary]:
	var routes: Array[Dictionary]=d.approach.fronts(d.game,center,4)
	if routes.size()<2:
		routes=d.approach.inland_fronts(d.game)
	var names:=PackedStringArray()
	for front in routes:
		names.append(str(front.name).get_slice(" ",0))
	crossing=" + ".join(names)
	return routes

func prepare(d) -> void:
	wave=1
	countdown=6.0
	d.approach.reserved.clear()
	d.event_origin=d.encounter_point()
	plan_fronts(d,d.event_origin)
	var level: int=d.game.level
	var finale:=level==30
	roster.clear()
	var pool:=COMMON.duplicate()
	var kinds: Array[String]=[]
	for i in 3:
		kinds.append(pool.pop_at(d.rng.randi_range(0,pool.size()-1)))
	var size:=formation(level,1+d.game.coop.avatars.size())
	var count:=size.x
	var elites:=size.y
	var heavy:=HEAVY.duplicate()
	if level<18: heavy.erase("armoured_polar_bear")
	for i in count-elites: roster.append(kinds[i%kinds.size()])
	# Draw without replacement until the heavy pool is exhausted.
	var bag:=heavy.duplicate()
	# Late formations always include a pursuer capable of overtaking a sprinter.
	if level>=19:
		bag.erase("troll")
	for i in elites:
		if i==1 and level>=19: bag.append("troll")
		if bag.is_empty(): bag=heavy.duplicate()
		roster.append(bag.pop_at(d.rng.randi_range(0,bag.size()-1)))
	# Spend existing elite slots on a pack, preserving the level's total.
	var polar_count:=0
	if roster.has("armoured_polar_bear"):
		polar_count=mini(elites,d.polar_bear_patrol_size(level,1+d.game.coop.avatars.size()))
		for i in range(count-elites,count):
			if i>=count-polar_count: roster[i]="armoured_polar_bear"
			elif roster[i]=="armoured_polar_bear": roster[i]="bear"
	if finale: roster.append("headless_horseman")
	var warning: String="Horseman and guard" if finale else "Mixed assault"
	if polar_count>0: warning=("Horseman + " if finale else "")+"%d armored bears · watch flanks"%polar_count
	d.announce("%s / %s / %s"%[warning,status(),crossing])

# Give each column a separate point outside the safe house buffer. Once
# a hunter leaves cover the normal perception and flanking logic takes over.
func perimeter_goal(world,center: Vector3) -> Vector3:
	var house: Vector3=world.bed_wake_position
	var approach:=center-house
	approach.y=0
	for radius in [9.0,12.0,15.0]:
		var p: Vector3=house+approach.normalized()*radius
		var cell: int=world.wolf_nav.nearest_reachable(p.x,p.z,3)
		if cell<0: continue
		var goal: Vector3=world.wolf_nav.point(cell)
		if not world.is_mob_excluded(goal): return goal
	return world.exterior_rally_point

func launch(d) -> void:
	var center: Vector3=d.approach.choose(d.game,d.rng,d.event_origin)
	var routes:=plan_fronts(d,center)
	# Each validated bank has at least 16 slots. Retry if hunters block
	# every flank instead of spawning the entire force on one landing.
	if routes.size()<2:
		countdown=1.0
		return
	for route in routes:
		route["rally"]=perimeter_goal(d.game.world,route.center)
	var bears: Array[Node3D]=[]
	d.pack_serial+=routes.size()
	for i in roster.size():
		var kind:=roster[i]
		var side:=i%routes.size()
		var rank:=i/routes.size()
		var front:=routes[side]
		d.approach.slots=front.slots
		var point: Vector3=front.center+Vector3((rank%3-1)*3,0,(rank/3)*3)
		var pack: int=d.pack_serial-side
		var actor: Node3D
		if kind in ["wolf","werewolf"]:
			actor=d.spawn_wolf(d.approach.take(point),kind=="werewolf",true,pack,true)
			actor.join_wave(front.rally)
		else:
			actor=d.spawn_threat(kind,point,true,true)
			if kind=="armoured_polar_bear": bears.append(actor)
			if kind=="gringe": actor.army_id=pack
			if kind in ["gringe","snowman"]: actor.army_slot=rank
			actor.flank_rank=[0,-1,1][rank%3]
			d.advance(actor,front.rally)
		actor.set_meta("defense_rally",front.rally)
		actor.set_meta("entry_crossing",front.name)
		attackers.append(actor)
	preload("res://scripts/armoured_polar_bear.gd").form_pack(bears)
	var angel: Node3D=d.game.supernatural.round_angel(true)
	if angel: attackers.append(angel)
	remaining=attackers.size()
	rally_timer=4.0
	d.announce("%s / %s"%[status(),crossing])

func tick(d,delta: float) -> void:
	if d.completion_pending or wave==0: return
	if countdown>0:
		countdown=maxf(0,countdown-delta)
		if countdown==0: launch(d)
		return
	rally_timer-=delta
	remaining=0
	for actor in attackers:
		if not is_instance_valid(actor) or actor.is_queued_for_deletion() or actor.dead: continue
		remaining+=1
		if rally_timer<=0 and not actor.get_meta("round_angel",false):
			if actor.has_method("join_wave"):
				if not actor.alerted: actor.join_wave(actor.get_meta("defense_rally"))
			elif not actor.alerted or actor.memory_left<=0:
				d.advance(actor,actor.get_meta("defense_rally"))
	if rally_timer<=0: rally_timer=4.0
	if remaining>0 or not d.game.coop.any_living(): return
	# Let deferred kill-board callbacks read the final hit before retiring the group.
	for actor in attackers:
		if is_instance_valid(actor) and not actor.is_queued_for_deletion(): actor.queue_free.call_deferred()
	attackers.clear()
	d.done["waves"]=wave
	d.game.coop.regroup_defense()
	d.refresh_progress()
