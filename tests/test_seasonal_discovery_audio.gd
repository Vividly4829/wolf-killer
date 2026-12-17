extends SceneTree
const Discovery=preload("res://scripts/seasonal_discovery_audio.gd")
var failures:=0
class TestWorld extends Node3D:
	var protected:=false
	var excluded:=false
	func is_safe_position(_point: Vector3) -> bool: return protected
	func is_mob_excluded(_point: Vector3) -> bool: return excluded
class TestSounds extends Node:
	var silent:=true
	var seasonal_duck:=0.0
class TestCoop extends Node:
	var game: Node3D
	var generation:=4
	var local_peer_id:=0
	var is_client:=false
	var events: Array=[]
	func client() -> bool: return is_client
	func broadcast_seasonal_discovery(id: int,species: String,point: Vector3) -> void:
		events.append([id,species,point])
		preload("res://scripts/seasonal_discovery_audio.gd").receive(game,id,species,point,generation)
class TestGame extends Node3D:
	var world: Node3D
	var sounds: Node
	var coop: Node
	var player: Node3D
	var health:=100.0
	var mode:="playing"
	func is_playing() -> bool: return mode=="playing"
class TestActor extends Node3D:
	var game: Node3D
	var species:="santa"
	var dead:=false
	var line_of_sight:=true
	func visible_to(_point: Vector3) -> bool: return line_of_sight

func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func fixture() -> Node3D:
	var game:=TestGame.new(); root.add_child(game)
	game.player=Node3D.new(); game.add_child(game.player)
	game.world=TestWorld.new(); game.add_child(game.world)
	game.sounds=TestSounds.new(); game.add_child(game.sounds)
	game.coop=TestCoop.new(); game.coop.game=game; game.add_child(game.coop)
	return game
func decode_check(stream: AudioStream,offset: float) -> bool:
	var playback:=stream.instantiate_playback(); playback.start(offset)
	var frames: PackedVector2Array=playback.mix_audio(1.0,4096)
	var power:=0.0; var peak:=0.0
	for sample in frames:
		power+=sample.x*sample.x; peak=maxf(peak,absf(sample.x))
	playback.stop()
	return frames.size()==4096 and sqrt(power/4096)>.015 and peak<.98
func run() -> void:
	var game=fixture()
	var santa:=TestActor.new(); santa.game=game; game.add_child(santa); santa.position=Vector3(10,12,15)
	check(game.coop.events.is_empty() and not santa.has_meta("seasonal_discovery_announced"),"Spawning an enemy does not play discovery audio")
	game.health=0
	check(not Discovery.discover(santa,game.player),"Dead hunters do not trigger discovery")
	game.health=100; game.world.protected=true
	check(not Discovery.discover(santa,game.player),"House sanctuary blocks discovery songs")
	game.world.protected=false; game.world.excluded=true
	check(not Discovery.discover(santa,game.player),"Protected terraces block discovery songs")
	game.world.excluded=false; santa.line_of_sight=false
	check(not Discovery.discover(santa,game.player),"Hearing or blocked sight alone does not trigger discovery")
	santa.line_of_sight=true; game.coop.is_client=true
	check(not Discovery.discover(santa,game.player),"Replicas cannot originate discovery events")
	game.coop.is_client=false; santa.dead=true
	check(not Discovery.discover(santa,game.player),"Dead enemies cannot announce discovery")
	santa.dead=false; santa.position=Vector3(120,12,0)
	check(not Discovery.discover(santa,game.player) and not santa.has_meta("seasonal_discovery_announced"),"Distant heard targets do not consume the cue before it is audible")
	santa.position=Vector3(10,12,15)
	check(Discovery.discover(santa,game.player),"First visible living target triggers Santa discovery")
	var manager=Discovery.manager_for(game)
	manager.set_process(false)
	check(manager.event_count==1 and game.coop.events.size()==1 and santa.get_meta("seasonal_discovery_announced",false),"Authority records one event and consumes enemy trigger")
	for i in 20: Discovery.discover(santa,game.player)
	check(manager.event_count==1 and game.coop.events.size()==1,"Repeated engagement never retriggers the laugh or song")
	check(not Discovery.receive(game,santa.get_instance_id(),"santa",santa.position,game.coop.generation),"Duplicate reliable event is ignored")
	check(not Discovery.receive(game,991,"santa",santa.position,game.coop.generation-1),"Stale previous-run event is ignored")
	check(not Discovery.receive(game,992,"troll",santa.position,game.coop.generation),"Enemies without a configured discovery cue stay silent")
	var sint:=TestActor.new(); sint.game=game; sint.species="sinterklaas"; game.add_child(sint)
	check(Discovery.discover(sint,game.player) and manager.event_count==2 and manager.last_event.species=="sinterklaas","Sinterklaas has an independent once-per-enemy discovery cue")
	var secondary=fixture(); secondary.coop.local_peer_id=2
	check(not Discovery.receive(secondary,901,"santa",Vector3.ZERO,secondary.coop.generation) and secondary.sounds.get_child_count()==0,"Secondary split seat never creates duplicate shared-speaker music")
	var late=fixture()
	check(late.sounds.get_child_count()==0,"A late join creates no playback without a new discovery event")
	game.sounds.silent=false; Discovery.reset(game)
	check(manager.event_count==0 and manager.seen.is_empty(),"New-run reset clears event history")
	Discovery.receive(game,1001,"santa",Vector3(30,12,5),game.coop.generation)
	var voice: AudioStreamPlayer3D=manager.voices[0]
	check(voice.playing and voice.global_position==Vector3(30,12,5) and voice.max_distance>=75 and voice.unit_size>=20,"Dedicated positional cue stays audible at normal discovery range")
	check(voice.stream.get_length()>15 and voice.stream.get_length()<16 and voice.stream.loop_mode==AudioStreamWAV.LOOP_DISABLED,"Santa cue has hoho and a complete short non-looping melody")
	check(decode_check(voice.stream,.1) and decode_check(voice.stream,3.0),"Godot decodes audible unclipped Santa voice and Jingle Bells sections")
	check(decode_check(Discovery.CUES.sinterklaas,1.0) and Discovery.CUES.sinterklaas.get_length()>17,"Traditional Sinterklaas melody decodes to audible PCM")
	await process_frame; await process_frame; await create_timer(.08).timeout
	manager._process(.2)
	check(game.sounds.seasonal_duck>.9,"Nearby discovery music ducks the background score")
	game.mode="paused"; manager._process(.1)
	check(voice.stream_paused,"Pausing freezes discovery playback")
	game.mode="playing"; manager._process(.1)
	check(not voice.stream_paused,"Resuming continues the same cue")
	for i in 12: Discovery.receive(game,1100+i,"sinterklaas",Vector3.ZERO,game.coop.generation)
	check(manager.voices.size()==Discovery.MAX_VOICES,"Many simultaneous discoveries reuse a bounded voice pool")
	game.coop.generation+=1; manager._process(.1)
	check(manager.event_count==0 and manager.seen.is_empty() and not voice.playing and game.sounds.seasonal_duck==0,"Generation transition stops cues and clears deduplication state")
	game.queue_free(); secondary.queue_free(); late.queue_free(); await process_frame
	await create_timer(.15).timeout
	print("SEASONAL_DISCOVERY_AUDIO failures=",failures)
	quit(1 if failures else 0)
