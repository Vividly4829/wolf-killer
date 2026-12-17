extends Node3D
## Small host-owned cabin companions. Mount controls remain inert for old RPCs.
const CAT_NAMES := ["Tijgertje", "Sirius"]
const CAT_HEALTH := 150.0
const GUARD_RADIUS := 32.0
const LEASH_RADIUS := 42.0
const SWIPE_DAMAGE := 32.0
const BODY_RADIUS := .16
const BODY_HEIGHT := .56
const SWIPE_RANGE := 1.1
const Model = preload("res://scripts/guardian_cat_model.gd")
var game: Node3D
var cats: Array[Dictionary] = []
var elapsed := 0.0
var send_left := 0.0
func local_id() -> int: return game.coop.peer_id() if game.coop.active else 1
func hunter(peer: int) -> Node3D: return game.player if peer==1 else game.coop.avatars.get(peer)
func occupied(_peer: int) -> int: return -1
func home_point(index: int) -> Vector3:
	var anchor: Vector3=game.world.exterior_rally_point
	for radius in [4.0,7.0,10.0,14.0]:
		for step in 16:
			var p: Vector3=anchor+Vector3(cos((step+index*8)*TAU/16),0,sin((step+index*8)*TAU/16))*radius
			var cell: int=game.world.wolf_nav.nearest(p.x,p.z,1.5)
			if cell<0 or game.world.wolf_nav.distances[cell]<0: continue
			p=game.world.wolf_nav.point(cell)
			if cats.any(func(cat): return cat.home.distance_to(p)<3.2): continue
			if outside_buildings(p) and p.y>.15 and body_clear(p): return p
	return anchor
func outside_buildings(point: Vector3) -> bool:
	var p:=Vector2(point.x,point.z)
	for cabin in game.world.services.cabins:
		if Geometry2D.is_point_in_polygon(p,cabin.outline): return false
		for i in cabin.outline.size():
			if Geometry2D.get_closest_point_to_segment(p,cabin.outline[i],cabin.outline[(i+1)%cabin.outline.size()]).distance_to(p)<1.5: return false
	return true
func body_clear(point: Vector3) -> bool:
	var shape:=CapsuleShape3D.new(); shape.radius=BODY_RADIUS; shape.height=BODY_HEIGHT
	var query:=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=1
	query.transform=Transform3D(Basis.IDENTITY,Vector3(point.x,body_floor(point)+BODY_HEIGHT*.5+.03,point.z))
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
func supported_point(point: Vector3) -> Vector3:
	# Sparse deck/terrain seams can interpolate below the collision surface.
	# Only a real upward-facing floor within the allowed nav step may lift feet;
	# walls and higher roofs never become an escape from body collision.
	var ray:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.69,point-Vector3.UP*.08,1)
	ray.hit_from_inside=true
	var hit: Dictionary=get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.normal.y>.25 and hit.position.y>=point.y and hit.position.y-point.y<=.68:
		point.y=hit.position.y
	return point
func body_floor(point: Vector3) -> float:
	var floor_height:=point.y
	# A capsule needs clearance over the uphill side of its small footprint,
	# not just the sampled centre. This preserves steep, walkable landings.
	for offset: Vector3 in [Vector3.ZERO,Vector3.RIGHT*BODY_RADIUS,Vector3.LEFT*BODY_RADIUS,Vector3.FORWARD*BODY_RADIUS,Vector3.BACK*BODY_RADIUS]:
		floor_height=maxf(floor_height,supported_point(point+offset).y)
	return floor_height
func clear() -> void:
	for cat in cats: cat.node.queue_free()
	cats.clear()
func reset_round() -> void:
	if game.coop.client(): return
	release_all()
	clear()
	if game.level<10:
		if game.coop.active: game.coop.send_all("cat_state",[[]])
		return
	for i in 2:
		var hp: float=CAT_HEALTH
		add_cat(i,home_point(i),hp)
	if game.coop.active: game.coop.send_all("cat_state",[snapshot()])
