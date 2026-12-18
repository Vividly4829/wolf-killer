extends Node3D
## Host-authoritative bear / human opponent. Cover and LOS are world collisions.
const BEARS := ["bear","armoured_polar_bear"]
const HUMANOIDS := ["raider","legionary","musketeer","confederate","nazi","angel","devil","sinterklaas","piet","santa","zombie","troll","pumpkin_man","gringe","headless_horseman"]
const Route = preload("res://scripts/animal_route.gd")
var appearance_seed: int = 0
var game: Node
var species := "bear"
var health := 260.0
var max_health := 260.0
var dead := false
var model: Node3D
var animation: AnimationPlayer
var reaction: Node
var home := Vector3.ZERO
var goal := Vector3.ZERO
var memory := Vector3.INF
var alerted := false
var wounded := false
var bleeding_rate := 0.0
var paid := false
var route := PackedVector3Array()
var search: RefCounted
var think := 0.0
var cooldown := 0.0
var warning := 0.0
var memory_left := 0.0
var phase := 0.0
var legs: Array[Node3D]=[]
var limbs: Node
var target: Node3D
var cover_side := 1.0
var flank_rank:=0
var committed_swing:=0.0
var swing_target: Node3D
var swing_number:=0

# Keep slow enemies distinct. Fast predators can overtake a sprint in the
# open, but terrain, leg wounds and attack recovery still slow them down.
func pursuit_speed(base: float) -> float:
	if not alerted: return base
	var late:=clampf((float(game.level)-4.0)/26.0,0.0,1.0)
	match species:
		"bear","armoured_polar_bear": return base*lerpf(1.13,1.46,late)
		"headless_horseman": return base*2.55
		"gringe","piet","creeper","legionary": return base*lerpf(1.38,2.40,late)
		"zombie","troll","pumpkin_man","sinterklaas": return base*lerpf(1.40,2.05,late)
		"raider","snowman","musketeer","confederate","nazi": return base*lerpf(1.20,1.64,late)
	return base

# Lock direction at the tell. A hunter moving across the attack can dodge
# it, while straight retreat no longer automatically voids a close swing.
var strike_axis:=Vector3.ZERO
var strike_origin:=Vector3.ZERO
var strike_gap:=0.0
func commit_step(victim: Node3D) -> void:
	strike_origin=position
	strike_axis=victim.position-position
	strike_axis.y=0
	strike_gap=strike_axis.length()
	strike_axis=strike_axis.normalized()

func follow_through(victim: Node3D,delta: float) -> void:
	if not combat_target_valid(victim) or strike_axis.is_zero_approx(): return
	var offset:=victim.position-position
	var ahead:=offset.dot(strike_axis)
	if ahead<=strike_gap or absf(offset.cross(strike_axis).y)>1.1: return
	var travel:=minf(ahead-strike_gap,4.5-(position-strike_origin).dot(strike_axis))
	if travel<=0 or not visible_to(victim.position): return
	var step:=strike_axis*minf(travel,delta*7.2)
	var next: Vector3=game.world.wolf_nav.move_position(position,step.x,step.z)
	if not game.world.is_mob_excluded(next): position=next

func intercept_goal(point: Vector3) -> Vector3:
	var approach:=position-point
	approach.y=0
	if flank_rank==0 or approach.length_squared()<13 or approach.length_squared()>225:return point
	var flank:=Vector3(-approach.z,0,approach.x).normalized()
	return point+flank*flank_rank*minf(3.5,approach.length()*.38)

func begin_swing() -> void:
	swing_target=target
	commit_step(target)
	committed_swing=.31 if species=="legionary" else (.59 if species=="armoured_polar_bear" else .43)
	clear_ground_path()

