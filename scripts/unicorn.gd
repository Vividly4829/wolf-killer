extends "res://scripts/headless_horseman.gd"
## Optional rainbow equine. Its lowered horn warns of one committed charge;
## host authority, swept body collision and shelter rules are shared with boss AI.
const UNICORN_HEALTH:=680.0
const PURSUIT_SPEED:=18.0
const CHARGE_SPEED:=32.0
const CHARGE_DISTANCE:=18.0
const CHARGE_DAMAGE:=34.0
const CHARGE_WARNING:=.95
func _ready() -> void:
	super._ready()
	species="unicorn"; max_health=UNICORN_HEALTH; health=max_health
	for child in get_children():
		if child is Area3D: remove_child(child); child.queue_free()
	var area:=Area3D.new(); area.collision_layer=2; area.collision_mask=0
	area.set_meta("wolf",self); area.set_meta("hit_zone","body"); add_child(area)
	var torso:=BoxShape3D.new(); torso.size=Vector3(.93,1.10,2.20); add_volume(area,torso,Vector3(0,1.40,-.10))
	var neck:=CapsuleShape3D.new(); neck.radius=.28; neck.height=1.15; add_volume(area,neck,Vector3(0,1.89,.87))
	var head:=SphereShape3D.new(); head.radius=.31; add_volume(area,head,Vector3(0,2.20,1.20))
	mounted_shape.size=Vector3(1.08,2.35,3.05)
	limbs=preload("res://scripts/animal_limbs.gd").new(); limbs.animal=self; add_child(limbs)
	var rig=model.get_child(0)
	for code in ["LF","RF","LR","RR"]:
		var zone: String=("front" if code.ends_with("F") else "rear")+("_left_leg" if code.begins_with("L") else "_right_leg")
		limbs.register(zone,{"skeleton":rig.skeleton,"bone":rig.bones["UpperLeg_"+code],"nodes":[],"radius":.115})
	warning=2.2; cooldown=2.2
func build_raider() -> void:
	model.add_child(preload("res://scripts/unicorn_model.gd").new())
func _physics_process(delta: float) -> void:
	var was_winding:=attack_windup>0
	super._physics_process(delta)
	if was_winding and attack_windup<=0 and rush_left>0: rush_left=CHARGE_DISTANCE
# Both the inherited last-known-position route and direct pursuit use this pace.
func pursuit_speed(_base: float) -> float:
	return PURSUIT_SPEED*(limbs.speed_factor() if limbs else 1.0)

func walk(delta: float) -> void:
	var offset: Vector3=target.position-position; offset.y=0
	if cooldown<=0 and warning<=0 and offset.length()<19.0 and absf(target.position.y-position.y)<1.2 and visible_to(target.position):
		begin_charge(target); update_motion(); return
	update_ground_path(target.position,delta)
	if warning<=0: move_ground_path(PURSUIT_SPEED,delta); current_motion_speed=ground_motion_speed
	rotation.y=lerp_angle(rotation.y,atan2(offset.x,offset.z),minf(1,delta*9)); update_motion()
func begin_charge(victim: Node3D) -> bool:
	return begin_rush_warning(victim)
func begin_rush_warning(victim: Node3D) -> bool:
	if not super.begin_rush_warning(victim): return false
	attack_windup=CHARGE_WARNING; update_motion(); return true
func advance_rush(delta: float) -> void:
	var speed: float=CHARGE_SPEED*(limbs.speed_factor() if limbs else 1.0)
	var step:=rush_direction*minf(rush_left,speed*delta); var previous:=position
	var proposed: Vector3=game.world.wolf_nav.move_position(position,step.x,step.z)
	var actual:=proposed-position; actual.y=0
	if actual.length()<.001 or actual.normalized().dot(rush_direction)<.97 or not exclusion_clear(position,proposed): finish_rush(); return
	var fraction:=safe_fraction(position,proposed); position=position.lerp(proposed,fraction)
	var travelled:=Vector2(position.x-previous.x,position.z-previous.z).length()
	rush_left=maxf(0,rush_left-travelled); current_motion_speed=speed if travelled>.002 else 0.0
	try_swept_hit(previous,position)
	if rush_hit or rush_left<=.01 or fraction<.999 or travelled<step.length()*.8: finish_rush()
func try_swept_hit(from: Vector3,to: Vector3) -> void:
	if rush_hit or not attack_target_valid() or not exclusion_clear(from,to): return
	var end:=from.lerp(to,safe_fraction(from,to)); var chest: Vector3=attack_victim.position+Vector3.UP
	var closest:=Geometry3D.get_closest_point_to_segment(chest,from+Vector3.UP,end+Vector3.UP)
	if closest.distance_to(chest)>1.0 or absf(attack_victim.position.y-position.y)>1.2: return
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(closest,chest,1)).is_empty(): return
	rush_hit=true; strike(attack_victim,CHARGE_DAMAGE)
func finish_rush() -> void:
	super.finish_rush(); recovery_left=2.2; cooldown=2.2
func update_motion() -> void:
	if not is_instance_valid(model) or model.get_child_count()==0: return
	var rig=model.get_child(0); rig.set_motion(current_motion_speed,false,false,attack_windup>0 or rush_left>0)
	rig.set_charge_state(attack_windup,rush_left>0,recovery_left)
func apply_network_motion(speed: float,warning_time: float,charge_left: float,recovering: float) -> void:
	current_motion_speed=speed; attack_windup=warning_time; rush_left=charge_left; recovery_left=recovering; update_motion()
func damage(amount: float,reward_hunter: bool=false) -> void:
	if dead or game.coop.client(): return
	if amount>2 and is_instance_valid(model): model.get_child(0).hit_reaction(minf(1,amount/100))
	super.damage(amount,reward_hunter)
	if dead: cancel_attack()
func receive_ballistic_hit(amount: float,point: Vector3,direction: Vector3,zone: String,force: float,vital_bonus: float=1,penetration: float=.65) -> Dictionary:
	if limbs and limbs.parts.has(zone): paid=true; hear(point-direction*4); return limbs.hit(zone,amount,force,point,direction)
	var transform: Transform3D=reaction.anatomy_transform()
	var entry:=transform.affine_inverse()*point; var ray: Vector3=(transform.basis.inverse()*direction).normalized()
	var report: Dictionary=preload("res://scripts/wildlife_anatomy.gd").trace("unicorn",entry,ray,penetration)
	var before:=health; var amount_done: float=preload("res://scripts/vital_damage.gd").resolve(report.organs,amount*float(report.multiplier)*vital_bonus)
	if not dead and not game.coop.client():
		paid=true; bleeding_rate=maxf(bleeding_rate,.8 if report.organs.is_empty() else 2.2)
		damage(amount_done,true); hear(point-direction*4); game.gore.blood_burst(point,direction,1.0)
	report.merge({"damage":before-health,"calculated_damage":amount_done,"multiplier":amount_done/maxf(amount,.001),"fatal":dead,"instant_fatal":dead and (report.organs.has("heart") or report.organs.has("brain")),"bleed":bleeding_rate},true)
	return report
func hear(origin: Vector3) -> void:
	if dead: return
	memory=origin; memory_left=24
	if not alerted: alerted=true; warning=maxf(warning,2.2)
func get_identification() -> String:
	return "RAINBOW UNICORN / SIDESTEP THE LOWERED HORN / %d HP"%ceili(health)
