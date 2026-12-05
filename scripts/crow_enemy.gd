extends "res://scripts/campaign_threat.gd"
## Crows reserve attack slots, announce dives, then commit to a fixed aim point.
## Flight and damage run on the host. A sphere sweep keeps bodies out of geometry.
const BODY_CENTER := Vector3(0,.30,0)
const BODY_RADIUS := .23
const DIVE_SPEED := 7.2
const DIVE_DAMAGE := 8.0
const WINDUP_TIME := 1.1
const MAX_DIVERS := 2
var flight_state := "orbit"
var flight_phase := 0.0
var state_left := 0.0
var flock_id := 0
var flock_slot := 0
var dive_aim := Vector3.ZERO
var dive_direction := Vector3.FORWARD
var dive_hit := false
var landing_point := Vector3.INF
var caw_left := 4.0
var flight_nav:=preload("res://scripts/flight_navigation.gd").new()
var retreat_goal:=Vector3.ZERO
func _ready() -> void:
	var flight_volume:=SphereShape3D.new(); flight_volume.radius=BODY_RADIUS
	flight_nav.configure(self,flight_volume,BODY_CENTER)
	species="crow"; add_to_group("campaign_threats"); add_to_group("hostile_crows")
	if appearance_seed==0: appearance_seed=randi_range(1,2147483646)
	max_health=45; health=max_health
	flight_phase=float(flock_slot)*1.15
	cooldown=3.0+flock_slot*.65
	model=Node3D.new(); add_child(model)
	model.add_child(preload("res://scripts/crow_model.gd").new())
	for i in 2:
		var wing: Node3D=model.get_child(0).wings[i]
		var wing_hit:=Area3D.new(); wing_hit.collision_layer=2; wing_hit.collision_mask=0
		wing_hit.set_meta("wolf",self); wing_hit.set_meta("hit_zone","wing"); wing.add_child(wing_hit)
		var wing_shape:=CollisionShape3D.new(); var wing_box:=BoxShape3D.new(); wing_box.size=Vector3(.72,.10,.42)
		wing_shape.shape=wing_box; wing_shape.position=Vector3((-.38 if i==0 else .38),0,-.10); wing_hit.add_child(wing_shape)
	reaction=preload("res://scripts/animal_reaction.gd").new(); reaction.animal=self; add_child(reaction)
	var hit:=Area3D.new(); hit.collision_layer=2; hit.collision_mask=0; hit.set_meta("wolf",self); hit.set_meta("hit_zone","body"); add_child(hit)
	var shape:=CollisionShape3D.new(); var capsule:=CapsuleShape3D.new(); capsule.radius=.22; capsule.height=.65
	shape.shape=capsule; shape.position=BODY_CENTER; shape.rotation.x=PI/2; hit.add_child(shape)
	var head:=CollisionShape3D.new(); var sphere:=SphereShape3D.new(); sphere.radius=.14; head.shape=sphere; head.position=Vector3(0,.46,.29); hit.add_child(head)
	game.sounds.samples["crow_caw"]=preload("res://assets/audio/crow_caw.wav")
	game.sounds.samples["crow_hurt"]=game.sounds.samples.crow_caw
	game.sounds.samples["crow_wings"]=preload("res://assets/audio/crow_wings.wav")
func place_in_clear_air(ground: Vector3) -> bool:
	# Campaign host spawning only. Replica construction must not change received poses.
	if game.coop.client(): return false
	var shape:=SphereShape3D.new(); shape.radius=.9
	var query:=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=1; query.collide_with_areas=false
	for height in [6.0,9.0,13.0,18.0,26.0]:
		for offset in [Vector3.ZERO,Vector3(3,0,0),Vector3(-3,0,0),Vector3(0,0,3),Vector3(0,0,-3)]:
			var candidate: Vector3=ground+offset+Vector3.UP*height
			if game.world.has_method("is_mob_excluded") and game.world.is_mob_excluded(candidate): continue
			query.transform=Transform3D(Basis.IDENTITY,candidate+BODY_CENTER)
			if get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
				position=candidate; return true
	return false
func hear(origin: Vector3) -> void:
	if dead: return
	alerted=true; memory=origin; memory_left=30
func visible_to(p: Vector3) -> bool:
	var query:=PhysicsRayQueryParameters3D.create(position+BODY_CENTER,p+Vector3.UP,1)
	query.hit_from_inside=true
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
## House, tower and terrace exclusion applies to targets and ritual landing.
## Birds may fly above the footprint; swept geometry still blocks roofs/walls.
func has_open_sky(p: Vector3) -> bool:
	if game.world.is_safe_position(p) or (game.world.has_method("is_mob_excluded") and game.world.is_mob_excluded(p)): return false
	var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.15,p+Vector3.UP*12,1)
	query.hit_from_inside=true
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()
func choose_target() -> Node3D:
	var chosen: Node3D
	var best:=INF
	for hunter in [game.player]+game.coop.avatars.values():
		var hp: float=game.health if hunter==game.player else hunter.health
		if hp<=0 or not has_open_sky(hunter.position): continue
		var distance:=position.distance_to(hunter.position)
		if distance<best and (alerted or distance<42*game.world.weather.visibility_multiplier()) and visible_to(hunter.position):
			best=distance; chosen=hunter
	return chosen
