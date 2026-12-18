class_name IslandWorld
extends Node3D
## The existing island model and its sampled walkable terrain, in original metres.

const NavScript = preload("res://scripts/coastal_nav.gd")
const ISLAND: PackedScene = preload("res://assets/island-realistic.glb")
const TowerHouse = preload("res://scripts/tower_house.gd")
const SURROUNDINGS_PATH := "res://assets/surroundings.glb"
var nav: IslandNav
var wolf_nav: IslandNav
var spawn_position := Vector3(-1.5, 3.85, 1.25)
var spawn_yaw: float = 0.0
var bed_position := Vector3(-6.25, 3.85, 3.25)
var bed_yaw: float = -1.72
var bed_wake_position := Vector3(-5.75, 3.85, 2.5)
var bed_wake_yaw: float = -1.107
var exterior_rally_point := Vector3(-0.25, 3.75, 6.0)
var cabin_outline := PackedVector2Array()
var cabin_floor: float = 3.85
const WOLF_CABIN_BUFFER := 1.5
var mob_exclusion_outline := PackedVector2Array()
var mob_exclusion_bounds := Rect2()
var shop_position := Vector3(-6.05, 3.88, 11.6)
var world_data: Dictionary = {}
var sun: DirectionalLight3D
var shop: Node3D
var leaf_batches: Array[MultiMeshInstance3D] = []
var surroundings: Node3D
var exploration_data: Dictionary
var shooting_range: Node3D
var houses: Node3D
var weather: Node
var services: Node3D
var tower_access: RefCounted

static var _startup_layout: Dictionary = {}

func _navigation_layout(allow_cache: bool=true) -> void:
	# Store only pristine startup data. In particular, never retain the world
	# node or its bound exclusion callback after a split session closes.
	if allow_cache and not _startup_layout.is_empty():
		world_data=_startup_layout.world.duplicate(true)
		exploration_data=_startup_layout.exploration.duplicate(true)
		_read_cabin_footprint()
		nav=NavScript.new()
		nav.copy_initial_graph(_startup_layout.player)
		wolf_nav=NavScript.new()
		wolf_nav.copy_initial_graph(_startup_layout.enemy,is_mob_excluded)
		spawn_position=_startup_layout.spawn
		spawn_yaw=_startup_layout.spawn_yaw
		bed_position=_startup_layout.bed
		bed_yaw=_startup_layout.bed_yaw
		bed_wake_position=_startup_layout.wake
		bed_wake_yaw=_startup_layout.wake_yaw
		exterior_rally_point=_startup_layout.rally
		return
	world_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world.json"))
	exploration_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/exploration.json"))
	for sample: Array in exploration_data.deck_samples:
		world_data.grid.heights[int(sample[0])] = float(sample[1])
	preload("res://scripts/island_clearings.gd").apply_navigation(world_data.grid)
	TowerHouse.apply_navigation(world_data)
	_read_cabin_footprint()
	preload("res://scripts/cabin_portal.gd").open_navigation(world_data.grid)
	var restored:=allow_cache and preload("res://scripts/navigation_layout_cache.gd").restore(self)
	if not restored:
		nav = NavScript.new()
		nav.setup(world_data.grid)
	spawn_position = nav.point(nav.nearest(spawn_position.x, spawn_position.z))
	# Aim through the open living-room entrance.
	var doorway := Vector3(-1.0, 3.87, 4.2069)
	spawn_yaw = atan2(spawn_position.x - doorway.x, spawn_position.z - doorway.z)
	bed_position = nav.point(nav.nearest(bed_position.x, bed_position.z, 1.0))
	bed_yaw = atan2(bed_position.x + 5.15, bed_position.z - 3.4)
	# Stand beside the recovery bed, looking through its open aisle.
	bed_wake_position = nav.point(nav.nearest(bed_wake_position.x, bed_wake_position.z, .5))
	bed_wake_yaw = atan2(bed_wake_position.x + 4.75, bed_wake_position.z - 2.0)
	if not restored:
		nav.field(spawn_position.x, spawn_position.z)
		_create_wolf_navigation()
		nav.extend_coast(exploration_data)
		wolf_nav.extend_coast(exploration_data)
		_rebuild_bridge_approaches()
		# Apply after coast and bridge creation so no added deck can bypass the zone.
		wolf_nav.block_zone(is_mob_excluded)
		nav.load_edge_validation("player")
		wolf_nav.load_edge_validation("enemy",[mob_exclusion_outline,WOLF_CABIN_BUFFER])
	wolf_nav.exclusion_bounds=mob_exclusion_bounds.grow(.001)
	wolf_nav.bounded_predicate=is_mob_excluded
	var rally_cell := wolf_nav.nearest(4.0, 7.5, 15.0)
	if rally_cell >= 0: exterior_rally_point = wolf_nav.point(rally_cell)
	if not restored:
		nav.field(spawn_position.x,spawn_position.z)
		wolf_nav.field(exterior_rally_point.x,exterior_rally_point.z)
	else:
		print("NAV_LAYOUT_RESTORED")
	var initial_player:=NavScript.new()
	var initial_enemy:=NavScript.new()
	initial_player.copy_initial_graph(nav)
	initial_enemy.copy_initial_graph(wolf_nav)
	_startup_layout={"world":world_data.duplicate(true),"exploration":exploration_data.duplicate(true),
		"player":initial_player,"enemy":initial_enemy,"spawn":spawn_position,"spawn_yaw":spawn_yaw,
		"bed":bed_position,"bed_yaw":bed_yaw,"wake":bed_wake_position,"wake_yaw":bed_wake_yaw,
		"rally":exterior_rally_point}

