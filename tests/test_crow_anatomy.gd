extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	var anatomy=preload("res://scripts/wildlife_anatomy.gd")
	var head: Dictionary=anatomy.trace("crow",Vector3(0,.49,.65),Vector3.FORWARD,.8)
	var heart: Dictionary=anatomy.trace("crow",Vector3(0,.32,.65),Vector3.FORWARD,.8)
	var missed: Dictionary=anatomy.trace("crow",Vector3(0,1.65,.65),Vector3.FORWARD,.8)
	check(head.organs.has("brain") and not head.organs.has("heart"),"crow head and heart occupy separate bird-sized volumes")
	check(heart.organs.has("heart") and not heart.organs.has("brain"),"crow torso shot reaches bird heart")
	check(missed.organs.is_empty(),"human-height head shot cannot hit a crow organ")
	check(anatomy.organs("crow").size()==4,"crow has heart, brain and separate lungs")
	for front in [false,true]:
		var view=preload("res://scripts/wildlife_xray.gd").new(); view.front_view=front; root.add_child(view)
		view.review([heart])
		check(view.species=="crow" and view.scene.get_child_count()>25,"crow bird skeleton renders in "+("front" if front else "side")+" view")
		check(is_equal_approx(view.camera.size,2.1 if front else 1.1),"crow wings fit the X-ray framing")
		view.queue_free()
	await process_frame
	print("CROW_ANATOMY failures=",failures); quit(1 if failures else 0)
