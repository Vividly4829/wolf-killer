extends SceneTree
const Discovery=preload("res://scripts/seasonal_discovery_audio.gd")
var failures:=0
class Hunter extends Node3D:
	var health:=100.0
	var peer_id:=2
class Weather extends RefCounted:
	func visibility_multiplier() -> float: return 1.0
class Nav extends RefCounted:
	func move_position(p: Vector3,x: float,z: float) -> Vector3: return p+Vector3(x,0,z)
	func recover_position(p: Vector3) -> Vector3: return p
class World extends Node3D:
	var weather:=Weather.new()
	var wolf_nav:=Nav.new()
	func is_mob_excluded(p: Vector3) -> bool: return p.x>70
	func is_safe_position(p: Vector3) -> bool: return is_mob_excluded(p)
class Sounds extends Node:
	var silent:=true
	var seasonal_duck:=0.0
	func play_at(_kind: String,_point: Vector3,_volume: float=-12,_pitch: float=1) -> void: pass
class Coop extends Node:
	var game: Node3D
	var avatars: Dictionary={}
	var shooter:=1
	var active:=false
	var guest:=false
	var money:=0
	var generation:=4
	var local_peer_id:=0
	var events: Array=[]
	func client() -> bool: return guest
	func award(amount: int) -> void: money+=amount
	func friendly_hit(peer_id: int,amount: float) -> void: avatars[peer_id].health-=amount
	func broadcast_seasonal_discovery(id: int,species: String,point: Vector3) -> void:
		events.append([id,species,point])
		preload("res://scripts/seasonal_discovery_audio.gd").receive(game,id,species,point,generation)
class Effects extends RefCounted:
	var kills:=0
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
	var mode:="playing"
	var level:=30
	func _ready() -> void:
		add_child(player); add_child(world); add_child(coop); add_child(sounds); coop.game=self
	func is_playing() -> bool: return mode=="playing"
	func nodes_in_group(group: String) -> Array: return get_tree().get_nodes_in_group(group)
	func receive_gunshot(amount: float) -> void: health-=amount
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func gringe(game: Node3D,slot: int) -> Node3D:
	var actor=preload("res://scripts/gringe.gd").new(); actor.game=game
	actor.army_id=7; actor.army_slot=slot; game.add_child(actor)
	actor.set_physics_process(false); actor.position=Vector3(slot*3,0,-1.5)
	return actor
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	var actor=gringe(game,0); var other=gringe(game,1)
	await physics_frame; await physics_frame
	check(actor.species=="gringe" and actor.max_health==125 and actor.get_identification()=="GRINGE / UNAWARE","Gringe identity, health and label are distinct")
	check(actor.HUMANOIDS.has("gringe"),"Gringe uses humanoid collision and vital anatomy")
	var model=actor.model.get_child(0)
	check(model.materials.has("gringe_fur") and model.joints.has("head") and model.find_children("*","MeshInstance3D",true,false).size()<50,"Gringe has articulated green model with batched detail")
	actor.target=game.player; other.target=game.player
	actor.announce_army(); other.announce_army()
	check(game.coop.events.size()==1 and other.get_meta("seasonal_discovery_announced",false),"One discovery cue announces the entire army")
	var separate=gringe(game,2); separate.army_id=8; separate.target=game.player; separate.announce_army()
	check(game.coop.events.size()==2,"Independent army can play its own introduction")
	var cue: AudioStream=Discovery.CUES.gringe
	var playback:=cue.instantiate_playback(); playback.start(3)
	var frames:=playback.mix_audio(1.0,4096); var power:=0.0; var peak:=0.0
	for sample in frames: power+=sample.x*sample.x; peak=maxf(peak,absf(sample.x))
	playback.stop()
	check(absf(cue.get_length()-(32.0*60.0/138.0+.08))<.001 and sqrt(power/4096)>.02 and peak<.98,"Historical Grieg excerpt decodes at its score duration without clipping")
	actor.warning=0; actor.cooldown=0; actor.sense_left=1
	var start: Vector3=actor.position
	actor._physics_process(.01)
	check(actor.attack_windup==actor.WINDUP and game.health==100,"Close enemy first raises arms for a warning")
	actor._physics_process(.3)
	for frame in 18:model._process(1./60.)
	check(actor.position==start and game.health==100 and model.joints.shoulderR.rotation.x>1.9,"Warning plants feet and visibly raises the swinging arm")
	actor._physics_process(.41)
	check(game.health==64 and actor.cooldown>2 and actor.attack_victim==null,"Swing deals 36 damage once then recovers")
	actor.position=Vector3(0,0,-1)
	actor._physics_process(.1)
	check(game.health==64,"Recovery cannot repeatedly damage the hunter")
	actor.attack_victim=game.player; actor.attack_windup=.2; game.player.position.x=75
	actor._physics_process(.3)
	check(game.health==64 and actor.attack_windup==0,"Entering shelter cancels a committed attack")
	game.player.position=Vector3.ZERO
	var peer:=Hunter.new(); game.add_child(peer); game.coop.avatars[2]=peer
	actor.attack_victim=peer; actor.attack_windup=.2; actor._physics_process(.3)
	check(peer.health==64 and game.health==64,"Remote victim receives their own damage without hurting host")
	game.coop.guest=true; actor.attack_victim=peer; actor.attack_windup=.2
	actor._physics_process(1); actor.damage(9999,true)
	check(peer.health==64 and not actor.dead,"Replica cannot deal damage or decide death")
	game.coop.guest=false
	var sprint: float=preload("res://scripts/player.gd").SPRINT_SPEED
	for direction in [Vector3.BACK,Vector3.RIGHT]:
		game.player.position=Vector3.ZERO
		game.health=100
		actor.position=Vector3(0,0,-1.6)
		actor.target=game.player; actor.sense_left=2
		actor.attack_windup=0; actor.cooldown=0; actor.warning=0
		actor._physics_process(.01)
		check(actor.pursuit_speed(actor.WALK_SPEED)>sprint,"Late pursuit can close on a sprinter")
		for frame in 43:
			game.player.position+=direction*sprint/60
			actor._physics_process(1./60)
			if actor.attack_windup<=0: break
		if direction==Vector3.BACK:
			check(game.health==64,"Retreating straight at full sprint fails to evade the swing")
		else:
			check(game.health==100 and actor.position.x==0,"Sidestepping the tell beats the locked swing")
	game.coop.avatars.erase(2)
	actor.health=5; actor.reaction.hold_incapacitated()
	check(actor.reaction.incapacitated(),"Wounded Gringe can be incapacitated for sacrifice")
	actor.damage(9999,true); actor.damage(9999,true)
	check(actor.dead and game.coop.money==35,"Death awards normal bounty exactly once")
	var director=preload("res://scripts/campaign_director.gd")
	check(not director.encounter_choices(4).has("gringes") and director.encounter_choices(5).has("gringes"),"Gringe encounters enter the random pool at wave five")
	check(director.gringe_army_size(5,1)==6 and director.gringe_army_size(29,4)==12,"Army starts at six and is capped at twelve even with four hunters")
	game.queue_free(); await process_frame; await process_frame
	print("GRINGE failures=",failures); quit(1 if failures else 0)
