extends "res://scripts/seasonal_enemy.gd"
## A planted warning, then a short, committed charge. All combat runs on host.
const WALK_SPEED := 2.1
const RUSH_SPEED := 5.0
const RUSH_DISTANCE := 4.5
const WINDUP_TIME := 1.0
const RECOVERY_TIME := 2.8
const CONTACT_DAMAGE := 18.0
var current_motion_speed := 0.0
var rush_left := 0.0
var rush_direction := Vector3.ZERO
var rush_hit := false
var recovery_left := 0.0
var attack_victim: Node3D
var rush_shape := CapsuleShape3D.new()
func _ready() -> void:
	species="pumpkin_man"
	super._ready()
	max_health=240.0; health=max_health
	rush_shape.radius=.32; rush_shape.height=1.8
	# The oversized pumpkin is a real target, including its non-vital rind.
	var hit:=Area3D.new(); hit.collision_layer=2; hit.collision_mask=0
	hit.set_meta("wolf",self); hit.set_meta("hit_zone","head"); add_child(hit)
	var shape:=CollisionShape3D.new(); var head:=SphereShape3D.new(); head.radius=.30
	shape.shape=head; shape.position=Vector3(0,1.61,.025); hit.add_child(shape)
func build_raider() -> void:
	var character=preload("res://scripts/pumpkin_man_model.gd").new()
	character.rotation.y=PI; model.add_child(character)
func _physics_process(delta: float) -> void:
	if game.coop.client() or not game.is_playing(): return
	if dead or reaction.hold_incapacitated():
		cancel_attack(); return
	var recovered: Vector3=game.world.wolf_nav.recover_position(position)
	if not recovered.is_equal_approx(position):
		position=recovered; route.clear(); search=null; think=0; cancel_attack()
	cooldown=maxf(0,cooldown-delta); warning=maxf(0,warning-delta); phase+=delta
	if bleeding_rate>0: damage(bleeding_rate*delta,paid)
	if dead or reaction.down>0:
		cancel_attack(); return
	if game.get("guardians") and game.guardians.defend_against(self,delta):
		cancel_attack(); return
	current_motion_speed=0
	if attack_windup>0 or rush_left>0:
		# Shelter entry cancels the committed attack; it never redirects to a peer.
		if not attack_target_valid():
			finish_rush(); update_motion(); return
		if attack_windup>0:
			attack_windup=maxf(0,attack_windup-delta)
			if attack_windup<=0: rush_left=RUSH_DISTANCE
		else: advance_rush(delta)
		update_motion(); return
	if recovery_left>0:
		recovery_left=maxf(0,recovery_left-delta); update_motion(); return
	target=choose_target()
	if not is_instance_valid(target):
		route.clear(); search=null; update_motion(); return
	alerted=true
	walk(delta)
func walk(delta: float) -> void:
	var offset: Vector3=target.position-position; offset.y=0
	if cooldown<=0 and warning<=0 and offset.length()<5.3 and absf(target.position.y-position.y)<1.2 and visible_to(target.position):
		begin_rush_warning(target); update_motion(); return
	if search:
		search.advance()
		if search.finished: route=search.result; search=null
	think-=delta
	if think<=0:
		think=.65; goal=target.position
		if not search:
			var cell: int=game.world.wolf_nav.nearest_reachable(goal.x,goal.z,8)
			if cell>=0:
				search=preload("res://scripts/route_search.gd").new()
				search.start(game.world.wolf_nav,position,game.world.wolf_nav.point(cell))
	while not route.is_empty() and Vector2(position.x-route[0].x,position.z-route[0].z).length()<.15: route.remove_at(0)
	if not route.is_empty() and warning<=0:
		var direction:=route[0]-position; direction.y=0
		var step:=direction.normalized()*minf(direction.length(),delta*WALK_SPEED*game.world.wolf_nav.vegetation_factor(position))
		var previous:=position
		position=game.world.wolf_nav.move_position(position,step.x,step.z)
		if position.distance_to(previous)>.002: current_motion_speed=WALK_SPEED
	rotation.y=lerp_angle(rotation.y,atan2(offset.x,offset.z),delta*4)
	update_motion()
