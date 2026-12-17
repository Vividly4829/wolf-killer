extends SceneTree
const Fall = preload("res://scripts/ragdoll_pose.gd")
const Hunter = preload("res://scripts/field_character.gd")
const Player = preload("res://scripts/player.gd")

class Dummy extends Node3D:
	var sounds
	var world

class Audio extends RefCounted:
	var impacts := 0
	func surface_at(_world,_point) -> String: return "snow"
	func body_fall(_point,_surface,_mass) -> void: impacts+=1

var failed := 0
var checks := 0
func check(value: bool, what: String) -> void:
	checks+=1
	if not value:
		failed+=1
		printerr("FAIL ",what)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var actor := Dummy.new()
	actor.sounds = Audio.new()
	root.add_child(actor)
	actor.position = Vector3(50,2,-11)
	actor.rotation.y = 1.24
	var hunter := Hunter.new()
	hunter.player_slot=3
	actor.add_child(hunter)
	hunter.set_motion(3.5,false,true,false)
	hunter._process(.16)
	var stand := hunter.transform
	var elbow: Transform3D = hunter.joints.elbowR.transform
	var planted := actor.transform
	var previous := Transform3D.IDENTITY
	for fps in [20,60,144]:
		var fall := Fall.new()
		fall.start(hunter,actor,stand,.9,.26,1)
		check(fall.links.size()>=9,"articulated elbows, hips, knees and head")
		for frame in fps*2:
			fall.advance(1.0/fps)
		check(fall.sleeping and fall.landed_at>0 and fall.age<1.75,"settles and stops simulating at %s fps"%fps)
		check(landed(hunter),"body rests on its side")
		check(not hunter.joints.elbowR.transform.is_equal_approx(elbow),"hand has inertia")
		check(actor.transform==planted,"revive target never moved")
		for entry in fall.links:
			check(entry.joint.global_transform.is_finite(),"finite "+entry.joint.name)
		fall.advance(.2)
		check(actor.sounds.impacts==[20,60,144].find(fps)+1,"one impact per body")
		if fps>20: check(previous.is_equal_approx(hunter.transform),"fixed step independent of render rate")
		previous=hunter.transform
		fall.restore()
		check(hunter.is_processing() and hunter.transform==stand and hunter.joints.elbowR.transform.is_equal_approx(elbow),"revive restores standing rig")
	var player := Player.new()
	player._recoil_speed=73
	player._step_spring(.03)
	var peak: float=player._recoil
	check(peak>.5 and peak<1.4,"brief kick")
	player._step_spring(.45)
	check(absf(player._recoil)<.001,"settles without overshooting")
	player.free()
	actor.free()
	print("RAGDOLL checks=",checks," failed=",failed)
	quit(1 if failed else 0)

func landed(hunter: Node3D) -> bool:
	var p := hunter.transform*(Vector3.UP*.9)
	return absf(p.y-.26)<.02 and absf(hunter.basis.y.y)<.10