func finish_swing(delta: float) -> void:
	follow_through(swing_target,minf(delta,committed_swing))
	committed_swing=maxf(0,committed_swing-delta)
	if species=="legionary": model.get_child(0).set_motion(0,false,true,true)
	elif model.has_meta("detailed_rig"): model.get_meta("detailed_rig").update_motion(0,phase,false,true)
	if committed_swing>0:return
	var shield:=species=="legionary"
	var heavy:=species=="armoured_polar_bear"
	var reach:=2.12 if shield else (2.75 if heavy else 2.45)
	if combat_target_valid(swing_target) and position.distance_to(swing_target.position)<reach:
		var direction: Vector3=swing_target.position-position
		if direction.normalized().dot(strike_axis)>(.72 if shield else .18):
			strike(swing_target,26 if shield else (43 if heavy else 36))
	swing_target=null
	swing_number+=1
	cooldown=(.47 if swing_number%2 else 1.65) if shield else (1.7 if heavy else (.53 if swing_number%2 else 1.9))

var trail := 0.0
var voice_left:=0.0
var raider_weapon:=-1
var ground_motion_speed:=0.0
var _path_goal:=Vector3.INF
var _path_recheck:=0.0
var _ground_stuck:=0.0
func _ready() -> void:
	add_to_group("campaign_threats")
	if appearance_seed==0: appearance_seed=randi_range(1,2147483646)
	if species in ["bear","armoured_polar_bear","moose"]:
		var visual_rng:=RandomNumberGenerator.new(); visual_rng.seed=appearance_seed
		scale=Vector3.ONE*visual_rng.randf_range(.85,1.23)
	max_health=110 if species in HUMANOIDS else 260
	health=max_health; cover_side=-1 if randf()<.5 else 1
	model=Node3D.new(); add_child(model)
	if species in BEARS: build_bear()
	else: build_raider()
	reaction=preload("res://scripts/animal_reaction.gd").new(); reaction.animal=self; add_child(reaction)
	build_hit_areas()

func build_hit_areas() -> void:
	var hit:=Area3D.new(); hit.collision_layer=2; hit.collision_mask=0
	hit.set_meta("wolf",self); hit.set_meta("hit_zone","body"); add_child(hit)
	var shape:=CollisionShape3D.new(); var body:=CapsuleShape3D.new()
	body.radius=.30 if species in HUMANOIDS else .52; body.height=1.8 if species in HUMANOIDS else 2.0
	shape.shape=body; shape.position.y=.90
	if species in BEARS: shape.rotation.x=PI/2
	hit.add_child(shape)
	var organs: Array=preload("res://scripts/human_xray.gd").ORGANS if species in HUMANOIDS else preload("res://scripts/wildlife_anatomy.gd").organs("bear")
	for organ in organs:
		var extra:=CollisionShape3D.new(); var volume:=SphereShape3D.new(); volume.radius=1
		extra.shape=volume; extra.position=organ.center; extra.scale=organ.radii*1.1; hit.add_child(extra)
	if species in BEARS:
		limbs=preload("res://scripts/animal_limbs.gd").new(); limbs.animal=self; add_child(limbs)
func ellipsoid(p: Vector3,r: Vector3,color: Color) -> MeshInstance3D:
	var node:=MeshInstance3D.new(); var sphere:=SphereMesh.new(); sphere.radius=1; sphere.height=2
	sphere.radial_segments=18; sphere.rings=10; node.mesh=sphere; node.position=p; node.scale=r
	var mat:=StandardMaterial3D.new(); mat.albedo_color=color; mat.roughness=.95
	node.material_override=mat; model.add_child(node); return node
func build_bear() -> void:
	var rig=preload("res://scripts/animal_visual.gd").new()
	model.add_child(rig); rig.build(self,"bear")

func build_raider() -> void:
	var hunter=preload("res://scripts/field_character.gd").new()
	hunter.coat_color=Color("665043"); hunter.rotation.y=PI
	model.add_child(hunter)
	if raider_weapon<0: raider_weapon=[18,19,20,21,22,23][randi()%6]
	var gun=preload("res://scripts/weapon_model_builder.gd").new().build(raider_weapon).root
	gun.position=Vector3(.17,1.22,.30); gun.rotation.y=PI; model.add_child(gun)

