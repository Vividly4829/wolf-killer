extends RefCounted
## Approved house geometry, with a separate game-only ground-floor navigation patch.
const HOUSE: PackedScene = preload("res://assets/tower-house.glb")
const METADATA_PATH := "res://assets/tower-house.json"
static var _data: Dictionary = {}
static var _architecture_mesh_cache: Dictionary = {}

static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(METADATA_PATH))
	return _data

static func apply_navigation(world_data: Dictionary) -> void:
	var info := data()
	for entry: Array in info.navigation_patch:
		world_data.grid.heights[int(entry[0])] = float(entry[1])
		world_data.grid.blocked[int(entry[0])] = int(entry[2])
	_open_thresholds(world_data.grid)
	for building: Dictionary in world_data.buildings:
		if str(building.name) == "Cabin": building.outline = info.outline.duplicate(true)
	# The old separate WC/store has been incorporated into the rebuilt west wing.
	world_data.buildings = world_data.buildings.filter(func(b): return str(b.name) != "WC and store")
	world_data.rooms = world_data.rooms.filter(func(r): return str(r.name) not in ["Store", "Rear store", "Outside WC"])
	world_data.rooms.append({"name":"Lighthouse room", "navigationPoint":[-7.25,3.88,11.75]})

static func clear_old_architecture(mesh: Mesh, world_transform: Transform3D) -> Mesh:
	var key := str(mesh.get_instance_id())+":"+str(world_transform)
	if _architecture_mesh_cache.has(key):return _architecture_mesh_cache[key] as Mesh
	var info := data()
	var limits: Array = info.replace_local_bounds
	var matrix: Array = info.cabin_transform
	var yaw := atan2(float(matrix[1][0]), float(matrix[0][0]))
	var cabin := Transform3D(Basis(Vector3.UP, yaw), Vector3(matrix[0][3],matrix[2][3],-float(matrix[1][3])))
	var center := Vector3((float(limits[0])+float(limits[1]))*.5,3.0,-(float(limits[2])+float(limits[3]))*.5)
	var extent := Vector3((float(limits[1])-float(limits[0]))*.5,8.0,(float(limits[3])-float(limits[2]))*.5)
	var cleared: Mesh = preload("res://scripts/cabin_portal.gd").cut(mesh,world_transform,Transform3D(cabin.basis,cabin*center),extent)
	_architecture_mesh_cache[key]=cleared
	return cleared

static func replaces_position(point: Vector3, radius: float = 0.0) -> bool:
	var info := data()
	var matrix: Array = info.cabin_transform
	var yaw := atan2(float(matrix[1][0]), float(matrix[0][0]))
	var cabin := Transform3D(Basis(Vector3.UP,yaw),Vector3(matrix[0][3],matrix[2][3],-float(matrix[1][3])))
	var p := cabin.affine_inverse()*point
	var limits: Array = info.replace_local_bounds
	return p.x+radius>float(limits[0]) and p.x-radius<float(limits[1]) and -p.z+radius>float(limits[2]) and -p.z-radius<float(limits[3])

static func add_to(world: Node3D) -> Node3D:
	var house := HOUSE.instantiate() as Node3D
	house.name = "ApprovedTowerHouse"
	world.add_child(house)
	_prepare(house)
	_add_access_floors(house)
	return house

static func _open_thresholds(grid: Dictionary) -> void:
	for index in grid.heights.size():
		var x: float = grid.origin[0]+(index%int(grid.width))*float(grid.cellSize)
		var z: float = grid.origin[1]+int(index/int(grid.width))*float(grid.cellSize)
		if x < -14 or x > 2 or z < -4 or z > 17:continue
		for portal: Dictionary in data().portals:
			var center := Vector3(portal.center[0],3.85,portal.center[2])
			var inverse := Transform3D(Basis(Vector3.UP,float(portal.yaw)),center).affine_inverse()
			var point := inverse*Vector3(x,3.85,z)
			if absf(point.x)<float(portal.extent[0])-.07 and absf(point.z)<.8:
				grid.blocked[index]=0
				grid.heights[index]=3.85
		# A short porch stair/ramp bridges the elevated west landing to terrain.
		var west: Dictionary = data().portals[2]
		var inverse := Transform3D(Basis(Vector3.UP,float(west.yaw)),Vector3(west.center[0],3.85,west.center[2])).affine_inverse()
		var local := inverse*Vector3(x,3.85,z)
		if absf(local.x)<.44 and local.z<-.65 and local.z>-2.05:
			grid.blocked[index]=0
			grid.heights[index]=lerpf(3.85,3.03,clampf((-local.z-.65)/1.4,0,1))

static func _add_access_floors(house: Node3D) -> void:
	var timber := StandardMaterial3D.new()
	timber.albedo_color=Color("766b58")
	timber.roughness=.9
	for portal: Dictionary in data().portals:
		var floor := MeshInstance3D.new()
		floor.name="GameDoorThreshold"
		var box := BoxMesh.new()
		box.size=Vector3(float(portal.extent[0])*2,.08,1.6)
		floor.mesh=box
		floor.position=Vector3(portal.center[0],3.81,portal.center[2])
		floor.rotation.y=float(portal.yaw)
		floor.material_override=timber
		house.add_child(floor)
		floor.create_trimesh_collision()
	var west: Dictionary = data().portals[2]
	var ramp := MeshInstance3D.new()
	ramp.name="GameWestPorchApproach"
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri: Array in [[Vector3(-.50,0,-.65),Vector3(.50,0,-.65),Vector3(.50,-.82,-2.05)],[Vector3(-.50,0,-.65),Vector3(.50,-.82,-2.05),Vector3(-.50,-.82,-2.05)]]:
		for point: Vector3 in tri:builder.add_vertex(point)
	builder.generate_normals()
	ramp.mesh=builder.commit()
	ramp.material_override=timber
	ramp.transform=Transform3D(Basis(Vector3.UP,float(west.yaw)),Vector3(west.center[0],3.85,west.center[2]))
	house.add_child(ramp)
	ramp.create_trimesh_collision()

static func _prepare(node: Node) -> void:
	if node is MeshInstance3D:
		# Authored vertex colors preserve white timber, dark slate, clear windows
		# and the retained house. Do not apply the old red-cabin surface shader.
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not str(node.name).contains("foliage"):
			node.create_trimesh_collision()
	for child in node.get_children(): _prepare(child)
