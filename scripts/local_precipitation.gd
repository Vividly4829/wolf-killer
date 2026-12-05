extends Node3D
## Exactly one bounded emitter per rendered game world, including split screen.
## No weather nodes are created per network avatar or per weather update.
var world: Node3D
var emitter: CPUParticles3D
var kind := ""
var shelter_check_left := 0.0
var sheltered := false
var last_position := Vector3.INF

func _ready() -> void:
	emitter=CPUParticles3D.new()
	emitter.name="Precipitation"
	emitter.emitting=false
	emitter.local_coords=false
	emitter.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	emitter.emission_box_extents=Vector3(10,.3,10)
	emitter.visibility_aabb=AABB(Vector3(-15,-12,-15),Vector3(30,24,30))
	emitter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emitter)

func configure(condition: String) -> void:
	var next_kind:=condition if condition in ["rain","snow"] else ""
	if next_kind==kind: return
	kind=next_kind
	emitter.emitting=false
	if kind.is_empty(): emitter.visible=false; return
	var snow:=kind=="snow"
	emitter.amount=150 if snow else 240
	emitter.lifetime=5.0 if snow else .85
	emitter.preprocess=emitter.lifetime
	emitter.direction=Vector3(.10,-1,.04) if snow else Vector3(.15,-1,.06)
	emitter.spread=14.0 if snow else 3.0
	emitter.gravity=Vector3(.10,-.12,.04) if snow else Vector3.ZERO
	emitter.initial_velocity_min=1.5 if snow else 13.0
	emitter.initial_velocity_max=2.2 if snow else 17.0
	emitter.scale_amount_min=.6 if snow else .8
	emitter.scale_amount_max=1.2
	var material:=StandardMaterial3D.new()
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color=Color(.94,.97,1,.78) if snow else Color(.61,.74,.83,.44)
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.disable_receive_shadows=true
	if snow:
		var flake:=QuadMesh.new(); flake.size=Vector2(.05,.05)
		var gradient:=Gradient.new()
		gradient.offsets=PackedFloat32Array([0,.55,1])
		gradient.colors=PackedColorArray([Color.WHITE,Color.WHITE,Color(1,1,1,0)])
		var texture:=GradientTexture2D.new(); texture.width=32; texture.height=32
		texture.gradient=gradient; texture.fill=GradientTexture2D.FILL_RADIAL
		texture.fill_from=Vector2(.5,.5); texture.fill_to=Vector2(1,.5)
		material.albedo_texture=texture
		material.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
		flake.material=material; emitter.mesh=flake
	else:
		var drop:=BoxMesh.new(); drop.size=Vector3(.009,.26,.009)
		drop.material=material; emitter.mesh=drop
	shelter_check_left=0
	emitter.restart()

func _physics_process(delta: float) -> void:
	if not is_instance_valid(world) or not is_instance_valid(emitter): return
	var game=world.get_parent()
	var player=game.get("player")
	if not is_instance_valid(player) or kind.is_empty():
		emitter.emitting=false; emitter.visible=false
		return
	global_position=player.global_position+Vector3.UP*(5.5 if kind=="snow" else 8.0)
	# A cabin restart/fast travel should not leave old rain hovering at the prior site.
	if last_position.is_finite() and last_position.distance_to(global_position)>25: emitter.restart()
	last_position=global_position
	shelter_check_left-=delta
	if shelter_check_left<=0:
		shelter_check_left=.2
		sheltered=world.is_safe_position(player.position)
		if not sheltered:
			var origin: Vector3=player.global_position+Vector3.UP*1.8
			var roof:=PhysicsRayQueryParameters3D.create(origin,origin+Vector3.UP*12.0,1)
			sheltered=not get_world_3d().direct_space_state.intersect_ray(roof).is_empty()
	emitter.visible=not sheltered
	emitter.emitting=not sheltered
