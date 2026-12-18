extends "res://scripts/campaign_threat.gd"
## Host-authoritative seasonal encounters. Shared base provides hit anatomy,
## incapacitation, ritual eligibility, payouts, death and mission accounting.
const SPECIES := ["sinterklaas","piet","santa","zombie","troll"]
const HEALTH := {"sinterklaas":180.0,"piet":65.0,"santa":220.0,"zombie":95.0,"troll":1000.0}
const SPEEDS := {"sinterklaas":2.0,"piet":2.9,"santa":5.0,"zombie":1.65,"troll":2.3}
var attack_windup := 0.0
var fly_phase := 0.0
var flight_height := 13.0
var hoho_left := 1.0
var flight_state:="approach"
var flight_phase:=0.0
var flight_motion_speed:=0.0
var flight_left:=0.0
var flight_aim:=Vector3.ZERO
var retreat_goal:=Vector3.ZERO
var landing_goal:=Vector3.INF
var melee_target: Node3D
var combo_index:=0
var flight_nav:=preload("res://scripts/flight_navigation.gd").new()
func _ready() -> void:
	super._ready()
	max_health=HEALTH.get(species,100.0); health=max_health
	if species=="troll": scale=Vector3.ONE*1.45
	cooldown=3.5; warning=1.8
	if species=="santa":
		var volume:=BoxShape3D.new(); volume.size=Vector3(1.95,2.0,6.1)
		flight_nav.configure(self,volume,Vector3(0,1.08,1.75))
		game.sounds.samples["santa_hoho"]=preload("res://assets/audio/santa_hoho.wav")
		# Ensure the visible sleigh can be hit as well as its pilot.
		var hit:=Area3D.new(); hit.collision_layer=2; hit.collision_mask=0
		hit.set_meta("wolf",self); hit.set_meta("hit_zone","body"); add_child(hit)
		var collision:=CollisionShape3D.new(); var box:=BoxShape3D.new(); box.size=Vector3(1.2,1.0,2.0)
		collision.shape=box; collision.position=Vector3(0,.5,-.2); hit.add_child(collision)
func build_raider() -> void:
	var character=preload("res://scripts/seasonal_enemy_model.gd").new()
	character.species=species; character.rotation.y=PI; model.add_child(character)
func hear(origin: Vector3) -> void:
	if dead: return
	memory=origin; memory_left=10
	if not alerted: alerted=true; warning=1.8
func follow_memory(delta: float,speed: float) -> float:
	memory_left=maxf(0,memory_left-delta)
	if memory_left<=0 or not memory.is_finite() or game.world.is_mob_excluded(memory) or position.distance_to(memory)<1.5:
		clear_ground_path()
		return 0.0
	update_ground_path(memory,delta)
	if warning>0: return 0.0
	move_ground_path(speed,delta)
	return ground_motion_speed

func choose_target() -> Node3D:
	var nearest: Node3D
	var distance:=INF
	for candidate in [game.player]+game.coop.avatars.values():
		var hp: float=game.health if candidate==game.player else candidate.health
		if hp<=0 or game.world.is_mob_excluded(candidate.position): continue
		var d:=position.distance_to(candidate.position)
		var sight: float=(70.0 if alerted else 45.0)*game.world.weather.visibility_multiplier()
		var noise: float=candidate.get_noise_level() if candidate.has_method("get_noise_level") else 0.0
		if d<distance and ((d<sight and visible_to(candidate.position)) or d<minf(8,noise*12)):
			nearest=candidate; distance=d
	if is_instance_valid(nearest): memory=nearest.position; memory_left=8
	elif is_instance_valid(target) and not valid_hunter(target):
		# Abandon the last pursuit route as soon as its hunter reaches shelter.
		memory_left=0
		clear_ground_path()
	return nearest
