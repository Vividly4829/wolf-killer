extends Node
## One nonspatial score for all local seats. The host and remote PCs listen
## independently. The source recordings and volume curves are in assets/audio/orchestra.
enum Mood { HOME, HUNT, DANGER, BATTLE, BOSS }
const KEYS := ["home","hunt","danger","battle","boss"]
const TRACKS := [
	preload("res://assets/audio/orchestra/home.ogg"),
	preload("res://assets/audio/orchestra/hunt.ogg"),
	preload("res://assets/audio/orchestra/danger.ogg"),
	preload("res://assets/audio/orchestra/battle.ogg"),
	preload("res://assets/audio/orchestra/boss.ogg")
]
# Entry and exit windows in seconds. Resume quiet exploration after interruptions.
# Fast cues rotate through energetic passages instead of replaying one opening.
const PASSAGES := [
	[Vector2(0,226)],
	[Vector2(23,130),Vector2(153,475),Vector2(528,685)],
	[Vector2(21,48),Vector2(64,89),Vector2(145,179),Vector2(351,380),Vector2(430,461)],
	[Vector2(10.8,95),Vector2(146,190),Vector2(338,376),Vector2(526,596),Vector2(642,687)],
	[Vector2(100,151)]
]
const SCAN_SECONDS:=.18
var game:Node
var mood:=-1
var decks:Array[AudioStreamPlayer]=[]
var _gains:Dictionary
var _next:=[0,0,0,0,0]
var _resume:=[-1.,-1.]
var _ends:=[0.,0.]
var _cues:=[-1,-1]
var _active:=0
var _blend:=1.
var _duration:=1.
var _duck:=0.
var _scan:=0.
var _combat:=0.
var _contact:=0.
var _boss:=0.
var _cursor:=0
var _outgoing_level:=0.

func _ready() -> void:
	_gains=JSON.parse_string(FileAccess.get_file_as_string("res://assets/audio/orchestra/dynamics.json"))
	for i in 2:
		var deck:=AudioStreamPlayer.new()
		deck.name="Orchestra%d"%i
		deck.volume_db=-80
		add_child(deck)
		decks.append(deck)

func reset_encounter() -> void:
	_contact=0.
	_combat=0.
	_boss=0.
	_scan=0.

func _physics_process(delta:float) -> void:
	if not is_instance_valid(game):return
	_scan-=delta
	if _scan>0:return
	var elapsed:=SCAN_SECONDS-_scan
	_scan=SCAN_SECONDS
	var seats:Array=game.split_session.games if is_instance_valid(game.split_session) else [game]
	var highest:=Mood.HOME
	for seat in seats:
		if is_instance_valid(seat) and is_instance_valid(seat.player):
			highest=maxi(highest,observe(seat))
	_cursor+=1
	update_mood(highest,elapsed)

func observe(seat:Node) -> int:
	if not seat.is_playing() or seat.health<=0 or seat.is_player_safe():return Mood.HOME
	var hit:bool=seat.damage_flash>0 or seat.is_struggling()
	var result:=Mood.BATTLE if hit else Mood.HUNT
	var camera:Camera3D=seat.player.camera
	var origin:=camera.global_position
	var threats:Array=seat.nodes_in_group("campaign_threats")
	threats.append_array(seat.wolves)
	for animal in seat.nodes_in_group("wildlife"):
		if animal.species=="wererabbit" or animal.defensive_left>0 or (animal.alerted and animal.species in ["bear","moose","deer"]):
			threats.append(animal)
	# Only ray-test likely threats. Rotate the starting point when a crowd is
	# screened by terrain. A hostile on the other side of a ridge stays quiet.
	var rays:=0
	for i in threats.size():
		var enemy=threats[(i+_cursor*5)%threats.size()]
		if not is_instance_valid(enemy) or enemy.dead or enemy.is_queued_for_deletion():continue
		var wolf:=enemy is IslandWolf
		var boss:bool=not wolf and enemy.species=="headless_horseman"
		var point:Vector3=enemy.global_position+Vector3.UP*(1.45 if boss else .7 if wolf else .95)
		var d2:=origin.distance_squared_to(point)
		if d2>6400.:continue
		var attacking:bool=enemy.behavior in ["charge","maul"] if wolf else (
			enemy.get("flight_state") in ["attack","dive"] or _positive(enemy,"attack_windup")
			or _positive(enemy,"rush_left") or _positive(enemy,"committed_swing") or _positive(enemy,"defensive_left"))
		if not camera.is_position_in_frustum(point) and not (attacking and d2<144.):continue
		if rays>=5 and not boss and not attacking:continue
		rays+=1
		var ray:=PhysicsRayQueryParameters3D.create(origin,point,1)
		if not seat.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
		var fighting:bool=hit or attacking or seat.sounds.shot_left>0 or (d2<64. and enemy.get("alerted")==true)
		if boss and (fighting or enemy.get("alerted")==true):return Mood.BOSS
		result=maxi(result,Mood.BATTLE if fighting else Mood.DANGER)
	return result

