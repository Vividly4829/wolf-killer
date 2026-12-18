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
class World extends Node3D:
	var weather:=Weather.new()
	var wolf_nav:=Nav.new()
	func is_mob_excluded(p: Vector3) -> bool: return p.x>70
class Coop extends RefCounted:
	var avatars: Dictionary={}
	var shooter:=1
	var active:=false
	var guest:=false
	var money:=0
	func client() -> bool: return guest
	func award(amount: int) -> void: money+=amount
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
	var health:=100.0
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
func pumpkin(game: Node3D,p: Vector3) -> Node3D:
	var actor=preload("res://scripts/pumpkin_man.gd").new(); actor.game=game; game.add_child(actor)
	actor.position=p; actor.set_physics_process(false); actor.think=100; return actor
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	wall(game,Vector3(0,-.5,0),Vector3(200,1,200))
	var actor=pumpkin(game,Vector3(0,0,-4))
	await physics_frame; await physics_frame
	check(actor.species=="pumpkin_man" and actor.max_health==240,"pumpkin man has humanoid identity and240HP")
	var model=actor.model.get_child(0)
	check(model.lantern.emission_enabled and model.glow.omni_range>1,"carved jack-o-lantern is emissive and casts warm light")
	check(actor.find_children("*","Area3D",true,false).size()==2,"oversized pumpkin rind has a separate shootable head volume")
	check(actor.begin_rush_warning(game.player),"visible hunter triggers charge warning")
	var hp: float=game.health; var start: Vector3=actor.position
	actor._physics_process(.5)
	check(actor.position==start and game.health==hp and actor.attack_windup>.4,"first half-second warning plants feet and deals no damage")
	model._process(.05)
	check(model.attacking and model.lantern.emission_energy_multiplier>3 and model.joints.shoulderL.rotation.x>1.8,"warning raises both arms and brightens pumpkin")
	var heading: Vector3=actor.rush_direction
	game.player.position=Vector3(3,0,0)
	actor._physics_process(.51)
	check(actor.rush_left==4.5 and actor.position==start,"one-second warning precedes all charge movement")
	actor._physics_process(.2)
	check(actor.rush_direction==heading and is_zero_approx(actor.position.x),"charge heading stays committed after sidestep")
	check(is_equal_approx(actor.position.distance_to(start),1.0),"charge movement is bounded to5metres per second")
	for i in 5: actor._physics_process(.2)
	check(game.health==hp and actor.position.distance_to(start)<=4.51 and actor.recovery_left>0,"sidestep avoids charge and4.5metre reach limit begins recovery")
	var stop: Vector3=actor.position; actor._physics_process(.5)
	check(actor.position==stop and actor.attack_windup==0,"recovery holds position before another warning")
	actor.position=Vector3(0,0,-2); game.player.position=Vector3.ZERO
	actor.recovery_left=0; actor.begin_rush_warning(game.player); actor._physics_process(1)
	actor._physics_process(.3)
	check(game.health==hp-54 and actor.recovery_left==2.8,"charge contact deals 54 damage then enters recovery")
	actor.try_swept_hit(Vector3(0,0,-1),Vector3(0,0,1))
	check(game.health==hp-54,"a charge cannot hit the same hunter repeatedly")
	var peer:=Hunter.new(); game.add_child(peer); game.coop.avatars[2]=peer
	actor.position=Vector3(0,0,-2); actor.begin_rush_warning(peer); actor._physics_process(1); actor._physics_process(.3)
	check(peer.health==46 and game.health==hp-54,"peer damage routes to original victim without damaging nearby host")
	var barrier:=wall(game,Vector3(0,1.5,-1),Vector3(8,3,.1))
	await physics_frame; await physics_frame
	actor.position=Vector3(0,0,-3); actor.attack_victim=game.player; actor.rush_direction=Vector3.BACK; actor.rush_left=4.5; actor.rush_hit=false
	hp=game.health; actor.advance_rush(1)
	check(actor.position.z< -1.35 and actor.recovery_left>0,"swept capsule stops charge at thin wall even on a long frame")
	check(game.health==hp,"stopped charge does not hit through a wall")
	actor.attack_victim=game.player; actor.rush_hit=false
	actor.try_swept_hit(Vector3(0,0,-3),Vector3(0,0,1))
	check(game.health==hp,"swept contact independently clips wall obstruction")
	barrier.queue_free(); await physics_frame; await physics_frame
	actor.position=Vector3(69,0,0); game.player.position=Vector3(69.5,0,0)
	actor.begin_rush_warning(game.player); game.player.position.x=71; actor._physics_process(.2)
	check(actor.attack_windup==0 and actor.rush_left==0 and actor.position.x==69,"shelter entry during warning cancels attack immediately")
	actor.attack_victim=peer; peer.position=Vector3(69,0,2); actor.rush_direction=Vector3.RIGHT; actor.rush_left=4.5; actor.rush_hit=false
	actor.advance_rush(.8)
	check(actor.position.x<=70 and actor.rush_left==0,"committed path cannot cross the house exclusion to chase another target")
	actor.attack_victim=game.player; actor.rush_hit=false
	actor.try_swept_hit(Vector3(69,0,0),Vector3(72,0,0))
	check(game.health==hp,"protected victim cannot take direct swept contact damage")
	game.player.position=Vector3.ZERO; actor.position=Vector3(0,0,-3); actor.recovery_left=0; actor.begin_rush_warning(game.player)
	actor.reaction.down=2; start=actor.position; actor._physics_process(1)
	check(actor.attack_windup==0 and actor.rush_left==0 and actor.position==start,"knockdown interrupts a pending charge")
	actor.reaction.down=0; actor.health=actor.max_health*.07; actor.begin_rush_warning(game.player); actor._physics_process(1)
	check(actor.reaction.incapacitated() and actor.attack_windup==0 and actor.position==start,"incapacitated pumpkin remains grounded and still for ritual")
	actor.health=240; actor.reaction.down=0; actor.begin_rush_warning(game.player)
	game.playing=false; actor._physics_process(2)
	check(actor.attack_windup==1 and actor.position==start,"pause preserves windup without movement or damage")
	game.playing=true; game.coop.guest=true; actor._physics_process(2)
	check(actor.attack_windup==1 and actor.position==start,"network replicas never simulate charge attacks")
	game.coop.guest=false; actor.cancel_attack(); actor.rotation=Vector3.ZERO
	var hit: Dictionary=actor.receive_ballistic_hit(4,actor.position+Vector3(.28,1.65,0),Vector3.BACK,"head",1)
	check(hit.species=="pumpkin_man" and actor.health<240,"pumpkin rind shots preserve species and apply humanoid damage")
	actor.damage(1000,true); await process_frame
	check(actor.dead and game.kill_board.kills==1 and game.campaign.kills==1 and game.coop.money==35,"lethal damage awards one kill and standard35currency")
	actor.damage(1000,true)
	check(game.kill_board.kills==1 and game.coop.money==35,"corpse damage cannot repeat kill rewards")
	check(not model.is_processing() and actor.attack_windup==0,"dead pumpkin keeps corpse pose without attack animation")
	game.queue_free(); await process_frame; await process_frame
	print("PUMPKIN MAN failures=",failures); quit(1 if failures else 0)
