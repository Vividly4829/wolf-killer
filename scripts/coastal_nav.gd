extends IslandNav
## Original quarter-metre island grid plus sparse one-metre coastal samples.
var base_size := 0
var extras := PackedVector3Array()
var lookup: Dictionary = {}
var neighbors: Dictionary = {}
var working := PackedInt32Array()
var work_queue := PackedInt32Array()
var work_head := 0
var work_tail := 0
var requested := Vector2.INF
var crossings: Array = []
var deck_index:Dictionary={}
var deck_planes:Array=[]
var _edge_cache: Dictionary={}
var _adjacent_cache: Dictionary={}
var _height_stencils: Dictionary={}
var _projected_goals: Dictionary={}
var _room_scores: Dictionary={}
var _baked_verified := false
var _baked_invalid: Dictionary={}

# A single process may open the menu world and then up to four independent
# viewports. Copy the finished graph before play, never a live hunter's field.
# Each seat owns its search buffers, collision masks and exclusion callable.
func copy_initial_graph(from: IslandNav, exclusion := Callable()) -> void:
	_invalidate_graph()
	width=from.width; depth=from.depth; size=from.size
	cell_size=from.cell_size; origin=from.origin
	heights=from.heights.duplicate(); blocked=from.blocked.duplicate()
	links=from.links.duplicate(); _offsets=from._offsets.duplicate()
	distances=from.distances.duplicate(); reachable=from.reachable.duplicate()
	_queue.resize(size)
	excluded_region=exclusion
	base_size=from.base_size
	extras=from.extras.duplicate()
	lookup=from.lookup.duplicate()
	neighbors=from.neighbors.duplicate(true)
	crossings=from.crossings.duplicate(true)
	deck_index=from.deck_index.duplicate(true)
	deck_planes=from.deck_planes.duplicate(true)
	_baked_verified=from._baked_verified
	_baked_invalid=from._baked_invalid.duplicate()

func _invalidate_graph() -> void:
	_edge_cache.clear();_adjacent_cache.clear();_height_stencils.clear();_room_scores.clear();_projected_goals.clear()
	_baked_verified=false;_baked_invalid.clear()

func use_edge_validation(record: Dictionary,exclusion_identity: Variant=null) -> bool:
	_invalidate_graph()
	if not preload("res://scripts/navigation_edge_cache.gd").matches(self,record,exclusion_identity):return false
	for key in record.invalid_edges:_baked_invalid[int(key)]=true
	_baked_verified=true
	return true

func load_edge_validation(name: String,exclusion_identity: Variant=null) -> bool:
	return use_edge_validation(preload("res://scripts/navigation_edge_cache.gd").read_record(name),exclusion_identity)

func setup(grid: Dictionary) -> void:
	base_size=0; extras.clear(); lookup.clear(); neighbors.clear()
	working.clear(); work_queue.clear(); work_head=0; work_tail=0
	requested=Vector2.INF; crossings.clear(); deck_index.clear(); deck_planes.clear()
	_invalidate_graph()
	super.setup(grid)

func block_zone(predicate: Callable) -> void:
	super.block_zone(predicate)
	_invalidate_graph()
	for id in neighbors:
		var kept := PackedInt32Array()
		if valid(id):
			for other in neighbors[id]:
				if valid(other) and region_clear(point(id),point(other)): kept.append(other)
		neighbors[id]=kept
	working=PackedInt32Array(); work_head=0; work_tail=0; requested=Vector2.INF

