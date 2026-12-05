extends SceneTree
## Verifies playable navigation and physical doorway clearance after the remodel.
var failures := 0
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures += 1
func run() -> void:
	var world := IslandWorld.new()
	root.add_child(world)
	await process_frame
	# Exercise the existing automatic doors in their open traversal state.
	world.get_node("CabinComfort").set_process(false)
	for door: Node3D in world.get_node("CabinComfort").doors:door.rotation.y=-1.35
	await physics_frame
	world.set_process(false)
	world.weather.set_process(false)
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
		{"name":"new armory approach","point":world.shop_position+Vector3(0,0,1.6)},
	]:
		var p: Vector3 = target.point
		var cell := nav.nearest(p.x,p.z,.40)
		check(cell>=0 and nav.distances[cell]>=0,"reachable "+str(target.name))
	check(world.is_safe_position(world.bed_wake_position),"wake point remains indoors")
	check(world.is_safe_position(Vector3(-7.25,3.88,11.75)),"lighthouse room belongs to cabin interior")
	check(not world.is_safe_position(world.shop_position),"armory stays outside the new house")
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
