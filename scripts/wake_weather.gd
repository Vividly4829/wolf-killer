extends Node
## Host-selected conditions, mirrored by every online and split-screen world.
var world: Node3D
var season := 2
var hour := 23
var blood_moon := false
var revision := 0
var condition := "clear"
var encounter_weather := ""
var aurora_phase := 0.0
var precipitation: Node3D
const SEASONS := ["SPRING","SUMMER","AUTUMN","WINTER"]
const CONDITIONS := ["clear","overcast","rain","snow","fog","aurora"]
const FOG_DENSITY := {"clear":.0055,"overcast":.009,"rain":.013,"snow":.017,"fog":.032,"aurora":.0045}
const CLOUD_COVER := {"clear":.15,"overcast":.8,"rain":.95,"snow":.85,"fog":.75,"aurora":.08}
const AURORA_SPEED := .06

func wake(wave: int) -> void:
	revision += 1
	season = randi_range(0,3)
	hour = randi_range(0,23)
	blood_moon = wave % 5 == 0
	if blood_moon: hour = 0
	var choices: Array = ["clear","clear","overcast","rain","fog"]
	if season==2: choices=["clear","overcast","rain","rain","fog"]
	elif season==3: choices=["clear","overcast","snow","snow","fog"]
	if not blood_moon and (hour<=4 or hour>=20):
		choices.append("aurora")
		if season==3: choices.append("aurora")
	condition=choices.pick_random()
	encounter_weather=""
	aurora_phase=randf()*TAU if condition=="aurora" else 0.0
	apply()

func active_condition() -> String:
	return encounter_weather if encounter_weather in CONDITIONS else condition

func daylight_amount() -> float:
	return clampf(sin((hour-6)*PI/12.0)*1.5,0,1)

func aurora_visible() -> bool:
	return active_condition()=="aurora" and daylight_amount()<.1 and not blood_moon

func _process(delta: float) -> void:
	if not aurora_visible(): return
	aurora_phase=fposmod(aurora_phase+maxf(delta,0)*AURORA_SPEED,TAU)
	_update_aurora_phase()

func _update_aurora_phase() -> void:
	if not is_instance_valid(world) or not world.has_node("CoastalAtmosphere"): return
	var env: Environment=world.get_node("CoastalAtmosphere").environment
	env.sky.sky_material.set_shader_parameter("aurora_phase",aurora_phase)

func visibility_multiplier() -> float:
	# Hearing is unaffected: firing or sprinting still reveals a hunter in fog.
	var weather_visibility: float={"clear":1.0,"overcast":.9,"rain":.76,"snow":.70,"fog":.48,"aurora":1.08}.get(active_condition(),1.0)
	return clampf(weather_visibility*lerpf(.55,1.0,daylight_amount()),.3,1.0)

func description() -> String:
	var label: String={"clear":"CLEAR","overcast":"OVERCAST","rain":"RAIN","snow":"LIGHT SNOW","fog":"FOG","aurora":"NORTHERN LIGHTS"}.get(active_condition(),"CLEAR")
	return "%s / %02d:00 / %s%s" % [SEASONS[season],hour,label," / BLOOD MOON" if blood_moon else ""]

func set_encounter_weather(value: String) -> void:
	if encounter_weather==value: return
	encounter_weather=value
	apply()

func snapshot() -> Dictionary:
	return {"season":season,"hour":hour,"blood_moon":blood_moon,"condition":condition,"encounter_weather":encounter_weather,"revision":revision,"aurora_phase":aurora_phase}

func apply_snapshot(data: Dictionary) -> void:
	if data.is_empty(): return
	var next_season:=clampi(int(data.get("season",season)),0,3)
	var next_hour:=clampi(int(data.get("hour",hour)),0,23)
	var next_blood:=bool(data.get("blood_moon",blood_moon))
	var next_condition:=str(data.get("condition",condition))
	if next_condition not in CONDITIONS: next_condition="clear"
	var next_encounter:=str(data.get("encounter_weather",""))
	if next_encounter not in CONDITIONS+["wind",""]: next_encounter=""
	var changed:=season!=next_season or hour!=next_hour or blood_moon!=next_blood or condition!=next_condition or encounter_weather!=next_encounter
	season=next_season; hour=next_hour; blood_moon=next_blood
	condition=next_condition; encounter_weather=next_encounter
	revision=int(data.get("revision",revision))
	var next_phase:=float(data.get("aurora_phase",0.0))
	aurora_phase=fposmod(next_phase,TAU) if is_finite(next_phase) else 0.0
	if changed: apply()
	else: _update_aurora_phase()

