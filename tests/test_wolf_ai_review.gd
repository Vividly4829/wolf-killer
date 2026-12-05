extends SceneTree
## Focused behavioral regressions: sheltered teams, target identity and real walls.
class Hunter extends Node3D:
	var health:=100.0
	var noise:=.025
	var is_crouching:=false
	var mauling:=0
	var peer_id:=2
	func get_noise_level() -> float: return noise
	func get_visibility() -> float: return 1.0
class Ground extends Node3D:
	var nav: RefCounted
	var exterior_rally_point:=Vector3(-10,0,-10)
	func is_mob_excluded(p: Vector3) -> bool: return p.x>20
	func is_safe_position(p: Vector3) -> bool: return is_mob_excluded(p)
class Session extends Node:
	var active:=true
	var is_client:=false
	var avatars: Dictionary={}
	func client() -> bool: return is_client
	func broadcast_voice(_kind: String,_p: Vector3,_volume: float,_pitch: float) -> void: pass
	func nearest_hunter(_p: Vector3) -> Node3D: return null
class Sounds extends Node:
	func play_at(_kind: String,_p: Vector3,_volume: float=-12,_pitch: float=1) -> void: pass
class CornerNav extends RefCounted:
	func move_position(p: Vector3,dx: float,dz: float) -> Vector3:
		return p if dz==0 else p+Vector3(dx,0,dz)
	func at(x: float,_z: float) -> int: return 0 if x<.05 else 1
	func valid(cell: int) -> bool: return cell==0
