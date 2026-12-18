extends SceneTree
## Exercise connected goals, recovery and deck shortcuts on a small real nav graph.
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func exclusion(p: Vector3) -> bool:
	return p.x>=3 and p.x<=6 and p.z>=3 and p.z<=6
func run() -> void:
	var nav=preload("res://scripts/coastal_nav.gd").new()
	var heights: Array=[]; heights.resize(14*12); heights.fill(0.0)
	var blocked: Array=[]; blocked.resize(14*12); blocked.fill(0)
	# A valid but disconnected sample must never attract an outdoor enemy.
	for z in range(7,10):
		for x in range(9,12):
			if x!=10 or z!=8: blocked[z*14+x]=1
	nav.setup({"width":14,"depth":12,"cellSize":1.0,"origin":[0,0],"heights":heights,"blocked":blocked})
	nav.extend_coast({"points":[[-1,0,4],[2,0,4],[7,0,4],[4,0,4]],"edges":[[0,1],[1,2],[1,3],[3,2]],"joins":[[1,4*14+2],[2,4*14+7]],"bridges":[{"a":[2,0,4],"b":[7,0,4],"width":2.0}],"houses":[]})
	nav.block_zone(exclusion)
	nav.field(0,0)
	check(not nav.valid(nav.at(4,4)),"coastal samples cannot reopen excluded house cells")
	check(not nav.can_move(2,4,7,4),"deck shortcut cannot cross the house footprint")
	check(nav.deck_at(4,4)==-1,"deck height lookup respects the exclusion")
	check(not nav.adjacent(nav.base_size+1).has(nav.base_size+2),"sparse graph edges cannot jump across exclusion")
	check(nav.valid(nav.at(10,8)) and nav.distances[nav.at(10,8)]<0,"fixture contains a disconnected valid floor")
	var goal: int=nav.nearest_reachable(10,8,4)
	check(goal>=0 and nav.distances[goal]>=0 and goal!=nav.at(10,8),"goal projection rejects disconnected floor")
	var recovered: Vector3=nav.recover_position(Vector3(4,-20,4))
	check(not exclusion(recovered) and nav.distances[nav.at(recovered.x,recovered.z)]>=0,"actor under the house recovers onto connected ground")
	var pocket: Vector3=nav.recover_position(Vector3(10,0,8))
	check(nav.distances[nav.at(pocket.x,pocket.z)]>=0,"actor in isolated pocket recovers instead of getting stuck")
	var search=preload("res://scripts/route_search.gd").new()
	search.start(nav,Vector3(2,0,4),Vector3(7,0,4))
	for frame in 80:
		search.advance()
		if search.finished: break
		await process_frame
	check(search.finished and not search.result.is_empty(),"enemy finds an outdoor detour around house")
	# Check the asynchronous split scheduling against the immediate route.
	var jobs:Array=[]
	nav.set_meta("planning_queue",jobs)
	nav.set_meta("split_budget",true)
	var queued=preload("res://scripts/route_search.gd").new()
	queued.start(nav,Vector3(2,0,4),Vector3(7,0,4))
	await physics_frame
	queued.advance()
	queued.advance()
	check(jobs.size()==1,"physics can only queue a route once")
	for frame in 80:
		await process_frame
		preload("res://scripts/route_search.gd").pump(jobs,1000)
		if queued.finished:break
		await physics_frame
		queued.advance()
	check(queued.finished and queued.result==search.result,"scheduled and immediate searches agree")
	var cancelled=preload("res://scripts/route_search.gd").new()
	cancelled.start(nav,Vector3(2,0,4),Vector3(7,0,4))
	await physics_frame
	cancelled.advance()
	cancelled=null
	preload("res://scripts/route_search.gd").pump(jobs,1000)
	check(jobs.is_empty(),"retired route does not keep its owner alive")
	nav.remove_meta("planning_queue")
	nav.remove_meta("split_budget")
	var sample:=Vector2(1.25,1.5)
	var h:float=nav.height_at(sample.x,sample.y)
	var neighbors=nav.adjacent(nav.at(sample.x,sample.y))
	neighbors.clear()
	check(is_equal_approx(h,nav.height_at(sample.x,sample.y)) and not nav.adjacent(nav.at(sample.x,sample.y)).is_empty(),"cached terrain and links are isolated from callers")
	var walking:=Vector3(2,0,4)
	var points: PackedVector3Array=search.result.duplicate()
	var crossed:=false
	for step in 600:
		while not points.is_empty() and walking.distance_to(points[0])<.08: points.remove_at(0)
		if points.is_empty(): break
		var movement: Vector3=(points[0]-walking).limit_length(.08)
		walking=nav.move_position(walking,movement.x,movement.z)
		crossed=crossed or exclusion(walking)
	check(walking.distance_to(Vector3(7,0,4))<.15 and not crossed,"ground movement completes detour without entering house")
	var edge=preload("res://scripts/coastal_nav.gd").new()
	edge.setup({"width":14,"depth":12,"cellSize":1.0,"origin":[0,0],"heights":heights,"blocked":blocked})
	edge.block_zone(func(p: Vector3): return p.x>=3.1 and p.x<=6 and p.z>=3 and p.z<=6)
	edge.field(0,0)
	var stranded:=Vector3(3.2,0,4)
	check(edge.valid(edge.at(stranded.x,stranded.z)),"edge fixture rounds an excluded position to a valid cell")
	var rescued: Vector3=edge.recover_position(stranded)
	check(not edge.excluded_region.call(rescued) and rescued.distance_to(stranded)>.1,"exact excluded position recovers even when its sampled cell is valid")
	check(edge.move_position(rescued,-.2,0).distance_to(rescued)>.1,"recovered edge actor can walk away")
	var bridge=preload("res://scripts/coastal_nav.gd").new()
	bridge.setup({"width":3,"depth":3,"cellSize":.25,"origin":[0,0],"heights":[0,0,0,0,0,0,0,0,0],"blocked":[0,1,1,1,1,1,1,1,1]})
	bridge.extend_coast({"points":[[0,0,0],[1,0,1],[2,0,2]],"edges":[[0,1],[1,2]],"joins":[[0,0]],"bridges":[{"a":[0,0,0],"b":[2,0,2],"width":.9}],"houses":[]})
	bridge.field(0,0)
	var crossing=preload("res://scripts/route_search.gd").new(); crossing.start(bridge,Vector3.ZERO,Vector3(2,0,2))
	for frame in 80:
		crossing.advance()
		if crossing.finished: break
		await process_frame
	check(crossing.finished and not crossing.result.is_empty(),"sparse diagonal bridge routes do not require imaginary off-deck corner steps")
	var wolf=preload("res://scripts/wolf.gd").new(); wolf.nav=nav; wolf.position=Vector3(2,0,4)
	var pending=preload("res://scripts/route_search.gd").new(); pending.start(nav,wolf.position,Vector3(7,0,4))
	wolf.campaign_search=pending
	# A busy shared scheduler can leave a valid search pending longer than .35s.
	for tick in 30: wolf._update_stuck_recovery(wolf.position,Vector3.ZERO,3.0,1.0/60,0)
	check(wolf.campaign_search==pending and not pending.finished,"wolf preserves pending search through half a second of waiting")
	for tick in 30: wolf._update_stuck_recovery(wolf.position,Vector3.RIGHT,3.0,1.0/60,0)
	check(wolf.campaign_search==pending,"pack separation cannot cancel pending wolf search")
	for frame in 80:
		pending.advance()
		if pending.finished: break
		await process_frame
	check(pending.finished and not pending.result.is_empty(),"preserved wolf search can finish its house detour")
	wolf.campaign_search=null; wolf.campaign_route=pending.result.duplicate()
	for tick in 30: wolf._update_stuck_recovery(wolf.position,Vector3.RIGHT,3.0,1.0/60,0)
	check(wolf.campaign_route.is_empty() and wolf._unstick_left>0,"genuinely blocked completed route still triggers a sidestep")
	wolf.free()
	print("MOB_NAVIGATION_FAILURES=",failures)
	quit(1 if failures else 0)