func _ready() -> void:
	_navigation_layout()
	_create_environment()
	var island := ISLAND.instantiate()
	island.name = "OriginalIsland"
	add_child(island)
	var terrain_material := _surface_material(true)
	var building_material := _surface_material(false)
	_prepare_model(island, terrain_material, building_material)
	TowerHouse.add_to(self)
	tower_access = preload("res://scripts/tower_access.gd").new()
	tower_access.configure(self)
	_create_foliage()
	_create_surroundings()
	var photo_details=preload("res://scripts/coastal_details.gd").new(); photo_details.world=self; add_child(photo_details)
	houses = preload("res://scripts/loot_houses.gd").new()
	houses.world = self
	add_child(houses)
	var bridges := preload("res://scripts/coastal_bridges.gd").new()
	bridges.name = "GameOnlyBridges"
	add_child(bridges)
	bridges.build(exploration_data)
	_create_shop()
	_create_shelter_lighting()
	_create_cabin_bed()
	_create_chimney_smoke()
	shooting_range = preload("res://scripts/shooting_range.gd").new()
	shooting_range.world = self
	add_child(shooting_range)
	var brush := preload("res://scripts/undergrowth.gd").new()
	brush.name="GroundCover"
	brush.world = self
	add_child(brush)
	var comfort := preload("res://scripts/cabin_comfort.gd").new()
	comfort.world = self
	comfort.name = "CabinComfort"
	add_child(comfort)
	services = preload("res://scripts/cabin_services.gd").new()
	services.world = self
	services.name = "CabinServices"
	add_child(services)
	weather = preload("res://scripts/wake_weather.gd").new()
	weather.world = self
	add_child(weather)
	_clear_bridge_fixtures()

func _create_surroundings() -> void:
	# Preserve the separate source asset; gameplay navigation lives in exploration.json.
	if is_instance_valid(surroundings) or not ResourceLoader.exists(SURROUNDINGS_PATH):
		return
	var source := load(SURROUNDINGS_PATH) as PackedScene
	if source == null:
		return
	var context := source.instantiate() as Node3D
	if context == null:
		return
	if _is_surroundings_service(context):
		context.free()
		return
	context.name = "Surroundings"
	context.transform = Transform3D.IDENTITY
	context.process_mode = Node.PROCESS_MODE_DISABLED
	context.set_meta("visual_only", false)
	# Share shader code, not the existing island's material instances.
	_prepare_surroundings(context, _surface_material(true), _surface_material(false))
	surroundings = context
	add_child(surroundings)
	_add_coastal_collision(surroundings)
	var forest:=preload("res://scripts/natural_forest.gd").new()
	surroundings.add_child(forest)