func edge_clear(from: int,to: int) -> bool:
	if not valid(from) or not valid(to):return false
	if base_size==0:return true
	if from<base_size and to<base_size:
		var direction:=Vector2i(to%width-from%width,int(to/width)-int(from/width))
		var k:=DIRS.find(direction)
		if k>=0 and links[from] & (1<<k):return true
	var key: int=(mini(from,to)<<32)|maxi(from,to)
	if _baked_verified and neighbors.get(from,PackedInt32Array()).has(to):return not _baked_invalid.has(key)
	if _edge_cache.has(key):return _edge_cache[key]
	var a:=point(from); var b:=point(to)
	var fine_bounds:=Rect2(origin-Vector2.ONE*cell_size,Vector2(width+1,depth+1)*cell_size)
	var near_fine: bool=fine_bounds.has_point(Vector2(a.x,a.z)) or fine_bounds.has_point(Vector2(b.x,b.z))
	var near_deck: bool=deck_index.has(Vector2i(floori(a.x/8),floori(a.z/8))) or deck_index.has(Vector2i(floori(b.x/8),floori(b.z/8)))
	var delta:=Vector2(b.x-a.x,b.z-a.z)
	if not near_fine and not near_deck and absf(delta.x)<=1.001 and absf(delta.y)<=1.001:
		if absf(a.y-b.y)>STEP_HEIGHT:_edge_cache[key]=false;return false
		# A one-metre diagonal can round through either orthogonal sample,
		# depending on the actor's exact position and frame step. Both must link.
		if absf(delta.x)>.5 and absf(delta.y)>.5:
			for corner in [at(a.x,b.z),at(b.x,a.z)]:
				if not valid(corner) or not neighbors.get(from,PackedInt32Array()).has(corner) or not neighbors.get(corner,PackedInt32Array()).has(to):_edge_cache[key]=false;return false
				var corner_height:=point(corner).y
				if absf(corner_height-a.y)>STEP_HEIGHT or absf(corner_height-b.y)>STEP_HEIGHT:_edge_cache[key]=false;return false
		_edge_cache[key]=true
		return true
	# Mixed fine/coastal seams and bridge junctions need a continuous movement
	# check, not merely the existence of an endpoint pair in the coarse graph.
	var clear: bool=line_clear(a.x,a.z,b.x,b.z) and line_clear(b.x,b.z,a.x,a.z)
	_edge_cache[key]=clear
	return clear

func request_field(x: float,z: float) -> void:
	requested = Vector2(x,z)

func pump_field() -> void:
	if work_head >= work_tail:
		if not requested.is_finite(): return
		var start := nearest_reachable(requested.x,requested.y,12) if not reachable.is_empty() else nearest(requested.x,requested.y,2)
		requested = Vector2.INF
		if start < 0: return
		working.resize(size)
		working.fill(-1)
		work_queue.resize(size)
		work_queue[0] = start
		working[start] = 0
		work_head = 0
		work_tail = 1
	var deadline := Time.get_ticks_usec()+1400
	while work_head < work_tail:
		var i := work_queue[work_head]
		work_head += 1
		for j in _connections(i):
			if working[j] < 0:
				working[j] = working[i]+1
				work_queue[work_tail] = j
				work_tail += 1
		if work_head % 64 == 0 and Time.get_ticks_usec() >= deadline: return
	_projected_goals.clear()
	distances = working
	reachable = work_queue.slice(0,work_tail)
	working = PackedInt32Array()

func extend_coast(data: Dictionary) -> void:
	crossings = data.get("bridges",[]).duplicate()
	for house: Dictionary in data.get("houses",[]):
		crossings.append({"a":house.door,"b":house.end})
	_build_deck_index()
	base_size = size
	for p: Array in data.points:
		lookup[Vector2i(int(p[0]),int(p[2]))] = size
		extras.append(Vector3(p[0],p[1],p[2]))
		heights.append(float(p[1]))
		blocked.append(0)
		links.append(0)
		size += 1
	for pair: Array in data.edges: connect_nodes(base_size+int(pair[0]),base_size+int(pair[1]))
	for pair: Array in data.joins:
		if valid(int(pair[1])): connect_nodes(base_size+int(pair[0]),int(pair[1]))
	# Fine island cells take precedence in at(). Mirror existing coarse links
	# onto those canonical cells so overlap seams cannot trap moving actors.
	for pair:Array in data.edges:
		var pa:=point(base_size+int(pair[0])); var pb:=point(base_size+int(pair[1]))
		var ca:=at(pa.x,pa.z); var cb:=at(pb.x,pb.z)
		if ca!=cb and (ca<base_size or cb<base_size) and valid(ca) and valid(cb) and absf(point(ca).y-point(cb).y)<=STEP_HEIGHT:
			connect_nodes(ca,cb)
	distances.resize(size)
	for i in range(base_size,size):distances[i]=-1
	_queue.resize(size)

