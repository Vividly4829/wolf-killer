extends "res://scripts/seasonal_enemy.gd"
## Server-only proximity fuse. Retreat, cover or a disabling shot defuses it.
const WALK_SPEED:=1.9
const FUSE_SECONDS:=1.5
const TRIGGER_RANGE:=2.7
const DEFUSE_RANGE:=4.0
const BLAST_RADIUS:=4.5
const BLAST_DAMAGE:=42.0
var creeper_state:="idle"
var fuse_progress:=0.0
var current_motion_speed:=0.0
var exploded:=false
var fuse_target: Node3D
var hiss_player: AudioStreamPlayer3D
func _ready() -> void:
	species="creeper"; add_to_group("campaign_threats")
	if appearance_seed==0: appearance_seed=randi_range(1,2147483646)
	max_health=90; health=max_health; cooldown=3.0; warning=1.5
	model=Node3D.new(); add_child(model); model.add_child(preload("res://scripts/creeper_model.gd").new())
	reaction=preload("res://scripts/animal_reaction.gd").new(); reaction.animal=self; add_child(reaction)
	var hit:=Area3D.new(); hit.collision_layer=2; hit.collision_mask=0; hit.set_meta("wolf",self); hit.set_meta("hit_zone","body"); add_child(hit)
	add_box(hit,Vector3(0,.84,0),Vector3(.42,.86,.38))
	add_box(hit,Vector3(0,1.54,0),Vector3(.62,.62,.62))
	for x in [-1,1]:
		for z in [-1,1]: add_box(hit,Vector3(x*.16,.21,z*.18),Vector3(.20,.42,.24))
	hiss_player=AudioStreamPlayer3D.new(); hiss_player.stream=preload("res://assets/audio/creeper_hiss.wav")
	hiss_player.volume_db=-3; hiss_player.unit_size=8; hiss_player.max_distance=38; hiss_player.position.y=.9; add_child(hiss_player)
	game.sounds.samples["creeper_hurt"]=hiss_player.stream
func add_box(parent: Area3D,p: Vector3,size: Vector3) -> void:
	var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new(); box.size=size
	shape.shape=box; shape.position=p; parent.add_child(shape)
func _process(_delta: float) -> void:
	if is_instance_valid(hiss_player): hiss_player.stream_paused=not game.is_playing()
func _physics_process(delta: float) -> void:
	if game.coop.client() or not game.is_playing(): return
	if dead or reaction.hold_incapacitated():
		defuse(); update_visual(); return
	var recovered: Vector3=game.world.wolf_nav.recover_position(position)
	if not recovered.is_equal_approx(position):
		position=recovered; route.clear(); search=null; think=0; defuse()
	cooldown=maxf(0,cooldown-delta); warning=maxf(0,warning-delta)
	if bleeding_rate>0: damage(bleeding_rate*delta,paid)
	if dead or reaction.down>0:
		defuse(); update_visual(); return
	if game.get("guardians") and game.guardians.defend_against(self,delta):
		defuse(); update_visual(); return
	current_motion_speed=0
	if creeper_state=="fusing":
		if not fuse_target_valid(): defuse()
		else:
			fuse_progress=minf(1,fuse_progress+delta/FUSE_SECONDS)
			if fuse_progress>=1: detonate()
		update_visual(); return
	target=choose_target()
	if not is_instance_valid(target):
		route.clear(); search=null; creeper_state="idle"; update_visual(); return
	alerted=true; creeper_state="approach"
	if cooldown<=0 and warning<=0 and position.distance_to(target.position)<=TRIGGER_RANGE and visible_to(target.position):
		begin_fuse(target); return
	walk(delta)
func walk(delta: float) -> void:
	if search:
		search.advance()
		if search.finished: route=search.result; search=null
	think-=delta
	if think<=0:
		think=.65; goal=target.position
		if not search:
			var cell: int=game.world.wolf_nav.nearest_reachable(goal.x,goal.z,8)
			if cell>=0:
				search=preload("res://scripts/route_search.gd").new(); search.start(game.world.wolf_nav,position,game.world.wolf_nav.point(cell))
	while not route.is_empty() and Vector2(position.x-route[0].x,position.z-route[0].z).length()<.15: route.remove_at(0)
	if not route.is_empty() and warning<=0:
		var direction:=route[0]-position; direction.y=0
		var step:=direction.normalized()*minf(direction.length(),delta*WALK_SPEED*game.world.wolf_nav.vegetation_factor(position))
		var previous:=position
		var proposed: Vector3=game.world.wolf_nav.move_position(position,step.x,step.z)
		if not game.world.is_mob_excluded(proposed): position=proposed
		if position.distance_to(previous)>.002: current_motion_speed=WALK_SPEED
	var offset: Vector3=target.position-position
	rotation.y=lerp_angle(rotation.y,atan2(offset.x,offset.z),delta*4)
	update_visual()
func begin_fuse(victim: Node3D) -> bool:
	if game.coop.client() or dead or exploded or reaction.incapacitated() or reaction.down>0: return false
	fuse_target=victim
	if not fuse_target_valid() or position.distance_to(victim.position)>TRIGGER_RANGE:
		fuse_target=null; return false
	creeper_state="fusing"; fuse_progress=0; current_motion_speed=0; route.clear(); search=null
	start_hiss(0); update_visual(); return true
func fuse_target_valid() -> bool:
	if not is_instance_valid(fuse_target) or game.world.is_mob_excluded(fuse_target.position): return false
	var hp: float=game.health if fuse_target==game.player else fuse_target.health
	return hp>0 and position.distance_to(fuse_target.position)<=DEFUSE_RANGE and blast_visible(fuse_target.position)
