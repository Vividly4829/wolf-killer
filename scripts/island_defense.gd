extends RefCounted

const WAVES := preload("res://scripts/campaign_catalog.gd").DEFENSE_WAVES
const BREAK_SECONDS := 12.0
const COMMON := ["wolf","zombie","gringe","snowman","pumpkin_man","raider","creeper"]
const HEAVY := ["bear","werewolf","troll","armoured_polar_bear","unicorn"]
var used_types: Array[String] = []
var wave := 0
var countdown := 0.0
var remaining := 0
var roster: Array[String] = []
var attackers: Array[Node3D] = []
var rally_timer := 0.0
var crossing := ""

func reset() -> void:
	wave=0
	used_types.clear()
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
	if countdown>0: return "Wave %d/%d in %ds"%[wave,WAVES,ceili(countdown)]
	return "Wave %d/%d · %d left"%[wave,WAVES,remaining]

# Level 4 is the first possible defense with four players. Scale from
# 1x to 2x and leave the sixteenth formation slot for the Horseman.
static func formation(level: int,index: int,hunters: int) -> Vector2i:
	var multiplier:=1.0+clampf((level-4)/26.0,0.0,1.0)
	var count:=mini(15,roundi((3+index)*multiplier)+hunters-1)
	var elite_share:=.10+.25*(multiplier-1.0)+.05*(index-1)
	return Vector2i(count,maxi(1,roundi(count*elite_share)))

func prepare(d) -> void:
	wave+=1
	countdown=6.0 if wave==1 else BREAK_SECONDS
	d.approach.reserved.clear()
	d.event_origin=d.encounter_point()
	crossing=d.approach.crossing
	var level: int=d.game.level
	var finale:=level==30 and wave==WAVES
	roster.clear()
	var pool:=COMMON.duplicate()
	for used in used_types: pool.erase(used)
	var kind: String=pool[d.rng.randi_range(0,pool.size()-1)]
	used_types.append(kind)
	var size:=formation(level,wave,1+d.game.coop.avatars.size())
	var count:=size.x
	var elites:=size.y
	var heavy:=HEAVY.duplicate()
	if level<18: heavy.erase("armoured_polar_bear")
	for i in count-elites: roster.append(kind)
	# Draw without replacement until the heavy pool is exhausted.
	var bag:=heavy.duplicate()
	for i in elites:
		if bag.is_empty(): bag=heavy.duplicate()
		roster.append(bag.pop_at(d.rng.randi_range(0,bag.size()-1)))
	if finale: roster.append("headless_horseman")
	var warning: String="Horseman and guard" if finale else kind.replace("_"," ").capitalize()+" attack"
	d.announce("%s / %s / %s"%[status(),crossing,warning])

func launch(d) -> void:
	var center: Vector3=d.approach.choose(d.game,d.rng,d.event_origin)
	if not center.is_finite() or d.approach.slots.size()<roster.size():
		countdown=1.0
		return
	crossing=d.approach.crossing
	d.pack_serial+=1
	for i in roster.size():
		var kind:=roster[i]
		var point:=center+Vector3((i%4-1.5)*3,0,(i/4)*3)
		var actor: Node3D
		if kind in ["wolf","werewolf"]:
			actor=d.spawn_wolf(d.approach.take(point),kind=="werewolf",true,d.pack_serial,true)
			actor.join_wave(d.game.world.exterior_rally_point)
		else:
			actor=d.spawn_threat(kind,point,true,true)
			if kind=="gringe": actor.army_id=d.pack_serial
			if kind in ["gringe","snowman"]: actor.army_slot=i
			d.advance(actor)
		attackers.append(actor)
	remaining=attackers.size()
	rally_timer=8.0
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
		if rally_timer<=0:
			if actor.has_method("join_wave"):
				if not actor.alerted: actor.join_wave(d.game.world.exterior_rally_point)
			elif not actor.alerted or actor.memory_left<=0:
				d.advance(actor)
	if rally_timer<=0: rally_timer=8.0
	if remaining>0: return
	# Retire defeated actors before the next group enters the network snapshot.
	for actor in attackers:
		if is_instance_valid(actor) and not actor.is_queued_for_deletion(): actor.queue_free()
	attackers.clear()
	d.done["waves"]=wave
	d.refresh_progress()
	if wave<WAVES: prepare(d)
