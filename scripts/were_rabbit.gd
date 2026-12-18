extends "res://scripts/wildlife.gd"
var hunt_think:=0.0
var bite_left:=0.0
var voice_left:=0.0
var prey:Node3D
func clear_hunt() -> void:
	prey=null; route.clear(); search=null; velocity=Vector3.ZERO; alerted=false; hunt_think=0; blocked_time=0
	update_animation(0)
func _physics_process(delta:float) -> void:
	if dead or network_replica or game.coop.client() or not game.is_playing(): return
	if reaction.hold_incapacitated(): clear_hunt(); return
	var recovered: Vector3=game.world.wolf_nav.recover_position(position)
	if not recovered.is_equal_approx(position): position=recovered; route.clear(); search=null; hunt_think=0
	if game.free_play: super(delta); return
	delta=preload("res://scripts/animal_simulation.gd").step(self,delta)
	if delta<=0: return
	phase+=delta; bite_left=maxf(0,bite_left-delta); voice_left-=delta
	if bleeding_rate>0:
		trail_left-=delta
		if trail_left<=0:
			game.gore.blood_pool(position,.14); trail_left=.7
		set_meta("bleed_tick",true); damage(bleeding_rate*delta,wounded_by_hunter); remove_meta("bleed_tick")
	if dead or reaction.down>0: clear_hunt(); return
	if game.guardians and game.guardians.defend_against(self,delta): return
	if is_instance_valid(prey) and (not active_hunter(prey) or game.world.is_mob_excluded(prey.position)): clear_hunt()
	hunt_think-=delta
	if hunt_think<=0:
		var previous_prey: Variant=prey
		hunt_think=.3; prey=null
		var best:=110.0
		for hunter in [game.player]+game.coop.avatars.values():
			var distance:=position.distance_to(hunter.position)
			if active_hunter(hunter) and distance<best and not game.world.is_mob_excluded(hunter.position):
				prey=hunter; best=distance
		if previous_prey!=prey: route.clear(); search=null
		alerted=is_instance_valid(prey)
		if alerted and not search and not preload("res://scripts/animal_route.gd").corridor_clear(game.world.wolf_nav,position,prey.position):
			var cell: int=game.world.wolf_nav.nearest_reachable(prey.position.x,prey.position.z,8)
			if cell>=0:
				search=preload("res://scripts/route_search.gd").new()
				search.start(game.world.wolf_nav,position,game.world.wolf_nav.point(cell))
	if not is_instance_valid(prey): clear_hunt(); return
	if voice_left<=0:
		voice_left=randf_range(3,5); game.sounds.play_at("snarl_0",position,-8,1.35)
		if game.coop.active: game.coop.broadcast_voice("snarl_0",position,-8,1.35)
	if search:
		search.advance()
		if search.finished:
			var projected: int=game.world.wolf_nav.nearest_reachable(prey.position.x,prey.position.z,8)
			if projected>=0 and search.end.distance_to(game.world.wolf_nav.point(projected))<4:
				route=search.result
				# Rejoin a search from the current position, not its old origin.
				var far:=0
				for i in range(1,mini(route.size(),32)):
					if preload("res://scripts/animal_route.gd").corridor_clear(game.world.wolf_nav,position,route[i]): far=i
				if far>0: route=route.slice(far)
			else: hunt_think=0
			search=null
	while not route.is_empty() and Vector2(position.x-route[0].x,position.z-route[0].z).length()<.15: route.remove_at(0)
	velocity=Vector3.ZERO
	if preload("res://scripts/animal_route.gd").corridor_clear(game.world.wolf_nav,position,prey.position):
		search=null; route=PackedVector3Array([prey.position])
	if not route.is_empty():
		var offset:=route[0]-position; offset.y=0
		var step:=offset.normalized()*minf(offset.length(),delta*7.4*limbs.speed_factor()*game.world.wolf_nav.vegetation_factor(position))
		var before:=position; position=game.world.wolf_nav.move_position(position,step.x,step.z)
		velocity=(position-before)/maxf(delta,.001)
		blocked_time=blocked_time+delta if velocity.length()<.1 else 0.0
		if blocked_time>1.4:
			route.clear(); blocked_time=0
			if not search: hunt_think=0
		rotation.y=lerp_angle(rotation.y,atan2(offset.x,offset.z),delta*8)
	else: blocked_time=0
	update_animation(velocity.length())
	if bite_left<=0 and position.distance_to(prey.position)<1.8:
		var ray:=PhysicsRayQueryParameters3D.create(position+Vector3.UP*.8,prey.position+Vector3.UP,1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			bite_left=.8
			var attack_damage:=28.0*preload("res://scripts/mob_damage.gd").SCALE
			if prey==game.player: game.receive_wolf_bite(attack_damage,position,true)
			else:
				var old:int=game.coop.shooter; game.coop.shooter=0
				game.coop.friendly_hit(prey.peer_id,attack_damage); game.coop.shooter=old
				if not prey.has_meta("infected_wave"):
					prey.set_meta("infected_wave",game.level); prey.set_beast(true)
					game.coop.send_to(prey.peer_id,"beast_infection",[])
