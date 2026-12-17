extends Node
## One reliable discovery event per enemy, never replayed from actor snapshots.
const CUES := {
	"gringe": preload("res://assets/audio/gringe_march.wav"),
	"santa": preload("res://assets/audio/santa_discovery.wav"),
	"sinterklaas": preload("res://assets/audio/sinterklaas_discovery.wav")
}
const MAX_VOICES := 4
const MAX_DISTANCE := 90.0
const DISCOVERY_RANGE := 65.0
var game: Node3D
var epoch := -1
var seen: Dictionary = {}
var voices: Array[AudioStreamPlayer3D] = []
var next_voice := 0
var event_count := 0
var play_count := 0
var last_event: Dictionary = {}

static func discover(actor: Node3D, target: Node3D) -> bool:
	if not is_instance_valid(actor) or not is_instance_valid(target): return false
	var owner_game=actor.get("game")
	var species:=str(actor.get("species"))
	if not CUES.has(species) or not is_instance_valid(owner_game) or owner_game.coop.client(): return false
	if actor.get_meta("seasonal_discovery_announced",false) or actor.dead or not owner_game.is_playing(): return false
	var hp: float=owner_game.health if target==owner_game.player else float(target.get("health"))
	if hp<=0 or owner_game.world.is_safe_position(target.position) or owner_game.world.is_mob_excluded(target.position): return false
	if actor.global_position.distance_to(target.global_position)>DISCOVERY_RANGE: return false
	if not actor.visible_to(target.position): return false
	actor.set_meta("seasonal_discovery_announced",true)
	owner_game.coop.broadcast_seasonal_discovery(actor.get_instance_id(),species,actor.global_position+Vector3.UP*.8)
	return true

static func manager_for(owner_game: Node3D) -> Node:
	var manager=owner_game.sounds.get_node_or_null("SeasonalDiscoveryAudio")
	if not is_instance_valid(manager):
		manager=load("res://scripts/seasonal_discovery_audio.gd").new()
		manager.name="SeasonalDiscoveryAudio"; manager.game=owner_game
		owner_game.sounds.add_child(manager)
	return manager

static func receive(owner_game: Node3D, enemy_id: int, species: String, point: Vector3, generation: int) -> bool:
	if not is_instance_valid(owner_game) or not CUES.has(species) or not point.is_finite() or enemy_id<=0: return false
	if generation!=owner_game.coop.generation: return false
	# Split-screen seats share speakers and only View0 has a 3D audio listener.
	# Skip secondary managers entirely, not merely a second copy of the sample.
	if owner_game.coop.local_peer_id>1: return false
	return manager_for(owner_game).accept(enemy_id,species,point,generation)

static func reset(owner_game: Node3D) -> void:
	if not is_instance_valid(owner_game) or not is_instance_valid(owner_game.get("sounds")): return
	var manager=owner_game.sounds.get_node_or_null("SeasonalDiscoveryAudio")
	if is_instance_valid(manager): manager.clear(owner_game.coop.generation)

func clear(generation: int) -> void:
	for voice in voices: voice.stop(); voice.stream_paused=false
	epoch=generation; seen.clear(); event_count=0; play_count=0; last_event.clear()
	if is_instance_valid(game.sounds): game.sounds.seasonal_duck=0.0

func accept(enemy_id: int, species: String, point: Vector3, generation: int) -> bool:
	if epoch!=generation: clear(generation)
	if seen.has(enemy_id): return false
	seen[enemy_id]=true
	event_count+=1
	last_event={"enemy_id":enemy_id,"species":species,"point":point,"epoch":generation}
	if game.sounds.silent: return true
	var voice: AudioStreamPlayer3D
	if voices.size()<MAX_VOICES:
		voice=AudioStreamPlayer3D.new(); voice.name="DiscoveryCue%d"%voices.size()
		voice.unit_size=22.0; voice.max_distance=MAX_DISTANCE
		voice.attenuation_filter_cutoff_hz=6500
		add_child(voice); voices.append(voice)
	else:
		voice=voices[next_voice%MAX_VOICES]; next_voice+=1
	voice.stop(); voice.stream=CUES[species]
	voice.global_position=point; voice.volume_db=-2.0
	voice.pitch_scale=1.0; voice.stream_paused=false
	voice.play(); voice.stream_paused=not game.is_playing(); play_count+=1
	return true

func _process(delta: float) -> void:
	if not is_instance_valid(game): return
	if epoch!=game.coop.generation:
		clear(game.coop.generation)
		return
	var playing: bool=game.is_playing()
	var audible:=false
	for voice in voices:
		if game.mode in ["menu","dead","victory","resting"]: voice.stop()
		voice.stream_paused=not playing
		if voice.playing and playing and voice.global_position.distance_to(game.player.global_position)<65.0: audible=true
	game.sounds.seasonal_duck=move_toward(game.sounds.seasonal_duck,1.0 if audible else 0.0,delta*5.0)

func _exit_tree() -> void:
	if is_instance_valid(game) and is_instance_valid(game.get("sounds")): game.sounds.seasonal_duck=0.0
