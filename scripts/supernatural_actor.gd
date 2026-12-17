extends "res://scripts/campaign_threat.gd"
var pepperbox: Node3D
var pepper_muzzle:=Vector3.ZERO
var pepper_rounds:=6
const PEPPERBOX_RELOAD:=4.7
var marked_peer:=1
var dealt: Array[int]=[]
var wings: Array[Node3D]=[]
var flight_state:="approach"
var flight_phase:=0.0
var flight_motion_speed:=0.0
var flight_left:=0.0
var flight_aim:=Vector3.ZERO
var dive_direction:=Vector3.ZERO
var dive_hit:=false
var retreat_goal:=Vector3.ZERO
var landing_goal:=Vector3.INF
var flight_nav:=preload("res://scripts/flight_navigation.gd").new()
func _ready() -> void:
	super._ready()
	max_health=1000 if species=="devil" else 750; health=max_health
	alerted=species=="angel"
	if species=="angel":
		var volume:=CapsuleShape3D.new(); volume.radius=.55; volume.height=1.8
		flight_nav.configure(self,volume,Vector3.UP)
		model.get_child(0).airborne=true; cooldown=2.0
func build_raider() -> void:
	var character=preload("res://scripts/field_character.gd").new()
	character.costume=species
	character.coat_color=Color("655342") if species=="devil" else Color("eee6ce")
	character.rotation.y=PI; model.add_child(character)
	if species=="devil":
		var built=preload("res://scripts/weapon_model_builder.gd").new().build(6)
		pepperbox=built.root; pepper_muzzle=built.muzzle
		pepperbox.position=Vector3(.17,1.24,.30); pepperbox.rotation.y=PI
		model.add_child(pepperbox); pepperbox.visible=false
		character.materials.skin.albedo_color=Color("bc2425")
		var shirt:=character.mat("shirt",Color("ede4cf"))
		character.panel(character.torso,Vector3(0,.50,-.177),Vector3(.115,.25,.025),shirt)
		character.panel(character.torso,Vector3(0,.49,-.196),Vector3(.034,.21,.015),character.materials.dark)
		for side in [-1,1]:
			character.panel(character.torso,Vector3(side*.095,.46,-.185),Vector3(.085,.29,.03),character.materials.shadow)
		var head: Node3D=character.joints.head
		for side in [-1,1]:
			character.segment(head,Vector3(side*.1,.12,0),Vector3(side*.16,.40,.02),.06,0,character.materials.dark)
		# Fine woven checks, lapels and brass buttons distinguish the tweed suit.
		for i in 9:
			character.segment(character.torso,Vector3(-.23,.08+i*.055,-.15),Vector3(.23,.08+i*.055,-.15),.002,.002,character.materials.trim)
		for i in 7:
			character.segment(character.torso,Vector3(-.2+i*.065,.05,-.151),Vector3(-.2+i*.065,.55,-.151),.002,.002,character.materials.trim)
	else:
		var ivory: Material=character.materials.coat
		character.segment(character.torso,Vector3(0,.20,0),Vector3(0,-.45,0),.23,.34,ivory)
		character.panel(character.torso,Vector3(0,.09,-.21),Vector3(.48,.05,.035),character.materials.trim)
		for side in [-1,1]:
			var wing:=Node3D.new(); wing.position=Vector3(side*.20,1.35,-.12); model.add_child(wing); wings.append(wing)
			for feather in 10:
				var end:=Vector3(side*(.5+feather*.095),.45-feather*.11,-.08)
				var feather_mesh:=character.oval(wing,end*.60,Vector3(.10,end.length()*.56,.035),ivory)
				feather_mesh.quaternion=Quaternion(Vector3.UP,end.normalized())
		var gold:=character.mat("gold",Color("ecbe54"))
		for i in 24:
			character.segment(model,Vector3(cos(i*TAU/24)*.23,2.08,sin(i*TAU/24)*.23),Vector3(cos((i+1)*TAU/24)*.23,2.08,sin((i+1)*TAU/24)*.23),.016,.016,gold)
		var sword:=BoxMesh.new(); sword.size=Vector3(.07,.8,.025)
		var blade:=MeshInstance3D.new(); blade.mesh=sword; blade.material_override=character.mat("steel",Color("c8dce1"))
		character.joints.elbowR.add_child(blade); blade.position.y=-.70
		preload("res://scripts/flyer_visuals.gd").batch_joints(model,"angel")
func hear(origin: Vector3) -> void:
	if species=="devil" and not alerted: return
	memory=origin; memory_left=30
func valid_hunter(hunter: Node3D) -> bool:
	if not is_instance_valid(hunter) or game.world.is_mob_excluded(hunter.position): return false
	return (game.health if hunter==game.player else hunter.health)>0
