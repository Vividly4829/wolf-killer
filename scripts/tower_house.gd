extends RefCounted
## Approved house geometry, with a separate game-only ground-floor navigation patch.
const HOUSE: PackedScene = preload("res://assets/tower-house.glb")
const METADATA_PATH := "res://assets/tower-house.json"
static var _timber: ShaderMaterial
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
	_reserve_recovery_bed(world_data.grid)
	for building: Dictionary in world_data.buildings:
		if str(building.name) == "Cabin": building.outline = info.outline.duplicate(true)
	# The old separate WC/store has been incorporated into the rebuilt west wing.
	world_data.buildings = world_data.buildings.filter(func(b): return str(b.name) != "WC and store")
	world_data.rooms = world_data.rooms.filter(func(r): return str(r.name) not in ["Store", "Rear store", "Outside WC"])
	world_data.rooms.append({"name":"Lighthouse room", "navigationPoint":[-7.25,3.88,11.75]})

static func _reserve_recovery_bed(grid: Dictionary) -> void:
	# The only remaining large furniture is the game recovery bed. Its geometry
	# is procedural, so reserve this exact footprint after resampling the model.
	var inverse := Transform3D(Basis(Vector3.UP,.20),Vector3(-5.15,3.85,3.43)).affine_inverse()
	for index in grid.heights.size():
		var x: float = grid.origin[0]+(index%int(grid.width))*float(grid.cellSize)
		var z: float = grid.origin[1]+int(index/int(grid.width))*float(grid.cellSize)
		if x < -6.7 or x > -3.6 or z < 2.3 or z > 4.6:continue
		var local := inverse*Vector3(x,3.85,z)
		if absf(local.x)<1.16 and absf(local.z)<.72:grid.blocked[index]=1

static func _cabin_transform() -> Transform3D:
	var matrix: Array = data().cabin_transform
	var yaw := atan2(float(matrix[1][0]), float(matrix[0][0]))
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(matrix[0][3], matrix[2][3], -float(matrix[1][3])))

static func clear_old_architecture(mesh: Mesh, world_transform: Transform3D) -> Mesh:
	var key := str(mesh.get_instance_id())+":"+str(world_transform)
	if _architecture_mesh_cache.has(key):return _architecture_mesh_cache[key] as Mesh
	var info := data()
	var limits: Array = info.replace_local_bounds
	var cabin := _cabin_transform()
	var center := Vector3((float(limits[0])+float(limits[1]))*.5,3.0,-(float(limits[2])+float(limits[3]))*.5)
	var extent := Vector3((float(limits[1])-float(limits[0]))*.5,8.0,(float(limits[3])-float(limits[2]))*.5)
	var cleared: Mesh = preload("res://scripts/cabin_portal.gd").cut(mesh,world_transform,Transform3D(cabin.basis,cabin*center),extent)
	cleared = _clear_legacy_terrace_fixtures(cleared,world_transform)
	_architecture_mesh_cache[key]=cleared
	return cleared

static func _clear_legacy_terrace_fixtures(mesh: Mesh, world: Transform3D) -> Mesh:
	# Some as-is rails lie beyond the old cabin rectangle. Remove only short
	# legacy fixtures on the actual remodeled terrace; bridge meshes are separate.
	var polygon := PackedVector2Array()
	for point: Array in data().mob_exclusion_outline:polygon.append(Vector2(point[0],point[1]))
	var bounds := Rect2(polygon[0],Vector2.ZERO)
	for point: Vector2 in polygon:bounds=bounds.expand(point)
	bounds=bounds.grow(.25)
	var mesh_bounds: AABB=world*mesh.get_aabb()
	var terrace_bounds := AABB(Vector3(bounds.position.x,3.45,bounds.position.y),Vector3(bounds.size.x,2.15,bounds.size.y))
	if not mesh_bounds.intersects(terrace_bounds):return mesh
	var result := ArrayMesh.new()
	var removed := false
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			for index in vertices.size():indices.append(index)
		var kept := PackedInt32Array()
		for tri in range(0,indices.size(),3):
			var a: Vector3=world*vertices[indices[tri]]
			var b: Vector3=world*vertices[indices[tri+1]]
			var c: Vector3=world*vertices[indices[tri+2]]
			var center := (a+b+c)/3.0
			var point := Vector2(center.x,center.z)
			var fixture := false
			if minf(a.y,minf(b.y,c.y))>=3.45 and maxf(a.y,maxf(b.y,c.y))<=5.60 and center.y>3.60 and bounds.has_point(point):
				fixture=Geometry2D.is_point_in_polygon(point,polygon)
				if not fixture:
					for edge in polygon.size():
						if Geometry2D.get_closest_point_to_segment(point,polygon[edge],polygon[(edge+1)%polygon.size()]).distance_squared_to(point)<.0625:
							fixture=true
							break
			if fixture:
				removed=true
				continue
			kept.append_array(indices.slice(tri,tri+3))
		if not kept.is_empty():
			# Keep UVs, tangents, colors and every other authored vertex attribute.
			arrays[Mesh.ARRAY_INDEX]=kept
			result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
			result.surface_set_material(result.get_surface_count()-1,mesh.surface_get_material(surface))
	return result if removed else mesh