func add_cat(index: int,p: Vector3,hp: float) -> void:
	var model:=Model.new(); model.variant=index; add_child(model); model.position=p
	cats.append({"jump":0.0,"vertical":0.0,"name":CAT_NAMES[index],"node":model,"p":p,"home":p,"yaw":0.0,"hp":hp,"max_hp":hp,"rider":0,"axis":Vector2.ZERO,"heading":0.0,"input_at":-1.0,"speed":0.0,"cooldown":0.0,"target":null,"think":0.0,"search":null,"route":PackedVector3Array(),"route_at":0.0,"blocked":0.0,"swipe":0.0})
func hostile(enemy: Node3D) -> bool:
	if not is_instance_valid(enemy) or enemy.is_queued_for_deletion() or enemy.get("dead")==true or game.free_play: return false
	var reaction: Variant=enemy.get("reaction")
	if enemy.has_meta("ritual_owner") or (is_instance_valid(reaction) and reaction.incapacitated()): return false
	if enemy is IslandWolf: return true
	var species: String=str(enemy.get("species"))
	if species in ["deer","moose"]: return float(enemy.get("defensive_left"))>0
	if species in ["bear","armoured_polar_bear","devil"]: return enemy.get("alerted")==true
	return species in ["wererabbit","raider","legionary","musketeer","confederate","nazi","angel","sinterklaas","piet","santa","zombie","troll","pumpkin_man","gringe","snowman","headless_horseman","creeper"]
func candidates() -> Array:
	return game.wolves+game.nodes_in_group("campaign_threats")+game.nodes_in_group("wildlife")
func clear_sight(a: Vector3,b: Vector3,from_height: float=1.0,to_height: float=1.0) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a+Vector3.UP*from_height,b+Vector3.UP*to_height,1)).is_empty()
func nearby(p: Vector3) -> int:
	var found := -1; var distance := 3.4
	for i in cats.size():
		var cat:=cats[i]; var d: float=p.distance_to(cat.p)
		if cat.hp>0 and d<distance and clear_sight(p,cat.p): found=i; distance=d
	return found
func prompt() -> String:
	var i:=nearby(game.player.position)
	return "%s / %d HP"%[cats[i].name,ceili(cats[i].hp)] if i>=0 else ""
func interact() -> bool: return false
func request(_peer: int) -> bool: return false
func dismount(cat: Dictionary) -> void:
	cat.rider=0; cat.axis=Vector2.ZERO; cat.input_at=-1.0
func settle_rider(_point: Vector3) -> void:
	# Ignore stale cat-exit packets from earlier builds; cats never move players.
	pass
func release_all() -> void:
	for cat in cats: dismount(cat)
	place_riders()
func control(_peer: int,_axis: Vector2,_heading: float) -> void: pass
func local_control(_axis: Vector2,_heading: float,_delta: float) -> void: pass
func place_riders() -> void:
	for avatar in game.coop.avatars.values(): avatar.set_meta("cat_riding",false)
func step_clear(from: Vector3,to: Vector3) -> bool:
	if game.world.is_mob_excluded(to) or not body_clear(to): return false
	if from.distance_squared_to(to)<.000001: return true
	var shape:=CapsuleShape3D.new(); shape.radius=BODY_RADIUS; shape.height=BODY_HEIGHT
	var query:=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=1
	# Lift the short horizontal sweep to the higher sampled foot height so
	# walkable steps do not behave like full-height walls for a small cat.
	var floor_height:=maxf(body_floor(from),body_floor(to))
	query.transform=Transform3D(Basis.IDENTITY,Vector3(from.x,floor_height+BODY_HEIGHT*.5+.03,from.z))
	query.motion=Vector3(to.x-from.x,0,to.z-from.z)
	var sweep: PackedFloat32Array=get_world_3d().direct_space_state.cast_motion(query)
	return sweep.is_empty() or sweep[0]>=.999
