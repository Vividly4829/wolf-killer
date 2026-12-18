extends RefCounted

# Reserve three extra metres for flying enemies clearing obstacles on takeoff.
const COAST := 23.0
const HUNTER := 43.0
var exclusion := Rect2()
var banks: Array[Dictionary] = []
var slots: Array[Vector3] = []
var crossing := ""
var reserved := {}
var open_banks: Array[Dictionary]=[]

func prepare(world) -> void:
	if exclusion.has_area(): return
	var bounds := Rect2(Vector2.ZERO,Vector2.ZERO)
	for v in world.world_data.islandOutline:
		bounds = bounds.expand(Vector2(v[0],v[1]))
	exclusion = bounds.grow(COAST)
	var nav = world.wolf_nav
	for bridge in world.exploration_data.bridges:
		var start := Vector2(bridge.a[0],bridge.a[2])
		var end := Vector2(bridge.b[0],bridge.b[2])
		if not bounds.grow(16).has_point(start) or bounds.grow(16).has_point(end): continue
		var points: Array[Vector3] = []
		for x in range(-16,17,2):
			for z in range(-16,17,2):
				var cell: int = nav.at(end.x+x,end.y+z)
				if not nav.valid(cell) or nav.distances[cell]<0: continue
				var p: Vector3 = nav.point(cell)
				if land(nav,p) and not points.has(p): points.append(p)
		if points.size()>=16:
			banks.append({"name":bridge.name,"points":points,"end":Vector3(end.x,bridge.b[1],end.y)})

func land(nav,p: Vector3) -> bool:
	return p.y>0.1 and not exclusion.has_point(Vector2(p.x,p.z)) and nav.deck_at(p.x,p.z)<0

func allows(game,p: Vector3) -> bool:
	prepare(game.world)
	var flat := Vector2(p.x,p.z)
	if exclusion.has_point(flat): return false
	for actor in [game.player]+game.coop.avatars.values():
		if is_instance_valid(actor) and flat.distance_squared_to(Vector2(actor.position.x,actor.position.z))<HUNTER*HUNTER: return false
	return true

func choose(game,rng: RandomNumberGenerator,preferred := Vector3.INF) -> Vector3:
	prepare(game.world)
	slots = []
	open_banks.clear()
	var best := Vector3.INF
	var cost := INF
	for bank in banks:
		var available: Array[Vector3] = []
		var center := Vector3.INF
		var target: Vector3 = bank.end if preferred==Vector3.INF else preferred
		for p: Vector3 in bank.points:
			if reserved.has(p) or not allows(game,p): continue
			available.append(p)
			if p.distance_squared_to(target)<center.distance_squared_to(target): center=p
		if available.size()<16: continue
		open_banks.append({"center":center,"name":bank.name,"slots":available,"end":bank.end})
		var score := center.distance_to(target)
		if preferred==Vector3.INF:
			score += rng.randf_range(0,35)
			for actor in [game.player]+game.coop.avatars.values():
				if not is_instance_valid(actor): continue
				var ray := PhysicsRayQueryParameters3D.create(actor.position+Vector3.UP*1.6,center+Vector3.UP*1.5,1)
				if game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					score -= 24
					break
		if score<cost:
			cost=score
			best=center
			slots=available
			crossing=bank.name
	if slots.is_empty():
		# Hunters can camp every landing. Keep the same restrictions further inland.
		var nav = game.world.wolf_nav
		crossing="Outer coast"
		for cell in range(nav.base_size,nav.size,3):
			if nav.distances[cell]<0: continue
			var p: Vector3 = nav.point(cell)
			if reserved.has(p) or not land(nav,p) or not allows(game,p): continue
			slots.append(p)
			if slots.size()>=256: break
			if p.distance_squared_to(game.player.position)<best.distance_squared_to(game.player.position): best=p
	return best

# Keep the warned landing first. Pick additional banks by angular separation
# around the island, never relaxing the player or shoreline buffers.
func fronts(game,first: Vector3,count: int) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	if not first.is_finite() or slots.size()<16: return result
	result.append({"center":first,"name":crossing,"slots":slots})
	var origin: Vector3=game.world.exterior_rally_point
	var candidates: Array[Dictionary]=[]
	# choose() has already validated every slot against this tick's hunters.
	for bank in open_banks:
		if bank.name==crossing: continue
		var center:=Vector3.INF
		for p: Vector3 in bank.slots:
			if p.distance_squared_to(bank.end)<center.distance_squared_to(bank.end): center=p
		candidates.append({"center":center,"name":bank.name,"slots":bank.slots})
	while result.size()<count and not candidates.is_empty():
		var best:=-1
		var score:=-1.0
		for i in candidates.size():
			var separation:=2.0
			var direction: Vector3=origin.direction_to(candidates[i].center)
			for front in result:
				separation=minf(separation,1.0-direction.dot(origin.direction_to(front.center)))
			if separation>score:
				score=separation
				best=i
		if score<.035: break
		result.append(candidates.pop_at(best))
	return result

# If hunters cover the landings, assemble farther inland on separate banks.
# Only scan the outer navigation grid when ordinary approaches are blocked.
func inland_fronts(game) -> Array[Dictionary]:
	var nav=game.world.wolf_nav
	var routes: Array[Dictionary]=[]
	for bank in banks:
		var points: Array[Vector3]=[]
		routes.append({"name":bank.name,"center":bank.end,"slots":points})
	for cell in range(nav.base_size,nav.size,3):
		if nav.distances[cell]<0: continue
		var p: Vector3=nav.point(cell)
		if reserved.has(p) or not land(nav,p) or not allows(game,p): continue
		var nearest:=-1
		var distance:=INF
		for i in banks.size():
			var cost:=p.distance_squared_to(banks[i].end)
			if cost<distance:
				distance=cost
				nearest=i
		if nearest>=0: routes[nearest].slots.append(p)
	var result: Array[Dictionary]=[]
	for route in routes:
		if route.slots.size()<16: continue
		result.append(route)
		if result.size()==4: break
	return result

func take(target: Vector3) -> Vector3:
	var index := 0
	for i in range(1,slots.size()):
		if slots[i].distance_squared_to(target)<slots[index].distance_squared_to(target): index=i
	var p := slots[index]
	reserved[p]=true
	slots.remove_at(index)
	return p
