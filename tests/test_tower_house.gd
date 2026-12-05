extends SceneTree
## Verifies playable navigation and physical doorway clearance after the remodel.
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func original_fixture_triangles(world: Node3D, bounds: AABB) -> int:
	var found := 0
	for instance: MeshInstance3D in world.get_node("OriginalIsland").find_children("*","MeshInstance3D",true,false):
		var faces := instance.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var center: Vector3=instance.global_transform*((faces[i]+faces[i+1]+faces[i+2])/3)
			if bounds.has_point(center):found+=1
	return found
func check_legacy_mesh_attributes() -> void:
	# A partly removed scenery mesh must retain attributes on its surviving faces.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-7,4.4,11.5),Vector3(-7.1,4.4,11.5),Vector3(-7,4.5,11.5),Vector3(30,4.4,30),Vector3(31,4.4,30),Vector3(30,4.4,31)])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,3,4,5])
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	for index in 6:
		normals.append(Vector3.UP)
		tangents.append_array(PackedFloat32Array([1,0,0,1]))
		colors.append(Color(float(index)/6,.5,1))
		uv.append(Vector2(float(index)/6,.25))
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TANGENT]=tangents
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var original := ArrayMesh.new()
	original.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var material := StandardMaterial3D.new()
	original.surface_set_material(0,material)
	var filtered: Mesh=preload("res://scripts/tower_house.gd")._clear_legacy_terrace_fixtures(original,Transform3D.IDENTITY)
	check(filtered.get_surface_count()==1 and filtered.get_faces().size()==3,"partial terrace cleanup keeps a valid remaining triangle")
	var kept := filtered.surface_get_arrays(0)
	var before := original.surface_get_arrays(0)
	var attributes_preserved := filtered.surface_get_material(0)==material
	for attribute in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV]:
		attributes_preserved=attributes_preserved and kept[attribute]==before[attribute]
	check(attributes_preserved,"partial terrace cleanup preserves vertex attributes and material")
func check_connected_rooms(world: Node3D) -> void:
	var indoor=preload("res://scripts/coastal_nav.gd").new()
	indoor.setup(world.world_data.grid.duplicate(true))
	indoor.block_zone(func(point: Vector3):return not world.is_safe_position(point))
	var player=preload("res://scripts/player.gd").new()
	player.nav=indoor
	player.set_physics_process(false)
	world.add_child(player)
	player.position=world.spawn_position
	for room: Dictionary in preload("res://scripts/tower_house.gd").data().room_targets:
		var destination := Vector3(room.point[0],room.point[1],room.point[2])
		var cell: int=indoor.nearest(destination.x,destination.z,.45)
		var clear := cell>=0
		if cell>=0:
			destination=indoor.point(cell)
			indoor.field(destination.x,destination.z)
			for step in 2200:
				var current: Vector3=player.position
				if Vector2(current.x-destination.x,current.z-destination.z).length()<.18:break
				var next: Vector3=indoor.next_point(current.x,current.z)
				if not next.is_finite():clear=false;break
				var delta: Vector3=(next-current).limit_length(.07)
				var moved: Vector3=player.move_ground(current,delta.x,delta.z)
				if moved.distance_to(current)<.0001:clear=false;break
				for height in [.65,1.4,1.78]:
					if not world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(current+Vector3.UP*height,moved+Vector3.UP*height,1)).is_empty():clear=false;break
				if not clear:break
				player.position=moved
			clear=clear and Vector2(player.position.x-destination.x,player.position.z-destination.z).length()<.18
		if not clear:print("INDOOR_ROUTE_BLOCKED ",room.name," at ",player.position," target ",destination)
		check(clear,"continuous indoor player route to "+str(room.name))
	player.free()
func check_white_exterior(world: Node3D) -> void:
	var red_vertices := 0
	var white_vertices := 0
	for instance: MeshInstance3D in world.get_node("ApprovedTowerHouse").find_children("*","MeshInstance3D",true,false):
		if not str(instance.name).begins_with("TowerHouse_"):continue
		for surface in instance.mesh.get_surface_count():
			var colors: PackedColorArray=instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
			for color: Color in colors:
				if absf(color.r-.39)<.005 and absf(color.g-.025)<.005 and absf(color.b-.019)<.005:red_vertices+=1
				if absf(color.r-.78)<.005 and absf(color.g-.77)<.005 and absf(color.b-.71)<.005:white_vertices+=1
	check(red_vertices==0 and white_vertices>10000,"retained red facade now matches the white house weatherboards")
