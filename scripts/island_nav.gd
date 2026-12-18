class_name IslandNav
extends RefCounted
## Navigation sampled from the real island, including floors, stairs and doors.
## Invalid height queries return NAN; unreachable next points return Vector3.INF.

const STEP_HEIGHT := 0.68
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
var width: int
var depth: int
var size: int
var cell_size: float
var origin := Vector2.ZERO
var heights := PackedFloat32Array()
var blocked := PackedByteArray()
var links := PackedByteArray()
var distances := PackedInt32Array()
var reachable := PackedInt32Array()
var _queue := PackedInt32Array()
var _offsets := PackedInt32Array()
var excluded_region := Callable()
var recovery_retry: Dictionary = {}

# Optional conservative broad phase for the static cabin polygon. Arbitrary
# predicates still take the full sample path, including after replacement.
var exclusion_bounds:=Rect2()
var bounded_predicate:=Callable()

func crosses_exclusion_bounds(ax:float,az:float,bx:float,bz:float) -> bool:
	if not excluded_region.is_valid():return false
	if excluded_region!=bounded_predicate:return true
	var lo:=exclusion_bounds.position
	var hi:=exclusion_bounds.end
	return maxf(ax,bx)>=lo.x and maxf(az,bz)>=lo.y and minf(ax,bx)<=hi.x and minf(az,bz)<=hi.y

func region_clear(a: Vector3, b: Vector3) -> bool:
	if not crosses_exclusion_bounds(a.x,a.z,b.x,b.z): return true
	var steps := maxi(1, ceili(Vector2(b.x-a.x,b.z-a.z).length() / maxf(.2,cell_size)))
	if steps==1: return not excluded_region.call(a) and not excluded_region.call(b)
	for step in range(steps+1):
		if excluded_region.call(a.lerp(b,float(step)/steps)): return false
	return true

func block_zone(predicate: Callable) -> void:
	excluded_region=predicate
	recovery_retry.clear()
	for i in size:
		if predicate.call(point(i)): blocked[i]=1
	for i in mini(size,width*depth):
		if not valid(i): links[i]=0; continue
		var x: int=i%width; var z: int=i/width
		var boundary:=false
		for direction in DIRS:
			var other:=index(x+direction.x,z+direction.y)
			if other>=0 and not valid(other): boundary=true; break
		for k in 8:
			if (links[i] & (1 << k))==0: continue
			var direction := DIRS[k]
			var other:=index(x+direction.x,z+direction.y)
			if not valid(other) or (direction.x!=0 and direction.y!=0 and (not valid(index(x+direction.x,z)) or not valid(index(x,z+direction.y)))) or (boundary and not region_clear(point(i),point(other))):
				links[i] &= ~(1 << k)
	distances.fill(-1); reachable.clear()

func edge_clear(_from: int,_to: int) -> bool:
	# Fine-grid links already validate heights, diagonal corners and exclusion.
	return true

## Project onto the connected outdoor field, never an isolated floor or pocket.
func nearest_reachable(x: float,z: float,radius: float=8.0) -> int:
	var candidate := nearest(x,z,radius)
	if candidate>=0 and distances[candidate]>=0: return candidate
	var best := -1
	var score := INF
	var count := ceili(radius/cell_size)
	for ring in range(count+1):
		# Visit each shell edge directly; large recovery searches stay quadratic.
		for offset in range(-ring,ring+1):
			for delta in [Vector2i(offset,-ring),Vector2i(offset,ring),Vector2i(-ring,offset),Vector2i(ring,offset)]:
				var i := at(x+delta.x*cell_size,z+delta.y*cell_size)
				if not valid(i) or distances[i]<0: continue
				var p := point(i)
				var distance := Vector2(p.x-x,p.z-z).length_squared()
				if distance<=radius*radius and distance<score: best=i; score=distance
		if score<=pow(maxf(0,(ring-.5)*cell_size),2): break
	return best

func recover_position(p: Vector3) -> Vector3:
	var cell := at(p.x,p.z)
	var excluded: bool=excluded_region.is_valid() and excluded_region.call(p)
	if reachable.is_empty() or (not excluded and valid(cell) and distances[cell]>=0): return p
	var key:=Vector2i(roundi(p.x/cell_size),roundi(p.z/cell_size))
	var now:=Time.get_ticks_msec()
	if now<int(recovery_retry.get(key,0)): return p
	cell=nearest_reachable(p.x,p.z,24.0)
	if cell<0:
		if recovery_retry.size()>128: recovery_retry.clear()
		recovery_retry[key]=now+1000
	return point(cell) if cell>=0 else p

