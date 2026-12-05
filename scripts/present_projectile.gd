extends "res://scripts/raider_projectile.gd"
## Slow, straight, non-homing gifts: the aimed point is fixed at release.
const SPEED := 8.0
const HIT_RADIUS := .60
static func make_visual() -> Node3D:
	var root:=Node3D.new()
	for i in 3:
		var piece:=MeshInstance3D.new(); var mesh:=BoxMesh.new()
		mesh.size=Vector3(.46,.46,.46) if i==0 else Vector3(.49,.10,.49) if i==1 else Vector3(.10,.49,.49)
		piece.mesh=mesh
		var material:=StandardMaterial3D.new(); material.albedo_color=Color("c93746") if i==0 else Color("ffdd65")
		material.emission_enabled=true; material.emission=material.albedo_color; material.emission_energy_multiplier=.28
		piece.material_override=material; root.add_child(piece)
	return root
func _ready() -> void:
	spec={"id":"enemy_present"}; add_to_group("enemy_bolts"); add_child(make_visual())
func _physics_process(delta: float) -> void:
	if game.coop.client(): return
	if not is_instance_valid(attacker) or attacker.dead or life>12: queue_free(); return
	if not game.is_playing(): return
	life+=delta
	var next:=position+velocity*delta
	var query:=PhysicsRayQueryParameters3D.create(position,next,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3=hit.position if not hit.is_empty() else next
	var chosen: Node3D
	var nearest:=INF
	for victim in [game.player]+game.coop.avatars.values():
		var hp: float=game.health if victim==game.player else victim.health
		if hp<=0 or game.world.is_safe_position(victim.position): continue
		var chest: Vector3=victim.position+Vector3.UP
		var closest:=Geometry3D.get_closest_point_to_segment(chest,position,end)
		if closest.distance_to(chest)>HIT_RADIUS: continue
		if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(position,chest,1)).is_empty(): continue
		var distance:=position.distance_squared_to(closest)
		if distance<nearest: nearest=distance; chosen=victim
	if is_instance_valid(chosen):
		attacker.strike(chosen,power); queue_free(); return
	if not hit.is_empty():
		game.coop.surface_impact(hit.position,hit.normal,"wood")
		if game.coop.active: game.coop.send_all("surface_impact",[hit.position,hit.normal,"wood"])
		queue_free(); return
	position=next; rotation+=Vector3(.5,1.4,.3)*delta
