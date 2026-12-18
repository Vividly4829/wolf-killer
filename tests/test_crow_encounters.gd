extends SceneTree
var failures:=0
class Hunter extends Node3D:
	var health:=100.0
class Weather extends RefCounted:
	func visibility_multiplier() -> float: return 1.0
class Nav extends RefCounted:
	func nearest(_x: float,_z: float,_radius: float) -> int: return 0
	func nearest_reachable(_x: float,_z: float,_radius: float) -> int: return 0
	func point(_cell: int) -> Vector3: return Vector3.ZERO
class World extends Node3D:
	var weather:=Weather.new()
	var wolf_nav:=Nav.new()
	func is_safe_position(p: Vector3) -> bool: return p.x>80
	func is_mob_excluded(p: Vector3) -> bool: return p.x>70
class Coop extends RefCounted:
	var avatars: Dictionary={}
	var shooter:=1
	var active:=false
	var guest:=false
	func client() -> bool: return guest
	func award(_amount: int) -> void: pass
	func broadcast_voice(_kind: String,_point: Vector3,_volume: float,_pitch: float) -> void: pass
class Sounds extends RefCounted:
	var samples: Dictionary={}
	func play_at(_kind: String,_point: Vector3,_volume: float=-12,_pitch: float=1) -> void: pass
class Effects extends RefCounted:
	func blood_burst(_point: Vector3,_direction: Vector3,_amount: float) -> void: pass
	func blood_pool(_point: Vector3,_size: float) -> void: pass
	func killed(_animal: Node3D,_amount: int) -> void: pass
	func animal_killed(_animal: Node3D,_paid: bool) -> void: pass
class Game extends Node3D:
	var player:=Hunter.new()
	var world:=World.new()
	var coop:=Coop.new()
	var sounds:=Sounds.new()
	var gore:=Effects.new()
	var kill_board:=Effects.new()
	var campaign:=Effects.new()
	var health:=100.0
	func _ready() -> void: add_child(player); add_child(world)
	func is_playing() -> bool: return true
	func nodes_in_group(group: String) -> Array: return get_tree().get_nodes_in_group(group)
	func receive_gunshot(amount: float) -> void: health-=amount
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func wall(parent: Node3D,p: Vector3,size: Vector3) -> StaticBody3D:
	var body:=StaticBody3D.new(); body.collision_layer=1; body.collision_mask=0; parent.add_child(body); body.position=p
	var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new(); box.size=size; shape.shape=box; body.add_child(shape); return body
func bird(game: Node3D,p: Vector3) -> Node3D:
	var crow=preload("res://scripts/crow_enemy.gd").new(); crow.game=game; game.add_child(crow); crow.position=p; crow.home=Vector3.ZERO; crow.set_physics_process(false); crow.set_process(false); return crow