func setup(grid: Dictionary) -> void:
	excluded_region=Callable()
	recovery_retry.clear()
	reachable.clear()
	width = int(grid.width)
	depth = int(grid.depth)
	size = width * depth
	cell_size = float(grid.cellSize)
	origin = Vector2(float(grid.origin[0]), float(grid.origin[1]))
	heights.resize(size)
	blocked = PackedByteArray(grid.blocked)
	links.resize(size)
	links.fill(0)
	distances.resize(size)
	distances.fill(-1)
	_queue.resize(size)
	_offsets.clear()
	for i in size:
		heights[i] = -999.0 if grid.heights[i] == null else float(grid.heights[i])
	for direction in DIRS:
		_offsets.append(direction.y * width + direction.x)
	for i in size:
		if not valid(i):
			continue
		var x: int = i % width
		var z: int = i / width
		for k in 8:
			var direction := DIRS[k]
			var j := index(x + direction.x, z + direction.y)
			if not valid(j) or absf(heights[j] - heights[i]) > STEP_HEIGHT:
				continue
			if direction.x != 0 and direction.y != 0:
				var a := index(x + direction.x, z)
				var b := index(x, z + direction.y)
				# Flow fields traverse links backwards from a goal. A diagonal must
				# therefore clear both corner steps from either endpoint.
				if not valid(a) or not valid(b) or absf(heights[a] - heights[i]) > STEP_HEIGHT or absf(heights[b] - heights[i]) > STEP_HEIGHT or absf(heights[a] - heights[j]) > STEP_HEIGHT or absf(heights[b] - heights[j]) > STEP_HEIGHT:
					continue
			links[i] |= 1 << k

func index(x: int, z: int) -> int:
	return -1 if x < 0 or z < 0 or x >= width or z >= depth else z * width + x

func at(x: float, z: float) -> int:
	return index(roundi((x - origin.x) / cell_size), roundi((z - origin.y) / cell_size))

func valid(i: int) -> bool:
	return i >= 0 and i < size and blocked[i] == 0 and heights[i] > -900.0

func point(i: int) -> Vector3:
	if i < 0 or i >= size:
		return Vector3.INF
	return Vector3(origin.x + (i % width) * cell_size, heights[i], origin.y + int(i / width) * cell_size)

func nearest(x: float, z: float, radius: float = 8.0) -> int:
	if radius<0 or not is_finite(x) or not is_finite(z):return -1
	var column := roundi((x-origin.x)/cell_size)
	var row := roundi((z-origin.y)/cell_size)
	var n := ceili(radius/cell_size)
	if column+n<0 or row+n<0 or column-n>=width or row-n>=depth: return -1
	var best := index(column,row)
	if valid(best) and Vector2(point(best).x-x,point(best).z-z).length_squared()<=radius*radius:return best
	best=-1
	var score:=INF
	# Visit shell edges directly: stranded recovery must stay quadratic rather
	# than repeatedly scanning each shell's interior. Respect the circular radius.
	for ring in range(1,n+1):
		for offset in range(-ring,ring+1):
			for delta in [Vector2i(offset,-ring),Vector2i(offset,ring),Vector2i(-ring,offset),Vector2i(ring,offset)]:
				var i:=index(column+delta.x,row+delta.y)
				if not valid(i): continue
				var p:=point(i)
				var distance:=Vector2(p.x-x,p.z-z).length_squared()
				if distance<=radius*radius and distance<score: score=distance; best=i
		if score<=pow((ring+.5)*cell_size,2): break
	return best

func height_at(x: float, z: float) -> float:
	var i := at(x, z)
	return heights[i] if valid(i) else NAN

func can_move(ax: float, az: float, bx: float, bz: float) -> bool:
	var a := at(ax, az)
	var b := at(bx, bz)
	if not valid(a) or not valid(b):
		return false
	if a == b:
		return true
	var direction := Vector2i(b % width - a % width, int(b / width) - int(a / width))
	var k := DIRS.find(direction)
	return k >= 0 and bool(links[a] & (1 << k))