func visible_to(p: Vector3) -> bool:
	var ray=PhysicsRayQueryParameters3D.create(position+Vector3.UP*(1.5 if species in HUMANOIDS else .9),p+Vector3.UP,1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func hear(origin: Vector3) -> void:
	if dead: return
	memory=origin; memory_left=24
	if not alerted:
		alerted=true; warning=2.5 if species in BEARS else 1.7
		if species in BEARS: bear_voice()
		if position.distance_to(game.player.position)<45: game.show_notice("A bear huffs and stamps." if species in BEARS else "Shields raised! Legionaries advance." if species=="legionary" else "Muskets raised! Take cover." if species=="musketeer" else "A raider shouts: Who's there?",3)
func bear_voice() -> void:
	voice_left=randf_range(2.5,4.5)
	game.sounds.play_at("bear_growl",position,-3,.98)
	if game.coop.active: game.coop.broadcast_voice("bear_growl",position,-3,.98)

func choose_target() -> Node3D:
	var result: Node3D
	var best:=INF
	for candidate in [game.player]+game.coop.avatars.values():
		var hp: float=game.health if candidate==game.player else candidate.health
		if hp<=0 or game.world.is_mob_excluded(candidate.position): continue
		var d:=position.distance_to(candidate.position)
		var noise: float=candidate.get_noise_level()
		var sight: float=(23.0 if candidate.is_crouching else 40.0)*game.world.weather.visibility_multiplier()
		if d<5 or d<noise*42 or (d<sight and visible_to(candidate.position)):
			if d<best: result=candidate; best=d
	# Predators and raiders can fight; loud combat creates real opportunities.
	if species in HUMANOIDS:
		for enemy in game.wolves+game.nodes_in_group("campaign_threats"):
			if enemy==self or not combat_target_valid(enemy) or enemy.get("species") in HUMANOIDS or game.world.is_mob_excluded(enemy.position): continue
			var d:=position.distance_to(enemy.position)
			if d<minf(best,25) and visible_to(enemy.position): result=enemy; best=d
	else:
		for enemy in game.nodes_in_group("campaign_threats"):
			if enemy.species in HUMANOIDS and combat_target_valid(enemy) and position.distance_to(enemy.position)<minf(best,18) and visible_to(enemy.position): result=enemy; best=position.distance_to(enemy.position)
	return result
func combat_target_valid(candidate: Node3D) -> bool:
	if not is_instance_valid(candidate) or candidate.is_queued_for_deletion() or game.world.is_mob_excluded(candidate.position): return false
	return game.health>0 if candidate==game.player else (candidate.get("health")!=null and float(candidate.health)>0 and candidate.get("dead")!=true)

var _shortcut_delay:=0.0

func clear_ground_path() -> void:
	route.clear(); search=null; _path_goal=Vector3.INF; _path_recheck=0; _ground_stuck=0; ground_motion_speed=0

func _trim_ground_route(rebase: bool=false) -> void:
	while not route.is_empty() and Vector2(position.x-route[0].x,position.z-route[0].z).length()<.15: route.remove_at(0)
	if route.size()<2 or (not rebase and _shortcut_delay>0): return
	# A completed search may have started several ticks ago. Probe far to
	# near, stopping at the first visible waypoint instead of testing every
	# prefix of the same corridor. Never jump a corner or move off the grid.
	_shortcut_delay=.14
	var index:=mini(route.size()-1,32 if rebase else 4)
	while index>0:
		if position.distance_squared_to(route[index])<=36 and Route.corridor_clear(game.world.wolf_nav,position,route[index]):
			route=route.slice(index)
			return
		index=index>>1

func update_ground_path(destination: Vector3,delta: float) -> void:
	goal=destination; _path_recheck-=delta; _shortcut_delay-=delta
	if not destination.is_finite() or game.world.is_mob_excluded(destination): clear_ground_path(); return
	var nav=game.world.wolf_nav
	var cell: int=-2 # Project once when completing a search or replanning.
	if search:
		search.advance()
		if search.finished:
			# Compare walkable endpoints: the requested point may legitimately be
			# up to five metres off-grid, farther than the stale-goal tolerance.
			cell=nav.nearest_reachable(destination.x,destination.z,5)
			var projected: Vector3=nav.point(cell) if cell>=0 else Vector3.INF
			if cell>=0 and Vector2(search.end.x-projected.x,search.end.z-projected.z).length()<4.0 and not search.result.is_empty():
				route=search.result; _trim_ground_route(true)
			else: _path_goal=Vector3.INF
			search=null
	if _path_recheck>0: return
	_path_recheck=.20 if alerted and position.distance_squared_to(destination)<144 else .65
	if cell==-2: cell=nav.nearest_reachable(destination.x,destination.z,5)
	if cell<0: clear_ground_path(); _path_recheck=1.2; return
	var endpoint: Vector3=nav.point(cell)
	if not search and not route.is_empty() and _path_goal.is_equal_approx(endpoint): return
	var distance:=Vector2(endpoint.x-position.x,endpoint.z-position.z).length()
	if distance<.15:
		route.clear(); search=null; _path_goal=endpoint; _ground_stuck=0; return
	if distance<=12 and Route.corridor_clear(nav,position,endpoint):
		route=PackedVector3Array([endpoint]); search=null; _path_goal=endpoint; return
	if search: return # Keep a budget-limited search alive until it can finish.
	if not route.is_empty() and _path_goal.is_finite() and endpoint.distance_to(_path_goal)<1.5: return
	_path_goal=endpoint
	search=preload("res://scripts/route_search.gd").new()
	search.start(nav,position,endpoint)

func move_ground_path(speed: float,delta: float) -> bool:
	ground_motion_speed=0
	_trim_ground_route()
	if route.is_empty() or speed<=0 or delta<=0:
		_ground_stuck=0; return false
	var direction:=route[0]-position; direction.y=0
	var step:=direction.normalized()*minf(direction.length(),pursuit_speed(speed)*game.world.wolf_nav.vegetation_factor(position)*delta)
	var prior:=position
	var proposed: Vector3=game.world.wolf_nav.move_position(position,step.x,step.z)
	if not game.world.is_mob_excluded(proposed): position=proposed
	var displacement:=position-prior; displacement.y=0
	ground_motion_speed=displacement.length()/delta
	var moving:=displacement.length()>.002
	if moving and displacement.dot(direction.normalized())>step.length()*.08: _ground_stuck=0
	else: _ground_stuck+=delta
	if _ground_stuck>=.75:
		_ground_stuck=0; route.clear(); _path_goal=Vector3.INF; _path_recheck=0
		# A short valid side step frees a corner without teleporting or crossing a wall.
		for side in [1.0,-1.0]:
			var offset: Vector3=Vector3(-direction.z,0,direction.x).normalized()*.4*side
			var escape: Vector3=game.world.wolf_nav.move_position(position,offset.x,offset.z)
			if escape.distance_to(position)>.18 and not game.world.is_mob_excluded(escape):
				route=PackedVector3Array([escape]); _path_recheck=.4; break
	if moving: rotation.y=lerp_angle(rotation.y,atan2(direction.x,direction.z),delta*6)
	return moving

func _physics_process(delta: float) -> void:
	if game.coop.client() or not game.is_playing(): return
	ground_motion_speed=0
	if species in HUMANOIDS: model.get_child(0).set_motion(0,false,alerted,false)
	if not dead:
		delta=preload("res://scripts/animal_simulation.gd").step(self,delta)
		if delta<=0: return
	if reaction and reaction.hold_incapacitated(): return
	if dead or is_queued_for_deletion() or game.coop.client() or not game.is_playing(): return
	var recovered: Vector3=game.world.wolf_nav.recover_position(position)
	if not recovered.is_equal_approx(position): position=recovered; clear_ground_path(); think=0
	voice_left=maxf(0,voice_left-delta)
	if species in BEARS and alerted and voice_left<=0: bear_voice()
	phase+=delta; cooldown=maxf(0,cooldown-delta); warning=maxf(0,warning-delta); memory_left-=delta
	if wounded or bleeding_rate>0:
		trail-=delta
		if trail<=0: game.gore.blood_pool(position,.15); trail=.65
		if bleeding_rate>0: damage(bleeding_rate*delta,paid)
	if dead or reaction.down>0:
		committed_swing=0; swing_target=null
		return
	if committed_swing>0:
		finish_swing(delta)
		return
	if game.get("guardians") and game.guardians.defend_against(self,delta): return
	if is_instance_valid(target) and not combat_target_valid(target):
		target=null; memory_left=0; alerted=false; clear_ground_path(); think=0
	think-=delta
	if think<=0:
		target=choose_target()
		think=.20 if is_instance_valid(target) and position.distance_squared_to(target.position)<144 else .65
		# Refresh a nearby moving goal on the same tick as perception.
		# Two unsynchronized timers used to strand predators at old positions.
		if think<.65: _path_recheck=0
		if is_instance_valid(target): hear(target.position)
		elif memory_left<=0: alerted=false
		if memory.is_finite() and game.world.is_mob_excluded(memory): memory_left=0; alerted=false
		goal=memory if alerted and memory.is_finite() else home+Vector3(sin(phase*.08)*8,0,cos(phase*.08)*8)
		if species in BEARS and is_instance_valid(target): goal=intercept_goal(goal)
		if species=="raider" and is_instance_valid(target):
			var away: Vector3=(position-target.position).normalized()
			if raider_weapon in [18,19,20]: goal=target.position
			elif position.distance_to(target.position)<6: goal=position+away*3
			elif position.distance_to(target.position)<28 and cooldown>1.0:
				goal=position+Vector3(-away.z,0,away.x)*cover_side*5
				# Prefer a reachable point hidden behind geometry while reloading.
				for i in 8:
					var p:=position+away.rotated(Vector3.UP,i*TAU/8)*5
					var ray=PhysicsRayQueryParameters3D.create(target.position+Vector3.UP,p+Vector3.UP,1)
					if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): goal=p; break
		if species in ["legionary","musketeer","confederate","nazi"]: goal=formation_goal(goal)
	update_ground_path(goal,delta)
	if combat_target_valid(target) and warning<=0 and cooldown<=0 and visible_to(target.position):
		var range_to:=position.distance_to(target.position)
		if species in ["raider","musketeer","confederate","nazi"] and range_to<(65 if species=="musketeer" else 42): shoot()
		elif species=="legionary" and range_to<1.9: begin_swing(); return
		elif species in BEARS and range_to<2.25: begin_swing(); return
	var moving:=false
	var holding_melee:=combat_target_valid(target) and species in ["bear","armoured_polar_bear","legionary"] and position.distance_to(target.position)<(1.55 if species in BEARS else 1.3) and visible_to(target.position)
	if warning<=0 and not holding_melee:
		var speed: float=(6.1 if species in BEARS else 2.6) if alerted else .85
		if limbs: speed*=limbs.speed_factor()
		moving=move_ground_path(speed,delta)
	if species in HUMANOIDS: model.get_child(0).set_motion(ground_motion_speed,false,alerted,species=="legionary" and cooldown>.85)
	if is_instance_valid(target) and species in HUMANOIDS:
		var direction:=target.position-position; rotation.y=lerp_angle(rotation.y,atan2(direction.x,direction.z),delta*8)
	if model.has_meta("detailed_rig"): model.get_meta("detailed_rig").update_motion(ground_motion_speed,phase,false,false)
	else:
		for i in legs.size(): legs[i].rotation.x=sin(phase*(10 if alerted else 4)+i*PI)*(.24 if moving else 0)