func _add_coastal_collision(node: Node) -> void:
	if node is MeshInstance3D and not str(node.name).to_lower().begins_with("context_foliage"):
		if str(node.name).to_lower().begins_with("context_ground"):
			node.mesh = preload("res://scripts/loot_houses.gd").lower_interior_ground(node.mesh,node.global_transform,exploration_data.get("houses",[]))
		for house: Dictionary in exploration_data.get("houses",[]):
			var normal := Vector3(house.normal[0],0,house.normal[1])
			var center := Vector3(house.door[0],house.floor+1.15,house.door[2])
			var portal := Transform3D(Basis(Vector3.UP,atan2(normal.x,normal.z)),center)
			node.mesh = preload("res://scripts/cabin_portal.gd").cut(node.mesh,node.global_transform,portal,Vector3(1.6,1.2,.8))
		if node.mesh.get_surface_count()>0: preload("res://scripts/tree_collision.gd").add_to(node,true)
		return
	for child in node.get_children(): _add_coastal_collision(child)

func _is_surroundings_service(node: Node) -> bool:
	return node is CollisionObject3D or node is CollisionShape3D or node is CollisionPolygon3D or node is NavigationRegion3D or node is NavigationLink3D or node is NavigationObstacle3D or node is NavigationAgent3D or node is Camera3D or node is Light3D or node is WorldEnvironment or node is AnimationPlayer or node is AnimationTree

func _prepare_surroundings(node: Node, terrain: ShaderMaterial, vegetation: ShaderMaterial) -> void:
	terrain.set_shader_parameter("photo_architecture",true)
	vegetation.set_shader_parameter("photo_architecture",true)
	if node is GeometryInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if node is MeshInstance3D:
		var label := str(node.name).to_lower()
		node.mesh=preload("res://scripts/coastal_details.gd").refine_mesh(node.mesh,label,exploration_data.houses)
		node.mesh=_clear_bridge_mesh(node.mesh,node.transform,label.begins_with("context_ground"))
		var is_land := label.begins_with("context_ground") or label.begins_with("context_rock")
		if label.begins_with("context_ground"):
			node.mesh=preload("res://scripts/natural_terrain_normals.gd").smooth(node.mesh)
		node.material_override = terrain if is_land else vegetation
	for child in node.get_children():
		# Strip service nodes before entering the tree, even if a future export
		# accidentally adds a collision suffix, light, camera or navigation node.
		if _is_surroundings_service(child):
			child.free()
		else:
			_prepare_surroundings(child, terrain, vegetation)

func _read_cabin_footprint() -> void:
	for building: Dictionary in world_data.buildings:
		if str(building.name) == "Cabin":
			cabin_floor = float(building.floorHeight)
			for vertex: Array in building.outline:
				cabin_outline.append(Vector2(float(vertex[0]), float(vertex[2])))
			break
	for vertex: Array in TowerHouse.data().get("mob_exclusion_outline", TowerHouse.data().outline):
		mob_exclusion_outline.append(Vector2(float(vertex[0]), float(vertex[1] if vertex.size() == 2 else vertex[2])))
	if not mob_exclusion_outline.is_empty():
		mob_exclusion_bounds = Rect2(mob_exclusion_outline[0], Vector2.ZERO)
		for vertex: Vector2 in mob_exclusion_outline: mob_exclusion_bounds = mob_exclusion_bounds.expand(vertex)
		mob_exclusion_bounds = mob_exclusion_bounds.grow(WOLF_CABIN_BUFFER)

func is_safe_position(pos: Vector3) -> bool:
	# Both indoor floors are sanctuary; the balcony remains an outdoor surface.
	if tower_access and tower_access.is_upper_interior(pos): return true
	return pos.y >= cabin_floor - .35 and pos.y <= cabin_floor + 2.55 and Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), cabin_outline)

# Many enemies check the exact same hunter coordinates during one tick.
# Keep exact positions so the buffer boundary stays identical.
var _exclusion_cache:Dictionary={}
var _exclusion_tick:=-1

func is_mob_excluded(pos: Vector3) -> bool:
	# Ground enemies stay outside the house and terraces at every height.
	var p := Vector2(pos.x, pos.z)
	if not mob_exclusion_bounds.has_point(p): return false
	var tick:=Engine.get_physics_frames()
	if tick!=_exclusion_tick or _exclusion_cache.size()>=256:
		_exclusion_cache.clear()
		_exclusion_tick=tick
	if _exclusion_cache.has(p):return _exclusion_cache[p]
	var result:=_inside_mob_buffer(p)
	_exclusion_cache[p]=result
	return result