func choose_target() -> Node3D:
	var marked: Node3D=game.player if marked_peer==1 else game.coop.avatars.get(marked_peer)
	if can_pursue(marked):
		memory=marked.position; memory_left=10; return marked
	var chosen: Node3D
	var best:=INF
	for hunter in [game.player]+game.coop.avatars.values():
		if not can_pursue(hunter): continue
		var distance:=position.distance_squared_to(hunter.position)
		if distance<best: best=distance; chosen=hunter
	if is_instance_valid(chosen): memory=chosen.position; memory_left=10
	return chosen
func can_pursue(hunter: Node3D) -> bool:
	if not valid_hunter(hunter): return false
	# Angels are summoned to a marked soul. The earthly gunner still needs
	# ordinary sight and only investigates a recent last-known position.
	return species=="angel" or (position.distance_to(hunter.position)<70*game.world.weather.visibility_multiplier() and visible_to(hunter.position))
func _physics_process(delta: float) -> void:
	if game.coop.client() or not game.is_playing(): return
	flight_motion_speed=0; ground_motion_speed=0
	if dead or reaction.hold_incapacitated():
		if species=="angel": flight_state="grounded"; descend(delta); update_flight_visual()
		return
	if bleeding_rate>0: damage(bleeding_rate*delta,paid)
	if dead: return
	cooldown=maxf(0,cooldown-delta); memory_left=maxf(0,memory_left-delta)
	if reaction.down>0:
		if species=="angel": flight_state="grounded"; descend(delta); update_flight_visual()
		else: model.get_child(0).set_motion(0,false,false,false)
		return
	if not alerted: return
	if game.get("guardians") and game.guardians.defend_against(self,delta): return
	if species=="angel": fly(delta); return
	var recovered: Vector3=game.world.wolf_nav.recover_position(position)
	if not recovered.is_equal_approx(position): position=recovered; clear_ground_path()
	target=choose_target()
	if not valid_hunter(target):
		if memory_left>0 and memory.is_finite() and not game.world.is_mob_excluded(memory) and position.distance_to(memory)>1.2:
			update_ground_path(memory,delta); move_ground_path(3.2,delta)
		else: clear_ground_path()
		model.get_child(0).set_motion(ground_motion_speed); return
	var offset: Vector3=target.position-position
	# The gunner plants his feet with a clear firing lane, repositions for cover.
	if offset.length()>24 or not visible_to(target.position):
		update_ground_path(target.position,delta)
		if move_ground_path(3.2,delta): flight_motion_speed=ground_motion_speed
	else: clear_ground_path()
	rotation.y=lerp_angle(rotation.y,atan2(offset.x,offset.z),minf(1,delta*5))
	model.get_child(0).set_motion(flight_motion_speed,false,true,false)
	if offset.length()<=35 and cooldown<=0: shoot_pepperbox()
func fly(delta: float) -> void:
	var before:=position
	flight_phase+=delta
	if flight_state in ["windup","dive"]:
		if not valid_hunter(target): start_flight_retreat()
	else: target=choose_target()
	if flight_state=="grounded": flight_state="approach"; cooldown=maxf(cooldown,2); landing_goal=Vector3.INF
	var hunter: Vector3=target.position if valid_hunter(target) else home
	var ceiling:=hunter.y+18
	if not valid_hunter(target) and flight_state!="recover":
		flight_nav.steer(home,4,delta,home.y+12)
		flight_motion_speed=position.distance_to(before)/maxf(delta,.001)
		update_flight_visual(); return
	match flight_state:
		"windup":
			flight_left-=delta
			if flight_nav.safe_fraction(position,flight_aim)<.999: start_flight_retreat()
			elif flight_left<=0: flight_state="dive"; flight_left=position.distance_to(flight_aim)/7.4+.35
		"dive":
			var dive_start:=position
			var fraction:=flight_nav.move_safely(position+dive_direction*7.4*delta)
			flight_motion_speed=7.4
			try_dive_hit(dive_start,position)
			flight_left-=delta
			if dive_hit or fraction<.999 or flight_left<=0 or (position-flight_aim).dot(dive_direction)>.6: start_flight_retreat()
		"recover":
			flight_left-=delta
			if flight_nav.steer(retreat_goal,6,delta,ceiling): flight_motion_speed=6
			flight_nav.turn_toward(retreat_goal-position,delta,5)
			if flight_left<=0: flight_state="approach"; cooldown=maxf(cooldown,.8)
		_:
			var away:=position-hunter; away.y=0
			if away.length()<.1: away=Vector3.RIGHT
			var destination:=hunter+away.normalized()*7+Vector3.UP*5
			if flight_nav.steer(destination,5.2,delta,ceiling): flight_motion_speed=5.2
			flight_nav.turn_toward(hunter-position,delta,5)
			if cooldown<=0 and position.distance_to(hunter)<11 and position.y>hunter.y+2:
				begin_dive_warning(target)
	flight_motion_speed=position.distance_to(before)/maxf(delta,.001)
	update_flight_visual()