func run() -> void:
	check(preload("res://scripts/campaign_director.gd").encounter_choices(1).has("crows"),"crow encounter eligible in opening hunt")
	var game:=Game.new(); root.add_child(game)
	var floor:=wall(game,Vector3(0,-.5,0),Vector3(100,1,100))
	var crow=bird(game,Vector3(0,6,-8))
	var other=bird(game,Vector3(3,6,-8))
	await physics_frame; await physics_frame
	check(crow.max_health==45 and crow.model.get_child(0).wings.size()==2,"crow has45HP and animated paired wings")
	var feathers=crow.model.get_child(0)
	check(feathers.tips.size()==2 and feathers.torso.find_children("*","MeshInstance3D",true,false).all(func(part):return part.get_active_material(0)==feathers.feather_material()),"crow has two separately moving wing tips and shared feather finish")
	check(crow.find_children("*","Area3D",true,false).size()==3,"body and both visible wings can be shot")
	var canopy:=wall(game,Vector3(0,6.3,0),Vector3(8,2,8))
	await physics_frame; await physics_frame
	check(crow.place_in_clear_air(Vector3.ZERO) and crow.position.y>=9,"host spawn searches above an occupied canopy")
	check(crow.safe_fraction(crow.position,crow.position+Vector3.UP)>.999,"clear-air spawn can immediately move without intersecting geometry")
	canopy.queue_free(); await physics_frame; await physics_frame
	crow.position=Vector3(0,6,-8)

	check(crow.begin_dive_warning(game.player),"open-air hunter admits a dive warning")
	check(not other.begin_dive_warning(game.player),"only one crow may attack the same hunter at once")
	var second_hunter:=Hunter.new(); game.add_child(second_hunter); second_hunter.position=Vector3(3,0,0)
	var third_hunter:=Hunter.new(); game.add_child(third_hunter); third_hunter.position=Vector3(-3,0,0)
	var third_bird=bird(game,Vector3(-3,6,-8))
	check(other.begin_dive_warning(second_hunter),"a second hunter can receive the second reserved dive")
	check(not third_bird.begin_dive_warning(third_hunter),"flock permits at most two simultaneous divers across all hunters")
	other.flight_state="orbit"; third_bird.queue_free(); second_hunter.queue_free(); third_hunter.queue_free()

	var hp: float=game.health; var before: Vector3=crow.position
	crow._physics_process(.5)
	check(game.health==hp and crow.position.is_equal_approx(before) and crow.flight_state=="windup","windup holds position and causes no damage")
	crow._physics_process(.65)
	check(crow.flight_state=="dive","crow commits after1.1second warning")
	var committed: Vector3=crow.dive_direction
	game.player.position=Vector3(5,0,0); crow._physics_process(.05)
	check(crow.dive_direction.is_equal_approx(committed),"dive direction does not home after dodge")
	game.player.position=Vector3.ZERO; crow.target=game.player; crow.dive_hit=false
	crow.try_swept_hit(Vector3(0,1.1,-1),Vector3(0,1.1,1))
	check(game.health==hp-24,"swept dive contact inflicts 24 damage")
	crow.try_swept_hit(Vector3(0,1.1,-1),Vector3(0,1.1,1))
	check(game.health==hp-24,"one dive cannot deal repeated contact damage")
	crow.start_recovery(); check(crow.cooldown>=4 and crow.flight_state=="recover","each dive has recovery and cooldown")
	var barrier:=wall(game,Vector3(0,2,-3),Vector3(8,4,.2))
	await physics_frame; await physics_frame
	crow.position=Vector3(0,2,-6)
	check(crow.safe_fraction(crow.position,Vector3(0,2,0))<.6,"sphere sweep catches a thin wall")
	crow.move_safely(Vector3(0,2,0))
	check(crow.position.z<-3.2,"flight cannot tunnel through thin wall")
	crow.target=game.player; crow.dive_hit=false; hp=game.health
	crow.try_swept_hit(Vector3(0,1.1,-6),Vector3(0,1.1,1))
	check(game.health==hp,"dive cannot damage through wall")
	barrier.queue_free(); await physics_frame; await physics_frame
	var roof:=wall(game,Vector3(0,3,0),Vector3(8,.2,8))
	await physics_frame; await physics_frame
	check(not crow.has_open_sky(game.player.position) and not other.begin_dive_warning(game.player),"roof shelters hunter from aerial attack")
	roof.queue_free(); await physics_frame; await physics_frame
	game.player.position=Vector3(90,0,0)
	check(not crow.has_open_sky(game.player.position),"safe cabin area never permits crow attacks")
	game.player.position=Vector3(75,0,0)
	check(not crow.has_open_sky(game.player.position),"expanded house and terrace exclusion blocks aerial targeting")
	game.player.position=Vector3.ZERO; crow.position=Vector3(0,5,0); crow.health=2
	crow.reaction.hold_incapacitated(); crow._physics_process(.5)
	check(crow.flight_state=="grounded" and crow.position.y<5,"incapacitated crow descends for rituals")
	for i in 4: crow._physics_process(.5)
	check(crow.position.distance_to(Vector3.ZERO)<.1,"incapacitated crow reaches accessible ground")
	crow.health=45; crow.reaction.down=0; crow.landing_point=Vector3.INF; crow.flight_state="orbit"
	var wing_hit: Dictionary=crow.receive_ballistic_hit(3,crow.position+Vector3(.6,.35,0),Vector3.FORWARD,"wing",1)
	check(wing_hit.species=="crow" and wing_hit.zone=="WING" and crow.health==42,"wing hits use ordinary crow damage")
	game.coop.guest=true; before=crow.position; hp=game.health
	crow._physics_process(1)
	check(crow.position==before and game.health==hp,"network replicas never simulate attacks")
	crow.apply_network_flight("orbit",0,Vector3.ZERO); var angle: float=crow.model.get_child(0).wings[0].rotation.z
	crow.apply_network_flight("orbit",.1,Vector3(0,.5,0))
	check(not is_equal_approx(angle,crow.model.get_child(0).wings[0].rotation.z) and crow.rotation.y==.5,"flight snapshots animate wings and heading")
	game.queue_free(); await process_frame; await process_frame
	print("CROW ENCOUNTERS failures=",failures); quit(1 if failures else 0)
