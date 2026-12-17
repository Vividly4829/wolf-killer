extends RefCounted
## Static holiday trim for the timber house and its lighthouse. All dimensions
## are in the original cabin's local metres, measured from its ground floor.
const PINE := [Color("124233"), Color("1a6546"), Color("247652"), Color("105239")]
const RED := Color("cb1639")
const GOLD := Color("f6b434")
const CREAM := Color("fff3d8")
const WIRE := Color("203729")
const LIGHTS := [Color("ffdd8a"), Color("ff3942"), Color("fff2b0"), Color("44f3b3")]
const TOWER := Vector3(-1.81, 0, 7.03)
const BOX := "Trim"
const CONE := "Branches"
const ORB := "Ornaments"
const BULB := "Lights"
const STAR := "Stars"

var _decor := Node3D.new()
var _meshes := {}
var _parts := {}

func build(house: Node3D, cabin: Transform3D) -> void:
	_decor.name = "ChristmasDecor"
	_decor.transform = cabin
	house.add_child(_decor)
	_make_meshes()
	_house_outside()
	_batch("HouseExterior")
	_house_inside()
	_batch("HouseInterior")
	_tower_outside()
	_batch("TowerExterior")
	_tower_inside()
	_batch("TowerInterior")
	# Only two short-range pools of light, even with hundreds of bulbs.
	_warm_light("TerraceGlow", Vector3(1.57, 1.06, 4.55), 2.25)
	_warm_light("LanternGlow", TOWER + Vector3.UP * 4.96, 2.1)