func connect_nodes(a: int,b: int) -> void:
	if not valid(a) or not valid(b) or a==b:return
	_invalidate_graph()
	if not neighbors.has(a): neighbors[a] = PackedInt32Array()
	if not neighbors.has(b): neighbors[b] = PackedInt32Array()
	if not neighbors[a].has(b): neighbors[a].append(b)
	if not neighbors[b].has(a): neighbors[b].append(a)

func at(x: float,z: float) -> int:
	var old := super.at(x,z)
	if valid(old): return old
	return int(lookup.get(Vector2i(roundi(x),roundi(z)),-1))

func point(i: int) -> Vector3:
	return extras[i-base_size] if base_size > 0 and i >= base_size and i < size else super.point(i)

func height_at(x: float,z: float) -> float:
	var deck:=deck_at(x,z)
	if deck>=0: return deck_height(deck,x,z)
	var cell := at(x,z)
	if not valid(cell): return NAN
	# Interpolate only connected samples: walls and inaccessible water stay blocked.
	# Only interpolation weights change as an animal crosses a cell.
	var samples:PackedVector3Array
	if _height_stencils.has(cell):
		samples=_height_stencils[cell]
	else:
		var center:=point(cell)
		for neighbor in _connections(cell):
			var sample:=point(neighbor)
			if absf(sample.y-center.y)<=1.1:samples.append(sample)
		samples.append(center)
		if _height_stencils.size()<32768:_height_stencils[cell]=samples
	var spacing := 1.0 if cell>=base_size and base_size>0 else cell_size
	var weighted := 0.0
	var weight_sum := 0.0
	for p in samples:
		var weight := maxf(0,1.0-absf(p.x-x)/spacing)*maxf(0,1.0-absf(p.z-z)/spacing)
		weighted += p.y*weight
		weight_sum += weight
	return weighted/weight_sum if weight_sum>.001 else samples[-1].y

# Patrol offsets and path endpoints stay fixed for many ticks. Cache the
# exact query, including misses, only for the current connectivity field.
func nearest_reachable(x:float,z:float,radius:float=8.) -> int:
	if not has_meta("split_budget"):return super.nearest_reachable(x,z,radius)
	var key:=[x,z,radius]
	if _projected_goals.has(key):return _projected_goals[key]
	var cell:=super.nearest_reachable(x,z,radius)
	if _projected_goals.size()>=4096:_projected_goals.clear()
	_projected_goals[key]=cell
	return cell

func nearest(x: float,z: float,radius: float = 8.0) -> int:
	if radius<0 or not is_finite(x) or not is_finite(z):return -1
	var closest:=Vector2i(roundi(x),roundi(z))
	var center:=int(lookup.get(closest,-1))
	# An overlapping coastal sample bounds the entire fine-grid search.
	# This matters when a pack converges on a goal just outside the island.
	var limit:=radius
	if valid(center):
		var p:=point(center)
		limit=minf(limit,Vector2(p.x-x,p.z-z).length()+.00001)
	var best := super.nearest(x,z,limit)
	var score := INF if best<0 else Vector2(point(best).x-x,point(best).z-z).length_squared()
	if valid(center):
		var distance:=Vector2(point(center).x-x,point(center).z-z).length_squared()
		if distance<=radius*radius and distance<score:return center
	for ring in range(1,ceili(radius)+1):
		if score<pow(ring-.5,2): break
		for offset in range(-ring,ring+1):
			for delta in [Vector2i(offset,-ring),Vector2i(offset,ring),Vector2i(-ring,offset),Vector2i(ring,offset)]:
				var i:=int(lookup.get(closest+delta,-1))
				if not valid(i): continue
				var p:=point(i)
				var distance:=Vector2(p.x-x,p.z-z).length_squared()
				if distance<=radius*radius and distance<score: best=i; score=distance
	return best