func _inside_mob_buffer(p:Vector2) -> bool:
	if Geometry2D.is_point_in_polygon(p, mob_exclusion_outline):
		return true
	for i in mob_exclusion_outline.size():
		var closest := Geometry2D.get_closest_point_to_segment(p, mob_exclusion_outline[i], mob_exclusion_outline[(i + 1) % mob_exclusion_outline.size()])
		if p.distance_squared_to(closest) <= WOLF_CABIN_BUFFER * WOLF_CABIN_BUFFER:
			return true
	return false

func _create_wolf_navigation() -> void:
	var wolf_grid: Dictionary = world_data.grid.duplicate(true)
	wolf_nav = NavScript.new()
	wolf_nav.setup(wolf_grid)

func is_tower_armory_position(pos: Vector3) -> bool:
	# Tower room only; the house's old outdoor kiosk no longer grants shop access.
	return absf(pos.y - shop_position.y) < 1.0 and is_safe_position(pos) and Vector2(pos.x + 7.25, pos.z - 11.75).length() < 1.65

func _create_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "CoastalAtmosphere"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.radiance_size=Sky.RADIANCE_SIZE_128
	sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	var sky_material := ShaderMaterial.new()
	sky_material.shader = preload("res://assets/environment/autumn_sky.gdshader")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.sky_rotation = Vector3.ZERO
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("78949d")
	environment.ambient_light_energy = .30
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.0
	environment.fog_enabled = true
	environment.fog_light_color = Color("727d8e")
	environment.fog_light_energy = .45
	environment.fog_density = .006
	environment.fog_sky_affect = .08
	world_environment.environment = environment
	add_child(world_environment)
	sun = DirectionalLight3D.new()
	sun.name = "AutumnMoonlight"
	sun.rotation_degrees = Vector3(-29, -35, 0)
	sun.light_color = Color("a4bbd1")
	sun.light_energy = .54
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 75.0
	sun.shadow_bias = .04
	sun.shadow_normal_bias = 1.0
	add_child(sun)
	var sea := MeshInstance3D.new()
	sea.name = "CoastalSea"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1800, 1800)
	sea.mesh = plane
	sea.position.y = -.14
	var sea_material := ShaderMaterial.new()
	sea_material.shader = preload("res://assets/environment/coastal_water.gdshader")
	sea_material.set_shader_parameter("ocean_normal",load("res://assets/environment/nature/ocean_normal.png"))
	sea.material_override = sea_material
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)

func _surface_material(terrain: bool) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/environment/island_surface.gdshader")
	if terrain:
		material.shader=preload("res://assets/environment/photographic_ground.gdshader")
		for surface in ["grass","forest","rock","snow"]:
			for channel in ["albedo","normal","roughness"]:
				material.set_shader_parameter(surface+"_"+channel,load("res://assets/environment/nature/%s_%s.jpg" % [surface,channel]))
	material.set_shader_parameter("terrain", terrain)
	material.set_shader_parameter("cabin_outline", cabin_outline)
	return material

