extends SceneTree
var failures:=0
class Hunter extends Node3D:
	var health:=100.0
	var peer_id:=2
class Weather extends RefCounted:
	func visibility_multiplier() -> float: return 1.0
class Nav extends RefCounted:
	func recover_position(p: Vector3) -> Vector3: return p
	func move_position(p: Vector3,dx: float,dz: float) -> Vector3: return p+Vector3(dx,0,dz)
	func vegetation_factor(_p: Vector3) -> float: return 1.0
	func nearest(_x: float,_z: float,_r: float) -> int: return 0
	func nearest_reachable(_x: float,_z: float,_r: float) -> int: return 0
	func point(_cell: int) -> Vector3: return Vector3.ZERO
class World extends Node3D:
	var weather:=Weather.new()
	var wolf_nav:=Nav.new()
	func is_mob_excluded(p: Vector3) -> bool: return p.x>70
	func is_safe_position(p: Vector3) -> bool: return p.x>70
class Coop extends RefCounted:
	var avatars: Dictionary={}
	var shooter:=1
	var active:=false
	var guest:=false
	var money:=0
	var discoveries:=0
	func client() -> bool: return guest
	func award(amount: int) -> void: money+=amount
	func broadcast_seasonal_discovery(_id: int,_species: String,_position: Vector3) -> void: discoveries+=1
	func broadcast_voice(_kind: String,_point: Vector3,_volume: float,_pitch: float) -> void: pass
	func friendly_hit(peer_id: int,amount: float) -> void: avatars[peer_id].health-=amount
class Sounds extends RefCounted:
	var samples: Dictionary={}
	func play_at(_kind: String,_point: Vector3,_volume: float=-12,_pitch: float=1) -> void: pass
class Effects extends RefCounted:
	var kills:=0
	func blood_burst(_point: Vector3,_direction: Vector3,_amount: float) -> void: pass
	func blood_pool(_point: Vector3,_size: float) -> void: pass
	func killed(animal: Node3D,amount: int) -> void:
		kills+=1
		animal.game.coop.award(amount)
	func animal_killed(_animal: Node3D,_paid: bool) -> void: kills+=1
class Game extends Node3D:
	var player:=Hunter.new()
	var world:=World.new()
	var coop:=Coop.new()
	var sounds:=Sounds.new()
	var gore:=Effects.new()
	var kill_board:=Effects.new()
	var campaign:=Effects.new()
	var health:=10000.0
	var playing:=true
	func _ready() -> void: add_child(player); add_child(world)
	func is_playing() -> bool: return playing
	func nodes_in_group(group: String) -> Array: return get_tree().get_nodes_in_group(group)
	func receive_gunshot(amount: float) -> void: health-=amount
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func wall(parent: Node3D,p: Vector3,size: Vector3) -> StaticBody3D:
	var body:=StaticBody3D.new(); body.collision_layer=1; body.collision_mask=0; parent.add_child(body); body.position=p
	var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new(); box.size=size; shape.shape=box; body.add_child(shape); return body