func recover_cat(cat: Dictionary) -> void:
	var nav=game.world.wolf_nav
	var recovered: Vector3=supported_point(nav.recover_position(cat.p))
	if recovered.is_equal_approx(cat.p) and body_clear(cat.p): return
	if game.world.is_mob_excluded(recovered) or not body_clear(recovered):
		recovered=cat.p
		for radius in [.75,1.5,3.0]:
			for i in 12:
				var probe: Vector3=cat.p+Vector3(cos(i*TAU/12),0,sin(i*TAU/12))*radius
				var cell: int=nav.nearest_reachable(probe.x,probe.z,.6)
				if cell<0: continue
				var point: Vector3=nav.point(cell)
				if not game.world.is_mob_excluded(point) and body_clear(point): recovered=point; break
			if not recovered.is_equal_approx(cat.p): break
	if recovered.is_equal_approx(cat.p): return
	cat.p=recovered; cat.route.clear(); cat.search=null; cat.route_at=0; cat.think=0; cat.blocked=0
func move_cat(cat: Dictionary,direction: Vector3,speed: float,delta: float) -> void:
	var before: Vector3=cat.p
	direction.y=0; direction=direction.normalized()
	var movement:=direction*minf(speed*delta,.35)
	var next: Vector3=supported_point(game.world.wolf_nav.move_position(cat.p,movement.x,movement.z))
	if step_clear(cat.p,next): cat.p=next
	elif cat.rider==0:
		# Slide around trunks/rocks that are narrower in the sampled wolf grid.
		for angle in [.55,-.55,1.0,-1.0,1.5,-1.5]:
			var slide:=movement.rotated(Vector3.UP,angle)
			var alternate: Vector3=supported_point(game.world.wolf_nav.move_position(cat.p,slide.x,slide.z))
			if alternate.distance_to(cat.p)>.001 and step_clear(cat.p,alternate): cat.p=alternate; break
	cat.speed=Vector2(cat.p.x-before.x,cat.p.z-before.z).length()/maxf(.001,delta)
	cat.blocked=float(cat.blocked)+delta if direction.length_squared()>.01 and cat.speed<.05 else 0.0
	if cat.blocked>1.4:
		cat.route.clear(); cat.think=0; cat.blocked=0
		if not cat.search: cat.route_at=0
	if direction.length_squared()>.01: cat.yaw=lerp_angle(cat.yaw,atan2(direction.x,direction.z),minf(1,delta*7))
func route_direction(cat: Dictionary,goal: Vector3) -> Vector3:
	var nav=game.world.wolf_nav
	if preload("res://scripts/animal_route.gd").corridor_clear(nav,cat.p,goal):
		cat.route.clear(); cat.search=null; return (goal-cat.p).normalized()
	if cat.search:
		cat.search.advance()
		if cat.search.finished:
			if cat.search.end.distance_to(goal)<4:
				cat.route=cat.search.result
				var far:=0
				for i in range(1,mini(cat.route.size(),32)):
					if preload("res://scripts/animal_route.gd").corridor_clear(nav,cat.p,cat.route[i]): far=i
				if far>0: cat.route=cat.route.slice(far)
			else: cat.route_at=elapsed
			cat.search=null
	if elapsed>=cat.route_at and not cat.search:
		cat.route_at=elapsed+1.0
		cat.search=preload("res://scripts/route_search.gd").new(); cat.search.start(nav,cat.p,goal)
	while not cat.route.is_empty() and Vector2(cat.p.x-cat.route[0].x,cat.p.z-cat.route[0].z).length()<.35: cat.route.remove_at(0)
	if cat.route.is_empty(): return Vector3.ZERO
	var direction: Vector3=cat.route[0]-cat.p; direction.y=0; return direction.normalized()
func hurt(cat: Dictionary,amount: float) -> void:
	if game.coop.client() or cat.hp<=0: return
	cat.hp=maxf(0,cat.hp-amount)
	game.gore.blood_burst(cat.p+Vector3.UP*.3,Vector3.UP,.4)
	if cat.hp<=0:
		dismount(cat); cat.node.fallen=true; cat.target=null
		game.show_notice("%s has fallen. They return next round."%cat.name,5)