func _prepare_model(node: Node, terrain: ShaderMaterial, buildings: ShaderMaterial) -> void:
	if node.has_meta("natural_leaf_details"): return
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if str(node.name).begins_with("ground"):
			mesh_instance.mesh=preload("res://scripts/natural_terrain_normals.gd").smooth(mesh_instance.mesh)
		var foliage_key:=str(mesh_instance.mesh.get_rid())+":"+str(mesh_instance.global_transform)
		if not str(node.name).begins_with("ground"):
			mesh_instance.mesh=preload("res://scripts/island_clearings.gd").thin(mesh_instance.mesh)
			if mesh_instance.mesh.get_surface_count()==0: return
			mesh_instance.mesh = TowerHouse.clear_old_architecture(mesh_instance.mesh,mesh_instance.global_transform)
		mesh_instance.mesh = _clear_bridge_mesh(mesh_instance.mesh,mesh_instance.global_transform,str(node.name).begins_with("ground"))
		mesh_instance.mesh = preload("res://scripts/cabin_portal.gd").cut(mesh_instance.mesh,mesh_instance.global_transform)
		if mesh_instance.mesh.get_surface_count()==0: return
		var tags: Dictionary=node.get_meta("extras",{})
		if tags.get("gameClass","")=="scenery" and not tags.get("collision",false):
			preload("res://scripts/natural_leaf_details.gd").attach(mesh_instance,foliage_key)
			if mesh_instance.mesh.get_surface_count()==0: return
		var original := mesh_instance.get_active_material(0)
		var is_glass := original is BaseMaterial3D and (original as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		if is_glass:
			var glass := StandardMaterial3D.new()
			glass.albedo_color = Color(.77, .54, .27, .32)
			glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			glass.emission_enabled = true
			glass.emission = Color("dd9752")
			glass.emission_energy_multiplier = .52
			glass.roughness = .14
			glass.metallic = .12
			glass.cull_mode = BaseMaterial3D.CULL_DISABLED
			mesh_instance.material_override = glass
			mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			mesh_instance.material_override = terrain if str(node.name).begins_with("ground") else buildings
			var soft_cover: bool=["bush","shrub","foliage","canopy","grass"].any(func(word): return str(node.name).to_lower().contains(word))
			# The source batches already distinguish leafy scenery from solid wood/stone.
			var source_tags: Dictionary=node.get_meta("extras",{})
			if source_tags.get("gameClass","")=="scenery" and not source_tags.get("collision",false): soft_cover=true
			if mesh_instance.mesh != null and not soft_cover:
				preload("res://scripts/tree_collision.gd").add_to(mesh_instance)
	for child in node.get_children():
		_prepare_model(child, terrain, buildings)

func _create_foliage() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/foliage/canopies.json"))
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/foliage/leaves.gdshader")
	material.set_shader_parameter("use_photograph",true)
	material.set_shader_parameter("photographed_leaf",load("res://assets/environment/nature/broadleaf_albedo.png"))
	# Irregular native leaf sprays retain open birch silhouettes and broad color.
	var leaf_spray := _make_autumn_leaf_spray(material)
	var tiles: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 27613
	for index in preload("res://scripts/island_clearings.gd").manifest().clusters:
		var cluster: Dictionary=data.clusters[int(index)]
		var center := Vector3(float(cluster.center[0]), float(cluster.center[1]), float(cluster.center[2]))
		var radii := Vector3(float(cluster.radii[0]), float(cluster.radii[1]), float(cluster.radii[2]))
		if TowerHouse.replaces_position(center,maxf(radii.x,radii.z)): continue
		if nav.deck_at(center.x,center.z)>=0: continue
		var key := Vector2i(floori(center.x / 16), floori(center.z / 16))
		if not tiles.has(key):
			tiles[key] = []
		var rotation_euler := Vector3(rng.randf_range(-.3, .3), rng.randf() * TAU, rng.randf_range(-.2, .2))
		var basis := Basis.from_euler(rotation_euler).scaled(radii * Vector3(1.1, 1.0, 1.1))
		var brightness := .84 + rng.randf() * .16
		var green_variation := rng.randf_range(.77, 1.05)
		tiles[key].append([Transform3D(basis, center), Color(brightness, brightness * green_variation, brightness * .88)])
	for key: Vector2i in tiles:
		var cards: Array = tiles[key]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = leaf_spray
		multimesh.instance_count = cards.size()
		for i in cards.size():
			multimesh.set_instance_transform(i, cards[i][0])
			multimesh.set_instance_color(i, cards[i][1])
		var batch := MultiMeshInstance3D.new()
		batch.name = "BirchCanopy_%d_%d" % [key.x, key.y]
		batch.multimesh = multimesh
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		leaf_batches.append(batch)

func _make_autumn_leaf_spray(material: Material) -> ArrayMesh:
	# Blender-authored folded leaves share the existing canopy placements and
	# one instanced mesh. This is visual-only: no tree hitboxes or nav changes.
	var path:="res://assets/foliage/leaf-spray.glb"
	if ResourceLoader.exists(path):
		var source: Node3D=(load(path) as PackedScene).instantiate()
		var meshes:=source.find_children("*","MeshInstance3D",true,false)
		if source is MeshInstance3D: meshes.push_front(source)
		if not meshes.is_empty():
			var authored: ArrayMesh=meshes[0].mesh.duplicate()
			authored.surface_set_material(0,material)
			source.free()
			return authored
		source.free()
	# A shared spray of angular birch leaves; no images or solid crown blobs.
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 48931
	var palette := [Color("b9983b"), Color("be7c35"), Color("9c522d"), Color("c7a153"), Color("888044")]
	var outline: Array[Vector2] = [Vector2(0, -.65), Vector2(-.38, -.24), Vector2(-.45, .16), Vector2(-.24, .44), Vector2(0, .56), Vector2(.26, .4), Vector2(.46, .1), Vector2(.36, -.27)]
	for i in 36:
		var angle := i * 2.39996
		var y := float(i) / 35.0 * 1.7 - .85
		var radius := sqrt(maxf(.05, 1.0 - y * y)) * rng.randf_range(.55, 1.0)
		var center := Vector3(cos(angle) * radius, y, sin(angle) * radius)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-1.3, 1.3), angle, rng.randf_range(-.8, .8)))
		var leaf_size := rng.randf_range(.28, .43)
		var tint: Color = palette[i % palette.size()]
		var ridge := center + basis * Vector3(0, 0, .025)
		for k in outline.size():
			var p := outline[k] * leaf_size
			var q := outline[(k + 1) % outline.size()] * leaf_size
			var a := center + basis * Vector3(p.x, p.y, 0)
			var b := center + basis * Vector3(q.x, q.y, 0)
			var normal := (a - ridge).cross(b - ridge).normalized()
			for vertex: Vector3 in [ridge, a, b]:
				vertices.append(vertex)
				normals.append(normal)
				colors.append(tint)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var leaf_mesh := ArrayMesh.new()
	leaf_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	leaf_mesh.surface_set_material(0, material)
	return leaf_mesh