func shoot() -> void:
	if game.coop.client() or dead or not combat_target_valid(target) or not visible_to(target.position): return
	var distance: float=position.distance_to(target.position)
	if distance<1.9:
		strike(target,18); cooldown=1.1; return
	var throwing: bool=raider_weapon in [18,19,20]
	if distance>(18 if throwing else 35): return
	cooldown=3.0 if throwing else 3.8
	var origin:=position+Vector3.UP*1.4
	var aim: Vector3=target.position+Vector3.UP
	var speed:=18.0 if throwing else 32.0
	var direction: Vector3=(aim-origin).normalized()
	var flight_time:=origin.distance_to(aim)/speed
	direction=(aim+Vector3.UP*4.9*flight_time*flight_time-origin+Vector3(randf_range(-1.0,1.0),randf_range(-.7,.7),randf_range(-.6,.6))*maxf(.35,distance*.055)).normalized()
	var bolt=preload("res://scripts/raider_projectile.gd").new()
	bolt.attacker=self; bolt.game=game; bolt.power=22 if throwing else 25
	bolt.spec=preload("res://scripts/weapon_catalog.gd").weapon(raider_weapon)
	game.add_child(bolt); bolt.position=origin; bolt.velocity=direction*speed
	game.sounds.play_at("crossbow",origin,-10)
	if game.coop.active: game.coop.broadcast_voice("crossbow",origin,-10,1)