func move_position(pos: Vector3, dx: float, dz: float) -> Vector3:
	var steps := maxi(1, ceili(Vector2(dx, dz).length() / (cell_size * 0.45)))
	var sx := dx / steps
	var sz := dz / steps
	for _step in steps:
		if can_move(pos.x, pos.z, pos.x + sx, pos.z + sz):
			pos.x += sx
			pos.z += sz
		else:
			var wanted:=Vector2(sx,sz)
			var best:=Vector2.ZERO
			var score:=0.0
			# Follow the nearest clear tangent around roots and trunk corners.
			for angle in [.30,-.30,.60,-.60,.95,-.95,1.25,-1.25]:
				var slide:=wanted.rotated(angle)
				var progress: float=slide.dot(wanted)
				if progress>score and can_move(pos.x,pos.z,pos.x+slide.x,pos.z+slide.y):
					best=slide; score=progress
			for slide in [Vector2(sx,0),Vector2(0,sz)]:
				var progress: float=slide.dot(wanted)
				if progress>score and can_move(pos.x,pos.z,pos.x+slide.x,pos.z+slide.y):
					best=slide; score=progress
			# A rounded turn still has a forward component, so every old option
			# eventually stopped exactly against a cell edge. A short, verified
			# tangent can clear a narrow root/corner without crossing blocked cells.
			# Require a clear forward continuation; do not drift along long walls.
			if score<wanted.length_squared()*.35:
				var tangent:=_corner_slide(pos,wanted)
				if tangent!=Vector2.ZERO: best=tangent
			pos.x+=best.x; pos.z+=best.y

	var ground := height_at(pos.x, pos.z)
	if not is_nan(ground):
		pos.y = ground
	return pos

func _corner_slide(pos: Vector3,wanted: Vector2) -> Vector2:
	if wanted.length_squared()<.000001: return Vector2.ZERO
	var forward:=wanted.normalized()
	var side:=Vector2(-forward.y,forward.x)
	var spacing:=movement_spacing(pos.x,pos.z)
	for distance in [spacing*.6,spacing*1.1,spacing*1.6]:
		for sign_value in [1.0,-1.0]:
			var along: Vector2=side*sign_value
			var end: Vector2=Vector2(pos.x,pos.z)+along*distance
			var continuation: Vector2=end+forward*spacing*1.1
			if line_clear(pos.x,pos.z,end.x,end.y) and line_clear(end.x,end.y,continuation.x,continuation.y):
				var step: Vector2=along*wanted.length()
				if can_move(pos.x,pos.z,pos.x+step.x,pos.z+step.y): return step
	return Vector2.ZERO

func movement_spacing(_x: float,_z: float) -> float:
	return cell_size

func field(x: float, z: float) -> void:
	var start := nearest(x, z, 2.0)
	distances.fill(-1)
	reachable.clear()
	if start < 0:
		return
	var head := 0
	var tail := 1
	_queue[0] = start
	distances[start] = 0
	while head < tail:
		var i := _queue[head]
		head += 1
		for k in 8:
			if links[i] & (1 << k):
				var j := i + _offsets[k]
				if distances[j] < 0:
					distances[j] = distances[i] + 1
					_queue[tail] = j
					tail += 1
	reachable = _queue.slice(0, tail)

func next_point(x: float, z: float) -> Vector3:
	var i := at(x, z)
	if not valid(i) or distances[i] < 0:
		return Vector3.INF
	var best := i
	var distance := distances[i]
	for k in 8:
		if links[i] & (1 << k):
			var j := i + _offsets[k]
			if distances[j] >= 0 and distances[j] < distance:
				distance = distances[j]
				best = j
	return point(best)

func line_clear(ax: float, az: float, bx: float, bz: float) -> bool:
	var steps := maxi(1, ceili(Vector2(bx - ax, bz - az).length() / (cell_size * 0.5)))
	var x := ax
	var z := az
	for step in range(1, steps + 1):
		var nx := lerpf(ax, bx, float(step) / steps)
		var nz := lerpf(az, bz, float(step) / steps)
		if not can_move(x, z, nx, nz):
			return false
		x = nx
		z = nz
	return true