func available_attack_slot(hunter: Node3D) -> bool:
	var attackers:=0
	for bird in game.nodes_in_group("hostile_crows"):
		if bird==self or bird.dead or bird.reaction.incapacitated(): continue
		if bird.flight_state not in ["windup","dive"]: continue
		attackers+=1
		if bird.target==hunter: return false
	return attackers<MAX_DIVERS
func begin_dive_warning(hunter: Node3D) -> bool:
	if game.coop.client() or dead or reaction.incapacitated() or reaction.down>0 or not is_instance_valid(hunter) or not has_open_sky(hunter.position) or not available_attack_slot(hunter): return false
	var aim: Vector3=hunter.position+Vector3.UP*1.1
	if safe_fraction(position,aim-BODY_CENTER)<.999: return false
	target=hunter; dive_aim=aim; dive_direction=(aim-(position+BODY_CENTER)).normalized()
	flight_state="windup"; state_left=WINDUP_TIME; dive_hit=false
	caw()
	return true
func caw() -> void:
	game.sounds.play_at("crow_caw",position,-4,1.0+flock_slot*.025)
	if game.coop.active: game.coop.broadcast_voice("crow_caw",position,-4,1.0+flock_slot*.025)
func _physics_process(delta: float) -> void:
	if game.coop.client() or not game.is_playing(): return
	flight_phase+=delta; cooldown=maxf(0,cooldown-delta)
	if dead or reaction.hold_incapacitated():
		flight_state="grounded"; descend(delta); update_visual(); return
	if bleeding_rate>0: damage(bleeding_rate*delta,paid)
	if dead: flight_state="grounded"; descend(delta); update_visual(); return
	if reaction.down>0:
		if flight_state!="recover": start_recovery()
		flight_nav.steer(retreat_goal,2.0,delta,retreat_goal.y+3); update_visual(); return
	if flight_state in ["windup","dive"] and (not is_instance_valid(target) or not has_open_sky(target.position) or (game.health if target==game.player else target.health)<=0): start_recovery()
	match flight_state:
		"windup":
			state_left-=delta
			face(dive_direction,delta)
			if state_left<=0:
				flight_state="dive"; state_left=minf(3.5,(position+BODY_CENTER).distance_to(dive_aim)/DIVE_SPEED+.55)
				game.sounds.play_at("crow_wings",position,-7)
				if game.coop.active: game.coop.broadcast_voice("crow_wings",position,-7,1)
		"dive":
			var before:=position
			var endpoint:=position+dive_direction*DIVE_SPEED*delta
			var fraction:=move_safely(endpoint)
			try_swept_hit(before+BODY_CENTER,position+BODY_CENTER)
			state_left-=delta
			face(dive_direction,delta)
			if dive_hit or fraction<.999 or state_left<=0 or (position+BODY_CENTER-dive_aim).dot(dive_direction)>.9: start_recovery()
		"recover":
			state_left-=delta
			var rise:=retreat_goal-position
			flight_nav.steer(retreat_goal,4.0,delta,retreat_goal.y+3)
			face(rise,delta)
			if state_left<=0: flight_state="orbit"
		_:
			target=choose_target()
			var center: Vector3=target.position if is_instance_valid(target) else home
			var angle:=flight_phase*.6+float(flock_slot)*TAU/6
			var destination:=center+Vector3(cos(angle)*(7+flock_slot%3),5.5+flock_slot%3*.8,sin(angle)*(7+flock_slot%3))
			var direction:=destination-position
			flight_nav.steer(destination,4.4,delta,center.y+15)
			face(direction,delta)
			if is_instance_valid(target) and cooldown<=0 and position.distance_to(target.position)<16:
				begin_dive_warning(target)
	update_visual()
func face(direction: Vector3,delta: float) -> void:
	if Vector2(direction.x,direction.z).length()>.001: rotation.y=lerp_angle(rotation.y,atan2(direction.x,direction.z),minf(1,delta*8))