func flyer(game: Node3D,kind: String,p: Vector3) -> Node3D:
	var script=preload("res://scripts/crow_enemy.gd") if kind=="crow" else preload("res://scripts/supernatural_actor.gd") if kind=="angel" else preload("res://scripts/seasonal_enemy.gd")
	var actor=script.new(); actor.game=game; actor.species=kind; game.add_child(actor)
	actor.position=p; actor.home=Vector3(0,0,-12); actor.cooldown=0; actor.warning=0; actor.alerted=true
	actor.set_physics_process(false); return actor
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	wall(game,Vector3(0,-.5,0),Vector3(150,1,150))
	await physics_frame; await physics_frame
	for kind in ["crow","angel","santa"]:
		var actor=flyer(game,kind,Vector3(0,7 if kind!="santa" else 13,-9 if kind!="santa" else -14))
		var attacks:=0; var retreats:=0; var reengagements:=0; var retreat_distance:=0.0; var retreat_time:=0.0
		var retreat_increased:=true; var retreat_timed:=true; var transitions: Array[String]=[]
		var old_state: String=actor.flight_state; var hp: float=game.health
		for tick in 1600:
			actor._physics_process(.05)
			var state: String=actor.flight_state
			if state!=old_state:
				transitions.append(state)
				if state in ["dive","attack"]: attacks+=1
				if state=="recover":
					retreats+=1; retreat_distance=actor.position.distance_to(game.player.position); retreat_time=0
				if old_state=="recover" and state in ["orbit","approach"]:
					reengagements+=1
					retreat_increased=retreat_increased and actor.position.distance_to(game.player.position)>retreat_distance+1.5
					retreat_timed=retreat_timed and retreat_time>=(2.1 if kind=="crow" else 3.1 if kind=="angel" else 4.1)
				old_state=state
			if state=="recover": retreat_time+=.05
			if reengagements>=3: break
		print(kind," flight transitions ",transitions)
		check(attacks>=3 and retreats>=3 and reengagements>=3,kind+" completes three warning attack retreat reengagement cycles")
		check(retreat_increased and retreat_timed,kind+" actively backs away for a full recovery interval")
		check(game.health<hp if kind!="santa" else game.nodes_in_group("enemy_bolts").size()>=3,kind+" attacks actually connect or release aimed presents")
		if kind=="santa": check(game.coop.discoveries==1,"Santa discovery cue triggers once across repeated attacks")
		actor.position=Vector3(0,7,-8); actor.target=game.player
		if kind in ["crow","angel"]: actor.begin_dive_warning(game.player)
		else: actor.flight_state="windup"; actor.flight_left=1
		var prior: Vector3=actor.position; game.player.position.x=75; hp=game.health
		actor._physics_process(.05)
		check(actor.flight_state=="recover" and game.health==hp,kind+" cancels committed attack when hunter enters shelter")
		game.player.position=Vector3.ZERO
		game.coop.guest=true; prior=actor.position; actor._physics_process(3)
		check(actor.position==prior and game.health==hp,kind+" replica never runs flight combat")
		game.coop.guest=false
		actor.health=actor.max_health*.06; prior=actor.position; actor._physics_process(.3)
		check(actor.flight_state=="grounded" and actor.position.y<prior.y,kind+" incapacitation cancels attacks and descends safely")
		actor.queue_free(); await process_frame
		for bolt in game.nodes_in_group("enemy_bolts"): bolt.queue_free()
		await process_frame
	for pace in [6.075,11.5,20.6]:
		for dodge in [false,true]:
			game.player.position=Vector3.ZERO
			var attacker=flyer(game,"angel",Vector3(0,6,-24))
			var hp: float=game.health
			var signaled:=false
			for step in 1200:
				if attacker.aim_locked: signaled=true
				var direction:=Vector3.RIGHT if dodge and signaled else Vector3.BACK
				game.player.position+=direction*float(pace)/60.0
				attacker._physics_process(1./60)
				if attacker.flight_state=="recover": break
			print("Angel trial ",pace," dodge ",dodge," damage ",hp-game.health)
			check(signaled and attacker.flight_state=="recover","Angel catches sprint and commits to a dive")
			check(hp-game.health==(0.0 if dodge else 195.0),"Locked dive hits straight sprint once and misses sidestep")
			attacker.queue_free()
			await process_frame
	game.player.position=Vector3.ZERO
	var zombie=flyer(game,"zombie",Vector3.ZERO)
	game.player.position=Vector3(0,0,120)
	check(zombie.choose_target()==null,"alerted seasonal ground mob cannot track a distant unseen hunter forever")
	game.player.position=Vector3(0,0,4)
	var blind:=wall(game,Vector3(0,1.5,2),Vector3(6,3,.2))
	await physics_frame; await physics_frame
	check(zombie.choose_target()==null,"solid cover removes exact hidden target coordinates from seasonal pursuit")
	blind.queue_free(); zombie.queue_free(); game.player.position=Vector3.ZERO
	await physics_frame; await physics_frame
	var santa=flyer(game,"santa",Vector3(0,10,-8))
	santa.target=game.player; santa.throw_present()
	var gift=game.nodes_in_group("enemy_bolts")[0]; gift.set_physics_process(false)
	gift.position=Vector3(0,1,-1); gift.velocity=Vector3.BACK*8
	var shot_hp: float=game.health
	santa.dead=true
	blind=wall(game,Vector3(0,4,-5),Vector3(10,8,.2))
	await physics_frame; await physics_frame
	gift._physics_process(.2)
	check(game.health==shot_hp-48,"released present can hit after Santa dies behind different cover")
	gift=preload("res://scripts/present_projectile.gd").new(); gift.attacker=santa; gift.game=game; gift.power=16
	game.add_child(gift); gift.set_physics_process(false); gift.position=Vector3(75,1,-1); gift.velocity=Vector3.BACK*8
	game.player.position=Vector3(75,0,0); shot_hp=game.health; gift._physics_process(.2)
	check(game.health==shot_hp,"released presents respect the complete house and tower exclusion")
	gift.queue_free(); santa.dead=false; game.player.position=Vector3.ZERO; blind.queue_free()
	await physics_frame; await physics_frame
	var roof:=wall(game,Vector3(0,11,-8),Vector3(8,3,8))
	await physics_frame; await physics_frame
	check(santa.place_in_clear_air(Vector3(0,10,-8)) and santa.position.y>=14,"Santa placement checks entire sleigh and clears an occupied roof")
	var prior: Vector3=santa.position
	check(santa.flight_nav.move_safely(Vector3(0,0,-8))<1 and santa.position.y>12,"full sleigh sweep blocks descent through a roof")
	roof.queue_free(); await physics_frame; await physics_frame
	var angel=flyer(game,"angel",Vector3(0,5,-8))
	var wall_body:=wall(game,Vector3(0,5,-3),Vector3(12,10,.2))
	await physics_frame; await physics_frame
	check(not angel.begin_dive_warning(game.player),"angel refuses a dive through a wall")
	var ceiling:=wall(game,Vector3(0,7.5,-6),Vector3(12,.2,8))
	await physics_frame; await physics_frame
	prior=angel.position
	for i in 200: angel.flight_nav.steer(Vector3(0,5,3),5,.05,12)
	print("detour end ",angel.position)
	check(angel.position.z>0 and angel.flight_nav.clear_at(angel.position),"flight detour escapes a wall beneath a ceiling instead of rising through it")
	check(angel.position.y<=12.01,"obstacle detours honor bounded flight altitude")
	wall_body.queue_free(); ceiling.queue_free(); await physics_frame; await physics_frame
	angel.position=Vector3(0,30,-8)
	wall_body=wall(game,Vector3(0,25,-6.8),Vector3(12,40,.2))
	await physics_frame; await physics_frame
	var bounded:=true
	for i in 30:
		prior=angel.position; angel.flight_nav.steer(Vector3(0,30,3),5,.1,12)
		bounded=bounded and angel.position.distance_to(prior)<=.501
	check(bounded,"starting above altitude cap never causes an oversized downward movement")
	wall_body.queue_free(); await physics_frame; await physics_frame
	game.player.position=Vector3(75,0,0)
	santa.position=Vector3(20,15,-5); santa.home=Vector3(20,0,-12); santa.flight_state="approach"
	wall_body=wall(game,Vector3(20,14,-10),Vector3(10,28,.2))
	await physics_frame; await physics_frame
	var maximum_y: float=santa.position.y
	for i in 300:
		santa._physics_process(.1); maximum_y=maxf(maximum_y,santa.position.y)
	check(maximum_y<=santa.home.y+santa.flight_height+10.01,"targetless blocked Santa cannot raise its own altitude ceiling indefinitely")
	game.queue_free(); await process_frame; await process_frame
	print("FLYING AI failures=",failures); quit(1 if failures else 0)