func _physics_process(delta: float) -> void:
	if game.coop.client() or not game.is_playing(): return
	if species=="troll" and game.get("split_session") and not dead and attack_windup<=0. and reaction.down<=0.:
		delta=preload("res://scripts/animal_simulation.gd").step(self,delta)
		if delta<=0:return
	ground_motion_speed=0; flight_motion_speed=0
	if dead or reaction.hold_incapacitated():
		attack_windup=0; melee_target=null
		if species=="santa": flight_state="grounded"; descend(delta); update_flight_visual()
		return
	if species!="santa":
		var recovered: Vector3=game.world.wolf_nav.recover_position(position)
		if not recovered.is_equal_approx(position): position=recovered; clear_ground_path()
	cooldown=maxf(0,cooldown-delta); warning=maxf(0,warning-delta); phase+=delta; memory_left=maxf(0,memory_left-delta)
	if bleeding_rate>0: damage(bleeding_rate*delta,paid)
	if dead: return
	if reaction.down>0:
		attack_windup=0; melee_target=null
		if species=="santa": flight_state="grounded"; descend(delta); update_flight_visual()
		else: model.get_child(0).set_motion(0,false,false,false)
		return
	if game.get("guardians") and game.guardians.defend_against(self,delta): return
	if attack_windup>0 and species!="santa":
		if valid_hunter(melee_target): target=melee_target
		else: attack_windup=0; cooldown=maxf(cooldown,1.2); melee_target=null; target=null
	elif species!="santa" or flight_state not in ["windup","attack"]: target=choose_target()
	if not get_meta("seasonal_discovery_announced",false) and is_instance_valid(target):
		preload("res://scripts/seasonal_discovery_audio.gd").discover(self,target)
	if species=="santa": fly(delta); return
	if not is_instance_valid(target):
		attack_windup=0; flight_motion_speed=0
		if memory_left>0 and memory.is_finite() and not game.world.is_mob_excluded(memory) and position.distance_to(memory)>1.2 and warning<=0:
			update_ground_path(memory,delta); move_ground_path(float(SPEEDS[species]),delta)
		else:
			clear_ground_path()
			if memory_left<=0: alerted=false
		model.get_child(0).set_motion(ground_motion_speed,false,false,false); return
	alerted=true
	walk(delta)
func valid_hunter(hunter: Node3D) -> bool:
	if not is_instance_valid(hunter) or game.world.is_mob_excluded(hunter.position): return false
	return (game.health if hunter==game.player else hunter.health)>0
func walk(delta: float) -> void:
	ground_motion_speed=0
	var distance:=position.distance_to(target.position)
	var reach:=2.7 if species=="troll" else 1.8
	var planted:=attack_windup>0
	if planted:
		follow_through(melee_target,minf(delta,attack_windup))
		attack_windup=maxf(0,attack_windup-delta)
		if attack_windup<=0:
			if target==melee_target and valid_hunter(target) and distance<reach and visible_to(target.position):
				strike(target,{"troll":34,"sinterklaas":18,"zombie":13,"piet":9}.get(species,8))
			combo_index+=1
			cooldown={"troll":2.35,"sinterklaas":.52 if combo_index%2 else 2.1,"zombie":1.45,"piet":.34 if combo_index%3 else 2.3}.get(species,1.8)
	elif cooldown<=0 and warning<=0 and distance<reach and visible_to(target.position):
		attack_windup={"troll":.85,"sinterklaas":.56,"zombie":.66,"piet":.32}.get(species,.5)
		commit_step(target)
		melee_target=target; cooldown=attack_windup; planted=true
	if not planted and warning<=0 and distance>reach*.70:
		update_ground_path(intercept_goal(target.position),delta); move_ground_path(float(SPEEDS[species])*(1.54 if species=="zombie" and distance<4 else 1.0),delta)
	else: clear_ground_path()
	var offset: Vector3=target.position-position
	rotation.y=lerp_angle(rotation.y,atan2(offset.x,offset.z),minf(1,delta*4))
	model.get_child(0).set_motion(ground_motion_speed,false,true,attack_windup>0)
