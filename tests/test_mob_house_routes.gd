extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func run() -> void:
	var world:=IslandWorld.new(); root.add_child(world)
	await process_frame
	world.set_process(false); world.weather.set_process(false)
	var nav=world.wolf_nav
	print("OUTDOOR_GRAPH reachable=",nav.reachable.size()," total=",nav.size," rally=",world.exterior_rally_point)
	check(nav.reachable.size()>40000,"house exclusion preserves the connected outdoor world")
	for record in [{"name":"west bridge","point":Vector3(-13,1.818,0)},{"name":"south bridge approach","point":Vector3(5.25,3.368,13)},{"name":"southwest bridge approach","point":Vector3(-10,3.049,16.75)}]:
		var p: Vector3=record.point
		var cell: int=nav.nearest(p.x,p.z,.8)
		print("LANDING ",record.name," excluded=",world.is_mob_excluded(p)," cell=",cell," connected=",cell>=0 and nav.distances[cell]>=0)
		check(not world.is_mob_excluded(p) and cell>=0 and nav.distances[cell]>=0,record.name+" remains reachable")
	var invalid:=0
	for cell in nav.reachable:
		if world.is_mob_excluded(nav.point(cell)): invalid+=1
	check(invalid==0,"no reachable fine or coastal cell enters house or terrace")
	var recovered: Vector3=nav.recover_position(world.bed_position-Vector3.UP*8)
	check(not world.is_mob_excluded(recovered) and nav.distances[nav.at(recovered.x,recovered.z)]>=0,"under-house ground enemy recovers outside sanctuary")
	var start: Vector3=world.exterior_rally_point
	for destination in [Vector3(-13,1.818,0),Vector3(-10,3.049,16.75)]:
		var cell: int=nav.nearest_reachable(destination.x,destination.z,2)
		var search=preload("res://scripts/route_search.gd").new()
		if cell<0: check(false,"outdoor detour has connected destination"); continue
		search.start(nav,start,nav.point(cell))
		var search_usec:=0
		var frames_used:=0
		for frame in 1800:
			frames_used+=1
			var began:=Time.get_ticks_usec()
			for slice in 4: search.advance()
			search_usec+=Time.get_ticks_usec()-began
			if search.finished: break
			await process_frame
		var clear: bool=search.finished and not search.result.is_empty()
		print("DETOUR ",destination," finished=",search.finished," source=",search.source," target=",search.target," closed=",search.closed.size()," points=",search.result.size()," search_ms=",search_usec/1000.0," frames=",frames_used)
		var last: Vector3=start
		for p in search.result:
			clear=clear and nav.region_clear(last,p)
			last=p
		check(clear,"ground route goes around house to "+str(destination))
		var walking: Vector3=start
		var waypoints: PackedVector3Array=search.result.duplicate()
		var entered_zone:=false
		for step in 5000:
			while not waypoints.is_empty() and Vector2(walking.x-waypoints[0].x,walking.z-waypoints[0].z).length()<.09: waypoints.remove_at(0)
			if waypoints.is_empty(): break
			var movement: Vector3=waypoints[0]-walking; movement.y=0; movement=movement.limit_length(.08)
			walking=nav.move_position(walking,movement.x,movement.z)
			entered_zone=entered_zone or world.is_mob_excluded(walking)
		check(Vector2(walking.x-nav.point(cell).x,walking.z-nav.point(cell).z).length()<.2 and not entered_zone,"enemy movement completes outdoor detour to "+str(destination))
	world.queue_free(); await process_frame
	print("MOB_HOUSE_ROUTE_FAILURES=",failures)
	quit(1 if failures else 0)