class Game extends Node3D:
	var player: Hunter
	var world: Ground
	var coop: Session
	var sounds: Sounds
	var gore: Node
	var guardians: Node
	var health:=100.0
	var free_play:=false
	var struggle_wolf: Node3D
	func is_playing() -> bool: return true
	func is_struggling() -> bool: return is_instance_valid(struggle_wolf)
	func is_player_safe() -> bool: return world.is_mob_excluded(player.position)
	func nodes_in_group(group: String) -> Array:
		return get_tree().get_nodes_in_group(group).filter(func(n): return is_ancestor_of(n))
	func wolf_defeated(_wolf: Node3D) -> void: pass
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func grid() -> RefCounted:
	var nav=preload("res://scripts/coastal_nav.gd").new()
	var heights: Array=[]; heights.resize(121*121); heights.fill(0)
	var blocked: Array=[]; blocked.resize(121*121); blocked.fill(0)
	nav.setup({"width":121,"depth":121,"cellSize":.5,"origin":[-30,-30],"heights":heights,"blocked":blocked})
	nav.field(0,0)
	return nav
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	game.world=Ground.new(); game.add_child(game.world); game.world.nav=grid()
	game.coop=Session.new(); game.add_child(game.coop)
	game.sounds=Sounds.new(); game.add_child(game.sounds)
	game.player=Hunter.new(); game.add_child(game.player); game.player.position=Vector3(0,0,3)
	var peer:=Hunter.new(); game.add_child(peer); peer.position=Vector3(4,0,6); game.coop.avatars[2]=peer
	var wolf=preload("res://scripts/wolf.gd").new(); wolf.configure(game,game.world.nav,1,431)
	game.add_child(wolf); wolf.set_physics_process(false)
	var wall:=StaticBody3D.new(); var shape:=CollisionShape3D.new(); var box:=BoxShape3D.new()
	box.size=Vector3(1.2,2.5,.25); shape.shape=box; wall.add_child(shape); wall.position=Vector3(0,1.25,1.5); game.add_child(wall)
	await physics_frame; await physics_frame
	check(wolf._select_hunter(.2)==peer,"a visible farther teammate is detected despite a nearer hunter behind a wall")
	wolf.alerted=true; wolf.awareness=1; wolf._target_velocity=Vector3(7,0,0); wolf.last_known_position=peer.position
	game.player.position=Vector3(.5,0,4); wall.position.x=10
	await physics_frame
	check(wolf._select_hunter(.2)==peer,"a visible current target remains stable when another hunter approaches")
	peer.position=Vector3(25,0,5)
	check(wolf._select_hunter(.2)==game.player,"a sheltered target is replaced by an available hunter")
	check(not wolf.alerted and wolf.awareness==0 and wolf._target_velocity==Vector3.ZERO and not wolf.last_known_position.is_finite(),"a target switch discards the previous hunter's awareness and velocity")
	game.player.position=Vector3(25,0,3)
	wolf.position=Vector3.ZERO; wolf._pack.tour_goal=Vector3(-10,0,-10); wolf._pack.tour_until=100
	wolf.bleeding_rate=1; wolf._attack_cooldown=3
	var before: float=wolf.health
	for tick in 60: wolf._physics_process(1.0/60)
	check(wolf.health<before-.9 and wolf._time>=.99 and wolf._attack_cooldown<2.1,"sheltering the entire team does not pause wolf bleeding or timers")
	check(wolf.position.length()>.5 and not wolf.alerted,"wolves continue outdoor patrol when every hunter is sheltered")
	game.coop.is_client=true
	var stopped: Vector3=wolf.position; var health: float=wolf.health; var clock: float=wolf._time
	wolf._physics_process(1)
	check(wolf.position==stopped and wolf.health==health and wolf._time==clock,"replica physics cannot simulate movement or bleed damage")
	game.coop.is_client=false; wolf.bleeding_rate=0
	wolf.position=Vector3.ZERO; peer.position=Vector3(0,0,.9); peer.mauling=99999
	wolf.hunted_hunter=peer; wolf.behavior="maul"; wolf._tick_maul(peer,.1)
	check(wolf.behavior!="maul" and peer.mauling==99999,"a wolf cannot inherit another wolf's active maul")
	wolf.reaction.down=0; wall.position=Vector3(0,1.25,.45)
	peer.mauling=0; wolf.alerted=true; wolf.warned=true; wolf._warning_until=0; wolf._close_warning_until=0; wolf._attack_cooldown=0
	await physics_frame
	check(not wolf._prey_contact_clear(peer),"a close prey bite is blocked by a physical wall")
	check(not wolf._can_bite(peer.position),"a close hunter maul cannot cross a physical wall")
	wall.position.x=10; await physics_frame
	check(wolf._prey_contact_clear(peer),"removing cover restores a valid close prey contact")
	check(wolf._can_bite(peer.position),"a warned wolf can attack an exposed hunter within actual reach")
	wolf._close_warning_until=wolf._time+1
	check(not wolf._can_bite(peer.position),"fresh close-warning time still protects the hunter")
	wolf.health=wolf.max_health*.05
	var resting: Vector3=wolf.position
	wolf._physics_process(.5)
	check(wolf.position==resting and wolf.reaction.incapacitated(),"an incapacitated wolf cannot move or resume attacking")
	wolf.health=wolf.max_health; wolf.reaction.down=0
	peer.position.y=3
	check(not wolf._prey_contact_clear(peer),"a prey directly above the wolf is outside bite height")
	var pending=preload("res://scripts/route_search.gd").new(); pending.start(wolf.nav,Vector3.ZERO,Vector3(5,0,5))
	wolf.campaign_search=pending; wolf.campaign_route=PackedVector3Array([Vector3(5,0,5)])
	wolf._toward_goal(Vector3(2,0,0))
	check(wolf.campaign_search==null and wolf.campaign_route.is_empty(),"a clear direct goal discards an obsolete pending detour")
	wolf.campaign_route=PackedVector3Array([Vector3(5,0,5)]); wolf._toward_goal(Vector3.INF)
	check(wolf.campaign_route.is_empty(),"an invalid goal cannot retain a previous chase route")
	var deck=preload("res://scripts/coastal_nav.gd").new()
	deck.setup({"width":3,"depth":3,"cellSize":.25,"origin":[0,0],"heights":[0,0,0,0,0,0,0,0,0],"blocked":[0,1,1,1,1,1,1,1,1]})
	deck.extend_coast({"points":[[0,0,0],[3,0,3]],"edges":[[0,1]],"joins":[[0,0]],"bridges":[{"a":[0,0,0],"b":[3,0,3],"width":1.2}],"houses":[]}); deck.field(0,0)
	wolf.nav=deck; wolf.size_scale=2; wolf.position=Vector3(1,0,1)
	check(not deck.valid(deck.at(1.2,1.2)) and deck.deck_at(1.2,1.2)>=0,"bridge fixture has continuous deck between sparse graph samples")
	check(wolf._move_scaled(.1,.1).distance_to(wolf.position)>.1,"large wolves can traverse a supported sparse bridge footprint")
	wolf.nav=CornerNav.new(); wolf.size_scale=1; wolf.position=Vector3.ZERO
	check(wolf._move_scaled(.1,.1).is_equal_approx(Vector3(0,0,.1)),"a blocked X slide cannot suppress an available Z slide around a corner")
	wolf.nav=game.world.nav; wolf.damage(wolf.health+1)
	var corpse: Vector3=wolf.position
	wolf._physics_process(.5)
	check(wolf.dead and wolf.position==corpse,"a dead wolf cannot navigate or attack")
	game.queue_free(); await process_frame
	print("WOLF_AI_REVIEW_FAILURES=",failures)
	quit(1 if failures else 0)
