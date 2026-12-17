extends SceneTree
var failures:=0
const Hat=preload("res://scripts/christmas_hat.gd")
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	var stage:=Node3D.new(); root.add_child(stage)
	var seen: Array[Color]=[]
	for slot in range(1,5):
		var avatar=preload("res://scripts/coop_avatar.gd").new()
		avatar.peer_id=100000+slot*71; avatar.player_slot=slot; stage.add_child(avatar); avatar.set_process(false)
		var hat=avatar.character.joints.head.get_node("ChristmasHat")
		check(hat.player_slot==slot and hat.cloth.albedo_color==Hat.color_for(slot),"P%d uses authoritative slot colour, independent of network ID"%slot)
		check(not seen.has(hat.cloth.albedo_color),"P%d has a distinct Christmas hat"%slot); seen.append(hat.cloth.albedo_color)
		check(hat.find_children("*","MeshInstance3D",true,false).size()==2,"hat colours and trim are batched into two meshes")
		var model_id: int=avatar.character.get_instance_id(); avatar.set_player_slot(slot)
		check(avatar.character.get_instance_id()==model_id,"unchanged roster slot does not rebuild each snapshot")
		avatar.set_beast(true)
		check(avatar.character.beast and avatar.character.joints.head.get_node("ChristmasHat").cloth.albedo_color==Hat.color_for(slot),"werewolf transformation retains the player's hat colour")
		avatar.health=0; avatar.set_player_slot(slot)
		check(avatar.character.joints.head.has_node("ChristmasHat"),"downed player retains Christmas hat")
		avatar.health=100; avatar.set_beast(false)
		check(not avatar.character.beast and avatar.character.player_slot==slot and avatar.character.joints.head.get_node("ChristmasHat").player_slot==slot,"human respawn retains the same slot hat")
		avatar.set_player_slot(5-slot)
		check(avatar.character.joints.head.get_node("ChristmasHat").cloth.albedo_color==Hat.color_for(5-slot),"roster reassignment changes baked colour once")
	var enemy=preload("res://scripts/field_character.gd").new(); stage.add_child(enemy)
	check(not enemy.joints.head.has_node("ChristmasHat"),"player cosmetics are not assigned to ordinary enemy rigs")
	stage.queue_free(); await process_frame; await process_frame
	print("CHRISTMAS HATS failures=",failures); quit(1 if failures else 0)
