extends SceneTree
## Actual assembled world collision/navigation, without a game profile or sound.
var failures:=0
class Hunter extends "res://scripts/player.gd":
	func _ready() -> void: set_physics_process(false)
	func _tower_access(): return null
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	var started:=Time.get_ticks_msec()
	var world:=IslandWorld.new(); root.add_child(world); world.weather.set_process(false)
	var hunter:=Hunter.new(); root.add_child(hunter); hunter.nav=world.nav
	await physics_frame; await physics_frame
	var trees:=get_nodes_in_group(preload("res://scripts/tree_collision.gd").GROUP)
	check(trees.size()>=5,"assembled island registers separate tree colliders")
	var probe:=Node3D.new(); root.add_child(probe)
	var sphere:=SphereShape3D.new(); sphere.radius=.15
	var flight=preload("res://scripts/flight_navigation.gd").new(); flight.configure(probe,sphere,Vector3.ZERO)
	var checked:=0; var ground_hits:=0; var clear_flights:=0
	for tree: StaticBody3D in trees:
		var faces: PackedVector3Array=tree.get_child(0).shape.get_faces()
		for i in range(0,faces.size(),maxi(3,(faces.size()/180)*3)):
			if i+2>=faces.size(): continue
			var a: Vector3=tree.global_transform*faces[i]; var b: Vector3=tree.global_transform*faces[i+1]; var c: Vector3=tree.global_transform*faces[i+2]
			var normal: Vector3=(b-a).cross(c-a).normalized()
			if absf(normal.y)>.35: continue
			var center: Vector3=(a+b+c)/3
			var start: Vector3=center+normal*.7; var end: Vector3=center-normal*.7
			if not flight.clear_at(start) or not flight.clear_at(end): continue
			var ray:=PhysicsRayQueryParameters3D.create(start,end,1); ray.hit_back_faces=true
			var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or not hit.collider.is_in_group(preload("res://scripts/tree_collision.gd").GROUP): continue
			checked+=1; ground_hits+=1
			if flight.safe_fraction(start,end)>.999: clear_flights+=1
			if checked>=120: break
		if checked>=120: break
	check(checked>=80 and ground_hits==checked and clear_flights>=80,"real tree crossings remain solid to ground/LOS rays and clear to flight")
	var body_checks:=0; var body_failures:=0
	# The same queries must still stop against surviving authored building/terrain
	# triangles; no broad mask change is allowed to punch holes in the island.
	for body in world.find_children("*","StaticBody3D",true,false):
		if body.is_in_group(preload("res://scripts/tree_collision.gd").GROUP): continue
		if body.get_child_count()==0 or not body.get_child(0) is CollisionShape3D or not body.get_child(0).shape is ConcavePolygonShape3D: continue
		var faces: PackedVector3Array=body.get_child(0).shape.get_faces()
		for i in range(0,faces.size(),maxi(3,(faces.size()/12)*3)):
			if i+2>=faces.size():continue
			var a: Vector3=body.global_transform*faces[i]; var b: Vector3=body.global_transform*faces[i+1]; var c: Vector3=body.global_transform*faces[i+2]
			var normal: Vector3=(b-a).cross(c-a).normalized(); var center: Vector3=(a+b+c)/3
			if normal.length()<.5:continue
			var from: Vector3=center+normal*.7; var to: Vector3=center-normal*.7
			if not flight.clear_at(from):continue
			var ray:=PhysicsRayQueryParameters3D.create(from,to,1)
			var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
			if hit.is_empty() or hit.collider!=body:continue
			body_checks+=1
			if flight.safe_fraction(from,to)>.999:body_failures+=1
			break
	check(body_checks>30 and body_failures==0,"real building/terrain crossings still stop flight sweeps")
	var nav=world.nav; var hills:=0; var hill_failures:=0; var min_ratio:=1.0; var old_min_ratio:=1.0
	for i in range(0,nav.size,71):
		if not nav.valid(i):continue
		var a: Vector3=nav.point(i)
		if nav.deck_at(a.x,a.z)>=0:continue
		for j in nav.adjacent(i):
			var b: Vector3=nav.point(j); var rise:=absf(a.y-b.y)
			if rise<.10 or rise>.6 or a.distance_to(b)>1.8 or not nav.line_clear(a.x,a.z,b.x,b.z):continue
			var position:=a
			for tick in 45:
				var d:=b-position;d.y=0;d=d.limit_length(.08)
				position=hunter.move_ground(position,d.x,d.z)
			hills+=1
			if Vector2(position.x-b.x,position.z-b.z).length()>.15:hill_failures+=1
			var d: Vector3=(b-a); d.y=0; d=d.normalized()*.04
			var raw: Vector3=nav.move_position(a,d.x,d.z)
			var actual: Vector3=hunter.move_ground(a,d.x,d.z)
			if Vector2(raw.x-a.x,raw.z-a.z).length()>.039:
				min_ratio=minf(min_ratio,Vector2(actual.x-a.x,actual.z-a.z).length()/.04)
				old_min_ratio=minf(old_min_ratio,.28 if absf(raw.y-a.y)>.028 else 1.0)
			break
	check(hills>150 and hill_failures==0,"actual player controller traverses sampled island/coastal slopes in both directions")
	print("REAL_MOVEMENT tree_bodies=",trees.size()," tree_crossings=",checked," clear_tree_crossings=",clear_flights," solid_crossings=",body_checks," hills=",hills," hill_failures=",hill_failures," minimum_speed_ratio=",snappedf(min_ratio,.001)," previous_minimum=",old_min_ratio," elapsed_ms=",Time.get_ticks_msec()-started)
	hunter.queue_free(); probe.queue_free(); world.queue_free(); await process_frame; await process_frame
	print("REAL_MOVEMENT failures=",failures); quit(1 if failures else 0)
