extends SceneTree
var failures:=0
class WeatherGame extends Node3D:
	var player: Node3D
class WeatherWorld extends Node3D:
	var sun: DirectionalLight3D
	var leaf_batches: Array=[]
	var shelter:=false
	func is_safe_position(_point: Vector3) -> bool: return shelter
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func fixture() -> Dictionary:
	var game:=WeatherGame.new(); root.add_child(game)
	game.player=Node3D.new(); game.add_child(game.player)
	var world:=WeatherWorld.new(); game.add_child(world)
	var atmosphere:=WorldEnvironment.new(); atmosphere.name="CoastalAtmosphere"
	atmosphere.environment=Environment.new()
	atmosphere.environment.sky=Sky.new()
	var material:=ShaderMaterial.new(); material.shader=load("res://assets/environment/autumn_sky.gdshader")
	atmosphere.environment.sky.sky_material=material
	world.add_child(atmosphere)
	world.sun=DirectionalLight3D.new(); world.add_child(world.sun)
	var weather=load("res://scripts/wake_weather.gd").new(); weather.world=world; world.add_child(weather)
	weather.set_process(false)
	return {"game":game,"world":world,"weather":weather,"env":atmosphere.environment}
func run() -> void:
	var host:=fixture(); var guest:=fixture()
	var weather=host.weather
	weather.hour=12; weather.condition="clear"; weather.apply()
	var clear_fog: float=host.env.fog_density; var day_energy: float=host.world.sun.light_energy
	check(weather.visibility_multiplier()==1.0,"Clear midday grants normal sight")
	var emitter_id: int=weather.precipitation.emitter.get_instance_id()
	var sky: ShaderMaterial=host.env.sky.sky_material
	check(is_zero_approx(sky.get_shader_parameter("twilight")),"No sunset tint at midday")
	weather.hour=17;weather.apply()
	guest.weather.apply_snapshot(weather.snapshot())
	check(float(sky.get_shader_parameter("twilight"))>.7 and guest.world.sun.global_basis.is_equal_approx(host.world.sun.global_basis),"Dusk uses the same low sun on both seats")
	check(guest.env.fog_light_color.is_equal_approx(host.env.fog_light_color),"Dusk atmospheric colors match on both seats")
	weather.hour=12
	weather.condition="fog"; weather.apply()
	check(host.env.fog_density>clear_fog*5 and weather.visibility_multiplier()<.5,"Fog reduces rendered visibility and enemy sight")
	weather.condition="snow"; weather.apply()
	check(weather.precipitation.kind=="snow" and weather.precipitation.emitter.amount==150,"Mild snowfall has a bounded 150-flake emitter")
	weather.condition="rain"; weather.apply()
	check(weather.precipitation.kind=="rain" and weather.precipitation.emitter.amount==240,"Rain uses faster, bounded precipitation")
	weather.hour=0; weather.apply()
	check(host.world.sun.light_energy<day_energy*.2 and weather.visibility_multiplier()<.5,"Night reduces lighting and sight without a blackout")
	weather.condition="aurora"; weather.aurora_phase=1.25; weather.apply()
	check(weather.aurora_visible() and "NORTHERN LIGHTS" in weather.description(),"Northern lights are a named night weather condition")
	check(weather.visibility_multiplier()>.55 and weather.visibility_multiplier()<.65 and host.world.sun.light_energy<day_energy*.2,"Aurora grants a small sight bonus while retaining night lighting")
	check(weather.precipitation.kind=="" and not weather.precipitation.emitter.visible,"Northern lights clear rain and snow particles")
	var host_material: ShaderMaterial=host.env.sky.sky_material
	var guest_material: ShaderMaterial=guest.env.sky.sky_material
	check(float(host_material.get_shader_parameter("aurora_strength"))==1.0,"Night sky enables visible aurora curtains")
	weather._process(.5)
	check(is_equal_approx(weather.aurora_phase,1.28) and is_equal_approx(float(host_material.get_shader_parameter("aurora_phase")),1.28),"Aurora animation advances from weather-owned phase")
	guest.weather.apply_snapshot(weather.snapshot())
	check(guest.weather.snapshot()==weather.snapshot() and guest.weather.aurora_visible(),"Aurora state and animation phase replicate to late joiners")
	check(host_material!=guest_material and host_material.get_shader_parameter("aurora_phase")==guest_material.get_shader_parameter("aurora_phase"),"Split view has separate materials with identical aurora phase")
	weather._process(.25); guest.weather.apply_snapshot(weather.snapshot())
	check(host_material.get_shader_parameter("aurora_phase")==guest_material.get_shader_parameter("aurora_phase"),"Same-condition snapshots update animation without rebuilding weather")
	weather.set_encounter_weather("rain")
	var paused_phase: float=weather.aurora_phase
	weather._process(2)
	check(not weather.aurora_visible() and weather.aurora_phase==paused_phase and float(host_material.get_shader_parameter("aurora_strength"))==0.0,"Rain encounter hides aurora and pauses its phase")
	check(weather.precipitation.kind=="rain","Rain encounter retains ordinary precipitation over an aurora night")
	weather.set_encounter_weather("")
	check(weather.aurora_visible() and weather.precipitation.kind=="","Encounter clearing restores northern lights without leftover rain")
	weather.hour=12; weather.apply(); weather._process(2)
	check(not weather.aurora_visible() and float(host_material.get_shader_parameter("aurora_strength"))==0.0 and weather.aurora_phase==paused_phase,"Daylight suppresses stale aurora before a new network snapshot")
	weather.hour=0; weather.blood_moon=true; weather.apply()
	check(not weather.aurora_visible() and float(host_material.get_shader_parameter("aurora_strength"))==0.0,"Blood moons retain their red sky instead of aurora")
	weather.blood_moon=false
	for index in 30:
		weather.condition=weather.CONDITIONS[index%weather.CONDITIONS.size()]; weather.apply()
	check(weather.precipitation.emitter.get_instance_id()==emitter_id and weather.precipitation.get_child_count()==1,"Changing weather reuses one emitter")
	weather.condition="snow"; weather.season=3; weather.hour=22; weather.blood_moon=true; weather.apply()
	weather.set_encounter_weather("fog")
	guest.weather.apply_snapshot(weather.snapshot())
	check(guest.weather.snapshot()==weather.snapshot(),"Join/late snapshot matches season, hour, moon and weather")
	check(guest.env.fog_density==host.env.fog_density,"Host and guest have identical visibility")
	weather.set_encounter_weather("")
	check(weather.active_condition()=="snow","Encounter clearing restores the wake weather")
	await physics_frame
	host.world.shelter=true; weather.precipitation.shelter_check_left=0; weather.precipitation._physics_process(.3)
	check(not weather.precipitation.emitter.emitting and not weather.precipitation.emitter.visible,"Snow is hidden inside shelter")
	host.world.shelter=false; weather.precipitation.shelter_check_left=0; weather.precipitation._physics_process(.3)
	check(weather.precipitation.emitter.emitting and weather.precipitation.emitter.visible,"Snow returns on leaving shelter")
	host.game.player.position=Vector3(50,4,20); weather.precipitation._physics_process(.3)
	check(weather.precipitation.global_position==host.game.player.global_position+Vector3.UP*5.5,"Precipitation follows the local viewport player")
	var saw: Dictionary={}
	var valid_aurora_rolls:=true
	seed(1092)
	for wave in 150:
		weather.wake(wave+1); saw[weather.condition]=true
		if weather.condition=="aurora": valid_aurora_rolls=valid_aurora_rolls and weather.aurora_visible() and (weather.hour<=4 or weather.hour>=20)
		if (wave+1)%5==0: check(weather.hour==0 and weather.blood_moon,"Blood moon remains forced at wave %d"%(wave+1))
	check(saw.size()==6,"Wake rolls include northern lights and all five existing weather types")
	check(valid_aurora_rolls and saw.has("aurora"),"Random northern lights occur only on ordinary nights")
	guest.weather.apply_snapshot({"condition":"aurora","hour":22,"blood_moon":false,"aurora_phase":TAU+.5})
	check(is_equal_approx(guest.weather.aurora_phase,.5),"Replicated animation phase wraps to its seamless cycle")
	guest.weather.apply_snapshot({"aurora_phase":INF})
	check(guest.weather.aurora_phase==0.0,"Invalid animation phase cannot poison sky rendering")
	guest.weather.apply_snapshot({"season":99,"hour":-3,"condition":"invalid","encounter_weather":"invalid"})
	check(guest.weather.season==3 and guest.weather.hour==0 and guest.weather.condition=="clear" and guest.weather.encounter_weather=="","Snapshots validate weather fields")
	host.game.queue_free(); guest.game.queue_free()
	await process_frame
	print("DYNAMIC_WEATHER failures=",failures)
	quit(1 if failures else 0)