static func replaces_position(point: Vector3, radius: float = 0.0) -> bool:
	var info := data()
	var p := _cabin_transform().affine_inverse()*point
	var limits: Array = info.replace_local_bounds
	return p.x+radius>float(limits[0]) and p.x-radius<float(limits[1]) and -p.z+radius>float(limits[2]) and -p.z-radius<float(limits[3])

static func add_to(world: Node3D) -> Node3D:
	var house := HOUSE.instantiate() as Node3D
	house.name = "ApprovedTowerHouse"
	world.add_child(house)
	_prepare(house)
	# Trim is visual only. Keep the original openings and collision surfaces.
	preload("res://scripts/festival_art.gd").attach(house,"ClapboardLips")
	_add_access_floors(house)
	preload("res://scripts/christmas_decor.gd").new().build(house, _cabin_transform())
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
	var timber:=preload("res://scripts/harbour_art.gd").material()
	var openings: Array=data().portals.duplicate()
	openings.append(data().upper_floor.entrance)
	for portal: Dictionary in openings:
		var floor := MeshInstance3D.new()
		floor.name="GameDoorThreshold"
		var size:=Vector3(float(portal.extent[0])*2,.08,1.6)
		floor.mesh=preload("res://scripts/harbour_art.gd").mesh("OakBeam")
		floor.scale=size
		floor.position=Vector3(portal.center[0],float(portal.get("floor_height",3.85))-.04,portal.center[2])
		floor.rotation.y=float(portal.yaw)
		floor.material_override=timber
		house.add_child(floor)
		var body:=StaticBody3D.new()
		var collision:=CollisionShape3D.new()
		collision.shape=BoxShape3D.new()
		collision.shape.size=size
		body.transform=Transform3D(Basis(Vector3.UP,floor.rotation.y),floor.position)
		body.add_child(collision)
		house.add_child(body)
	var west: Dictionary = data().portals[2]
	var ramp := MeshInstance3D.new()
	ramp.name="GameWestPorchApproach"
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri: Array in [[Vector3(-.50,0,-.65),Vector3(.50,0,-.65),Vector3(.50,-.82,-2.05)],[Vector3(-.50,0,-.65),Vector3(.50,-.82,-2.05),Vector3(-.50,-.82,-2.05)]]:
		for point: Vector3 in tri:
			builder.set_color(Color("bda079").srgb_to_linear()); builder.set_uv(Vector2(.125,1))
			builder.add_vertex(point)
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
		if str(node.name).begins_with("TowerHouse_solid"):
			if not _timber:
				_timber = ShaderMaterial.new()
				_timber.shader = preload("res://assets/models/weatherboards.gdshader")
				preload("res://scripts/harbour_art.gd").bind_maps(_timber,{"slate":"roof_slates_02","chalk":"white_planks_clean","deck":"brown_planks_05"})
				_timber.set_shader_parameter("cabin_inverse",_cabin_transform().affine_inverse())
			node.material_override = _timber
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if not str(node.name).contains("foliage"):
			node.create_trimesh_collision()
	for child in node.get_children(): _prepare(child)
