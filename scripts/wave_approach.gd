extends RefCounted

# Reserve three extra metres for flying enemies clearing obstacles on takeoff.
const COAST := 23.0
const HUNTER := 43.0
var exclusion := Rect2()
var banks: Array[Dictionary] = []
var slots: Array[Vector3] = []
var crossing := ""
var reserved := {}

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

func take(target: Vector3) -> Vector3:
	var index := 0
	for i in range(1,slots.size()):
		if slots[i].distance_squared_to(target)<slots[index].distance_squared_to(target): index=i
	var p := slots[index]
	reserved[p]=true
	slots.remove_at(index)
	return p
