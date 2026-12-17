extends SceneTree
const Bank = preload("res://scripts/foley_bank.gd")
var failures := 0
class GroundNav extends RefCounted:
	func deck_at(x: float,_z: float) -> int: return 0 if x>10 else -1
class UpperFloor extends RefCounted:
	func contains_upper(p: Vector3) -> bool: return p.y>4
class World extends Node3D:
	var nav:=GroundNav.new()
	var tower_access:=UpperFloor.new()
	var weather: Dictionary={"season":2}
	func is_safe_position(p: Vector3) -> bool: return p.x< -10
class Game extends Node3D:
	var player: Node3D
	var split_session: Variant=null
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func tile(owner: Node3D,name_value: String,x: float,color: Color) -> void:
	var mesh:=MeshInstance3D.new(); mesh.name=name_value; mesh.position.x=x
	var plane:=PlaneMesh.new(); plane.size=Vector2(2,2)
	var arrays:=plane.get_mesh_arrays()
	var colors:=PackedColorArray(); colors.resize(arrays[Mesh.ARRAY_VERTEX].size()); colors.fill(color)
	arrays[Mesh.ARRAY_COLOR]=colors
	var geometry:=ArrayMesh.new(); geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.mesh=geometry; owner.add_child(mesh)
	var body:=StaticBody3D.new(); body.collision_layer=1; mesh.add_child(body)
	var shape:=CollisionShape3D.new(); shape.shape=geometry.create_trimesh_shape(); body.add_child(shape)
func run() -> void:
	var start:=Time.get_ticks_usec()
	Bank.prepare()
	var load_ms:=(Time.get_ticks_usec()-start)/1000.0
	check(Bank.cache.size()==56,"56 prewarmed variants share a static cache across local seats")
	var bytes:=0
	var peaks:=0.0
	var silence_ok:=true
	var unique: Dictionary={}
	for key in Bank.cache:
		var stream: AudioStreamWAV=Bank.cache[key]
		var data:=stream.data
		bytes+=data.size()
		var energy:=0.0
		for i in data.size()/2:
			var value:=float(data.decode_s16(i*2))/32768.0
			peaks=maxf(peaks,absf(value)); energy+=value*value
		silence_ok=silence_ok and data.decode_s16(0)==0 and abs(data.decode_s16(data.size()-2))<3 and energy>1.0
		unique[data.hex_encode().sha256_text()]=true
	check(peaks<.8 and silence_ok,"every contact is audible, unclipped and fades to silence")
	check(unique.size()==56,"every surface/action/variant has distinct PCM")
	check(bytes<2000000,"all contact PCM stays below 2 MB")
	var original:=Bank.sample("step_wood",1)
	start=Time.get_ticks_usec()
	for i in 2000: Bank.sample("step_wood",1)
	var cache_us:=(Time.get_ticks_usec()-start)/2000.0
	check(Bank.sample("step_wood",1)==original,"repeat playback reuses resources without new synthesis")
	var game:=Game.new(); root.add_child(game)
	game.player=Node3D.new(); game.add_child(game.player)
	var world:=World.new(); game.add_child(world)
	tile(world,"ground_meadow",0,Color(.18,.4,.1))
	tile(world,"ground_bedrock",3,Color(.3,.31,.32))
	tile(world,"wood_floor",6,Color(.4,.2,.1))
	var sounds:=preload("res://scripts/soundscape.gd").new(); game.add_child(sounds)
	await physics_frame; await physics_frame
	check(sounds.surface_at(world,Vector3.ZERO)=="grass","authored green terrain produces grass footsteps")
	check(sounds.surface_at(world,Vector3(3,0,0))=="rock","authored grey terrain produces rock footsteps")
	check(sounds.surface_at(world,Vector3(6,0,0))=="wood","wood floor geometry produces wood footsteps")
	check(sounds.surface_at(world,Vector3(12,0,0))=="wood" and sounds.surface_at(world,Vector3(0,5,0))=="wood","bridge decks and the tower floor produce wood footsteps")
	world.weather.season=3
	check(sounds.surface_at(world,Vector3.ZERO)=="snow" and sounds.surface_at(world,Vector3(-12,0,0))=="wood","winter exterior snow keeps indoor timber footsteps")
	check(sounds.foley_voices.size()==6 and sounds.foley_spatial.size()==6,"local and spatial contacts have fixed six-voice pools")
	# No music is started: this test is headless and only enables these effects
	# after soundscape has finished its normal silent initialization.
	sounds.silent=false
	for i in 20: sounds.footstep_at(Vector3(1,0,0),"rock")
	check(sounds.foley_spatial_index==20 and sounds.foley_spatial.size()==6,"busy footsteps recycle voices instead of allocating nodes")
	var before: int=sounds.foley_spatial_index
	sounds.body_fall(Vector3(100,0,0),"grass")
	check(sounds.foley_spatial_index==before,"distant body impacts are culled before sample/voice work")
	sounds.body_fall(Vector3(1,0,0),"grass")
	sounds.body_fall(Vector3(1,0,0),"grass")
	check(sounds.foley_spatial_index==before+1,"simultaneous corpse impacts share an 80 ms budget")
	await create_timer(.04).timeout
	sounds.set_context(false,false)
	check(sounds.foley_spatial[before%sounds.foley_spatial.size()].stream_paused,"pausing freezes contact voices")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://qa/foley"))
	var audition:=PackedByteArray()
	var pause:=PackedByteArray(); pause.resize(int(.25*Bank.RATE)*2)
	for surface in Bank.SURFACES:
		for variant in 2: audition.append_array(Bank.sample("step_"+surface,variant).data); audition.append_array(pause)
	for kind in ["jump","land_wood","land_snow","body_grass","body_rock","mechanism"]:
		audition.append_array(Bank.sample(kind,0).data); audition.append_array(pause)
	var preview:=AudioStreamWAV.new(); preview.format=AudioStreamWAV.FORMAT_16_BITS; preview.mix_rate=Bank.RATE; preview.data=audition
	check(preview.save_to_wav(ProjectSettings.globalize_path("res://qa/foley/contact-audition.wav"))==OK,"audio-only preview exports without game music or saves")
	print("FOLEY_METRICS ",JSON.stringify({"variants":Bank.cache.size(),"pcm_bytes":bytes,"load_ms":load_ms,"cached_lookup_us":cache_us,"peak":peaks}))
	# Spatial starts are deferred to physics. Let the mixer consume queued
	# starts and unpauses before releasing the six voices in this test.
	for voice in sounds.foley_spatial+sounds.foley_voices: voice.stream_paused=false
	await physics_frame
	await physics_frame
	await create_timer(.12).timeout
	for voice in sounds.foley_spatial+sounds.foley_voices:
		voice.stop(); voice.stream=null
	await create_timer(.16).timeout
	game.queue_free(); await process_frame; await process_frame
	Bank.cache.clear()
	print("FOLEY_TEST failures=",failures)
	quit(1 if failures else 0)