func safe_fraction(start: Vector3,finish: Vector3) -> float:
	var sphere:=SphereShape3D.new(); sphere.radius=BODY_RADIUS
	var query:=PhysicsShapeQueryParameters3D.new(); query.shape=sphere; query.collision_mask=1; query.collide_with_areas=false
	query.transform=Transform3D(Basis.IDENTITY,start+BODY_CENTER); query.motion=finish-start; query.margin=.015
	var space:=get_world_3d().direct_space_state
	if not space.intersect_shape(query,1).is_empty(): return 0.0
	var fractions:=space.cast_motion(query)
	var fraction:=clampf(fractions[0],0,1) if fractions.size()==2 else 0.0
	# The ray also catches concave surfaces when a physics backend misses a sweep.
	var ray:=PhysicsRayQueryParameters3D.create(start+BODY_CENTER,finish+BODY_CENTER,1); ray.hit_from_inside=true
	var hit:=space.intersect_ray(ray)
	if not hit.is_empty() and start.distance_to(finish)>.001: fraction=minf(fraction,maxf(0,(start+BODY_CENTER).distance_to(hit.position)-BODY_RADIUS)/start.distance_to(finish))
	return fraction
func move_safely(destination: Vector3) -> float:
	var fraction:=safe_fraction(position,destination)
	position=position.lerp(destination,maxf(0,fraction-.001) if fraction<1 else 1.0)
	return fraction
func try_swept_hit(start: Vector3,finish: Vector3) -> void:
	if dive_hit or game.coop.client() or not is_instance_valid(target) or not has_open_sky(target.position): return
	var hp: float=game.health if target==game.player else target.health
	if hp<=0: return
	var chest: Vector3=target.position+Vector3.UP*1.1
	if Geometry3D.get_closest_point_to_segment(chest,start,finish).distance_to(chest)>.58: return
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,chest,1)).is_empty(): return
	strike(target,DIVE_DAMAGE); dive_hit=true
func start_recovery() -> void:
	flight_state="recover"; state_left=2.2; cooldown=4.0+flock_slot*.15
	var hunter: Vector3=target.position if is_instance_valid(target) else dive_aim
	var away:=position-hunter; away.y=0
	if away.length()<.1: away=Vector3(-dive_direction.x,0,-dive_direction.z)
	if away.length()<.1: away=Vector3.RIGHT
	retreat_goal=position+away.normalized()*8
	retreat_goal.y=maxf(position.y,hunter.y+6)
func descend(delta: float) -> void:
	if not landing_point.is_finite(): landing_point=find_landing_point()
	if not landing_point.is_finite(): return
	move_safely(position.move_toward(landing_point,delta*4.0))
func find_landing_point() -> Vector3:
	var nav=game.world.wolf_nav
	for radius in [0.0,2.0,4.0,8.0,12.0,18.0]:
		for step in (1 if radius==0 else 12):
			var angle:=step*TAU/12
			var sample: Vector3=position+Vector3(cos(angle),0,sin(angle))*radius
			var cell: int=nav.nearest_reachable(sample.x,sample.z,3)
			if cell<0: continue
			var ground: Vector3=nav.point(cell)
			if game.world.is_safe_position(ground) or (game.world.has_method("is_mob_excluded") and game.world.is_mob_excluded(ground)): continue
			if safe_fraction(position,ground)>.999: return ground
	return Vector3.INF
func update_visual() -> void:
	model.get_child(0).set_flight_pose(flight_state,flight_phase)
func apply_network_flight(state: String,phase_value: float,heading: Vector3) -> void:
	flight_state=state; flight_phase=phase_value; rotation=heading; update_visual()
func receive_ballistic_hit(amount: float,point: Vector3,direction: Vector3,_zone: String,_force: float,vital_bonus: float=1,penetration: float=.65) -> Dictionary:
	if _zone=="wing":
		var before:=health; paid=true; damage(amount,true); hear(point-direction*3)
		game.gore.blood_burst(point,direction,.2)
		return {"species":"crow","zone":"WING","organs":[],"entry":to_local(point),"end":to_local(point+direction*penetration),"damage":before-health,"calculated_damage":amount,"multiplier":1.0,"fatal":dead,"bleed":bleeding_rate,"instant_fatal":false}
	var transform: Transform3D=reaction.anatomy_transform()
	var entry: Vector3=transform.affine_inverse()*point
	var ray: Vector3=(transform.basis.inverse()*direction).normalized()
	var report: Dictionary=preload("res://scripts/wildlife_anatomy.gd").trace("crow",entry,ray,penetration*.75)
	var before:=health; var multiplier: float=report.multiplier*vital_bonus
	var calculated:=preload("res://scripts/vital_damage.gd").resolve(report.organs,amount*multiplier)
	paid=true; bleeding_rate=maxf(bleeding_rate,.3 if report.organs.is_empty() else .7)
	damage(calculated,true); hear(point-direction*3); game.gore.blood_burst(point,direction,.35)
	report.merge({"species":"crow","damage":before-health,"calculated_damage":calculated,"multiplier":multiplier,"fatal":dead,"bleed":bleeding_rate,"instant_fatal":dead and (report.organs.has("brain") or report.organs.has("heart"))},true)
	return report
func damage(amount: float,reward_hunter: bool=false) -> void:
	super.damage(amount,reward_hunter)
	if dead or reaction.incapacitated(): flight_state="grounded"; update_visual()
func get_identification() -> String: return "RED-EYED CROW / "+flight_state.to_upper()