func _positive(actor:Node,key:String) -> bool:
	var value=actor.get(key)
	return value!=null and float(value)>0.

func update_mood(observed:int,delta:float) -> void:
	# A safe house overrides combat immediately. Outdoors, keep a short tail
	# through a reload or when the enemy briefly passes behind a tree.
	if observed==Mood.HOME:
		reset_encounter()
		_scan=SCAN_SECONDS
	else:
		_boss=4. if observed==Mood.BOSS else maxf(0.,_boss-delta)
		_combat=6. if observed>=Mood.BATTLE else maxf(0.,_combat-delta)
		_contact=9. if observed>=Mood.BATTLE else 3. if observed==Mood.DANGER else maxf(0.,_contact-delta)
	var wanted:=Mood.BOSS if _boss>0 else Mood.BATTLE if _combat>0 else Mood.DANGER if _contact>0 else observed
	if wanted!=mood:_switch(wanted,false)

func _switch(next:int,continuation:bool) -> void:
	var old:=_active
	var incoming:=1-old
	# Reverse an interrupted fade without consuming another entry point.
	if not continuation and _cues[incoming]==next and decks[incoming].playing and _ends[incoming]-decks[incoming].get_playback_position()>4.:
		_blend=1.-_blend
		_outgoing_level=1.
		_duration=1.2 if next<=Mood.HUNT else .55
		mood=next
		_active=incoming
		return
	if mood>=0 and mood<=Mood.HUNT and not continuation:
		var at:=decks[old].get_playback_position()
		_resume[mood]=at if _ends[old]-at>7. else -1.
	var passage:Vector2=PASSAGES[next][_next[next]]
	var entry:=passage.x
	if next<=Mood.HUNT and _resume[next]>=0. and not continuation:
		entry=_resume[next]
		passage.y=_ends_for_position(next,entry)
		_resume[next]=-1.
	else:
		_next[next]=(_next[next]+1)%PASSAGES[next].size()
		if next<=Mood.HUNT:_resume[next]=-1.
	_duration=2.8 if next<=Mood.HUNT else 1.6 if continuation else .85 if next==Mood.DANGER else .48
	# For a third request mid-fade retain the louder side at its actual level.
	var phase:=smoothstep(0.,1.,_blend)*PI*.5
	var current_level:=sin(phase)
	var fading_level:=cos(phase)*_outgoing_level
	if decks[incoming].playing and fading_level>current_level:
		incoming=old
	_outgoing_level=maxf(current_level,fading_level)
	var deck:=decks[incoming]
	deck.stop()
	deck.stream=TRACKS[next]
	deck.volume_db=-80.
	deck.play(entry)
	_cues[incoming]=next
	_ends[incoming]=passage.y
	_blend=0.
	mood=next
	_active=incoming

func _ends_for_position(cue:int,at:float) -> float:
	for part:Vector2 in PASSAGES[cue]:
		if at>=part.x-.5 and at<part.y:return part.y
	return TRACKS[cue].get_length()

func _process(delta:float) -> void:
	if mood<0:return
	var attenuation:=0.
	if is_instance_valid(game):
		var seats:Array=game.split_session.games if is_instance_valid(game.split_session) else [game]
		for seat in seats:
			if not is_instance_valid(seat):continue
			var sound=seat.sounds
			attenuation=maxf(attenuation,sound.seasonal_duck*12.)
			if sound.dialogue.playing or (is_instance_valid(sound.angel_choir) and sound.angel_choir.playing):
				attenuation=maxf(attenuation,10.)
	_duck=move_toward(_duck,attenuation,delta*(48. if attenuation>_duck else 7.))
	var current:=decks[_active]
	if not current.playing or current.get_playback_position()>=_ends[_active]-(2.8 if mood<=Mood.HUNT else 1.6):
		_switch(mood,true)
	_blend=minf(1.,_blend+delta/_duration)
	var angle:=smoothstep(0.,1.,_blend)*PI*.5
	for i in 2:
		var deck:=decks[i]
		if not deck.playing:continue
		if i!=_active and _blend>=1.:
			deck.stop()
			continue
		var curve:Array=_gains[KEYS[_cues[i]]]
		var t:=clampf(deck.get_playback_position(),0.,curve.size()-1.)
		var index:=int(t)
		var trim:=lerpf(curve[index],curve[mini(index+1,curve.size()-1)],t-index)
		var weight:=sin(angle) if i==_active else cos(angle)*_outgoing_level
		deck.volume_db=maxf(-80.,trim+linear_to_db(maxf(.0001,weight))-_duck)
