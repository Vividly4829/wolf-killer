extends SceneTree
var failures:=0
class Hunter extends Node3D:
	var health:=100.0
	var peer_id:=2
	var is_crouching:=false
	func get_noise_level() -> float: return .03
class Weather extends RefCounted:
	func visibility_multiplier() -> float: return 1.0
class World extends Node3D:
	var weather:=Weather.new()
	var wolf_nav=preload("res://scripts/coastal_nav.gd").new()
	func _init() -> void:
		var heights: Array=[]; heights.resize(26*24); heights.fill(0.0)
		var blocked: Array=[]; blocked.resize(26*24); blocked.fill(0)
		for z in range(17): blocked[z*26+8]=1
		wolf_nav.setup({"width":26,"depth":24,"cellSize":1.0,"origin":[0,0],"heights":heights,"blocked":blocked})
		wolf_nav.field(2,2)
	func is_mob_excluded(p: Vector3) -> bool: return p.x>=24
	func is_safe_position(p: Vector3) -> bool: return is_mob_excluded(p)
class Coop extends RefCounted:
	var avatars: Dictionary={}
	var shooter:=1
	var active:=false
	var guest:=false
	func client() -> bool: return guest
	func broadcast_voice(_a: String,_b: Vector3,_c: float,_d: float) -> void: pass
	func enemy_muzzle(_a: Vector3,_b: Vector3) -> void: pass
	func friendly_hit(_peer: int,_amount: float) -> void: pass
class Sounds extends RefCounted:
	var samples: Dictionary={}
	var silent:=true
	func play_at(_a: String,_b: Vector3,_c: float=-12,_d: float=1) -> void: pass
class Effects extends RefCounted:
	func blood_pool(_p: Vector3,_s: float) -> void: pass
class Redirector extends RefCounted:
	func defend_against(enemy: Node3D,delta: float) -> bool:
		enemy.update_ground_path(enemy.position+Vector3.LEFT*2,delta)
		enemy.move_ground_path(3.8,delta)
		return true
class Game extends Node3D:
	var level:=24
	var player:=Hunter.new()
	var world:=World.new()
	var coop:=Coop.new()
	var sounds:=Sounds.new()
	var gore:=Effects.new()
	var health:=100.0
	var wolves: Array=[]
	var guardians: RefCounted
	func _ready() -> void: add_child(player); add_child(world)
	func is_playing() -> bool: return true
	func nodes_in_group(group: String) -> Array: return get_tree().get_nodes_in_group(group)
	func show_notice(_a: String,_b: float=0) -> void: pass
	func receive_gunshot(amount: float) -> void: health-=amount
	func receive_wolf_bite(amount: float,_source: Vector3) -> void: health-=amount
	func frighten_wildlife(_p: Vector3,_r: float) -> void: pass
class DeferredSearch extends RefCounted:
	var finished:=false
	var result:=PackedVector3Array()
	var end:=Vector3(13,0,5)
	func advance() -> void: pass
func _initialize() -> void: call_deferred("run")
func check(ok: bool,message: String) -> void:
	print("PASS " if ok else "FAIL ",message)
	if not ok: failures+=1
func actor(game: Game,kind: String,script: String="campaign_threat") -> Node3D:
	var enemy=load("res://scripts/"+script+".gd").new(); enemy.game=game; enemy.species=kind
	game.add_child(enemy); enemy.set_physics_process(false); enemy.position=Vector3(3,0,20); enemy.home=enemy.position
	return enemy