func apply() -> void:
	if not is_instance_valid(world) or not world.has_node("CoastalAtmosphere"): return
	var daylight:=daylight_amount()
	var current:=active_condition()
	var cloud: float=CLOUD_COVER[current]
	var env: Environment=world.get_node("CoastalAtmosphere").environment
	env.sky.sky_material.set_shader_parameter("daylight",daylight)
	env.sky.sky_material.set_shader_parameter("blood_moon",blood_moon)
	env.sky.sky_material.set_shader_parameter("cloud_cover",cloud)
	env.sky.sky_material.set_shader_parameter("aurora_strength",1.0 if aurora_visible() else 0.0)
	_update_aurora_phase()
	# Use the replicated clock for the peach band at dawn and dusk. Sight,
	# weather odds and gameplay still use the original daylight curve.
	var twilight:=smoothstep(.0,.4,daylight)*(1.-smoothstep(.39,1.,daylight))*(1.-cloud*.6)
	env.sky.sky_material.set_shader_parameter("twilight",twilight)
	env.ambient_light_color=Color("84a7cf").lerp(Color("94bddf"),daylight)
	env.ambient_light_energy=lerpf(.395,.54,daylight)*lerpf(1.,.9,cloud)
	if aurora_visible():
		env.ambient_light_color=Color("78c7d8")
		env.ambient_light_energy=.4
	env.fog_enabled=true
	env.fog_density=float(FOG_DENSITY[current])
	env.fog_sky_affect=lerpf(.035,.25,cloud)
	var fog_color:=Color("b5d5e7") if current=="snow" else Color("89bacc")
	fog_color=fog_color.lerp(Color("f1ae92"),twilight*.78)
	env.fog_light_color=Color("a5454c") if blood_moon else Color("3b5673").lerp(fog_color,daylight)
	env.fog_light_energy=.74
	var beam:=Color("ffdfad").lerp(Color("ff9c5c"),twilight)
	world.sun.light_color=Color("fb8667") if blood_moon else Color("96caff").lerp(beam,minf(daylight*2.4,1.))
	world.sun.light_energy=lerpf(.144,.91,daylight)*lerpf(1.0,.43,cloud)
	world.sun.rotation_degrees=Vector3(-lerpf(18.,39.,daylight)+twilight*14.,-49.+float(hour-12)*3.5 if daylight>0. else -46.,0.)
	env.sky.sky_material.set_shader_parameter("sun_direction",world.sun.global_basis.z.normalized())
	var sea:=world.get_node_or_null("CoastalSea")
	if sea and sea.material_override is ShaderMaterial:
		sea.material_override.set_shader_parameter("daylight",daylight)
		sea.material_override.set_shader_parameter("twilight",twilight)
		sea.material_override.set_shader_parameter("cloud_cover",cloud)
	var cover=world.get_node_or_null("GroundCover")
	if cover: cover.material.set_shader_parameter("season",season)
	for batch in world.leaf_batches:
		batch.visible=season!=3
		var mat: ShaderMaterial=batch.multimesh.mesh.surface_get_material(0)
		mat.set_shader_parameter("season",season)
	for node in world.find_children("*","GeometryInstance3D",true,false):
		if node.material_override is ShaderMaterial:
			node.material_override.set_shader_parameter("season",season)
	if not is_instance_valid(precipitation):
		precipitation=preload("res://scripts/local_precipitation.gd").new()
		precipitation.world=world
		precipitation.name="LocalWeather"
		world.add_child(precipitation)
	precipitation.configure(current)
