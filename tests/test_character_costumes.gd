extends SceneTree
var checks:=0
var failures:=0
func _initialize() -> void:call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func run() -> void:
	var stage:=Node3D.new();root.add_child(stage)
	var characters: Array[Node3D]=[]
	for id in ["field_character","legionary_model","musketeer_model","period_soldier_model","gringe_model","pumpkin_man_model"]:
		var actor: Node3D=load("res://scripts/"+id+".gd").new();stage.add_child(actor);actor.set_process(false);characters.append(actor)
	for species in ["sinterklaas","piet","santa","zombie","troll"]:
		var actor:=preload("res://scripts/seasonal_enemy_model.gd").new();actor.species=species;stage.add_child(actor);actor.set_process(false);characters.append(actor)
	for actor in characters:
		check(actor.find_children("*","CollisionObject3D",true,false).is_empty(),str(actor.get_script().resource_path)+" art leaves gameplay collision unchanged")
		var intact:=true
		for key in ["torso","head","shoulderL","shoulderR","elbowL","elbowR","hipL","hipR","kneeL","kneeR"]:intact=intact and is_instance_valid(actor.joints.get(key))
		check(intact,"costume retains all action and anatomy anchors")
		actor.set_motion(3.2,false,true,false)
		var before: float=actor.joints.hipL.rotation.x
		for frame in 12:actor._process(1.0/60)
		check(actor.joints.hipL.transform.is_finite() and not is_equal_approx(before,actor.joints.hipL.rotation.x),"keyed gait survives the imported costume")
	var first=characters[0]
	var second:=preload("res://scripts/field_character.gd").new();stage.add_child(second);second.set_process(false)
	check(first._portrait.mesh==second._portrait.mesh,"hunters share their imported portrait geometry")
	check(first._portrait.mesh.get_blend_shape_count()==1,"portrait retains the authored eyelid morph")
	first._blink_wait=0;first._tick_blink(.09)
	check(first._portrait.get_blend_shape_value(0)>.99 and second._portrait.get_blend_shape_value(0)==0,"one hunter blinks without moving another hunter's eyelids")
	first._tick_blink(.12)
	check(absf(first._portrait.get_blend_shape_value(0))<.001,"blink returns to the open portrait without accumulating deformation")
	var snow:=preload("res://scripts/snowman_model.gd").new();stage.add_child(snow);snow.set_process(false)
	snow.set_motion(0,true,false);snow._process(.8)
	check(snow.throw_marker.get_parent()==snow.hands[1] and snow.release_position().is_finite(),"snowball release remains attached to the animated right hand")
	var creeper:=preload("res://scripts/creeper_model.gd").new();stage.add_child(creeper);creeper.set_process(false)
	creeper.set_fuse("fusing",.5)
	check(creeper.face_pieces.size()==6 and creeper.legs.size()==4,"woodland spirit retains six warning eyes and four articulated roots")
	creeper.set_fuse("spent",1);check(not creeper.visible,"spent spirit still disappears through its existing visual API")
	stage.queue_free();await process_frame;await process_frame
	print("CHARACTER_COSTUMES checks=",checks," failures=",failures);quit(1 if failures else 0)