func _create_shop() -> void:
	shop = Node3D.new()
	shop.name = "TowerArmory"
	shop.position = shop_position
	shop.rotation.y = -PI / 2.0
	add_child(shop)
	var kit=preload("res://scripts/harbour_art.gd")
	kit.attach(shop,"Cabinet",Vector3(0,1.55,-.15),"ArmoryWallRack")
	kit.attach(shop,"SupplyShelf",Vector3(0,.90,.04))
	kit.attach(shop,"Sign",Vector3(0,2.22,-.13),"SignBoard")
	var title := Label3D.new()
	title.name = "StoreSign"
	title.text = "TOWER ARMORY"
	title.font_size = 48
	title.pixel_size = .0028
	title.modulate = Color("f5dc9c")
	title.position = Vector3(0, 2.22, -.08)
	shop.add_child(title)
	var instruction := Label3D.new()
	instruction.name = "StoreInstruction"
	instruction.text = "[ E ]  WEAPONS & SUPPLIES"
	instruction.font_size = 32
	instruction.pixel_size = .0023
	instruction.modulate = Color("bfeee6")
	instruction.position = Vector3(0, .68, .10)
	shop.add_child(instruction)
	for i in 2:
		var y := 1.32 + i * .42
		var mount := Node3D.new()
		mount.name = "DisplayWeapon%d" % i
		mount.position = Vector3(0, y, -.015)
		shop.add_child(mount)
		var model: Dictionary = preload("res://scripts/weapon_model_builder.gd").new().build([0, 2][i])
		var gun: Node3D = model.root
		mount.add_child(gun)
		gun.rotation.y = PI / 2.0
		var bounds := AABB()
		var found_bounds := false
		for mesh: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
			var local_box: AABB = (mount.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
			bounds = bounds.merge(local_box) if found_bounds else local_box
			found_bounds = true
		var fit := minf(1.12 / maxf(bounds.size.x, .001), .30 / maxf(bounds.size.y, .001))
		gun.scale = Vector3.ONE * fit
		gun.position = -bounds.get_center() * fit
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.1, .6)
	lamp.light_color = Color("ffd68c")
	lamp.light_energy = .72
	lamp.omni_range = 3.5
	shop.add_child(lamp)

