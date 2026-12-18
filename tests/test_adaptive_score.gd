extends SceneTree
const Director=preload("res://scripts/adaptive_score.gd")
const Mood=Director.Mood

class Seat extends Node3D:
	var split_session:Node
	var player:Node3D
	var health:=100.
	var sheltered:=false
	var damage_flash:=0.
	var wolves:Array=[]
	var sounds=preload("res://scripts/soundscape.gd").new()
	var controller_device:=-1
	func is_playing()->bool:return true
	func is_struggling()->bool:return false
	func is_player_safe()->bool:return sheltered
	func nodes_in_group(_name:String)->Array:return []
class Player extends Node3D:
	var camera:=Camera3D.new()
class Split extends Node:
	var games:Array=[]
class Enemy extends Node3D:
	var species:="raider"
	var alerted:=false
	var dead:=false
	var attack_windup:=0.

var failures:=0
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize()->void:call_deferred("run")

func seat_at(x:float)->Seat:
	var seat:=Seat.new()
	root.add_child(seat)
	seat.position.x=x
	seat.player=Player.new()
	seat.add_child(seat.player)
	seat.player.add_child(seat.player.camera)
	seat.add_child(seat.sounds)
	return seat

func run()->void:
	var one:=seat_at(0.)
	var two:=seat_at(40.)
	var session:=Split.new()
	root.add_child(session)
	session.games=[one,two]
	one.split_session=session
	two.split_session=session
	two.controller_device=0
	one.sounds.start_score(one)
	two.sounds.start_score(two)
	var score=one.sounds.score
	score.set_physics_process(false)
	score.set_process(false)
	check(score!=null and not two.sounds.score,"single soundtrack for two local hunters")
	for i in Director.KEYS.size():
		var clip=Director.TRACKS[i]
		var valid:bool=clip.get_length()>100. and score._gains[Director.KEYS[i]].size()>=int(clip.get_length())
		for part in Director.PASSAGES[i]:
			valid=valid and part.x<part.y and part.y<=clip.get_length()
		check(valid,Director.KEYS[i]+" recording and cue ranges")
	var enemy:=Enemy.new()
	two.add_child(enemy)
	two.wolves.append(enemy)
	one.sheltered=true
	two.sheltered=true
	enemy.position=Vector3(0,0,-10)
	await physics_frame
	score._physics_process(.25)
	check(score.mood==Mood.HOME,"both inside")
	two.sheltered=false
	score._physics_process(.25)
	check(score.mood==Mood.DANGER,"second screen sees an enemy")
	enemy.position.z=10
	two.sounds.shot_left=2.
	check(score.observe(two)==Mood.HUNT,"shot without a visible threat stays quiet")
	enemy.position.z=-10
	var wall:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(4,5,.4)
	shape.shape=box
	wall.add_child(shape)
	two.add_child(wall)
	wall.position.z=-5
	await physics_frame
	await physics_frame
	check(score.observe(two)==Mood.HUNT,"wall blocks the threat cue")
	wall.queue_free()
	await physics_frame
	await physics_frame
	score._physics_process(.25)
	check(score.mood==Mood.BATTLE,"shot in sight of a hostile starts combat")
	two.sounds.shot_left=0.
	enemy.dead=true
	score._physics_process(2.)
	check(score.mood==Mood.BATTLE,"brief loss of sight holds combat")
	score._physics_process(4.2)
	check(score.mood==Mood.DANGER,"combat releases through tension")
	score._physics_process(3.)
	check(score.mood==Mood.HUNT,"quiet hunting returns")
	two.damage_flash=.4
	check(score.observe(two)==Mood.BATTLE,"incoming damage counts even from behind")
	two.damage_flash=0
	enemy.dead=false
	enemy.species="headless_horseman"
	enemy.attack_windup=1.
	score._physics_process(.25)
	check(score.mood==Mood.BOSS,"Horseman windup triggers crescendo")
	two.sheltered=true
	score._physics_process(.25)
	check(score.mood==Mood.HOME,"shelter clears combat memory")
	score._process(3.)
	check(score.decks.filter(func(d):return d.playing).size()==1,"outgoing decoder stops")
	two.sounds.seasonal_duck=1.
	score._process(.35)
	check(score._duck>10,"seasonal cue from second seat ducks orchestra")
	two.sounds.seasonal_duck=0.
	score._process(2.)
	score._ends[score._active]=.2
	var previous:int=score._active
	score._process(.01)
	check(score._active!=previous,"crossfade at end of passage")
	if "--preview" in OS.get_cmdline_user_args():
		await preview()
	one.free()
	two.free()
	session.free()
	# Dummy audio drains in real time even when CI advances fixed frames.
	var until:=Time.get_ticks_msec()+450
	while Time.get_ticks_msec()<until:
		OS.delay_msec(5)
		await process_frame
	print("ADAPTIVE_SCORE failures=",failures)
	quit(1 if failures else 0)

func preview()->void:
	AudioServer.add_bus()
	var bus:=AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,"ScorePreview")
	var recorder:=AudioEffectRecord.new()
	recorder.format=AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(bus,recorder)
	var score:=Director.new()
	root.add_child(score)
	for deck in score.decks:deck.bus="ScorePreview"
	recorder.set_recording_active(true)
	for cue in [Mood.HOME,Mood.HUNT,Mood.DANGER,Mood.BATTLE,Mood.BOSS,Mood.HOME]:
		score.update_mood(cue,.2)
		await create_timer(8.).timeout
	recorder.set_recording_active(false)
	var clip:=recorder.get_recording()
	check(clip.get_length()>46. and clip.save_to_wav("res://qa/music/preview.wav")==OK,"mixer preview captured")
	score.free()
	AudioServer.remove_bus(bus)