func recover_position(p: Vector3) -> Vector3:
	var deck:=deck_at(p.x,p.z)
	if deck>=0 and not reachable.is_empty():
		var cell:=at(p.x,p.z)
		if valid(cell) and distances[cell]>=0:return Vector3(p.x,deck_height(deck,p.x,p.z),p.z)
		# Continuous bridge floors may have no fine or sparse sample underfoot.
		# Keep an actor on a supported span if either connected landing is walkable.
		var plane: Dictionary=deck_planes[deck]
		for endpoint in [Vector2(plane.a.x,plane.a.z),Vector2(plane.a.x,plane.a.z)+plane.line]:
			cell=nearest_reachable(endpoint.x,endpoint.y,2.0)
			if cell<0:continue
			var landing:=point(cell)
			if line_clear(p.x,p.z,landing.x,landing.z):return Vector3(p.x,deck_height(deck,p.x,p.z),p.z)
	return super.recover_position(p)

func can_move(ax: float,az: float,bx: float,bz: float) -> bool:
	if not region_clear(Vector3(ax,0,az),Vector3(bx,0,bz)): return false
	return _linked(ax,az,bx,bz,_deck_at(ax,az),_deck_at(bx,bz),at(ax,az),at(bx,bz))

func line_clear(ax: float,az: float,bx: float,bz: float) -> bool:
	# Each half-cell is shorter than the exclusion sampling interval. Reuse
	# the shared endpoints, preserving the exact samples and deck transitions.
	var steps:=maxi(1,ceili(Vector2(bx-ax,bz-az).length()/(cell_size*.5)))
	var check_zone:=crosses_exclusion_bounds(ax,az,bx,bz)
	if check_zone and excluded_region.call(Vector3(ax,0,az)):return false
	var x:=ax; var z:=az
	var deck:=_deck_at(x,z); var cell:=at(x,z)
	for step in range(1,steps+1):
		var nx:=lerpf(ax,bx,float(step)/steps); var nz:=lerpf(az,bz,float(step)/steps)
		if check_zone and excluded_region.call(Vector3(nx,0,nz)):return false
		var next_deck:=_deck_at(nx,nz); var next_cell:=at(nx,nz)
		if not _linked(x,z,nx,nz,deck,next_deck,cell,next_cell):return false
		x=nx; z=nz; deck=next_deck; cell=next_cell
	return true

func _linked(ax: float,az: float,bx: float,bz: float,from_deck: int,to_deck: int,a: int,b: int) -> bool:
	if from_deck>=0 and to_deck>=0:
		return absf(deck_height(from_deck,ax,az)-deck_height(to_deck,bx,bz))<=STEP_HEIGHT
	# Keep feet on a raised deck rather than accepting a water/ground sample
	# beside its handrail. Only level landings allow stepping off.
	if from_deck>=0 or to_deck>=0:
		var terrain:=b if from_deck>=0 else a
		var deck_y:=deck_height(from_deck,ax,az) if from_deck>=0 else deck_height(to_deck,bx,bz)
		if not valid(terrain) or absf(point(terrain).y-deck_y)>STEP_HEIGHT: return false
		return true
	if not valid(a) or not valid(b): return false
	if a == b: return true
	if neighbors.has(a) and neighbors[a].has(b): return absf(point(a).y-point(b).y)<=STEP_HEIGHT
	if base_size == 0 or (a < base_size and b < base_size):
		var step:=Vector2i(b%width-a%width,int(b/width)-int(a/width))
		var k:=DIRS.find(step)
		return k>=0 and bool(links[a] & (1 << k))
	return false

func movement_spacing(x: float,z: float) -> float:
	return 1.0 if base_size>0 and at(x,z)>=base_size else cell_size

func adjacent(i: int) -> PackedInt32Array:
	return _connections(i).duplicate()

# Read-only within navigation. Public callers can still mutate adjacent().
func _connections(i:int) -> PackedInt32Array:
	if _adjacent_cache.has(i):return _adjacent_cache[i]
	var result:=PackedInt32Array()
	if not valid(i):return result
	for other: int in neighbors.get(i,PackedInt32Array()):
		if _baked_verified:
			if not _baked_invalid.has((mini(i,other)<<32)|maxi(i,other)):result.append(other)
		elif edge_clear(i,other):result.append(other)
	if base_size == 0 or i < base_size:
		for k in 8:
			if links[i] & (1 << k) and not result.has(i+_offsets[k]):result.append(i+_offsets[k])
	_adjacent_cache[i]=result
	return result