func _create_shelter_lighting() -> void:
	var shelter := Node3D.new()
	shelter.name = "WarmCabinShelter"
	add_child(shelter)
	var porch_lamp := OmniLight3D.new()
	porch_lamp.name = "WelcomingPorchLight"
	porch_lamp.position = Vector3(-.55, 5.8, 4.45)
	porch_lamp.light_color = Color("ff9a50")
	porch_lamp.light_energy = 1.47
	porch_lamp.omni_range = 4.2
	porch_lamp.omni_attenuation = 1.7
	shelter.add_child(porch_lamp)
	for lamp_position in [Vector3(-1.85, 5.55, 1.45), Vector3(-4.1, 5.5, 1.5), Vector3(-6.3, 5.4, .3)]:
		var lamp := OmniLight3D.new()
		lamp.position = lamp_position
		lamp.light_color = Color("ffb062")
		lamp.light_energy = 1.18
		lamp.omni_range = 4.8
		lamp.omni_attenuation = 1.4
		lamp.shadow_enabled = false
		shelter.add_child(lamp)
	var kit=preload("res://scripts/harbour_art.gd")
	var lantern:=Vector3(-1.85, 5.55, 1.45)
	kit.attach(shelter,"Hurricane",lantern,"ShelterLantern")
	kit.attach(shelter,"Glass",lantern,"OilChimney")

func _create_cabin_bed() -> void:
	# The source bedroom already has a furniture footprint. Dress that footprint
	# as the recovery bed and keep its existing walkable aisle completely open.
	var bed := Node3D.new()
	bed.name = "RecoveryBed"
	bed.position = Vector3(-5.15, cabin_floor, 3.43)
	bed.rotation.y = .20
	add_child(bed)
	preload("res://scripts/festival_art.gd").attach(bed,"Mattress")
	var lamp := OmniLight3D.new()
	lamp.name = "BedsideWarmLight"
	lamp.position = Vector3(-5.8, 5.45, 3.15)
	lamp.light_color = Color("ffd39b")
	lamp.light_energy = .78
	lamp.omni_range = 3.0
	add_child(lamp)

func _create_chimney_smoke() -> void:
	# The photo-backed masonry chimney is at cabin-local (8.665, 2.5).
	# Transform from the original footprint: its cap ends at world height 7.105.
	var smoke := MultiMeshInstance3D.new()
	smoke.name = "ChimneySmoke"
	smoke.position = Vector3(1.17718, 7.105, .40941)
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/environment/chimney_smoke.gdshader")
	var card := QuadMesh.new()
	card.size = Vector2(.85, .85)
	card.material = material
	var puffs := MultiMesh.new()
	puffs.transform_format = MultiMesh.TRANSFORM_3D
	puffs.use_custom_data = true
	puffs.mesh = card
	puffs.instance_count = 18
	for i in puffs.instance_count:
		puffs.set_instance_transform(i, Transform3D.IDENTITY)
		puffs.set_instance_custom_data(i, Color(float(i) / 18.0, float(i % 5) / 5.0, 0, 1))
	smoke.multimesh = puffs
	smoke.custom_aabb = AABB(Vector3(-2, 0, -2), Vector3(7, 9, 7))
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)

func set_quality(high_quality: bool) -> void:
	sun.shadow_enabled = high_quality
	for batch in leaf_batches:
		batch.visible = high_quality

## The starting cabin has a three-metre weapons-down apron, not invulnerability.
func firing_allowed(p: Vector3) -> bool:
	if is_safe_position(p): return false
	var point:=Vector2(p.x,p.z)
	if Geometry2D.is_point_in_polygon(point,cabin_outline): return false
	for i in cabin_outline.size():
		var nearest:=Geometry2D.get_closest_point_to_segment(point,cabin_outline[i],cabin_outline[(i+1)%cabin_outline.size()])
		if point.distance_to(nearest)<3.0: return false
	return true

func _rebuild_bridge_approaches() -> void:
	var approaches:Array=[]
	for route:Dictionary in exploration_data.bridges:
		route.width=4.2
		var a:=Vector3(route.a[0],route.a[1],route.a[2]); var b:=Vector3(route.b[0],route.b[1],route.b[2])
		var forward:=Vector3(b.x-a.x,0,b.z-a.z).normalized()
		for endpoint:int in 2:
			var edge:=a if endpoint==0 else b
			var connected:=false
			for other:Dictionary in exploration_data.bridges:
				if other==route: continue
				for end:Array in [other.a,other.b]:
					if edge.distance_to(Vector3(end[0],end[1],end[2]))<.75: connected=true
			if connected: continue
			var beyond:=edge+forward*(-3 if endpoint==0 else 3)
			var index:=nav.nearest(beyond.x,beyond.z,4)
			if index<0: continue
			var landing:=nav.point(index)
			var near_house:=false
			for house:Dictionary in exploration_data.houses:
				for vertex:Array in house.polygon:
					if Vector2(landing.x-vertex[0],landing.z-vertex[1]).length()<3: near_house=true
			if near_house: continue
			if edge.distance_to(landing)<.8 or absf(edge.y-landing.y)>2: continue
			approaches.append({"name":str(route.name)+" clear landing "+str(endpoint),"a":[edge.x,edge.y,edge.z],"b":[landing.x,landing.y,landing.z],"width":4.2})
	for approach:Dictionary in approaches: exploration_data.bridges.append(approach)
	for grid in [nav,wolf_nav]:
		grid.crossings=exploration_data.bridges.duplicate()
		for house:Dictionary in exploration_data.get("houses",[]): grid.crossings.append({"a":house.door,"b":house.end})
		grid._build_deck_index()