func defend_against(enemy: Node3D,delta: float) -> bool:
	# Called by enemy AI after death/incapacitation checks; replaces its attack,
	# rather than dealing a second invisible attack on top of the normal one.
	if game.coop.client() or not hostile(enemy): return false
	var reaction: Variant=enemy.get("reaction")
	if is_instance_valid(reaction) and reaction.down>0: return false
	# Authored flight, charge and fuse states must keep advancing; a nearby cat
	# cannot replace them with the generic ground-enemy retaliation below.
	var flight: Variant=enemy.get("flight_state")
	var windup: Variant=enemy.get("attack_windup")
	var rush: Variant=enemy.get("rush_left")
	if str(enemy.get("species")) in ["santa","angel","crow"] and flight!=null and str(flight)!="grounded": return false
	if (windup!=null and float(windup)>0) or (rush!=null and float(rush)>0) or str(enemy.get("creeper_state"))=="fusing": return false
	var nearest := -1; var distance := 5.0
	for i in cats.size():
		var cat:=cats[i]
		if cat.hp<=0 or cat.p.distance_to(cat.home)>LEASH_RADIUS or absf(enemy.position.y-cat.p.y)>1.5: continue
		var d: float=enemy.position.distance_to(cat.p)
		if d<distance and clear_sight(enemy.position,cat.p,1.0,.35): distance=d; nearest=i
	if nearest<0: return false
	var cat:=cats[nearest]
	if enemy is IslandWolf and enemy.behavior=="maul": return false
	var before:=enemy.position
	var offset: Vector3=cat.p-enemy.position; offset.y=0
	if distance>1.2:
		var step:=offset.normalized()*delta*3.8
		if enemy is IslandWolf: enemy.position=enemy._move_scaled(step.x,step.z)
		elif enemy.has_method("update_ground_path") and enemy.has_method("move_ground_path"):
			enemy.update_ground_path(cat.p,delta); enemy.move_ground_path(3.8,delta)
		else: enemy.position=game.world.wolf_nav.move_position(enemy.position,step.x,step.z)
	else:
		var cooldown: float=float(enemy.get_meta("cat_attack_left",0))-delta
		if cooldown<=0:
			var damage: float=enemy.bite_damage if enemy is IslandWolf else (36.0 if str(enemy.get("species")) in ["bear","armoured_polar_bear","moose"] else 24.0)
			hurt(cat,damage); cooldown=1.5
		enemy.set_meta("cat_attack_left",cooldown)
	var velocity: Vector3=(enemy.position-before)/maxf(.001,delta)
	var speed:=Vector2(velocity.x,velocity.z).length()
	for key in ["velocity","_velocity"]:
		if enemy.get(key)!=null: enemy.set(key,velocity)
	for key in ["current_motion_speed","ground_motion_speed"]:
		if enemy.get(key)!=null: enemy.set(key,speed)
	enemy.rotation.y=lerp_angle(enemy.rotation.y,atan2(offset.x,offset.z),delta*6)
	if enemy is IslandWolf:
		enemy.alerted=true; enemy._animate(speed,distance<=1.2); enemy._growl()
	else:
		if enemy.has_method("update_animation"): enemy.update_animation(speed)
		elif enemy.has_method("update_motion"): enemy.update_motion()
		elif enemy.has_method("update_visual"): enemy.update_visual()
		elif enemy.get("model")!=null and enemy.model.get_child_count()>0 and enemy.model.get_child(0).has_method("set_motion"):
			enemy.model.get_child(0).set_motion(speed,false,true,distance<=1.2)
		if str(enemy.get("species")) in ["bear","armoured_polar_bear"] and float(enemy.get("voice_left"))<=0: enemy.bear_voice()
	return true