func strike(victim: Node3D,amount: float) -> void:
	if game.coop.client() or dead or not combat_target_valid(victim) or not visible_to(victim.position): return
	apply_projectile_hit(victim,amount)
func apply_projectile_hit(victim: Node3D,amount: float) -> void:
	# A released projectile owns its swept LOS; the shooter can move or die later.
	if game.coop.client() or not combat_target_valid(victim): return
	amount*=preload("res://scripts/mob_damage.gd").SCALE
	if victim==game.player:
		if species in BEARS: game.receive_wolf_bite(amount,position)
		else: game.receive_gunshot(amount)
	elif victim.get("peer_id")!=null:
		var shooter: int=game.coop.shooter; game.coop.shooter=0; game.coop.friendly_hit(victim.peer_id,amount); game.coop.shooter=shooter
	else: preload("res://scripts/mob_damage.gd").uncredited_hit(game,victim,amount)
func receive_ballistic_hit(amount: float,point: Vector3,direction: Vector3,_zone: String,_force: float,vital_bonus: float=1,penetration: float=.65) -> Dictionary:
	if limbs and limbs.parts.has(_zone):
		paid=true; hear(point-direction*4)
		return limbs.hit(_zone,amount,_force,point,direction)
	var entry: Vector3 = reaction.anatomy_transform().affine_inverse()*point; var ray: Vector3=(reaction.anatomy_transform().basis.inverse()*direction).normalized()
	var report: Dictionary=preload("res://scripts/human_xray.gd").trace(entry,ray,amount,penetration) if species in HUMANOIDS else preload("res://scripts/wildlife_anatomy.gd").trace("bear",entry,ray,penetration*.75)
	report.species=species if species in ["sinterklaas","piet","santa","zombie","troll","pumpkin_man","gringe","headless_horseman"] else "raider" if species in HUMANOIDS else species if species in BEARS else "bear"; report.zone="BODY"
	report.instant_fatal=report.organs.has("brain") or report.organs.has("heart")
	var before:=health; var mult: float=report.multiplier*vital_bonus
	paid=true; bleeding_rate=maxf(bleeding_rate,.8 if report.organs.is_empty() else 2.2)
	damage(preload("res://scripts/vital_damage.gd").resolve(report.organs,amount*mult),true)
	hear(point-direction*4); game.gore.blood_burst(point,direction,1.0)
	report.merge({"damage":before-health,"calculated_damage":preload("res://scripts/vital_damage.gd").resolve(report.organs,amount*mult),"multiplier":mult,"fatal":dead,"bleed":bleeding_rate},true)
	report.instant_fatal=dead and (report.organs.has("brain") or report.organs.has("heart"))
	if report.organs.has("brain") or report.organs.has("heart"):
		report.vital_cap=900 if report.organs.has("heart") else 450
		report.multiplier=float(report.calculated_damage)/maxf(amount,.001)
	return report
func damage(amount: float,reward_hunter: bool=false) -> void:
	if dead or game.coop.client(): return
	if amount>2: reaction.hit(amount/max_health)
	health=maxf(0,health-amount)
	if reaction: reaction.hold_incapacitated()
	paid=paid or reward_hunter
	if health<=0:
		dead=true; reaction.die()
		if species in HUMANOIDS: model.get_child(0).set_process(false)
		for area in find_children("*","Area3D",true,false): area.set_deferred("collision_layer",0)
		if paid: game.kill_board.killed(self,535 if species=="devil" else 60 if species in BEARS else 35)
		# Required threats count even when the player engineers an animal fight.
		game.campaign.animal_killed(self,true)
		death_effect()
func death_effect() -> void:
	game.gore.blood_pool(position,.4)
func get_identification() -> String: return species.to_upper()+" / "+("ALERTED" if alerted else "UNAWARE")

func formation_goal(destination: Vector3) -> Vector3: return destination