static var cleared_bridge_meshes:Dictionary={}
func _clear_bridge_mesh(mesh: Mesh,transform: Transform3D,ground: bool=false) -> Mesh:
	var key:=str(mesh.get_rid())+str(transform)+str(ground)
	if cleared_bridge_meshes.has(key): return cleared_bridge_meshes[key]
	var bounds: AABB=transform*mesh.get_aabb()
	var corridors:Array=[]
	for bridge:Dictionary in exploration_data.bridges:
		var a:=Vector3(bridge.a[0],bridge.a[1],bridge.a[2]); var b:=Vector3(bridge.b[0],bridge.b[1],bridge.b[2])
		var low:=a.min(b)-Vector3(3,0,3); var high:=a.max(b)+Vector3(3,5,3)
		if not bounds.intersects(AABB(low,high-low)): continue
		var forward:=(b-a).normalized(); var right:=forward.cross(Vector3.UP).normalized(); var up:=right.cross(forward).normalized()
		corridors.append({"inverse":Transform3D(Basis(right,up,-forward),(a+b)*.5).affine_inverse(),"length":a.distance_to(b)*.5+1.5})
	if corridors.is_empty(): return mesh
	var output:=ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays:=mesh.surface_get_arrays(surface)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		if indices.is_empty():
			for i in vertices.size(): indices.append(i)
		var kept:=PackedInt32Array()
		for i in range(0,indices.size(),3):
			var a:Vector3=transform*vertices[indices[i]]; var b:Vector3=transform*vertices[indices[i+1]]; var c:Vector3=transform*vertices[indices[i+2]]
			var center:Vector3=(a+b+c)/3.0; var blocked:=false
			for corridor:Dictionary in corridors:
				var q:Vector3=corridor.inverse*center
				if q.y<(.035 if ground else -.3) or q.y>4.5 or absf(q.z)>corridor.length+1.0 or absf(q.x)>3.4: continue
				blocked=true; break
			if not blocked: kept.append_array(indices.slice(i,i+3))
		if kept.is_empty(): continue
		arrays[Mesh.ARRAY_INDEX]=kept; output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		output.surface_set_material(output.get_surface_count()-1,mesh.surface_get_material(surface))
	if output.get_surface_count()==0:
		# Empty placeholder retains a valid resource without collision geometry.
		cleared_bridge_meshes[key]=output; return output
	cleared_bridge_meshes[key]=output; return output

func _clear_bridge_fixtures() -> void:
	for body in find_children("*","StaticBody3D",true,false):
		var visual:Node=body.get_parent()
		if not visual is MeshInstance3D or not visual.mesh is BoxMesh: continue
		var dimensions:Vector3=visual.mesh.size
		if dimensions.length()>6: continue
		var p:Vector3=visual.global_position
		for route:Dictionary in exploration_data.bridges:
			var a:=Vector3(route.a[0],route.a[1],route.a[2]); var b:=Vector3(route.b[0],route.b[1],route.b[2])
			var nearest:=Geometry3D.get_closest_point_to_segment(p,a,b)
			var flat:=Vector2(p.x-nearest.x,p.z-nearest.z)
			if flat.length()>2.3+dimensions.length()*.5 or p.y+dimensions.y*.5<nearest.y+.1 or p.y-dimensions.y*.5>nearest.y+2.5: continue
			var side:=(b-a).cross(Vector3.UP).normalized()
			if side.dot(p-nearest)<0: side=-side
			visual.global_position=nearest+side*(3.5+dimensions.length()*.5)+Vector3.UP*(p.y-nearest.y)
			break