func begin_dive_warning(hunter: Node3D) -> bool:
	if game.coop.client() or dead or reaction.incapacitated() or reaction.down>0 or not valid_hunter(hunter): return false
	var aim:=hunter.position+Vector3.UP*.3
	if flight_nav.safe_fraction(position,aim)<.999 or not visible_to(hunter.position): return false
	target=hunter; flight_aim=aim; dive_direction=(aim-position).normalized()
	flight_state="windup"; flight_left=1.0; dive_hit=false; flight_motion_speed=0
	flight_nav.turn_toward(dive_direction,1,5); return true
func try_dive_hit(from: Vector3,to: Vector3) -> void:
	if dive_hit or not valid_hunter(target) or game.coop.client(): return
	var chest: Vector3=target.position+Vector3.UP
	var closest:=Geometry3D.get_closest_point_to_segment(chest,from+Vector3.UP,to+Vector3.UP)
	if closest.distance_to(chest)>.85: return
	var ray:=PhysicsRayQueryParameters3D.create(from+Vector3.UP,chest,1); ray.hit_from_inside=true
	if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): return
	dive_hit=true; strike(target,30)
func start_flight_retreat() -> void:
	flight_state="recover"; flight_left=3.2; cooldown=3.2
	var hunter: Vector3=target.position if is_instance_valid(target) else flight_aim
	var away:=position-hunter; away.y=0
	if away.length()<.1: away=Vector3(-dive_direction.x,0,-dive_direction.z)
	if away.length()<.1: away=Vector3.RIGHT
	retreat_goal=position+away.normalized()*12; retreat_goal.y=maxf(position.y,hunter.y+7)
func descend(delta: float) -> void:
	if not landing_goal.is_finite(): landing_goal=flight_nav.landing_point(delta)
	if landing_goal.is_finite() and position.distance_squared_to(landing_goal)>.0001:
		flight_nav.move_safely(position.move_toward(landing_goal,delta*5))
func place_in_clear_air(desired: Vector3) -> bool:
	return species=="angel" and flight_nav.place_in_clear_air(desired)
func update_flight_visual() -> void:
	model.get_child(0).airborne=flight_state!="grounded"
	model.get_child(0).set_motion(flight_motion_speed,false,true,flight_state in ["windup","dive"])
func apply_network_flight(state: String,phase_value: float) -> void:
	flight_state=state; flight_phase=phase_value; update_flight_visual()
func shoot_pepperbox() -> void:
	if species!="devil" or not alerted or dead or game.coop.client() or not game.is_playing() or cooldown>0 or reaction.incapacitated() or reaction.down>0: return
	if not is_instance_valid(target) or game.world.is_mob_excluded(target.position) or position.distance_to(target.position)>35 or not visible_to(target.position): return
	if pepper_rounds==0: pepper_rounds=6
	pepperbox.visible=true
	var origin:=pepperbox.to_global(pepper_muzzle)
	# Check from the actual barrel as well, so it cannot poke through nearby cover.
	var cover:=PhysicsRayQueryParameters3D.create(position+Vector3.UP*1.4,origin,1)
	if not get_world_3d().direct_space_state.intersect_ray(cover).is_empty(): return
	var aim: Vector3=target.position+Vector3.UP
	var spread:=maxf(.08,origin.distance_to(aim)*.08)
	var direction: Vector3=(aim-origin+Vector3(randf_range(-spread,spread),randf_range(-spread,spread),randf_range(-spread,spread))).normalized()
	var bolt=preload("res://scripts/raider_projectile.gd").new()
	bolt.attacker=self; bolt.game=game; bolt.power=30; bolt.spec={"id":"enemy_pepperbox"}
	game.add_child(bolt); bolt.position=origin; bolt.velocity=direction*150
	pepper_rounds-=1; cooldown=PEPPERBOX_RELOAD if pepper_rounds==0 else .60
	game.coop.enemy_muzzle(origin,direction,"pepperbox")
	if game.coop.active: game.coop.send_all("enemy_muzzle",[origin,direction,"pepperbox"])
	game.frighten_wildlife(origin,70)

func damage(amount: float,reward_hunter: bool=false) -> void:
	if dead or game.coop.client(): return
	var was_dead:=dead
	if amount>0 and reward_hunter: alerted=true; marked_peer=game.coop.shooter
	super.damage(amount,reward_hunter)
	if species=="angel" and (dead or reaction.incapacitated() or reaction.down>0):
		flight_state="grounded"; flight_motion_speed=0; update_flight_visual()
	if dead and not was_dead and paid:
		if species=="angel": game.rituals.give(maxi(1,marked_peer),"angel")
		else: game.coop.award(500)

func _process(delta: float) -> void:
	if is_instance_valid(pepperbox): pepperbox.visible=alerted and not dead and not reaction.incapacitated()
	if dead or not game.is_playing() or reaction.incapacitated() or reaction.down>0: return
	if game.coop.client(): flight_phase+=delta
	for i in wings.size():
		var side:=1 if i==0 else -1
		wings[i].rotation.z=side*(.12+sin(flight_phase*5)*(.55 if flight_state=="windup" else .3))
		if flight_state=="dive": wings[i].rotation.z=side*.16
