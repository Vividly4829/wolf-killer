extends "res://scripts/pumpkin_man.gd"
## A mounted finale boss. A raised burning sword warns of a locked gallop;
## the horse cannot steer its charge or strike hunters behind solid cover.
const BOSS_HEALTH := 2400.0
const GALLOP_SPEED := 8.0
const GALLOP_DISTANCE := 10.0
const GALLOP_DAMAGE := 32.0
var mounted_shape := BoxShape3D.new()

func _ready() -> void:
	super._ready()
	species="headless_horseman"; health=BOSS_HEALTH; max_health=BOSS_HEALTH
	# Replace the inherited human anatomy, including its phantom head. Both the
	# mount and rider are shootable, but neither has human brain/heart multipliers.
	for child in get_children():
		if child is Area3D:
			remove_child(child); child.queue_free()
	var area:=Area3D.new(); area.collision_layer=2; area.collision_mask=0
	area.set_meta("wolf",self); area.set_meta("hit_zone","body"); add_child(area)
	var horse:=BoxShape3D.new(); horse.size=Vector3(.9,1.2,2.25)
	add_volume(area,horse,Vector3(0,1.0,0))
	var rider:=CapsuleShape3D.new(); rider.radius=.38; rider.height=.95
	add_volume(area,rider,Vector3(0,2.12,0))
	var horse_head:=SphereShape3D.new(); horse_head.radius=.35
	add_volume(area,horse_head,Vector3(0,1.82,1.25))
	mounted_shape.size=Vector3(1.15,2.65,2.95)
	warning=2.5; cooldown=3.0

func add_volume(area: Area3D,volume: Shape3D,point: Vector3) -> void:
	var collision:=CollisionShape3D.new(); collision.shape=volume; collision.position=point; area.add_child(collision)

func build_raider() -> void:
	var character=preload("res://scripts/headless_horseman_model.gd").new()
	character.rotation.y=PI; model.add_child(character)

func _physics_process(delta: float) -> void:
	var was_winding:=attack_windup>0
	super._physics_process(delta)
	# The shared warning logic starts the rush; the mounted boss has more reach.
	if was_winding and attack_windup<=0 and rush_left>0: rush_left=GALLOP_DISTANCE

func walk(delta: float) -> void:
	var offset: Vector3=target.position-position; offset.y=0
	if cooldown<=0 and warning<=0 and offset.length()<11.0 and absf(target.position.y-position.y)<1.2 and visible_to(target.position):
		begin_rush_warning(target); update_motion(); return
	update_ground_path(target.position,delta)
	if warning<=0:
		move_ground_path(2.8,delta); current_motion_speed=ground_motion_speed
	rotation.y=lerp_angle(rotation.y,atan2(offset.x,offset.z),minf(1,delta*3))
	update_motion()

func begin_rush_warning(victim: Node3D) -> bool:
	if not super.begin_rush_warning(victim): return false
	attack_windup=1.4
	return true

func advance_rush(delta: float) -> void:
	var step:=rush_direction*minf(rush_left,GALLOP_SPEED*delta)
	var previous:=position
	var proposed: Vector3=game.world.wolf_nav.move_position(position,step.x,step.z)
	var actual:=proposed-position; actual.y=0
	if actual.length()<.001 or actual.normalized().dot(rush_direction)<.97 or not exclusion_clear(position,proposed):
		finish_rush(); return
	var fraction:=safe_fraction(position,proposed)
	position=position.lerp(proposed,fraction)
	var travelled:=Vector2(position.x-previous.x,position.z-previous.z).length()
	rush_left=maxf(0,rush_left-travelled)
	current_motion_speed=GALLOP_SPEED if travelled>.002 else 0.0
	try_swept_hit(previous,position)
	if rush_hit or rush_left<=.01 or fraction<.999 or travelled<step.length()*.8: finish_rush()

func safe_fraction(from: Vector3,to: Vector3) -> float:
	var space:=get_world_3d().direct_space_state
	# Hoof movement already follows the validated ground navigation. Align the
	# mounted volume with that supporting surface, otherwise the long box's low
	# corners intersect even a gentle slope and cancel every gallop uphill.
	var support:=PhysicsRayQueryParameters3D.create(from+Vector3.UP,from-Vector3.UP,1)
	var ground:=space.intersect_ray(support)
	var up:=Vector3.UP
	if not ground.is_empty() and ground.normal.y>.45: up=ground.normal
	var forward:=global_basis.z.slide(up).normalized()
	if forward.length_squared()<.01: forward=Vector3.FORWARD.slide(up).normalized()
	var orientation:=Basis(up.cross(forward).normalized(),up,forward)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=mounted_shape; query.transform=Transform3D(orientation,from+up*1.4+forward*.15)
	query.motion=to-from; query.collision_mask=1; query.margin=.015
	if not space.intersect_shape(query,1).is_empty(): return 0.0
	var result:=space.cast_motion(query)
	return clampf(result[0]-.005,0,1) if result[0]<1 else 1.0

func try_swept_hit(from: Vector3,to: Vector3) -> void:
	if rush_hit or not attack_target_valid() or not exclusion_clear(from,to): return
	var end:=from.lerp(to,safe_fraction(from,to))
	var chest: Vector3=attack_victim.position+Vector3.UP
	var closest:=Geometry3D.get_closest_point_to_segment(chest,from+Vector3.UP,end+Vector3.UP)
	if closest.distance_to(chest)>1.35 or absf(attack_victim.position.y-position.y)>1.2: return
	var ray:=PhysicsRayQueryParameters3D.create(closest,chest,1)
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return
	rush_hit=true; strike(attack_victim,GALLOP_DAMAGE)

func receive_ballistic_hit(amount: float,point: Vector3,direction: Vector3,_zone: String,_force: float,_vital_bonus: float=1,_penetration: float=.65) -> Dictionary:
	var before:=health
	var transform: Transform3D=reaction.anatomy_transform()
	var entry: Vector3=transform.affine_inverse()*point
	var ray: Vector3=(transform.basis.inverse()*direction).normalized()
	var depth: float=preload("res://scripts/wolf_anatomy.gd").tissue_length(entry,ray,_penetration,[{"center":Vector3(0,1.0,0),"radii":Vector3(.45,.60,1.125)},{"center":Vector3(0,2.12,0),"radii":Vector3(.38,.475,.38)},{"center":Vector3(0,1.82,1.25),"radii":Vector3.ONE*.35}])
	if not dead:
		paid=true; damage(maxf(0,amount),true); hear(point-direction*4)
		game.gore.blood_burst(point,direction,.7)
	return {"entry":entry,"end":entry+ray*depth,"species":species,"zone":"MOUNT / ARMOR","organs":[],"damage":before-health,"calculated_damage":maxf(0,amount),"multiplier":1.0,"fatal":dead,"instant_fatal":false,"bleed":0.0}

func hear(origin: Vector3) -> void:
	if dead: return
	memory=origin; memory_left=20
	if not alerted: alerted=true; warning=maxf(warning,1.4)

func get_identification() -> String:
	return "HEADLESS HORSEMAN / FINAL BOSS / %d HP"%ceili(health)
