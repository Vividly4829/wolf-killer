extends Node3D
## Tower armory and outlying supply rooms, with a separate coffee interaction.
var world: Node3D
var cabins: Array[Dictionary] = []
var store_positions: Array[Vector3] = []
func _ready() -> void:
	store_positions.append(world.shop_position)
	for building in world.world_data.buildings:
		var outline:=PackedVector2Array()
		for point in building.outline: outline.append(Vector2(point[0],point[2]))
		var point:=Vector3.ZERO
		for room in world.world_data.rooms:
			var p:=Vector3(room.navigationPoint[0],room.navigationPoint[1],room.navigationPoint[2])
			if Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),outline): point=p; break
		if point==Vector3.ZERO: continue
		var cup: Vector3=world.shop_position+Vector3(-.10,1.0,.40) if building.name=="Cabin" else point+Vector3(0,.70,0)
		add_cabin(str(building.name),outline,float(building.floorHeight),cup,false,building.name!="Cabin")
	for house in world.exploration_data.houses:
		var outline:=PackedVector2Array()
		for p in house.polygon: outline.append(Vector2(p[0],p[1]))
		# Use the existing interior supply table, beside the weapon pickup.
		add_cabin(str(house.id),outline,float(house.floor),Vector3(house.center[0]+.30,house.floor+.47,house.center[1]),false,false)

func add_cabin(id: String,outline: PackedVector2Array,floor_y: float,cup: Vector3,existing: bool,table: bool) -> void:
	cabins.append({"id":id,"outline":outline,"floor":floor_y,"cup":cup})
	if id != "Cabin": store_positions.append(Vector3(cup.x,floor_y,cup.z))
	if not existing: world.get_node("CabinComfort").add_coffee(cup)
	if table:
		var shelf:=supply_table()
		shelf.name="Coffee shelf"
		shelf.scale=Vector3(.7,1.7,.92)
		shelf.position=cup-Vector3.UP*.153
		add_child(shelf)
	var sign:=Label3D.new()
	sign.text="COFFEE" if id=="Cabin" else "SUPPLIES / COFFEE"
	sign.font_size=28; sign.pixel_size=.004
	sign.position=cup+Vector3.UP*.55
	sign.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	sign.modulate=Color("edcf97")
	add_child(sign)

func inside(p: Vector3,cabin: Dictionary) -> bool:
	return absf(p.y-float(cabin.floor))<1.7 and Geometry2D.is_point_in_polygon(Vector2(p.x,p.z),cabin.outline)
func near_store(p: Vector3) -> bool:
	if world.is_tower_armory_position(p): return true
	for cabin in cabins:
		if cabin.id != "Cabin" and inside(p,cabin): return true
	return false
func nearest_store(p: Vector3) -> Vector3:
	var best: Vector3=world.shop_position
	for point in store_positions:
		if p.distance_squared_to(point)<p.distance_squared_to(best): best=point
	return best
func nearby_coffee(p: Vector3) -> int:
	for i in cabins.size():
		var cabin: Dictionary=cabins[i]
		if not inside(p,cabin) or Vector2(p.x-cabin.cup.x,p.z-cabin.cup.z).length()>1.6: continue
		var sight:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.4,cabin.cup+Vector3.UP*.12,1)
		if get_world_3d().direct_space_state.intersect_ray(sight).is_empty(): return i
	return -1

static func supply_table() -> Node3D:
	var table: Node3D=preload("res://assets/models/props/supply_table.glb").instantiate()
	for part in table.find_children("*","MeshInstance3D",true,false):
		for surface in part.mesh.get_surface_count():
			var finish: Material=part.mesh.surface_get_material(surface)
			if finish is StandardMaterial3D and finish.resource_name.begins_with("armory_"):
				part.mesh.surface_set_material(surface,preload("res://scripts/weapon_model_builder.gd")._finished_material(finish))
	return table
