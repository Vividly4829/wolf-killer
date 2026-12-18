extends Node3D
var world: Node3D
var doors: Array[Node3D] = []
var fire: OmniLight3D
var time := 0.0
func _ready() -> void:
	# Door leaves and loose furnishings are deliberately omitted for clear routes.
	# Dress the existing surveyed stove, rather than hiding a new fireplace behind it.
	var window := MeshInstance3D.new()
	var glass := QuadMesh.new()
	glass.size = Vector2(.30,.33)
	window.mesh = glass
	window.position = Vector3(.392,4.38,.983)
	window.rotation.y = .2
	var flame := ShaderMaterial.new()
	flame.shader = preload("res://assets/environment/harbour/hearth.gdshader")
	preload("res://scripts/harbour_art.gd").attach(window,"Stove",Vector3.ZERO)
	window.material_override = flame
	add_child(window)
	fire = OmniLight3D.new()
	fire.position = Vector3(.39,4.55,1.15)
	fire.light_color = Color("ffa651")
	fire.omni_range = 5
	add_child(fire)
	# CabinServices places coffee on the tower armory shelf.

func add_coffee(tea: Vector3) -> void:
	var cup: Node3D=preload("res://assets/models/props/coffee_set.glb").instantiate()
	cup.name="CoffeeSet%d"%get_child_count()
	cup.position=tea
	# Keep the existing visible-cup marker at the exact interaction coordinate.
	var body: MeshInstance3D=cup.find_children("*","MeshInstance3D",true,false)[0]
	body.name="CoffeeCup%d"%get_child_count()
	add_child(cup)
	var steam := GPUParticles3D.new()
	steam.name = "CoffeeSteam%d"%get_child_count()
	steam.position = tea+Vector3.UP*.08
	steam.amount = 18
	steam.lifetime = 1.8
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 12
	process.initial_velocity_min = .09
	process.initial_velocity_max = .15
	process.gravity = Vector3(0,.05,0)
	process.scale_min = .012
	process.scale_max = .03
	steam.process_material = process
	var puff:=QuadMesh.new()
	puff.size=Vector2(2.5,3.5)
	var mist:=ShaderMaterial.new()
	mist.shader=preload("res://assets/environment/harbour/hearth.gdshader")
	mist.set_shader_parameter("vapour",true)
	puff.material=mist
	steam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	steam.visibility_range_end=12
	steam.draw_pass_1 = puff
	add_child(steam)
func _process(delta: float) -> void:
	time += delta
	fire.light_energy = 1.5+sin(time*8)*.15+sin(time*13)*.08