func _physics_process(delta: float) -> void:
	elapsed+=delta
	if game.coop.client():
		for cat in cats:
			cat.node.position=cat.node.position.lerp(cat.p+Vector3.UP*float(cat.get("jump",0)),minf(1,delta*18)); cat.node.rotation.y=lerp_angle(cat.node.rotation.y,cat.yaw,minf(1,delta*18))
		place_riders(); return
	if not game.is_playing(): return
	for cat in cats:
		cat.cooldown=maxf(0,cat.cooldown-delta); cat.swipe=maxf(0,cat.swipe-delta); cat.speed=0.0
		if cat.hp<=0: cat.node.fallen=true; continue
		cat.rider=0
		recover_cat(cat)
		cat.think-=delta
		if cat.think<=0:
			var old_target: Variant=cat.target
			cat.think=.35; cat.target=null; var best:=GUARD_RADIUS
			if cat.p.distance_to(cat.home)<LEASH_RADIUS:
				for enemy in candidates():
					if not hostile(enemy) or enemy.position.distance_to(cat.home)>GUARD_RADIUS or absf(enemy.position.y-cat.p.y)>1.5 or game.world.is_mob_excluded(enemy.position): continue
					var d: float=cat.p.distance_to(enemy.position)
					if d<best and clear_sight(cat.p,enemy.position,.35,.6): best=d; cat.target=enemy
			if old_target!=cat.target: cat.route.clear(); cat.search=null; cat.route_at=0
		var target: Node3D=cat.target if is_instance_valid(cat.target) else null
		if not is_instance_valid(target) or not hostile(target) or cat.p.distance_to(cat.home)>LEASH_RADIUS or absf(target.position.y-cat.p.y)>1.5 or game.world.is_mob_excluded(target.position): cat.target=null; target=null
		var goal: Vector3=target.position if target else cat.home
		var distance: float=cat.p.distance_to(goal)
		if distance>(.85 if target else .6): move_cat(cat,route_direction(cat,goal),5.2 if target else 2.6,delta)
		if target and distance<=SWIPE_RANGE and absf(goal.y-cat.p.y)<1.5 and cat.cooldown<=0 and clear_sight(cat.p,goal,.35,.6):
			cat.yaw=lerp_angle(cat.yaw,atan2(goal.x-cat.p.x,goal.z-cat.p.z),minf(1,delta*8))
			swipe(cat,target)
		cat.vertical-=18.0*delta
		cat.jump=maxf(0,cat.jump+cat.vertical*delta)
		if cat.jump<=0: cat.vertical=0.0
		cat.node.airborne=cat.jump>.05
		cat.node.position=cat.p+Vector3.UP*cat.jump; cat.node.rotation.y=cat.yaw; cat.node.moving=cat.speed
	place_riders()
func swipe(cat: Dictionary,target: Node3D) -> void:
	if game.coop.client() or cat.hp<=0 or cat.cooldown>0 or not hostile(target): return
	cat.cooldown=1.1; cat.swipe=.38; cat.node.attacking=.38
	game.kill_board.mark(target,"GUARDIAN CAT",1)
	if target is IslandWolf: target.damage(SWIPE_DAMAGE)
	else: target.damage(SWIPE_DAMAGE,true)
	game.gore.blood_burst(target.position+Vector3.UP,(target.position-cat.p).normalized(),.6)
func snapshot() -> Array:
	var result: Array=[]
	for cat in cats: result.append({"jump":0.0,"p":cat.p,"home":cat.home,"yaw":cat.yaw,"hp":cat.hp,"max_hp":cat.max_hp,"rider":0,"speed":cat.speed,"swipe":cat.swipe})
	return result
func apply_snapshot(data: Array) -> void:
	if not game.coop.client(): return
	if cats.size()!=mini(2,data.size()):
		clear()
		for i in mini(2,data.size()): add_cat(i,data[i].p,data[i].max_hp)
	for i in cats.size():
		for key in ["p","home","yaw","hp","max_hp","speed","swipe"]: cats[i][key]=data[i][key]
		cats[i].rider=0; cats[i].jump=0.0; cats[i].vertical=0.0
		cats[i].node.airborne=false
		cats[i].node.fallen=cats[i].hp<=0; cats[i].node.moving=cats[i].speed; cats[i].node.attacking=cats[i].swipe
	place_riders()
func jump_local() -> void: pass
func jump_rider(_peer: int) -> void: pass
