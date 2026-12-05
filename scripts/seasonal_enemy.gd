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
func _ready() -> void:
	super._ready()
	max_health=HEALTH.get(species,100.0); health=max_health
	if species=="troll": scale=Vector3.ONE*1.45
	cooldown=3.5; warning=1.8
	if species=="santa":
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
	memory=origin; memory_left=40
	if not alerted: alerted=true; warning=1.8
func choose_target() -> Node3D:
	var nearest: Node3D
	var distance:=INF
	for candidate in [game.player]+game.coop.avatars.values():
		var hp: float=game.health if candidate==game.player else candidate.health
		if hp<=0 or game.world.is_mob_excluded(candidate.position): continue
		var d:=position.distance_to(candidate.position)
		if d<distance and (alerted or d<45*game.world.weather.visibility_multiplier() and visible_to(candidate.position)):
			nearest=candidate; distance=d
	return nearest
func _physics_process(delta: float) -> void:
	if game.coop.client() or not game.is_playing(): return
	if dead or reaction.hold_incapacitated():
		if species=="santa": descend(delta)
		return
	if species!="santa":
		var recovered: Vector3=game.world.wolf_nav.recover_position(position)
		if not recovered.is_equal_approx(position): position=recovered; route.clear(); search=null; think=0
	cooldown=maxf(0,cooldown-delta); warning=maxf(0,warning-delta); phase+=delta
	if bleeding_rate>0: damage(bleeding_rate*delta,paid)
	if dead: return
	if reaction.down>0:
		if species=="santa": descend(delta)
		return
	if game.get("guardians") and game.guardians.defend_against(self,delta): return
	target=choose_target()
	if not is_instance_valid(target):
		route.clear(); search=null; attack_windup=0
		model.get_child(0).set_motion(0,false,false,false); return
	alerted=true
	if species=="santa": fly(delta); return
	walk(delta)
func walk(delta: float) -> void:
	if search:
		search.advance()
		if search.finished: route=search.result; search=null
	think-=delta
	if think<=0:
		think=.65
		goal=target.position
		if not search:
			var cell: int=game.world.wolf_nav.nearest_reachable(goal.x,goal.z,8)
			if cell>=0:
				search=preload("res://scripts/route_search.gd").new(); search.start(game.world.wolf_nav,position,game.world.wolf_nav.point(cell))
	var distance:=position.distance_to(target.position)
	var reach:=2.7 if species=="troll" else 1.8
	if attack_windup>0:
		attack_windup=maxf(0,attack_windup-delta)
		if attack_windup<=0:
			if distance<reach and visible_to(target.position): strike(target,28 if species=="troll" else 15 if species=="sinterklaas" else 10 if species=="zombie" else 8)
			cooldown=2.8 if species=="troll" else 1.8
	elif cooldown<=0 and warning<=0 and distance<reach and visible_to(target.position):
		attack_windup=.85 if species=="troll" else .50
		cooldown=attack_windup
	var moved:=false
	while not route.is_empty() and Vector2(position.x-route[0].x,position.z-route[0].z).length()<.15: route.remove_at(0)
	if not route.is_empty() and warning<=0 and attack_windup<=0 and distance>reach*.70:
		var direction:=route[0]-position; direction.y=0
		var speed: float=SPEEDS[species]*game.world.wolf_nav.vegetation_factor(position)
		var step:=direction.normalized()*minf(direction.length(),delta*speed)
		var previous:=position
		position=game.world.wolf_nav.move_position(position,step.x,step.z)
		moved=position.distance_to(previous)>.002
	var offset: Vector3=target.position-position
	rotation.y=lerp_angle(rotation.y,atan2(offset.x,offset.z),delta*4)
	model.get_child(0).set_motion(SPEEDS[species] if moved else 0,false,true,attack_windup>0)
func fly(delta: float) -> void:
	fly_phase+=delta*.25
	var horizontal:=Vector3(sin(fly_phase)*15,0,cos(fly_phase)*15)
	var center: Vector3=target.position
	var desired: Vector3=center+horizontal+Vector3.UP*flight_height
	var offset:=desired-position
	var step:=offset.normalized()*minf(offset.length(),delta*5.0)
	var wall:=PhysicsRayQueryParameters3D.create(position+Vector3.UP*.7,position+Vector3.UP*.7+step*2,1)
	if get_world_3d().direct_space_state.intersect_ray(wall).is_empty(): position+=step
	else: position.y+=delta*3
	var aim: Vector3=target.position-position
	rotation.y=lerp_angle(rotation.y,atan2(aim.x,aim.z),delta*2)
	model.get_child(0).set_motion(2.0,false,true,false)
	hoho_left-=delta
	if hoho_left<=0:
		hoho_left=7.0
		game.sounds.play_at("santa_hoho",position,0,1)
		if game.coop.active: game.coop.broadcast_voice("santa_hoho",position,0,1)
	if cooldown<=0 and warning<=0 and position.distance_to(target.position)<42 and visible_to(target.position):
		throw_present(); cooldown=3.6
func throw_present() -> void:
	if not is_instance_valid(target) or game.coop.client(): return
	var bolt=preload("res://scripts/present_projectile.gd").new()
	bolt.attacker=self; bolt.game=game; bolt.power=16.0
	var origin:=position+Vector3.UP*.5+global_basis.z*.9
	var aim: Vector3=target.position+Vector3.UP
	game.add_child(bolt); bolt.position=origin
	bolt.velocity=(aim-origin).normalized()*bolt.SPEED
func descend(delta: float) -> void:
	var nav=game.world.wolf_nav
	var cell: int=nav.nearest(position.x,position.z,20)
	if cell<0: return
	var ground: Vector3=nav.point(cell)
	position=position.move_toward(ground,delta*6.0)
func get_identification() -> String:
	return {"sinterklaas":"SINTERKLAAS","piet":"PIET HELPER","santa":"SANTA'S SLEIGH","zombie":"ZOMBIE","troll":"ISLAND TROLL"}.get(species,species.to_upper())+" / "+("ALERTED" if alerted else "UNAWARE")