func run() -> void:
	check_legacy_mesh_attributes()
	var world := IslandWorld.new()
	root.add_child(world)
	await process_frame
	check(world.get_node("CabinComfort").doors.is_empty(),"automatic door leaves removed from house routes")
	await physics_frame
	world.set_process(false)
	world.weather.set_process(false)
	check_connected_rooms(world)
	check_white_exterior(world)
	var nav := world.nav
	check(world.has_node("ApprovedTowerHouse"),"approved house model is instantiated")
	check(nav.reachable.size()>40000,"house keeps the island navigation connected")
	for target: Dictionary in [
		{"name":"spawn","point":world.spawn_position},
		{"name":"recovery bed aisle","point":world.bed_position},
		{"name":"standing wake point","point":world.bed_wake_position},
		{"name":"new west entrance","point":Vector3(-10,3.87,4.75)},
		{"name":"connecting wing","point":Vector3(-8.5,3.87,7.5)},
		{"name":"lighthouse ground floor","point":Vector3(-7.25,3.88,11.75)},
		{"name":"tower armory approach","point":world.shop_position+Vector3(-1,0,0)},
		{"name":"cleared living-room table footprint","point":Vector3(-.5,3.85,2.5)},
	]:
		var p: Vector3 = target.point
		var cell := nav.nearest(p.x,p.z,.40)
		check(cell>=0 and nav.distances[cell]>=0,"reachable "+str(target.name))
	check(world.is_safe_position(world.bed_wake_position),"wake point remains indoors")
	check(world.is_safe_position(Vector3(-7.25,3.88,11.75)),"lighthouse room belongs to cabin interior")
	check(world.is_safe_position(world.shop_position),"armory is inside the lighthouse")
	check(not world.wolf_nav.valid(world.wolf_nav.at(-7.25,11.75)),"wolves cannot enter lighthouse sanctuary")
	for portal: Dictionary in preload("res://scripts/tower_house.gd").data().portals:
		var center := Vector3(portal.center[0],portal.center[1],portal.center[2])
		var direction := Vector3.FORWARD.rotated(Vector3.UP,float(portal.yaw))
		for height in [4.3,5.4]:
			center.y=height
			var query := PhysicsRayQueryParameters3D.create(center-direction*.65,center+direction*.65,1)
			var hit := world.get_world_3d().direct_space_state.intersect_ray(query)
			check(hit.is_empty(),"doorway physically open at "+str(center))
	var west: Dictionary = preload("res://scripts/tower_house.gd").data().portals[2]
	var wall_center := Vector3(west.center[0],4.9,west.center[2])+Vector3.RIGHT.rotated(Vector3.UP,float(west.yaw))*1.0
	var wall_normal := Vector3.FORWARD.rotated(Vector3.UP,float(west.yaw))
	check(not world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(wall_center-wall_normal*.8,wall_center+wall_normal*.8,1)).is_empty(),"wall beside west doorway retains collision")
	for clearance: Dictionary in [
		{"label":"former glass terrace fence","a":Vector3(1.2,4.5,4.2),"b":Vector3(2.2,4.5,4.2)},
		{"label":"former white terrace rail and post","a":Vector3(-4.6,4.5,12.3),"b":Vector3(-3.3,4.5,12.3)},
		{"label":"former upper tower railing","a":Vector3(-9.6,8.1,11.5),"b":Vector3(-8.7,8.1,11.5)},
		{"label":"removed living-room table","a":Vector3(-1.3,4.3,2.46),"b":Vector3(.1,4.3,2.46)},
	]:
		check(world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(clearance.a,clearance.b,1)).is_empty(),"clear collision at "+str(clearance.label))
	check(original_fixture_triangles(world,AABB(Vector3(4.3,4.2,8.1),Vector3(.65,.8,.9)))==0,"legacy green stair rail is removed from visible original-island geometry")
	var armory_approach := world.shop_position+Vector3(-1,0,0)
	nav.field(armory_approach.x,armory_approach.z)
	var inside_walk := nav.point(nav.nearest(-8.5,7.5,.5))
	for step in 600:
		if Vector2(inside_walk.x-armory_approach.x,inside_walk.z-armory_approach.z).length()<.3:break
		var next := nav.next_point(inside_walk.x,inside_walk.z)
		if not next.is_finite():break
		var movement := next-inside_walk
		movement.y=0
		movement=movement.limit_length(.09)
		inside_walk=nav.move_position(inside_walk,movement.x,movement.z)
	check(Vector2(inside_walk.x-armory_approach.x,inside_walk.z-armory_approach.z).length()<.3,"player can walk from wing into tower armory")
	var exit_point := nav.point(nav.nearest(-.75,5.6,1.0))
	nav.field(exit_point.x,exit_point.z)
	var walking := world.bed_wake_position
	for step in 600:
		if walking.distance_to(exit_point)<.2: break
		var next := nav.next_point(walking.x,walking.z)
		if not next.is_finite():break
		var movement := next-walking
		movement.y=0
		movement=movement.limit_length(.09)
		walking=nav.move_position(walking,movement.x,movement.z)
	check(walking.distance_to(exit_point)<.2,"player can walk from recovery bed through retained exit")
	if "--capture" in OS.get_cmdline_user_args():
		root.mode=Window.MODE_WINDOWED
		root.size=Vector2i(1280,720)
		world.weather.hour=12
		world.weather.condition="clear"
		world.weather.blood_moon=false
		world.weather.apply()
		var camera := Camera3D.new()
		root.add_child(camera)
		camera.current=true
		camera.fov=55
		camera.position=Vector3(-22,14,25)
		camera.look_at(Vector3(-4.8,5.9,5.7))
		await create_timer(.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/tower-house-west.png")
		camera.position=Vector3(12,12,22)
		camera.look_at(Vector3(-4.3,5.7,5.5))
		await create_timer(.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/tower-house-east.png")
		camera.queue_free()
	print("TOWER_HOUSE_FAILURES=",failures)
	world.queue_free()
	await process_frame
	quit(1 if failures else 0)