func _warm_light(label: String, p: Vector3, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.name = label
	lamp.position = p
	lamp.light_color = Color("ffbd72")
	lamp.light_energy = 1.3
	lamp.omni_range = reach
	lamp.shadow_enabled = false
	_decor.add_child(lamp)

func _make_meshes() -> void:
	var pine := CylinderMesh.new()
	pine.top_radius = 0
	pine.bottom_radius = 1
	pine.height = 1
	pine.radial_segments = 9
	var ball := SphereMesh.new()
	ball.radius = 1
	ball.height = 2
	ball.radial_segments = 8
	ball.rings = 3
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = .72
	_meshes = {BOX: BoxMesh.new(), CONE: pine, ORB: ball}
	for mesh: PrimitiveMesh in _meshes.values():
		mesh.material = paint
	# Lit glass uses a bright centre without adding lights to each viewport.
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://assets/environment/christmas_bulb.gdshader")
	var bulb := ball.duplicate() as SphereMesh
	bulb.material = glass
	_meshes[BULB] = bulb
	_meshes[STAR] = _paper_star()

func _paper_star() -> ArrayMesh:
	# Raised centres and alternating folded faces on both sides.
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: int in [-1, 1]:
		for i in 10:
			tool.set_color(Color("ffcf54") if i % 2 else Color("ff8428"))
			tool.add_vertex(Vector3(0, 0, .34 * side))
			for j in [i, i + 1]:
				var angle: float = TAU * j / 10.0
				var radius := 1.0 if j % 2 == 0 else .46
				tool.add_vertex(Vector3(sin(angle) * side, cos(angle), 0) * radius)
	var paper := StandardMaterial3D.new()
	paper.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.vertex_color_use_as_albedo = true
	tool.set_material(paper)
	return tool.commit()

# One draw per shape per area, independent of the number of bulbs or sprigs.
func _batch(area: String) -> void:
	var group := Node3D.new()
	group.name = area
	_decor.add_child(group)
	for key: String in _parts:
		var pieces: Array = _parts[key]
		var data := MultiMesh.new()
		data.transform_format = MultiMesh.TRANSFORM_3D
		data.use_colors = true
		data.mesh = _meshes[key]
		data.instance_count = pieces.size()
		for i in pieces.size():
			data.set_instance_transform(i, pieces[i][0])
			data.set_instance_color(i, pieces[i][1])
		var batch := MultiMeshInstance3D.new()
		batch.name = key
		batch.multimesh = data
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.visibility_range_end = 40.0 if area.ends_with("Interior") else 105.0
		group.add_child(batch)
	_parts.clear()

func _part(shape: String, p: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	if not _parts.has(shape):
		_parts[shape] = []
	_parts[shape].append([Transform3D(basis.scaled_local(size), p), color])

func _link(a: Vector3, b: Vector3, width: float, color: Color, shape := BOX) -> void:
	var basis := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	_part(shape, (a + b) * .5, Vector3(width, a.distance_to(b), width), color, basis)

func _star(center: Vector3, radius: float, yaw: float) -> void:
	_part(STAR, center, Vector3.ONE * radius, Color.WHITE, Basis(Vector3.UP, yaw))

func _pendant(top: Vector3, drop: float, radius: float, yaw: float) -> void:
	var center := top + Vector3.DOWN * drop
	_link(top, center + Vector3.UP * radius * .85, .009, GOLD)
	_star(center, radius, yaw)

func _bow(center: Vector3, size: float, yaw: float, color := RED) -> void:
	var face := Basis(Vector3.UP, yaw)
	for side: int in [-1, 1]:
		var loop := face * Basis(Vector3.BACK, side * 1.83)
		_part(CONE, center - loop.y * .43 * size, Vector3(.52, 1.12, .32) * size, color, loop)
		var tail := face * Basis(Vector3.BACK, side * .43)
		_part(BOX, center - tail.y * .68 * size, Vector3(.4, 1.35, .13) * size, color, tail)
	_part(ORB, center + face.z * size * .12, Vector3(.36, .38, .32) * size, color, face)
	_part(ORB, center + face.z * size * .4, Vector3.ONE * size * .15, GOLD)

func _wreath(center: Vector3, radius: float, yaw: float) -> void:
	var face := Basis(Vector3.UP, yaw)
	for i in 32:
		var frame := face * Basis(Vector3.BACK, TAU * i / 32.0)
		var p := center + frame.x * radius * .76
		_part(ORB, p, Vector3(.20, .23, .14) * radius, PINE[i % 4], frame)
		var tip := p + (frame.y * .34 + frame.x * (.29 if i % 2 else -.25)) * radius
		_link(p, tip, radius * .14, PINE[(i + 1) % 4], CONE)
		if i % 2 == 0:
			var front := p + face.z * radius * .145
			if i % 4 == 0:
				_part(ORB, front, Vector3.ONE * radius * .105, RED if i % 8 else GOLD)
			else:
				_part(BULB, front, Vector3.ONE * radius * .055, LIGHTS[0])
	_bow(center + (face.z * .24 - face.y * .68) * radius, radius * .45, yaw)

func _lights(a: Vector3, b: Vector3, sag: float, spacing := .22, radius := .046) -> void:
	var count := maxi(2, roundi(a.distance_to(b) / spacing))
	var last := a
	for i in range(1, count + 1):
		var u := float(i) / count
		var p := a.lerp(b, u) + Vector3.DOWN * (4 * sag * u * (1 - u))
		_link(last, p, radius * .38, WIRE)
		var bulb := (last + p) * .5 + Vector3.DOWN * radius
		_part(BULB, bulb, Vector3(.82, 1.24, .82) * radius, LIGHTS[i % 4])
		last = p

func _garland(a: Vector3, b: Vector3, sag: float, r: float, yaw: float) -> void:
	var face := Basis(Vector3.UP, yaw)
	var count := maxi(4, roundi(a.distance_to(b) / (r * 1.15)))
	for i in count + 1:
		var u := float(i) / count
		var p := a.lerp(b, u) + Vector3.DOWN * (4 * sag * u * (1 - u))
		_part(ORB, p, Vector3(1.38, .94, .82) * r, PINE[i % 4], face)
		var tip := p + face * Vector3(1.45, 1.2 if i % 2 else -1.28, .31) * r
		_link(p, tip, .79 * r, PINE[(i + 1) % 4], CONE)
		var front := p + face.z * (.83 * r)
		if i % 2:
			_part(BULB, front, Vector3.ONE * r * .37, LIGHTS[0])
		else:
			_part(ORB, front - Vector3.UP * .36 * r, Vector3.ONE * r * .55, RED if i % 4 else GOLD)

func _parcel(base: Vector3, size: Vector3, yaw: float, paper: Color, ribbon: Color) -> void:
	var face := Basis(Vector3.UP, yaw)
	var center := base + Vector3.UP * size.y * .5
	var width := size.x * .16
	_part(BOX, center, size, paper, face)
	_part(BOX, center, Vector3(width, size.y + .004, size.z + .005), ribbon, face)
	_part(BOX, center, Vector3(size.x + .005, size.y + .007, width), ribbon, face)
	_bow(base + Vector3.UP * (size.y + width * .48), width * 1.12, yaw, ribbon)

func _tree(base: Vector3, height: float, yaw: float) -> void:
	var face := Basis(Vector3.UP, yaw)
	_link(base, base + Vector3.UP * height * .28, .07 * height, Color("64412e"))
	# Overlapping skirts with a staggered whorl of individual branch tips.
	for level in 5:
		var radius := (.245 - level * .037) * height
		var bottom := base + Vector3.UP * (.17 + level * .144) * height
		var rise := (.34 - level * .028) * height
		_part(CONE, bottom + Vector3.UP * rise * .5, Vector3(radius, rise, radius), PINE[level % 4])
		var count := 14 - level * 2
		for i in count:
			var angle := TAU * i / count + .89 * level
			var out := Vector3(sin(angle), 0, cos(angle))
			var tip := bottom + (out * 1.04 - Vector3.UP * .11) * radius
			_link(bottom + (out * .41 + Vector3.UP * .4) * radius, tip,
				radius * .32, PINE[(i + level) % 4], CONE)
			var p := bottom + out * radius * .93
			_part(ORB, p, Vector3.ONE * height * .025, RED if i % 2 else GOLD)
			var lamp := bottom + out.rotated(Vector3.UP, PI / count) * radius * .79
			_part(BULB, lamp + Vector3.UP * rise * .24, Vector3.ONE * height * .014, LIGHTS[i % 4])
	_star(base + Vector3.UP * .97 * height, .082 * height, yaw)
	_parcel(base + face * Vector3(-.14, 0, .16) * height, Vector3(.17, .12, .15) * height, yaw + .18, RED, GOLD)
	_parcel(base + face * Vector3(.08, 0, .2) * height, Vector3(.18, .1, .12) * height, yaw - .13, Color("168382"), CREAM)
	_parcel(base + face * Vector3(.19, 0, .06) * height, Vector3(.1, .14, .11) * height, yaw + .46, GOLD, RED)

func _stocking(top: Vector3, yaw: float, wool: Color) -> void:
	var face := Basis(Vector3.UP, yaw)
	_link(top, top + Vector3.UP * .085, .014, GOLD)
	_part(BOX, top - Vector3.UP * .11, Vector3(.14, .22, .066), wool, face)
	_part(ORB, top + face * Vector3(.039, -.222, 0), Vector3(.123, .073, .046), wool, face)
	_part(ORB, top + face * Vector3(.121, -.219, 0), Vector3(.055, .067, .048), CREAM, face)
	_part(BOX, top, Vector3(.18, .079, .088), CREAM, face)
	_star(top + face * Vector3(0, -.108, .036), .046, yaw)

func _house_outside() -> void:
	# Living room gable, porch and side windows.
	var peak := Vector3(6.28, 3.8, 1.27)
	_lights(Vector3(3.79, 1.97, 1.27), peak, 0)
	_lights(peak, Vector3(8.83, 1.92, 1.27), 0)
	_lights(Vector3(8.86, 1.92, 1.21), Vector3(8.86, 1.92, -3.13), .07)
	_pendant(peak, .94, .39, 0)
	_garland(Vector3(4.39, 2.32, 1.03), Vector3(8.17, 2.32, 1.03), .13, .103, 0)
	for x in [4.65, 8.0]:
		_wreath(Vector3(x, 1.12, 1.01), .264, 0)
		_bow(Vector3(x, 2.3, 1.15), .21, 0)
	_lights(Vector3(-.06, 2.02, 1.30), Vector3(4.15, 2.02, 1.30), .085)
	_lights(Vector3(.085, 2.09, 1.35), Vector3(.085, 2.09, 5.72), .11)
	_tree(Vector3(.86, -.095, 4.06), 2.54, 1.18)
	# Kitchen, bedroom and west wing, wrapping all the way to the sea.
	_lights(Vector3(8.83, 1.92, -3.19), Vector3(6.28, 3.8, -3.19), 0)
	_lights(Vector3(6.28, 3.8, -3.19), Vector3(4.18, 2.25, -3.19), 0)
	_lights(Vector3(3.07, 2.52, -4.69), Vector3(5.98, 2.52, -4.69), .14)
	_lights(Vector3(6.6, 2.16, -4.69), Vector3(8.66, 2.16, -4.69), .095)
	_lights(Vector3(.28, 2.04, -6.7), Vector3(3.07, 2.04, -6.7), .11)
	_lights(Vector3(.26, 2.04, -6.7), Vector3(-1.81, 3.17, -6.7), 0)
	_lights(Vector3(-1.81, 3.17, -6.7), Vector3(-3.55, 2.08, -6.7), 0)
	_wreath(Vector3(-1.805, 2.6, -6.57), .34, PI)
	for i in 4:
		var start := Vector3(-3.61, 2.08, -6.64 + i * 3.12)
		_lights(start, start + Vector3.BACK * 3.12, .14)

func _house_inside() -> void:
	_tree(Vector3(4.76, .01, .08), 1.91, 2.33)
	_wreath(Vector3(4.29, 1.35, -1.16), .42, PI / 2)
	_garland(Vector3(6.1, 1.86, -2.68), Vector3(7.45, 1.86, -2.68), .10, .066, 0)
	for i in 4:
		_stocking(Vector3(6.29 + i * .31, 1.69, -2.64), 0, [RED, PINE[2], RED, PINE[1]][i])
	# Paper stars and lights at the windows, clear of the stove and doorway.
	_lights(Vector3(8.21, 2.09, -1.95), Vector3(8.21, 2.09, .63), .18, .155, .034)
	for z in [-1.18, .12]:
		_pendant(Vector3(8.21, 1.945, z), .385, .186, -PI / 2)
	# The recovery bed and the long connecting hall.
	_wreath(Vector3(2.70, 1.48, -1.43), .43, -PI / 2)
	_lights(Vector3(.36, 2.08, -.207), Vector3(2.72, 2.08, -.207), .165, .144, .032)
	_pendant(Vector3(1.53, 1.92, -.207), .35, .195, PI)
	for i in 3:
		var start := Vector3(-3.06, 2.24, -5.45 + i * 3.46)
		_lights(start, start + Vector3.BACK * 3.46, .12, .18, .037)
	_wreath(Vector3(-1.77, 1.43, -5.72), .46, 0)

func _tower_outside() -> void:
	# Match each flat of the octagonal balcony and lantern roof. The east
	# face (2) stays completely open at the ladder and balcony landing.
	for i in 8:
		var yaw := i * PI / 4
		var face := Basis(Vector3.UP, yaw)
		var roof := TOWER + face.z * 1.47 + Vector3.UP * 5.61
		_lights(roof - face.x * .61, roof + face.x * .61, .095, .16, .052)
		var corner := roof + face.x * .61
		_lights(corner + Vector3.UP * .135, TOWER + Vector3.UP * 6.39, 0, .185, .038)
		if i == 1 or i == 7:
			var window := TOWER + face.z * 1.71 + Vector3.UP * 1.95
			_part(BOX, window + Vector3.UP * .33, Vector3(.055, .29, .015), RED, face)
			_wreath(window, .29, yaw)
		if i != 2:
			var edge := TOWER + face.z * 2.18 + Vector3.UP * 3.36
			_garland(edge - face.x * .90, edge + face.x * .90, .18, .112, yaw)
			_bow(edge + face.z * .14 - face.x * .85, .19, yaw)
			if i % 2 == 0:
				_pendant(edge + face.z * .07, .51, .22, yaw)

func _tower_inside() -> void:
	# The shop faces due west in the world, at a slight angle to the tower.
	var yaw := -PI / 2 - _decor.rotation.y
	var face := Basis(Vector3.UP, yaw)
	var shelf := TOWER + Vector3(1.16, .03, 0)
	var top := shelf + Vector3.UP * 2.56
	_garland(top - face.x * .72, top + face.x * .72, .07, .082, yaw)
	for side: int in [-1, 1]:
		_bow(top + face.x * .64 * side + face.z * .08, .146, yaw)
		var hook := shelf + face.x * .744 * side + Vector3.UP * 2.25
		_link(hook + Vector3.UP * .08, top + face.x * .72 * side, .014, GOLD)
		_stocking(hook, yaw, RED)
	_parcel(shelf + face * Vector3(-.39, .94, .104), Vector3(.23, .19, .21), yaw + .16, RED, GOLD)
	_parcel(shelf + face * Vector3(-.147, .94, .11), Vector3(.154, .13, .164), yaw - .29, PINE[2], CREAM)
	# Keep the lantern's central view clear. Hang trim at the perimeter
	# against the window frames, skipping the open east door.
	for i in 8:
		if i == 2:
			continue
		var angle := i * PI / 4
		var frame := Basis(Vector3.UP, angle)
		var rail := TOWER + Vector3.UP * 5.47 + frame.z * 1.02
		_garland(rail - frame.x * .42, rail + frame.x * .42, .075, .052, angle + PI)
		if i % 2:
			_pendant(rail - frame.z * .035, .32, .122, angle)
		else:
			_bow(rail - frame.z * .065 - Vector3.UP * .07, .107, angle + PI)