func begin_rush_warning(victim: Node3D) -> bool:
	attack_victim=victim
	if not attack_target_valid() or not visible_to(victim.position):
		attack_victim=null; return false
	var direction:=victim.position-position; direction.y=0
	if direction.length()<.05: direction=global_basis.z
	rush_direction=direction.normalized(); rotation.y=atan2(rush_direction.x,rush_direction.z)
	attack_windup=WINDUP_TIME; rush_left=0; rush_hit=false
	route.clear(); search=null; current_motion_speed=0
	return true
func attack_target_valid() -> bool:
	if not is_instance_valid(attack_victim) or game.world.is_mob_excluded(attack_victim.position): return false
	var hp: float=game.health if attack_victim==game.player else attack_victim.health
	return hp>0
func advance_rush(delta: float) -> void:
	var step:=rush_direction*minf(rush_left,RUSH_SPEED*delta)
	var previous:=position
	var proposed: Vector3=game.world.wolf_nav.move_position(position,step.x,step.z)
	var actual:=proposed-position; actual.y=0
	# Navigation may slide walkers around a corner; a locked charge must stop.
	if actual.length()<.001 or actual.normalized().dot(rush_direction)<.97 or not exclusion_clear(position,proposed):
		finish_rush(); return
	var fraction:=safe_fraction(position,proposed)
	position=position.lerp(proposed,fraction)
	var travelled:=Vector2(position.x-previous.x,position.z-previous.z).length()
	rush_left=maxf(0,rush_left-travelled)
	current_motion_speed=RUSH_SPEED if travelled>.002 else 0.0
	try_swept_hit(previous,position)
	if rush_hit or rush_left<=.01 or fraction<.999 or travelled<step.length()*.8: finish_rush()
func exclusion_clear(from: Vector3,to: Vector3) -> bool:
	# Check the path, not only its endpoint, even during a long physics frame.
	var count:=maxi(1,ceili(from.distance_to(to)/.2))
	for i in range(count+1):
		if game.world.is_mob_excluded(from.lerp(to,float(i)/count)): return false
	return true
func safe_fraction(from: Vector3,to: Vector3) -> float:
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=rush_shape; query.transform=Transform3D(Basis.IDENTITY,from+Vector3.UP)
	query.motion=to-from; query.collision_mask=1; query.margin=.015
	var space:=get_world_3d().direct_space_state
	if not space.intersect_shape(query,1).is_empty(): return 0.0
	var result:=space.cast_motion(query)
	return clampf(result[0]-.005,0,1) if result[0]<1 else 1.0
func try_swept_hit(from: Vector3,to: Vector3) -> void:
	if rush_hit or not attack_target_valid(): return
	if not exclusion_clear(from,to): return
	var end:=from.lerp(to,safe_fraction(from,to))
	var a:=from+Vector3.UP; var b:=end+Vector3.UP
	# A single victim and one contact per rush keeps split/co-op damage bounded.
	var chest: Vector3=attack_victim.position+Vector3.UP
	var closest:=Geometry3D.get_closest_point_to_segment(chest,a,b)
	if closest.distance_to(chest)>.85 or absf(attack_victim.position.y-position.y)>1.2: return
	var ray:=PhysicsRayQueryParameters3D.create(closest,chest,1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return
	rush_hit=true; strike(attack_victim,CONTACT_DAMAGE)
func finish_rush() -> void:
	attack_windup=0; rush_left=0; attack_victim=null
	recovery_left=RECOVERY_TIME; cooldown=RECOVERY_TIME; current_motion_speed=0; think=0
func cancel_attack() -> void:
	if attack_windup>0 or rush_left>0: finish_rush()
	current_motion_speed=0; update_motion()
func update_motion() -> void:
	if is_instance_valid(model) and model.get_child_count()>0:
		model.get_child(0).set_motion(current_motion_speed,false,false,attack_windup>0 or rush_left>0)
func get_identification() -> String:
	return "PUMPKIN MAN / "+("ALERTED" if alerted else "UNAWARE")
