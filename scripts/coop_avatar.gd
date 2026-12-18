extends Node3D
var status_label: Label3D
var peer_id := 1
var player_slot := 1
var health := 100.0
var is_crouching := false
var is_climbing := false
var noise := .03
var visibility_factor := 1.0
var mauling := 0
var _actual_speed := 0.0
var area: Area3D
var weapon_index := -1
var muzzle:=Vector3.ZERO
var weapon: Node3D
var character: Node3D
var previous_position:=Vector3.INF
var rendered_speed:=0.0
var jump_height:=0.0
var label_slot:=-1
var label_seconds:=-2
var fall: RefCounted
var step_travel:=0.0
func equip(index: int) -> void:
	if index<0:
		weapon_index=-1
		if is_instance_valid(weapon): weapon.queue_free()
		weapon=null
		return
	if index==weapon_index or index<0 or index>=preload("res://scripts/weapon_catalog.gd").WEAPONS.size(): return
	weapon_index = index
	if is_instance_valid(weapon): weapon.queue_free()
	var model: Dictionary = preload("res://scripts/weapon_model_builder.gd").new().build(index)
	muzzle=model.muzzle
	weapon = model.root
	weapon.position = Vector3(.16,1.15,-.27)
	add_child(weapon)
func get_visibility() -> float: return visibility_factor
func get_noise_level() -> float: return noise
func _ready() -> void:
	character=preload("res://scripts/field_character.gd").new()
	character.player_slot=player_slot
	character.coat_color=Color("52675c") if peer_id%2 else Color("876449")
	add_child(character)
	area = hitbox(self,peer_id)
	var label := Label3D.new(); status_label=label
	label.text = "P%d"%player_slot
	label.font_size = 32
	label.pixel_size = .004
	label.position.y = 2.05
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
static func hitbox(parent: Node3D,id: int) -> Area3D:
	var hit := Area3D.new()
	hit.collision_layer = 2
	hit.collision_mask = 0
	hit.set_meta("hunter_peer",id)
	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .28
	capsule.height = 1.8
	collision.shape = capsule
	collision.position.y = .9
	hit.add_child(collision)
	parent.add_child(hit)
	return hit

func _process(delta: float) -> void:
	var remaining: float=get_parent().coop.revive_seconds_left(peer_id) if health<=0 else 0.0
	var seconds:=ceili(remaining) if health<=0 else -1
	if seconds!=label_seconds or label_slot!=player_slot:
		label_seconds=seconds
		label_slot=player_slot
		status_label.text="P%d / "%player_slot+(("DOWN / REVIVE %ds"%seconds if seconds>0 else "DOWN / PAID REVIVE") if health<=0 else "HUNTER")
		status_label.modulate=Color("ffbb77") if health<=0 else preload("res://scripts/christmas_hat.gd").color_for(player_slot)
	if is_instance_valid(weapon): weapon.visible=health>0 and not is_climbing
	if not previous_position.is_finite(): previous_position=position
	if health<=0:
		if not fall:
			settle_downed()
			step_travel = 0
			fall = preload("res://scripts/ragdoll_pose.gd").new()
			fall.start(character,get_parent(),Transform3D.IDENTITY,.89,.26,-1.0 if peer_id%2 else 1.0)
		fall.advance(delta)
		previous_position=position
		return
	if fall:
		fall.restore()
		fall=null
	var distance:=Vector2(position.x-previous_position.x,position.z-previous_position.z).length()
	if distance>0 and distance<3.0 and not is_climbing and jump_height<.04 and not get_meta("cat_riding",false):
		step_travel+=distance
		if step_travel >= (1.22 if is_crouching else 1.78):
			step_travel=0
			var game=get_parent()
			if game.get("sounds") and game.sounds.has_method("surface_at") and not game.coop.local_partners.has(peer_id) and (not game.get("boats") or game.boats.occupied(peer_id)<0) and game.player.position.distance_squared_to(position)<400:
				game.sounds.footstep_at(position,game.sounds.surface_at(game.world,position),.39 if is_crouching else 1.0)
	elif distance>=3: step_travel=0
	var moved:=distance/maxf(delta,.001)
	rendered_speed=lerpf(rendered_speed,minf(10,moved),1-exp(-delta*8))
	previous_position=position
	character.seated=bool(get_meta("cat_riding",false))
	character.airborne=jump_height>.06 and not is_climbing
	character.climbing=is_climbing and health>0
	character.set_motion(maxf(rendered_speed,_actual_speed) if health>0 else 0,is_crouching,true,mauling!=0)
	character.rotation.y=lerp_angle(character.rotation.y,0,1-exp(-delta*24))
	character.position.x=lerpf(character.position.x,0,1-exp(-delta*22))
	character.position.z=lerpf(character.position.z,0,1-exp(-delta*22))
	character.position.y=lerpf(character.position.y,0.0,1-exp(-delta*12))
	area.position.y=0.0
	area.scale.y=.75 if is_crouching else 1.0
	if is_instance_valid(weapon):
		weapon.position.x=.16+character.position.x; weapon.position.z=-.27+character.position.z
		weapon.position.y=lerpf(weapon.position.y,(.78 if is_crouching else 1.15)+character.position.y,1-exp(-delta*12))

func settle_downed() -> void:
	var game=get_parent()
	var base:=position-Vector3.UP*jump_height
	if game.get("world") and is_climbing:
		base=game.world.tower_access.bottom_exit
	is_climbing=false; jump_height=0; _actual_speed=0
	if not game.get("world"): return
	var ground: float=game.world.tower_access.support_height(base)
	if not is_finite(ground): ground=game.world.nav.height_at(base.x,base.z)
	if is_finite(ground): position=Vector3(base.x,ground,base.z)
	else:
		var cell: int=game.world.nav.nearest(base.x,base.z,12)
		position=game.world.nav.point(cell) if cell>=0 else game.world.exterior_rally_point

func set_beast(value: bool) -> void:
	if not is_instance_valid(character) or character.beast == value: return
	fall=null
	character.queue_free()
	character=preload("res://scripts/field_character.gd").new(); character.beast=value
	character.player_slot=player_slot
	add_child(character)

func set_player_slot(slot: int) -> void:
	slot=clampi(slot,1,4)
	if player_slot==slot: return
	player_slot=slot
	if not is_instance_valid(character): return
	# Used when an authoritative roster first assigns a slot. Rebuild once so
	# old baked hat colours cannot linger after a disconnect/rejoin.
	var beast_value: bool=character.beast
	fall=null
	character.queue_free()
	character=preload("res://scripts/field_character.gd").new()
	character.beast=beast_value; character.player_slot=player_slot
	character.coat_color=Color("52675c") if peer_id%2 else Color("876449")
	add_child(character)

func set_network_pose(point: Vector3,heading: float) -> void:
	# Root stays authoritative for hits; smooth only the visible model.
	var old:=character.global_transform
	position=point; rotation.y=heading
	if health>0 and not fall:
		if old.origin.distance_squared_to(point)<4.0:
			character.global_transform=old
		else:
			character.position=Vector3.ZERO
			character.rotation.y=0
