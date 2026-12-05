extends SceneTree
var failures:=0
class Hunter extends Node3D:
	var marked_peer:=0
class FakeCoop extends RefCounted:
	var active:=false
	var avatars: Dictionary={}
	func client() -> bool: return false
class FakeSounds extends RefCounted:
	var arrivals:=0
	func play_angel_arrival() -> void: arrivals+=1
class FakeGame extends Node3D:
	var player: Node3D
	var coop:=FakeCoop.new()
	var sounds:=FakeSounds.new()
	var level:=1
	func show_notice(_message: String,_duration: float) -> void: pass
class ArrivalSpy extends "res://scripts/supernatural.gd":
	var spawned: Array[Node3D]=[]
	func spawn(_species: String,point: Vector3) -> Node3D:
		var actor:=Hunter.new(); actor.position=point
		spawned.append(actor)
		return actor
class ReviewSpy extends "res://scripts/shot_review.gd":
	func capture_nearby() -> Array[Dictionary]: return []
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	var game:=FakeGame.new(); game.player=Node3D.new(); game.add_child(game.player)
	game.coop.avatars[2]=Node3D.new(); game.add_child(game.coop.avatars[2])
	var powers:=ArrivalSpy.new(); powers.game=game
	for i in 4: powers.sacrifice_completed(1)
	check(powers.spawned.is_empty(),"Only a fifth sacrifice summons an arrival")
	powers.sacrifice_completed(1)
	check(powers.spawned.size()==3 and powers.spawned.all(func(a): return a.marked_peer==1),"First hunter summons three marked angels")
	for i in 5: powers.sacrifice_completed(2)
	check(powers.spawned.size()==9 and powers.spawned.back().marked_peer==2,"Another hunter triggers the shared doubled six-angel arrival")
	for i in 5: powers.sacrifice_completed(1)
	check(powers.spawned.size()==21,"Third shared arrival contains twelve angels")
	for i in 5: powers.sacrifice_completed(2)
	check(powers.spawned.size()==45,"Fourth shared arrival contains twenty-four angels")
	for i in 5: powers.sacrifice_completed(1)
	check(powers.pending_angels.size()==1 and powers.pending_angels[0].quantity==48 and powers.spawned.size()==57,"Fifth arrival queues all forty-eight with a bounded initial batch")
	for i in 5: powers.process_angel_arrivals(.25)
	check(powers.pending_angels.is_empty() and powers.spawned.size()==93,"Staggering preserves the complete doubled population")
	powers.reset_run()
	check(powers.angel_arrivals==0 and powers.sacrifices.is_empty() and powers.pending_angels.is_empty(),"New session resets escalation and pending arrivals")
	var before:=powers.spawned.size()
	for i in 5: powers.sacrifice_completed(2)
	check(powers.spawned.size()-before==3,"First arrival after a new session is three again")
	var review:=ReviewSpy.new()
	for i in 20: review.begin_shot()
	check(review.history.size()==3 and review.history[0].serial==20 and review.history[2].serial==18,"Shot history retains exactly the latest three shots")
	check(review.entry_for(17).is_empty(),"Discarded shot snapshots cannot be reopened")
	for actor in powers.spawned: actor.free()
	powers.free(); review.free(); game.free()
	print("RESTORED_PLAYTEST_LIMITS failures=",failures)
	quit(1 if failures else 0)