func field(x: float,z: float) -> void:
	_projected_goals.clear()
	if base_size == 0: super.field(x,z); return
	var start := nearest(x,z,2)
	distances.fill(-1)
	reachable.clear()
	if start < 0: return
	var head := 0
	var tail := 1
	_queue[0] = start
	distances[start] = 0
	while head < tail:
		var i := _queue[head]
		head += 1
		for j in _connections(i):
			if distances[j] < 0:
				distances[j] = distances[i]+1
				_queue[tail] = j
				tail += 1
	reachable = _queue.slice(0,tail)

func next_point(x: float,z: float) -> Vector3:
	var i := at(x,z)
	if not valid(i) or distances[i] < 0: return Vector3.INF
	var best := i
	for j in _connections(i):
		if distances[j] >= 0 and distances[j] < distances[best]: best = j
	var destination := point(best)
	# Coarse deck samples can overlap a fine island cell. Skip such virtual
	# waypoints so an animal never aims forever at its current physical position.
	if at(destination.x,destination.z)!=best or Vector2(destination.x-x,destination.z-z).length()<.06:
		var candidates := adjacent(i)
		for neighbor in adjacent(i): candidates.append_array(adjacent(neighbor))
		var score := distances[i]
		for candidate in candidates:
			var p := point(candidate)
			var canonical := at(p.x,p.z)
			if canonical==i or not valid(canonical) or distances[canonical]<0 or distances[canonical]>=score: continue
			if line_clear(x,z,p.x,p.z):
				destination = p
				score = distances[canonical]
	return destination

var brush: Dictionary = {}
func vegetation_factor(p: Vector3) -> float:
	var key:=Vector2i(floori(p.x/4),floori(p.z/4))
	var factor:=1.0
	for x in range(-1,2):
		for z in range(-1,2):
			var other:=key+Vector2i(x,z)
			if brush.has(other):
				var distance:=Vector2(p.x-brush[other].x,p.z-brush[other].z).length()
				factor=minf(factor,lerpf(.68,1.0,smoothstep(.25,1.7,distance)))
	return factor

func _build_deck_index() -> void:
	_invalidate_graph()
	deck_planes.clear(); deck_index.clear()
	for crossing:Dictionary in crossings:
		var a:=Vector3(crossing.a[0],crossing.a[1],crossing.a[2])
		var b:=Vector3(crossing.b[0],crossing.b[1],crossing.b[2])
		var line:=Vector2(b.x-a.x,b.z-a.z)
		if line.length_squared()<.001: continue
		var half:=float(crossing.get("width",2.0))*.5-.28
		var entry:Dictionary={"a":a,"line":line,"inverse":1.0/line.length_squared(),"rise":b.y-a.y,"half":half,"margin":.45/line.length()}
		var id:=deck_planes.size(); deck_planes.append(entry)
		for x in range(floori((minf(a.x,b.x)-half-1)/8),floori((maxf(a.x,b.x)+half+1)/8)+1):
			for z in range(floori((minf(a.z,b.z)-half-1)/8),floori((maxf(a.z,b.z)+half+1)/8)+1):
				var key:=Vector2i(x,z)
				if not deck_index.has(key): deck_index[key]=[]
				deck_index[key].append(id)
func deck_at(x:float,z:float) -> int:
	var id:=_deck_at(x,z)
	if id>=0 and excluded_region.is_valid() and excluded_region.call(Vector3(x,0,z)): return -1
	return id

func _deck_at(x:float,z:float) -> int:
	var key:=Vector2i(floori(x/8),floori(z/8))
	if not deck_index.has(key): return -1
	var candidates:Array=deck_index[key]
	var chosen:=-1; var score:=INF
	for id:int in candidates:
		var deck:Dictionary=deck_planes[id]
		var offset:=Vector2(x-deck.a.x,z-deck.a.z)
		var t:float=offset.dot(deck.line)*deck.inverse
		if t< -deck.margin or t>1+deck.margin: continue
		var distance:float=(offset-deck.line*t).length_squared()
		if distance<=deck.half*deck.half and distance<score: chosen=id; score=distance
	return chosen
func deck_height(id:int,x:float,z:float) -> float:
	var deck:Dictionary=deck_planes[id]
	var t:float=Vector2(x-deck.a.x,z-deck.a.z).dot(deck.line)*deck.inverse
	return deck.a.y+deck.rise*t
