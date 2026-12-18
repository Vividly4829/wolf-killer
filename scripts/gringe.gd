extends "res://scripts/campaign_threat.gd"
## Green winter raiders: a shared musical entrance and staggered sack swings.
const WALK_SPEED := 2.8
const REACH := 1.85
const WINDUP := .7
const DAMAGE := 12.0
var army_id := 0
var army_slot := 0
var attack_windup := 0.0
var attack_victim: Node3D
var sense_left := 0.0

func _ready() -> void:
	species="gringe"
	super._ready()
	max_health=125.0; health=max_health; warning=2.0; cooldown=3.0
	sense_left=float(appearance_seed%19)*.01

func build_raider() -> void:
	var character=preload("res://scripts/gringe_model.gd").new()
	character.rotation.y=PI; model.add_child(character)

func hear(origin: Vector3) -> void:
	if dead: return
	memory=origin; memory_left=12
	if not alerted: alerted=true; warning=2.0

func choose_target() -> Node3D:
	var nearest: Node3D
	var distance:=INF
	for candidate in [game.player]+game.coop.avatars.values():
		if not combat_target_valid(candidate): continue
		var d:=position.distance_to(candidate.position)
		var sight: float=(65.0 if alerted else 40.0)*game.world.weather.visibility_multiplier()
		if d<distance and d<sight and visible_to(candidate.position):
			nearest=candidate; distance=d
	if is_instance_valid(nearest): memory=nearest.position; memory_left=10
	return nearest

func announce_army() -> void:
	if not preload("res://scripts/seasonal_discovery_audio.gd").discover(self,target): return
	# Whichever surviving soldier first sees a hunter announces the whole army.
	# This is done once, not a per-frame crowd scan, and prevents overlapping music.
	if army_id<=0: return
	for actor in game.nodes_in_group("campaign_threats"):
		if actor.get("species")=="gringe" and actor.army_id==army_id:
			actor.set_meta("seasonal_discovery_announced",true)

func _physics_process(delta: float) -> void:
	if game.coop.client() or not game.is_playing(): return
	ground_motion_speed=0
	if dead or reaction.hold_incapacitated(): cancel_attack(); return
	var recovered: Vector3=game.world.wolf_nav.recover_position(position)
	if not recovered.is_equal_approx(position): position=recovered; clear_ground_path(); cancel_attack()
	phase+=delta; cooldown=maxf(0,cooldown-delta); warning=maxf(0,warning-delta)
	memory_left=maxf(0,memory_left-delta)
	if bleeding_rate>0: damage(bleeding_rate*delta,paid)
	if dead or reaction.down>0: cancel_attack(); return
	if game.get("guardians") and game.guardians.defend_against(self,delta): cancel_attack(); return
	if attack_windup>0:
		if not combat_target_valid(attack_victim): cancel_attack(); return
		follow_through(attack_victim,minf(delta,attack_windup))
		attack_windup=maxf(0,attack_windup-delta)
		if attack_windup<=0:
			if position.distance_to(attack_victim.position)<REACH and visible_to(attack_victim.position): strike(attack_victim,DAMAGE)
			attack_victim=null; cooldown=2.3+float(army_slot%4)*.15
		update_motion(); return
	sense_left-=delta
	if sense_left<=0:
		target=choose_target(); sense_left=.2
	if not combat_target_valid(target):
		if memory_left>0 and memory.is_finite() and not game.world.is_mob_excluded(memory) and position.distance_to(memory)>1.5 and warning<=0:
			update_ground_path(memory,delta); move_ground_path(WALK_SPEED,delta)
		else: clear_ground_path()
		update_motion(); return
	alerted=true
	if not get_meta("seasonal_discovery_announced",false): announce_army()
	var offset: Vector3=target.position-position
	rotation.y=lerp_angle(rotation.y,atan2(offset.x,offset.z),minf(1,delta*5))
	if cooldown<=0 and warning<=0 and offset.length()<REACH and visible_to(target.position):
		commit_step(target)
		attack_victim=target; attack_windup=WINDUP; clear_ground_path()
	elif warning<=0 and offset.length()>REACH*.72:
		var destination: Vector3=target.position
		if offset.length()>4:
			var angle:=float(army_slot)*2.39996
			destination+=Vector3(cos(angle),0,sin(angle))*2.0
		update_ground_path(destination,delta); move_ground_path(WALK_SPEED,delta)
	else: clear_ground_path()
	update_motion()

func cancel_attack() -> void:
	if attack_windup>0: cooldown=maxf(cooldown,1.5)
	attack_windup=0; attack_victim=null; update_motion()

func update_motion() -> void:
	if is_instance_valid(model) and model.get_child_count()>0:
		model.get_child(0).set_motion(ground_motion_speed,false,false,attack_windup>0)

func get_identification() -> String:
	return "GRINGE / "+("ALERTED" if alerted else "UNAWARE")