func wall(game: Game) -> StaticBody3D:
	var body:=StaticBody3D.new(); body.collision_layer=1; game.add_child(body); body.position=Vector3(8,1.5,5)
	var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new(); box.size=Vector3(.3,3,5); shape.shape=box; body.add_child(shape)
	return body
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	game.player.position=Vector3(4,0,20)
	var enemy=actor(game,"raider")
	enemy.position=Vector3(2,0,20)
	enemy.update_ground_path(Vector3(6,0,20),.016)
	check(enemy.search==null and enemy.route.size()==1,"nearby clear corridor starts pursuit without queued A-star")
	enemy.move_ground_path(2.6,.1)
	check(enemy.position.x>2.2 and is_equal_approx(enemy.ground_motion_speed,2.6),"ground animation speed follows actual movement")
	# A finished search must not send an advancing enemy back to its old origin.
	var finished:=DeferredSearch.new(); finished.finished=true; finished.end=Vector3(10,0,20)
	for x in range(3,11): finished.result.append(Vector3(x,0,20))
	enemy.position=Vector3(7,0,20); enemy.search=finished; enemy.route.clear(); enemy._path_recheck=2.0
	enemy.update_ground_path(Vector3(10,0,20),.016); enemy.move_ground_path(2.6,.1)
	check(enemy.position.x>7.2,"completed old-origin route rebases ahead instead of backtracking")
	# An exhausted scheduler must not lose a still-useful pending detour.
	enemy.clear_ground_path(); enemy.position=Vector3(3,0,5)
	var pending:=DeferredSearch.new(); enemy.search=pending
	for tick in 30:
		enemy.update_ground_path(Vector3(13,0,5),.1); enemy.move_ground_path(2.6,.1)
	check(enemy.search==pending and enemy.position==Vector3(3,0,5),"waiting for a budgeted route never triggers false stuck resets")
	enemy.clear_ground_path()
	var entered_wall:=false
	for tick in 600:
		enemy.update_ground_path(Vector3(13,0,5),.05); enemy.move_ground_path(2.6,.05)
		entered_wall=entered_wall or not game.world.wolf_nav.valid(game.world.wolf_nav.at(enemy.position.x,enemy.position.z))
		if enemy.position.distance_to(Vector3(13,0,5))<.15: break
		await process_frame
	check(enemy.position.distance_to(Vector3(13,0,5))<.15 and not entered_wall,"hostile follows completed detour around wall to target")
	# Projection accepts goals up to five metres off-grid; its completed endpoint
	# must not be discarded by the smaller moving-target tolerance.
	enemy.clear_ground_path(); enemy.position=Vector3(3,0,5)
	var off_grid:=Vector3(13,0,27.5)
	var projected: Vector3=game.world.wolf_nav.point(game.world.wolf_nav.nearest_reachable(off_grid.x,off_grid.z,5))
	check(projected.distance_to(off_grid)>4.0 and projected.distance_to(off_grid)<=5.0,"fixture projects off-grid target beyond four metres")
	for tick in 600:
		enemy.update_ground_path(off_grid,.05); enemy.move_ground_path(2.6,.05)
		if enemy.position.distance_to(projected)<.15: break
		await process_frame
	check(enemy.position.distance_to(projected)<.15,"completed detour reaches valid five-metre projected target")
	# A moved target supersedes a result aimed far away from its current position.
	finished=DeferredSearch.new(); finished.finished=true; finished.end=Vector3(22,0,20); finished.result=PackedVector3Array([Vector3(22,0,20)])
	enemy.position=Vector3(7,0,20); enemy.search=finished; enemy._path_recheck=0
	enemy.update_ground_path(Vector3(2,0,20),.016)
	check(enemy.route.size()==1 and enemy.route[0].x==2,"obsolete destination is replaced before following its route")
	# Corner recovery only reacts to attempted blocked movement, never waiting.
	enemy.clear_ground_path(); enemy.position=Vector3(7.45,0,5); enemy.route=PackedVector3Array([Vector3(8,0,5)])
	pending=DeferredSearch.new(); enemy.search=pending
	for tick in 25: enemy.move_ground_path(2.6,.05)
	check(enemy.search==pending and (enemy.route.is_empty() or enemy.route[0]!=Vector3(8,0,5)),"blocked waypoint is abandoned without discarding a useful pending search")
	check(game.world.wolf_nav.valid(game.world.wolf_nav.at(enemy.position.x,enemy.position.z)),"corner recovery stays on walkable cells")
	enemy.update_ground_path(Vector3(24,0,20),.1)
	check(enemy.route.is_empty() and enemy.search==null,"sheltered goal cancels pending pursuit")

	var bear=actor(game,"bear"); bear.target=game.player; bear.goal=game.player.position; bear.alerted=true; bear.memory=game.player.position; bear.think=10; bear.cooldown=2; bear.warning=0
	var prior: Vector3=bear.position; bear._physics_process(.1)
	check(bear.position==prior and bear.ground_motion_speed==0,"bear holds melee spacing instead of walking through hunter")
	var roman=actor(game,"legionary","legionary"); roman.target=game.player; roman.goal=game.player.position; roman.alerted=true; roman.memory=game.player.position; roman.think=10; roman.cooldown=2; roman.warning=1
	roman.route=PackedVector3Array([game.player.position]); roman._physics_process(.1)
	check(roman.ground_motion_speed==0 and roman.model.get_child(0).motion==0,"warning pose stays planted even when a path exists")
	var musket=actor(game,"musketeer","musketeer"); musket.position=Vector3(6,0,5); musket.target=game.player
	game.player.position=Vector3(12,0,5)
	var cover:=wall(game); await physics_frame; await physics_frame
	check(musket.formation_goal(game.player.position)==game.player.position,"musketeer pursues around cover instead of holding an obstructed firing line")
	var hp: float=game.health; bear.position=Vector3(6,0,5); bear.strike(game.player,36)
	check(game.health==hp,"direct melee request cannot hit through cover")
	var projectile=preload("res://scripts/raider_projectile.gd").new(); projectile.game=game; projectile.attacker=musket; projectile.power=10
	game.add_child(projectile); projectile.set_physics_process(false); projectile.position=Vector3(10,1,5); projectile.velocity=Vector3.RIGHT*100
	musket.dead=true
	projectile._physics_process(.02)
	check(game.health==hp-30 and projectile.is_queued_for_deletion(),"released projectile still hits after shooter dies behind cover")
	musket.dead=false; game.health=100
	var replica_bolt=preload("res://scripts/raider_projectile.gd").new(); replica_bolt.game=game; replica_bolt.attacker=musket; replica_bolt.power=10
	game.add_child(replica_bolt); replica_bolt.set_physics_process(false); replica_bolt.position=Vector3(10,1,5); replica_bolt.velocity=Vector3.RIGHT*100
	game.coop.guest=true; replica_bolt._physics_process(.02)
	check(game.health==100 and replica_bolt.position==Vector3(10,1,5),"replica projectile cannot simulate a second impact")
	game.coop.guest=false; replica_bolt.queue_free()
	cover.queue_free(); await physics_frame; await physics_frame
	check(musket.formation_goal(game.player.position)!=game.player.position,"musketeer resumes firing formation after line of sight returns")
	game.health=0; check(not musket.combat_target_valid(game.player),"dead hunter is not a combat target")
	game.health=100; game.coop.guest=true
	var projectile_count:=game.nodes_in_group("enemy_bolts").size()
	for unit in [enemy,musket,roman]:
		unit.target=game.player; unit.cooldown=0; unit.shoot(); unit.strike(game.player,30)
	check(game.health==100 and game.nodes_in_group("enemy_bolts").size()==projectile_count,"replica attack methods cannot create damage or projectiles")
	for kind in ["pumpkin_man","creeper"]:
		var unit=actor(game,kind,"pumpkin_man" if kind=="pumpkin_man" else "creeper_enemy")
		check(not (unit.begin_rush_warning(game.player) if kind=="pumpkin_man" else unit.begin_fuse(game.player)),kind+" cannot start attack on client")
	game.coop.guest=false
	for kind in ["pumpkin_man","creeper"]:
		game.player.position=Vector3(10,0,20)
		var unit=actor(game,kind,"pumpkin_man" if kind=="pumpkin_man" else "creeper_enemy")
		unit.cooldown=10; unit.warning=0
		unit._physics_process(.1)
		check(unit.position.x>3.1 and unit.current_motion_speed>0,kind+" follows shared pursuit on real navigation")
		game.player.position=Vector3(24,0,20); unit._physics_process(.1)
		check(unit.route.is_empty() and unit.search==null and unit.current_motion_speed==0,kind+" clears pursuit immediately when hunter shelters")
		game.guardians=Redirector.new(); unit._physics_process(.1)
		check(unit.current_motion_speed>0 and is_equal_approx(unit.current_motion_speed,unit.model.get_child(0).motion),kind+" keeps visible movement while guardian redirects and cancels attack")
		game.guardians=null
	game.queue_free(); await process_frame
	print("GROUND_COMBAT_AI failures=",failures); quit(1 if failures else 0)
