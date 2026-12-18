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
	var game: Node
	var effects:=0
	var broadcasts:=0
	func client() -> bool: return guest
	func award(amount: int) -> void: money+=amount
	func broadcast_voice(_kind: String,_point: Vector3,_volume: float,_pitch: float) -> void: pass
	func explosion_hit(peer_id: int,amount: float) -> void:
		if peer_id==1: game.health-=amount
		else: avatars[peer_id].health-=amount
	func explosion_effect(_point: Vector3,_radius: float) -> void: effects+=1
	func send_all(_method: String,_args: Array) -> void: broadcasts+=1
class Sounds extends RefCounted:
	var samples: Dictionary={}
	var silent:=true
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
	var wolves: Array=[]
	func _ready() -> void: add_child(player); add_child(world); coop.game=self
	func wildlife_defeated(_animal: Node3D) -> void: campaign.kills+=1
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
func creeper(game: Node3D,p: Vector3) -> Node3D:
	var actor=preload("res://scripts/creeper_enemy.gd").new(); actor.game=game; game.add_child(actor)
	actor.position=p; actor.set_physics_process(false); actor.think=100; return actor
class Creature extends Node3D:
	var health:=100.0
	var dead:=false
	var rewarded:=false
	var hits:=0
	func damage(amount: float,reward: bool=true) -> void:
		health=maxf(0,health-amount); dead=health<=0; rewarded=rewarded or reward; hits+=1
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	wall(game,Vector3(0,-.5,0),Vector3(200,1,200))
	var actor=creeper(game,Vector3(0,0,-2))
	await physics_frame; await physics_frame
	var model=actor.model.get_child(0)
	check(actor.species=="creeper" and actor.max_health==90 and model.legs.size()==4,"creeper has90HP and four articulated root legs")
	check(model.pieces.size()==6 and model.pieces.all(func(piece): return piece.mesh is ArrayMesh and piece.mesh.get_faces().size()>120) and model.face_pieces.size()==6,"Blender head torso legs and six glowing eyes")
	check(actor.find_children("*","CollisionShape3D",true,false).size()==6,"six block colliders match head torso and all four feet")
	check(is_equal_approx(actor.hiss_player.stream.get_length(),1.5),"original rising hiss spans the1.5second fuse")
	check(actor.begin_fuse(game.player),"nearby exposed hunter starts fuse")
	var start: Vector3=actor.position; var hp: float=game.health
	actor._physics_process(.3)
	check(actor.position==start and game.health==hp and actor.fuse_progress>.19,"charging plants feet and deals no early damage")
	var flashed: bool=model.flash_on; actor._physics_process(.2)
	check(model.flash_on!=flashed and model.scale.x>1.05,"fuse alternates white flashes and visibly swells")
	game.player.position=Vector3(0,0,3)
	actor._physics_process(3)
	check(actor.creeper_state=="idle" and actor.fuse_progress==0 and not actor.exploded and game.health==hp,"escaping four metres defuses even during a long update")
	check(model.scale==Vector3.ONE and not model.flash_on and actor.cooldown>=1.4,"defuse restores normal skin and size with rearm cooldown")
	game.player.position=Vector3.ZERO; actor.begin_fuse(game.player); actor._physics_process(.3)
	game.playing=false; var progress: float=actor.fuse_progress; actor._physics_process(2)
	check(actor.fuse_progress==progress and not actor.exploded,"pause does not advance fuse")
	game.playing=true; game.coop.guest=true; actor._physics_process(2); actor.detonate()
	check(actor.fuse_progress==progress and game.coop.effects==0 and game.health==hp,"replica cannot simulate fuse or detonate damage")
	actor.apply_network_fuse("fusing",.35)
	check(model.fuse_progress==.35 and model.scale.x>1,"remote fuse snapshot renders progress and swelling")
	actor.apply_network_fuse("idle",0)
	check(not model.flash_on and model.scale==Vector3.ONE,"remote cancellation restores model immediately")
	game.coop.guest=false
	var barrier:=wall(game,Vector3(0,1.5,-1),Vector3(3,3,.1))
	await physics_frame; await physics_frame
	check(not actor.begin_fuse(game.player),"solid wall prevents a proximity fuse through cover")
	barrier.queue_free(); await physics_frame; await physics_frame
	actor.begin_fuse(game.player); barrier=wall(game,Vector3(0,1.5,-1),Vector3(3,3,.1))
	await physics_frame; await physics_frame
	actor._physics_process(2)
	check(not actor.exploded and actor.creeper_state=="idle","new solid cover cancels an already armed fuse")
	barrier.queue_free(); await physics_frame; await physics_frame
	actor.position=Vector3(69,0,0); game.player.position=Vector3(69.5,0,0)
	actor.begin_fuse(game.player); game.player.position.x=71; actor._physics_process(2)
	check(not actor.exploded and actor.creeper_state=="idle","entering the house or tower exclusion defuses before blast")
	game.player.position=Vector3.ZERO; actor.position=Vector3(0,0,-2); actor.begin_fuse(game.player)
	actor.reaction.down=2; actor._physics_process(2)
	check(actor.creeper_state=="down" and actor.fuse_progress==0 and not actor.exploded,"knockdown cancels fuse")
	actor.reaction.down=0; actor.health=actor.max_health*.07; actor._physics_process(1)
	check(not actor.begin_fuse(game.player) and actor.reaction.incapacitated(),"incapacitated creeper remains grounded for sacrifice")
	actor.health=90; actor.reaction.down=0; actor.begin_fuse(game.player); actor.damage(200,true)
	check(actor.dead and not actor.exploded and game.coop.effects==0 and game.coop.money==35,"shooting an armed creeper kills without explosion and awards one kill")
	check(model.visible and not model.is_processing() and model.fuse_state=="dead","shot death keeps a still rooted corpse")
	var victim=creeper(game,Vector3(10,0,0)); victim.rotation=Vector3.ZERO
	var shot: Dictionary=victim.receive_ballistic_hit(40,Vector3(10,1.54,.32),Vector3.FORWARD,"body",1,1,1.0)
	check(shot.species=="creeper" and shot.organs.has("brain") and victim.dead,"brain shot uses block-head anatomy and original species")
	var blast=creeper(game,Vector3(69,0,0)); game.player.position=Vector3(67,0,0); game.health=100
	var peer:=Hunter.new(); peer.position=Vector3(66,0,0); game.add_child(peer); game.coop.avatars[2]=peer
	var protected:=Hunter.new(); protected.peer_id=3; protected.position=Vector3(71,0,0); game.add_child(protected); game.coop.avatars[3]=protected
	var covered:=Hunter.new(); covered.peer_id=4; covered.position=Vector3(69,0,2); game.add_child(covered); game.coop.avatars[4]=covered
	barrier=wall(game,Vector3(69,1.5,1),Vector3(1.5,3,.1))
	var exposed_mob:=Creature.new(); game.add_child(exposed_mob); exposed_mob.add_to_group("campaign_threats"); exposed_mob.position=Vector3(68,0,0)
	var covered_mob:=Creature.new(); game.add_child(covered_mob); covered_mob.add_to_group("campaign_threats"); covered_mob.position=Vector3(69,0,2)
	var wildlife:=Creature.new(); game.add_child(wildlife); wildlife.add_to_group("wildlife"); wildlife.position=Vector3(68,0,-.5); wildlife.health=1
	game.coop.active=true
	await physics_frame; await physics_frame
	check(blast.begin_fuse(game.player),"second creeper arms for complete explosion test")
	var money: int=game.coop.money; var ledger: int=game.kill_board.kills
	blast.paid=true; blast._physics_process(1.49)
	check(not blast.exploded and game.coop.effects==0,"fuse cannot detonate before1.5seconds")
	blast._physics_process(.02)
	check(blast.exploded and blast.dead and game.coop.effects==1 and game.coop.broadcasts==1,"completed fuse emits exactly one local and network explosion")
	check(game.health<100 and peer.health<100 and game.health<peer.health,"host and peer blast damage falls with distance")
	check(protected.health==100 and covered.health==100,"house exclusion and solid cover each protect nearby hunters")
	check(exposed_mob.health<100 and not exposed_mob.rewarded and exposed_mob.hits==1,"exposed neighboring mob receives one environmental blast hit without new credit")
	check(covered_mob.health==100 and covered_mob.hits==0,"solid cover also protects neighboring mobs")
	check(wildlife.dead and not wildlife.rewarded,"nearby wildlife can die from environmental blast without hunter reward")
	check(game.coop.money==money and game.kill_board.kills==ledger,"self-detonation grants no hunter reward even when previously wounded")
	check(not blast.model.get_child(0).visible,"detonated creeper disappears behind its explosion")
	hp=game.health; blast.detonate(); blast._physics_process(2)
	check(game.coop.effects==1 and game.coop.broadcasts==1 and game.health==hp and exposed_mob.hits==1,"repeated detonation cannot repeat effect or damage")
	game.queue_free(); await process_frame; await process_frame
	print("CREEPER ENEMY failures=",failures); quit(1 if failures else 0)