func fly(delta: float) -> void:
	var before:=position
	flight_phase+=delta; fly_phase=flight_phase*.18; flight_motion_speed=0
	if not valid_hunter(target):
		if flight_state in ["windup","attack"]: start_flight_retreat()
		if flight_state!="recover": flight_state="approach"
		var anchor: Vector3=memory if memory_left>0 and memory.is_finite() and not game.world.is_mob_excluded(memory) else home
		var idle:=retreat_goal if flight_state=="recover" else anchor+Vector3.UP*flight_height
		flight_nav.steer(idle,5,delta,anchor.y+flight_height+10)
		flight_left=maxf(0,flight_left-delta)
		if flight_state=="recover" and flight_left<=0: flight_state="approach"
		flight_motion_speed=position.distance_to(before)/maxf(delta,.001)
		update_flight_visual(); return
	alerted=true
	if flight_state=="grounded": flight_state="approach"; cooldown=maxf(cooldown,2); landing_goal=Vector3.INF
	var ceiling: float=target.position.y+flight_height+10
	match flight_state:
		"windup":
			flight_left-=delta
			if not visible_to(target.position): start_flight_retreat()
			elif flight_left<=0:
				throw_present(flight_aim); flight_state="attack"; flight_left=.35
		"attack":
			flight_left-=delta
			if flight_left<=0: start_flight_retreat()
		"recover":
			flight_left-=delta
			if flight_nav.steer(retreat_goal,6,delta,ceiling): flight_motion_speed=6
			flight_nav.turn_toward(retreat_goal-position,delta,2)
			if flight_left<=0: flight_state="approach"; cooldown=maxf(cooldown,.8)
		_:
			var desired: Vector3=target.position+Vector3(sin(fly_phase)*12,flight_height,cos(fly_phase)*12)
			if flight_nav.steer(desired,5,delta,ceiling): flight_motion_speed=5
			flight_nav.turn_toward(target.position-position,delta,2)
			if cooldown<=0 and warning<=0 and position.y>target.position.y+7 and position.distance_to(target.position)<29 and visible_to(target.position):
				flight_state="windup"; flight_left=1.0; flight_aim=target.position+Vector3.UP
	flight_motion_speed=position.distance_to(before)/maxf(delta,.001)
	update_flight_visual()
func start_flight_retreat() -> void:
	flight_state="recover"; flight_left=4.2; cooldown=4.2
	var hunter: Vector3=target.position if is_instance_valid(target) else flight_aim
	var away:=position-hunter; away.y=0
	if away.length()<.1: away=global_basis.z
	retreat_goal=position+away.normalized()*19
	retreat_goal.y=maxf(position.y,hunter.y+flight_height+3)
func throw_present(locked_aim: Vector3=Vector3.INF) -> void:
	if not valid_hunter(target) or game.coop.client() or dead or reaction.incapacitated() or reaction.down>0: return
	var bolt=preload("res://scripts/present_projectile.gd").new()
	bolt.attacker=self; bolt.game=game; bolt.power=16.0
	var origin:=position+Vector3.UP*.5+global_basis.z*.9
	var aim: Vector3=locked_aim if locked_aim.is_finite() else target.position+Vector3.UP
	var query:=PhysicsRayQueryParameters3D.create(position+Vector3.UP,origin,1); query.hit_from_inside=true
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty(): bolt.free(); return
	game.add_child(bolt); bolt.position=origin
	bolt.velocity=(aim-origin).normalized()*bolt.SPEED
func descend(delta: float) -> void:
	if not landing_goal.is_finite(): landing_goal=flight_nav.landing_point(delta)
	if landing_goal.is_finite() and position.distance_squared_to(landing_goal)>.0001:
		flight_nav.move_safely(position.move_toward(landing_goal,delta*6))
func place_in_clear_air(desired: Vector3) -> bool:
	return species=="santa" and flight_nav.place_in_clear_air(desired)
func update_flight_visual() -> void:
	model.get_child(0).set_motion(flight_motion_speed,false,true,flight_state in ["windup","attack"])
func apply_network_flight(state: String,phase_value: float) -> void:
	flight_state=state; flight_phase=phase_value; update_flight_visual()
func damage(amount: float,reward_hunter: bool=false) -> void:
	super.damage(amount,reward_hunter)
	if species=="santa" and (dead or reaction.incapacitated() or reaction.down>0):
		flight_state="grounded"; flight_motion_speed=0; update_flight_visual()
func get_identification() -> String:
	return {"sinterklaas":"SINTERKLAAS","piet":"PIET HELPER","santa":"SANTA'S SLEIGH","zombie":"ZOMBIE","troll":"ISLAND TROLL"}.get(species,species.to_upper())+" / "+("ALERTED" if alerted else "UNAWARE")
