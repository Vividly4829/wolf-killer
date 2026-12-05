extends SceneTree
## Validate the shipped island graph without spending time building render meshes.
var failures := 0
func _initialize() -> void:call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run() -> void:
	var world:=IslandWorld.new()
	world.world_data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/world.json"))
	world.exploration_data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/exploration.json"))
	for sample in world.exploration_data.deck_samples:world.world_data.grid.heights[int(sample[0])]=float(sample[1])
	preload("res://scripts/tower_house.gd").apply_navigation(world.world_data)
	world._read_cabin_footprint()
	preload("res://scripts/cabin_portal.gd").open_navigation(world.world_data.grid)
	world.nav=preload("res://scripts/coastal_nav.gd").new();world.nav.setup(world.world_data.grid)
	world._create_wolf_navigation()
	world.nav.extend_coast(world.exploration_data);world.wolf_nav.extend_coast(world.exploration_data)
	world._rebuild_bridge_approaches()
	world.wolf_nav.block_zone(world.is_mob_excluded)
	for nav in [world.nav,world.wolf_nav]:
		var label: String="player" if nav==world.nav else "enemy"
		var one_way:=0;var unsafe:=0;var checked:=0
		for i in nav.base_size:
			for k in 8:
				if not nav.links[i] & (1<<k):continue
				var j: int=i+nav._offsets[k]
				var reverse: int=nav.DIRS.find(-nav.DIRS[k])
				if not nav.links[j] & (1<<reverse):one_way+=1
		check(one_way==0,label+" fine-grid slope links are reversible")
		for i in nav.neighbors:
			if i%83!=0:continue
			for j in nav.neighbors[i]:
				checked+=1
				var a: Vector3=nav.point(i);var b: Vector3=nav.point(j)
				if nav.edge_clear(i,j) and not nav.line_clear(a.x,a.z,b.x,b.z):unsafe+=1
		check(checked>7000 and unsafe==0,label+" sampled coastal edges agree with continuous movement")
		var rally: Vector3=nav.point(nav.nearest(4.0,7.5,15.0))
		nav.field(rally.x,rally.z)
		check(nav.reachable.size()>100000,label+" outdoor graph retains island and mainland connectivity")
	for point in [Vector3(-13,1.818,0),Vector3(5.25,3.368,13),Vector3(-10,3.049,16.75)]:
		var cell: int=world.wolf_nav.nearest(point.x,point.z,.8)
		check(not world.is_mob_excluded(point) and cell>=0 and world.wolf_nav.distances[cell]>=0,"house exclusion preserves bridge landing "+str(point))
	var bridge_checks:=0;var bridge_failures:=0
	for bridge in world.exploration_data.bridges:
		var a:=Vector3(bridge.a[0],bridge.a[1],bridge.a[2]);var b:=Vector3(bridge.b[0],bridge.b[1],bridge.b[2])
		var side: Vector3=(b-a).cross(Vector3.UP).normalized()
		for offset in [-1.15,0.0,1.15]:
			for reverse in [false,true]:
				var start: Vector3=(b if reverse else a)+side*offset
				var end: Vector3=(a if reverse else b)+side*offset
				var position:=start;var error:=0.0
				var steps:=ceili(a.distance_to(b)/.10)
				for step in steps:
					var target: Vector3=start.lerp(end,float(step+1)/steps)
					var delta: Vector3=target-position;delta.y=0;delta=delta.limit_length(.15)
					position=world.nav.move_position(position,delta.x,delta.z)
					error=maxf(error,absf(position.y-target.y))
				bridge_checks+=1
				if position.distance_to(end)>.55 or error>.45:
					bridge_failures+=1;print("BRIDGE_FAILURE ",bridge.name," ",offset," ",reverse)
	check(bridge_checks>50 and bridge_failures==0,"all bridge widths and both travel directions remain traversable")
	var hill_checks:=0;var hill_failures:=0
	for i in range(world.nav.base_size,world.nav.size,137):
		var a: Vector3=world.nav.point(i)
		if world.nav.deck_at(a.x,a.z)>=0:continue
		for j in world.nav.adjacent(i):
			var b: Vector3=world.nav.point(j)
			if absf(a.y-b.y)<.10 or absf(a.y-b.y)>.6 or a.distance_to(b)>1.8:continue
			var position:=a
			for step in 30:
				var delta: Vector3=b-position;delta.y=0;delta=delta.limit_length(.08)
				position=world.nav.move_position(position,delta.x,delta.z)
			hill_checks+=1
			if not position.is_finite() or Vector2(position.x-b.x,position.z-b.z).length()>.15:hill_failures+=1
			break
	check(hill_checks>100 and hill_failures==0,"sampled sloping coastal routes complete without stalling")
	print("REAL_NAVIGATION_INTEGRITY_FAILURES=",failures," bridge_checks=",bridge_checks," hill_checks=",hill_checks)
	world.free();quit(1 if failures else 0)
