extends SceneTree
## Render with a native GPU display (not --headless). No main scene or save data.
## Optional arguments after --: --phase=day|dusk|night --view=<name>
## PNGs and the camera manifest are written only to ignored qa/christmas-decor.

const OUTPUT := "res://qa/christmas-decor"
const SIZE := Vector2i(1440, 900)
const Weather = preload("res://scripts/wake_weather.gd")
const VIEWS := [
	["01_house_and_lighthouse", Vector3(14, 12, 25), Vector3(-4.4, 5.6, 6.4), 44.0],
	["02_main_cabin_exterior", Vector3(5.4, 7.4, 10.4), Vector3(-2.6, 5.2, 1.9), 61.0],
	["03_west_wing_exterior", Vector3(-20.0, 9.0, 2.4), Vector3(-7.5, 5.8, 4.8), 62.0],
	["04_lighthouse_exterior", Vector3(-14.2, 8.8, 21.3), Vector3(-7.1, 6.9, 11.7), 58.0],
	["05_balcony_and_lantern", Vector3(-2.7, 9.9, 16.1), Vector3(-7.15, 8.7, 11.8), 65.0],
	["06_lantern_interior", Vector3(-6.45, 8.65, 12.35), Vector3(-7.8, 8.45, 11.3), 82.0],
	["07_tower_armory", Vector3(-8.28, 5.35, 12.35), Vector3(-6.1, 5.25, 11.6), 82.0],
	["08_main_cabin_interior", Vector3(-2.25, 5.35, 3.05), Vector3(.15, 4.95, 1.2), 84.0],
	["09_cabin_entrance_interior", Vector3(.10, 5.30, 1.05), Vector3(-2.1, 5.0, 3.05), 84.0],
	["10_bedroom", Vector3(-6.6, 5.25, 2.25), Vector3(-4.75, 4.8, 3.25), 76.0],
	["11_terrace", Vector3(14, 13.8, 25), Vector3(-4.35, 6.35, 6.65), 30.0],
	["12_rear", Vector3(-11.2, 8.15, -12.2), Vector3(-5.3, 5.1, .5), 52.0],
	["13_hall", Vector3(-8.18, 5.44, 8.24), Vector3(-9.78, 5.3, .08), 75.0],
	["14_waking_up", Vector3(-5.75, 5.63, 2.5), Vector3(-4.75, 5.63, 2.0), 78.0],
]
const PHASES := {"day": 13, "dusk": 17, "night": 22}

# Reuse the shipped visual builders without running navigation sampling, spawning
# game actors, opening networking, or constructing Main/ProgressStore/audio.
class PreviewWorld:
	extends "res://scripts/island_world.gd"
	func _ready() -> void:
		world_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world.json"))
		exploration_data = JSON.parse_string(FileAccess.get_file_as_string("res://assets/exploration.json"))
		for building: Dictionary in world_data.buildings:
			if building.name == "Cabin":
				building.outline = TowerHouse.data().outline.duplicate(true)
		world_data.buildings = world_data.buildings.filter(func(building): return building.name == "Cabin")
		_read_cabin_footprint()
		_create_environment()
		var island := ISLAND.instantiate()
		island.name = "OriginalIsland"
		add_child(island)
		_prepare_model(island, _surface_material(true), _surface_material(false))
		TowerHouse.add_to(self)
		_create_shop()
		_create_shelter_lighting()
		_create_cabin_bed()
		var comfort := preload("res://scripts/cabin_comfort.gd").new()
		comfort.world = self
		comfort.name = "CabinComfort"
		add_child(comfort)
		comfort.set_process(false)
		comfort.fire.light_energy = 1.5
		# Only the main cabin/tower coffee is in view; omit outlying supply rooms.
		exploration_data.houses = []
		services = preload("res://scripts/cabin_services.gd").new()
		services.world = self
		services.name = "CabinServices"
		add_child(services)
		for particle in find_children("*", "GPUParticles3D", true, false):
			particle.emitting = false

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Christmas decor previews require a GPU display; omit --headless.")
		quit(1)
		return
	var phase_filter := ""
	var view_filter := ""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--phase="):
			phase_filter = argument.trim_prefix("--phase=")
		elif argument.begins_with("--view="):
			view_filter = argument.trim_prefix("--view=")
	if not phase_filter.is_empty() and not PHASES.has(phase_filter):
		push_error("Unknown phase. Use day, dusk, or night.")
		quit(1)
		return
	root.mode = Window.MODE_WINDOWED
	root.size = SIZE
	root.content_scale_size = SIZE
	root.msaa_3d = Viewport.MSAA_2X
	Engine.max_fps = 60
	seed(221225)
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var started := Time.get_ticks_msec()
	var world := PreviewWorld.new()
	root.add_child(world)
	var weather := Weather.new()
	weather.world = world
	weather.season = 3
	weather.condition = "clear"
	weather.blood_moon = false
	world.add_child(weather)
	weather.set_process(false)
	var camera := Camera3D.new()
	camera.near = .035
	camera.far = 300.0
	world.add_child(camera)
	camera.current = true
	var manifest: Array[Dictionary] = []
	var count := 0
	await process_frame
	for phase: String in PHASES:
		if not phase_filter.is_empty() and phase != phase_filter:
			continue
		weather.hour = PHASES[phase]
		weather.apply()
		# Dusk captures focus on exteriors; day/night cover every room and balcony.
		for view: Array in VIEWS:
			var label: String = view[0]
			if not view_filter.is_empty() and not label.contains(view_filter):
				continue
			if phase == "dusk" and view_filter.is_empty() and label.left(2).to_int() > 5:
				continue
			camera.position = view[1]
			camera.look_at(view[2])
			camera.fov = view[3]
			await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			var filename := "%s/%s_%s.png" % [OUTPUT, phase, label]
			if image == null or image.is_empty() or image.save_png(filename) != OK:
				push_error("Could not save Christmas decor preview: " + filename)
				quit(1)
				return
			count += 1
			manifest.append({"file": filename.get_file(), "phase": phase, "hour": PHASES[phase], "position": [camera.position.x, camera.position.y, camera.position.z], "target": [view[2].x, view[2].y, view[2].z], "fov": camera.fov})
			print("CHRISTMAS_DECOR_CAPTURE ", filename)
	var manifest_name := "manifest_%s_%s.json" % [phase_filter if not phase_filter.is_empty() else "all", view_filter if not view_filter.is_empty() else "all"]
	var manifest_file := FileAccess.open(OUTPUT.path_join(manifest_name), FileAccess.WRITE)
	if manifest_file:
		manifest_file.store_string(JSON.stringify({"resolution": [SIZE.x, SIZE.y], "views": manifest}, "\t"))
		manifest_file.close()
	world.queue_free()
	await process_frame
	print("CHRISTMAS_DECOR_PREVIEW count=%d elapsed_ms=%d" % [count, Time.get_ticks_msec() - started])
	quit(0 if count > 0 else 1)