func blast_visible(destination: Vector3) -> bool:
	var ray:=PhysicsRayQueryParameters3D.create(position+Vector3.UP*.9,destination+Vector3.UP,1)
	ray.hit_from_inside=true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func defuse() -> void:
	if creeper_state=="fusing": cooldown=maxf(cooldown,1.4)
	fuse_progress=0; fuse_target=null; current_motion_speed=0
	creeper_state="spent" if exploded else "dead" if dead else "down" if reaction.incapacitated() or reaction.down>0 else "idle"
	if is_instance_valid(hiss_player): hiss_player.stop()
func detonate() -> void:
	if game.coop.client() or dead or exploded or reaction.incapacitated() or reaction.down>0: return
	if creeper_state!="fusing" or not fuse_target_valid(): defuse(); return
	exploded=true; creeper_state="spent"; fuse_progress=1; current_motion_speed=0
	hiss_player.stop()
	var center:=position+Vector3.UP*.9
	# The one-shot latch precedes effects and damage. Never mutate terrain/buildings.
	game.coop.explosion_effect(center,BLAST_RADIUS)
	if game.coop.active: game.coop.send_all("explosion_effect",[center,BLAST_RADIUS])
	var hunters: Dictionary={1:game.player}
	for peer_id in game.coop.avatars: hunters[peer_id]=game.coop.avatars[peer_id]
	for peer_id in hunters:
		var hunter: Node3D=hunters[peer_id]
		var hp: float=game.health if hunter==game.player else hunter.health
		if hp<=0 or game.world.is_mob_excluded(hunter.position): continue
		var distance:=center.distance_to(hunter.position+Vector3.UP)
		if distance>=BLAST_RADIUS or not blast_visible(hunter.position): continue
		game.coop.explosion_hit(peer_id,BLAST_DAMAGE*(1-distance/BLAST_RADIUS))
	damage_nearby_creatures(center)
	# Self-detonation clears the encounter but does not award a hunter kill/perk.
	paid=false; damage(max_health+1,false); update_visual()
func damage_nearby_creatures(center: Vector3) -> void:
	var creatures: Array=game.wolves.duplicate()
	creatures.append_array(game.nodes_in_group("wildlife"))
	creatures.append_array(game.nodes_in_group("campaign_threats"))
	var seen: Dictionary={}
	for creature in creatures:
		if not is_instance_valid(creature) or creature==self or creature.dead or seen.has(creature.get_instance_id()): continue
		seen[creature.get_instance_id()]=true
		if game.world.is_mob_excluded(creature.position): continue
		var chest: Vector3=creature.position+Vector3.UP*.5
		var distance:=center.distance_to(chest)
		if distance>=BLAST_RADIUS: continue
		var ray:=PhysicsRayQueryParameters3D.create(center,chest,1); ray.hit_from_inside=true
		if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		var amount:=BLAST_DAMAGE*(1-distance/BLAST_RADIUS)
		if creature is IslandWolf:
			var was_environmental: bool=creature.get_meta("environmental_damage",false)
			creature.set_meta("environmental_damage",true); creature.damage(amount)
			if was_environmental: creature.set_meta("environmental_damage",true)
			else: creature.remove_meta("environmental_damage")
		else:
			creature.damage(amount,false)
			# Unpaid wildlife death otherwise omits mission accounting entirely.
			if creature.dead and creature.is_in_group("wildlife"): game.wildlife_defeated(creature)
func start_hiss(progress: float) -> void:
	if is_instance_valid(hiss_player) and not bool(game.sounds.get("silent")): hiss_player.play(clampf(progress,0,.98)*FUSE_SECONDS)
func update_visual() -> void:
	if not is_instance_valid(model) or model.get_child_count()==0: return
	var character=model.get_child(0)
	character.set_motion(current_motion_speed,false,false,creeper_state=="fusing")
	character.set_fuse(creeper_state,fuse_progress)
func apply_network_fuse(state: String,progress: float) -> void:
	var was_fusing:=creeper_state=="fusing"
	creeper_state=state; fuse_progress=clampf(progress,0,1); exploded=state=="spent"
	if state=="fusing" and not was_fusing: start_hiss(fuse_progress)
	elif state!="fusing" and is_instance_valid(hiss_player): hiss_player.stop()
	update_visual()
func receive_ballistic_hit(amount: float,point: Vector3,direction: Vector3,_zone: String,_force: float,vital_bonus: float=1,penetration: float=.65) -> Dictionary:
	var transform: Transform3D=reaction.anatomy_transform()
	var entry: Vector3=transform.affine_inverse()*point
	var ray: Vector3=(transform.basis.inverse()*direction).normalized()
	var report: Dictionary=preload("res://scripts/wildlife_anatomy.gd").trace("creeper",entry,ray,penetration*.75)
	var before:=health; var multiplier: float=report.multiplier*vital_bonus
	var calculated:=preload("res://scripts/vital_damage.gd").resolve(report.organs,amount*multiplier)
	paid=true; bleeding_rate=maxf(bleeding_rate,.25 if report.organs.is_empty() else .6)
	damage(calculated,true); hear(point-direction*3); game.gore.blood_burst(point,direction,.3)
	report.merge({"species":"creeper","damage":before-health,"calculated_damage":calculated,"multiplier":multiplier,"fatal":dead,"bleed":bleeding_rate,"instant_fatal":dead and (report.organs.has("brain") or report.organs.has("heart"))},true)
	return report
func damage(amount: float,reward_hunter: bool=false) -> void:
	super.damage(amount,reward_hunter)
	if dead or reaction.incapacitated() or reaction.down>0:
		defuse(); update_visual()
		if dead: model.get_child(0).set_process(false)
func get_identification() -> String: return "CREEPER / "+creeper_state.to_upper()
