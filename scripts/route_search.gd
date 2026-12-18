extends RefCounted
const CoastGraph=preload("res://scripts/coastal_nav.gd")
## Incremental A*: per-render budget of 3 ms solo or 1.2 ms in split-screen. Searches retain state
## across frames instead of repeatedly blocking a render with thousands of cells.
## A modest heuristic weight favors prompt valid detours over exact shortest paths.
const HEURISTIC_WEIGHT := 1.25
static var frame := -1
static var spent := 0
var nav: RefCounted
var source := -1
var target := -1
var origin := Vector3.ZERO
var end := Vector3.ZERO
var queue: Array=[]
var costs: Dictionary={}
var parents: Dictionary={}
var closed: Dictionary={}
var finished := false
var result := PackedVector3Array()
var reversing := -1
var raw := PackedVector3Array()
func start(navigation: RefCounted,a: Vector3,b: Vector3) -> void:
	queue.clear(); costs.clear(); parents.clear(); closed.clear()
	result.clear(); raw.clear(); reversing=-1; finished=false
	nav=navigation; origin=a
	source=nav.at(a.x,a.z); target=nav.at(b.x,b.z)
	if not nav.valid(source): source=nav.nearest(a.x,a.z,3)
	if not nav.valid(target): target=nav.nearest(b.x,b.z,3)
	if source<0 or target<0: finished=true; return
	# The published field proves which endpoints share its connected component.
	# Do not spend thousands of expansions on an isolated floor or shoreline.
	if not nav.reachable.is_empty() and (nav.distances[source]>=0)!=(nav.distances[target]>=0):finished=true;return
	end=nav.point(target); costs[source]=0.0; push([0.0,source])
func push(entry: Array) -> void:
	queue.append(entry); var i:=queue.size()-1
	while i>0:
		var parent: int=(i-1)/2
		if queue[parent][0]<=queue[i][0]: break
		var swap=queue[parent]; queue[parent]=queue[i]; queue[i]=swap; i=parent
func pop() -> Array:
	var top: Array=queue[0]; var last=queue.pop_back()
	if queue.is_empty(): return top
	queue[0]=last; var i:=0
	while true:
		var child:=i*2+1
		if child>=queue.size(): break
		if child+1<queue.size() and queue[child+1][0]<queue[child][0]: child+=1
		if queue[i][0]<=queue[child][0]: break
		var swap=queue[i]; queue[i]=queue[child]; queue[child]=swap; i=child
	return top
var _waiting:=false

func advance() -> void:
	if finished or _waiting:return
	if Engine.is_in_physics_frame() and nav.has_meta("planning_queue"):
		var jobs:Array=nav.get_meta("planning_queue")
		jobs.append(weakref(self))
		_waiting=true
		return
	_expand()

# Keep the same search state and collision graph. Weak references allow
# a dead animal or a changed goal to cancel a queued search immediately.
static func pump(jobs:Array,limit_us:int) -> void:
	var until:=Time.get_ticks_usec()+limit_us
	var count:=jobs.size()
	while count>0 and Time.get_ticks_usec()<until:
		count-=1
		var job=jobs.pop_front().get_ref()
		if job==null:continue
		job._waiting=false
		if not job.finished:job._expand(until)

func _expand(limit:int=0) -> void:
	var current:=Engine.get_process_frames()
	if current!=frame: frame=current; spent=0
	var budget:=1200 if nav.get_meta("split_budget",false) else 3000
	if spent>=budget: return
	var start_time:=Time.get_ticks_usec()
	var deadline:=start_time+mini(350 if budget==1200 else 550,budget-spent)
	if limit>0:deadline=mini(limit,deadline)
	while Time.get_ticks_usec()<deadline:
		if reversing>=0:
			if reversing==source:
				raw.reverse(); result=raw; finished=true; break
			raw.append(nav.point(reversing)); reversing=parents[reversing]; continue
		if queue.is_empty() or closed.size()>24000: finished=true; break
		var entry=pop(); var id: int=entry[1]
		if closed.has(id): continue
		if id==target: reversing=id; continue
		closed[id]=true
		var here: Vector3=nav.point(id)
		var verified:=nav is CoastGraph
		for next in (nav._connections(id) if verified else nav.adjacent(id)):
			if closed.has(next): continue
			var point: Vector3=nav.point(next)
			if not verified and not nav.edge_clear(id,next): continue
			var cost: float=costs[id]+here.distance_to(point)
			if cost>=float(costs.get(next,INF)): continue
			costs[next]=cost; parents[next]=id
			push([cost+point.distance_to(end)*HEURISTIC_WEIGHT,next])
	spent+=Time.get_ticks_usec()-start_time
