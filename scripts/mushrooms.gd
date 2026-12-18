extends Node3D
var game: Node3D
var spots: Array[Vector3] = []
var models: Array[Node3D] = []
var consumed: Dictionary = {}
func regrow(wave: int) -> void:
	for model in models: model.queue_free()
	models.clear(); spots.clear(); consumed.clear()
	var nav = game.world.wolf_nav
	if nav.reachable.is_empty(): return
	var rng := RandomNumberGenerator.new(); rng.seed = 98431 + wave * 137
	for i in 10:
		var p: Vector3 = nav.point(nav.reachable[rng.randi_range(0,nav.reachable.size()-1)])
		if game.world.is_safe_position(p): continue
		spots.append(p)
		var cluster := Node3D.new(); add_child(cluster); cluster.position=p; models.append(cluster)
		var fungi:=preload("res://scripts/harbour_art.gd").attach(cluster,"Amanita",Vector3.ZERO)
		fungi.rotation.y=2.39996*i
		fungi.visibility_range_end=46
		fungi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
func nearby() -> int:
	for i in models.size():
		if models[i].visible and game.player.position.distance_to(spots[i])<2.2: return i
	return -1
func can_consume(index: int,peer: int,p: Vector3) -> bool:
	return index>=0 and index<spots.size() and p.distance_to(spots[index])<2.5 and not consumed.has("%d:%d"%[peer,index])
func mark(index: int,peer: int) -> void: consumed["%d:%d"%[peer,index]]=true
func apply(index: int) -> void:
	if index<0 or index>=models.size(): return
	models[index].hide(); game.affliction.consume()
