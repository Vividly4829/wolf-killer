extends RefCounted
## Swept flight volumes, bounded obstacle detours, and reachable ritual landings.
var actor: Node3D
var shape: Shape3D
var center:=Vector3.ZERO
var detour_left:=0.0
var detour_direction:=Vector3.ZERO
var shape_query:=PhysicsShapeQueryParameters3D.new()
var ray_query:=PhysicsRayQueryParameters3D.new()
var landing_retry_left:=0.0
var tree_exclusions: Array[RID]=[]
func configure(owner: Node3D,volume: Shape3D,offset: Vector3) -> void:
	actor=owner; shape=volume; center=offset
	shape_query.shape=shape; shape_query.collision_mask=1
	shape_query.collide_with_areas=false; shape_query.margin=.015
	ray_query.collision_mask=1; ray_query.hit_from_inside=true
	# Trees are still solid for hunters, ground mobs and attack visibility.
	# Cache only this world's tree RIDs once, not a tree scan per swarm frame.
	tree_exclusions.clear()
	for body in actor.get_tree().get_nodes_in_group(preload("res://scripts/tree_collision.gd").GROUP):
		if body is CollisionObject3D and body.get_world_3d()==actor.get_world_3d(): tree_exclusions.append(body.get_rid())
	shape_query.exclude=tree_exclusions; ray_query.exclude=tree_exclusions
func query_at(point: Vector3) -> PhysicsShapeQueryParameters3D:
	# Queries are synchronous and private to this flyer. Reuse their resources;
	# a swarm used to allocate several new shape/ray query objects per frame.
	shape_query.motion=Vector3.ZERO
	shape_query.transform=Transform3D(actor.global_basis,point+actor.global_basis*center)
	return shape_query
func clear_at(point: Vector3) -> bool:
	return actor.get_world_3d().direct_space_state.intersect_shape(query_at(point),1).is_empty()
func safe_fraction(from: Vector3,to: Vector3) -> float:
	var query:=query_at(from); query.motion=to-from
	var space:=actor.get_world_3d().direct_space_state
	if not space.intersect_shape(query,1).is_empty(): return 0
	var result:=space.cast_motion(query)
	var fraction:=clampf(result[0],0,1) if result.size()==2 else 0.0
	var a:=from+actor.global_basis*center; var b:=to+actor.global_basis*center
	ray_query.from=a; ray_query.to=b
	var hit:=space.intersect_ray(ray_query)
	if not hit.is_empty() and a.distance_to(b)>.001: fraction=minf(fraction,a.distance_to(hit.position)/a.distance_to(b))
	return maxf(0,fraction-.002) if fraction<1 else 1.0
func move_safely(to: Vector3) -> float:
	var fraction:=safe_fraction(actor.position,to)
	actor.position=actor.position.lerp(to,fraction)
	return fraction
func turn_toward(direction: Vector3,delta: float,speed: float=4.0) -> void:
	if Vector2(direction.x,direction.z).length()<.01: return
	var old:=actor.rotation.y
	actor.rotation.y=lerp_angle(old,atan2(direction.x,direction.z),minf(1,delta*speed))
	if not clear_at(actor.position): actor.rotation.y=old
func steer(to: Vector3,speed: float,delta: float,ceiling: float) -> bool:
	var origin:=actor.position
	var step_ceiling:=maxf(origin.y,ceiling)
	to.y=minf(to.y,ceiling)
	var direction:=(to-origin).normalized()
	var distance:=minf(origin.distance_to(to),speed*delta)
	if distance<.001: return false
	var direct:=origin+direction*distance
	var direct_fraction:=safe_fraction(origin,direct)
	if direct_fraction>.999:
		actor.position=origin.lerp(direct,direct_fraction); detour_left=0; return actor.position.distance_to(origin)>.001
	detour_left=maxf(0,detour_left-delta)
	if detour_left>0:
		var continued:=origin+detour_direction*distance; continued.y=minf(continued.y,step_ceiling)
		var continued_fraction:=safe_fraction(origin,continued)
		if continued_fraction>.999:
			actor.position=origin.lerp(continued,continued_fraction); return actor.position.distance_to(origin)>.001
	# Upward detours stop at a local altitude cap. A blocked ceiling instead
	# chooses a persistent side, avoiding endless upward pressure or jitter.
	var flat:=Vector3(direction.x,0,direction.z).normalized()
	if flat.length()<.1: flat=Vector3.FORWARD
	var side:=Vector3(-flat.z,0,flat.x)*(1 if actor.get_instance_id()%2==0 else -1)
	var ray_origin:=origin+actor.global_basis*center
	ray_query.from=ray_origin; ray_query.to=ray_origin+direction*maxf(4.0,distance)
	var wall:=actor.get_world_3d().direct_space_state.intersect_ray(ray_query)
	if not wall.is_empty() and absf(wall.normal.y)<.6:
		var normal: Vector3=wall.normal
		side=Vector3(-normal.z,0,normal.x).normalized()*(1 if actor.get_instance_id()%2==0 else -1)
	elif Vector2(detour_direction.x,detour_direction.z).length()>.5:
		# The center ray clears a corner before the full body does. Keep the
		# established side until the swept volume, too, has passed the edge.
		side=Vector3(detour_direction.x,0,detour_direction.z).normalized()
	var options: Array[Vector3]=[(flat*.3+Vector3.UP).normalized(),side,-side,-flat,Vector3.DOWN]
	var best:=Vector3.ZERO
	for candidate in options:
		var lookahead:=origin+candidate*maxf(distance,1.3); lookahead.y=minf(lookahead.y,step_ceiling)
		if origin.distance_to(lookahead)<.05 or safe_fraction(origin,lookahead)<.999: continue
		best=(lookahead-origin).normalized(); break
	if best.length()<.1:
		move_safely(direct); return actor.position.distance_to(origin)>.001
	detour_direction=best; detour_left=.8
	var endpoint:=origin+best*distance; endpoint.y=minf(endpoint.y,step_ceiling)
	move_safely(endpoint)
	return actor.position.distance_to(origin)>.001
func landing_point(delta: float=0.0) -> Vector3:
	landing_retry_left=maxf(0,landing_retry_left-delta)
	if landing_retry_left>0: return Vector3.INF
	var nav=actor.game.world.wolf_nav
	for radius in [0.0,3.0,6.0,12.0,20.0,30.0]:
		for step in (1 if radius==0 else 12):
			var angle:=step*TAU/12
			var sample: Vector3=actor.position+Vector3(cos(angle),0,sin(angle))*radius
			var cell: int=nav.nearest_reachable(sample.x,sample.z,3)
			if cell<0: continue
			var ground: Vector3=nav.point(cell)+Vector3.UP*.08
			if actor.game.world.is_mob_excluded(ground): continue
			if clear_at(ground) and safe_fraction(actor.position,ground)>.999: return ground
	# An unreachable shore used to repeat all 61 navigation/volume searches at
	# physics frequency for every fallen flyer. Retry slowly, staggered by actor.
	landing_retry_left=1.5+float(actor.get_instance_id()%11)*.05
	return Vector3.INF
func place_in_clear_air(desired: Vector3) -> bool:
	if actor.game.coop.client(): return false
	for extra in [0.0,4.0,8.0,14.0,24.0,40.0]:
		var candidate: Vector3=desired+Vector3.UP*extra
		if clear_at(candidate): actor.position=candidate; return true
	return false
