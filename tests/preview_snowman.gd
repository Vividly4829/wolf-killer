extends SceneTree
## Standalone, silent native renderer. No game, profile, save or audio nodes.
const Model=preload("res://scripts/snowman_model.gd")
var failures:=0
var models: Array[Node3D]=[]
func _initialize() -> void: call_deferred("run")
func check(ok: bool,message: String) -> void:
	print("PASS " if ok else "FAIL ",message)
	if not ok: failures+=1
func capture(path: String) -> void:
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://qa/snowman/"+path+".png")
func run() -> void:
	root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1440,900)
	DirAccess.make_dir_recursive_absolute("res://qa/snowman")
	var stage:=Node3D.new(); root.add_child(stage)
	var environment:=WorldEnvironment.new(); environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR; environment.environment.background_color=Color("182d3c")
	environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color=Color("c3d9e6"); environment.environment.ambient_light_energy=.62; stage.add_child(environment)
	var light:=DirectionalLight3D.new(); light.rotation_degrees=Vector3(-32,-35,0); light.light_energy=1.15; stage.add_child(light)
	var floor_node:=MeshInstance3D.new(); var floor_mesh:=BoxMesh.new(); floor_mesh.size=Vector3(12,.12,5)
	floor_node.mesh=floor_mesh; floor_node.position.y=-.065
	var material:=StandardMaterial3D.new(); material.albedo_color=Color("4c7184"); material.roughness=1
	floor_node.material_override=material; stage.add_child(floor_node)
	for seed in 3:
		var model:=Model.new(); model.appearance_seed=seed; stage.add_child(model)
		model.position=Vector3((seed-1)*2.45,0,0); model.set_process(false); models.append(model)
	var camera:=Camera3D.new(); stage.add_child(camera); camera.position=Vector3(0,2.8,10.2); camera.look_at(Vector3(0,1.05,0)); camera.fov=39
	var title:=Label.new(); title.position=Vector2(32,25); title.add_theme_font_size_override("font_size",26); root.add_child(title)
	title.text="SNOWMAN ARMY / KNIT, TOP HAT, STOCKING CAP"
	check(models[0].find_children("*","MeshInstance3D",true,false).size()==12,"Twelve batched meshes per soldier")
	check(is_equal_approx(models[0].head.position.y,1.56) and models[0].held_snowball.visible,"Head matches anatomy and ready snowball is visible")
	var triangles:=0
	for part in models[0].find_children("*","MeshInstance3D",true,false):
		var indices: PackedInt32Array=part.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		triangles+=indices.size()/3
	print("SNOWMAN_TRIANGLES=",triangles)
	# Sculpted packed snow replaces the smooth primitive bodies. Keep the
	# authored detail bounded and the twelve existing shared draw meshes.
	check(triangles<14000,"Sculpted army model stays below fourteen thousand triangles")
	check(models[0].head.mesh.get_aabb().end.z>.50,"Carrot faces local +Z without a PI correction")
	var clone:=Model.new(); clone.appearance_seed=6; stage.add_child(clone); clone.visible=false
	check(clone.head.mesh==models[0].head.mesh,"Repeated appearance variants reuse baked meshes")
	clone.queue_free()
	await capture("lineup")
	for model in models: model.set_motion(0,true,false); model._process(.8)
	var release: Vector3=models[1].to_local(models[1].release_position())
	check(release.distance_to(Vector3(.55,1.83,-.225))<.001,"Windup release marker matches the throwing-hand snowball center")
	print("SNOWMAN_WINDUP_RELEASE_LOCAL=",release)
	title.text="WIND-UP / SNOWBALL RAISED BEHIND SHOULDER"
	camera.position=Vector3(6,3.1,8.5); camera.look_at(Vector3(0,1.15,0)); await capture("windup")
	for model in models: model.set_motion(0,false,true); model._process(.22)
	check(models[1].to_local(models[1].release_position()).z>.5 and not models[1].held_snowball.visible,"Throw sweeps forward and hides the released snowball")
	title.text="THROW / FORWARD FOLLOW-THROUGH"
	await capture("throw")
	for model in models: model.set_motion(2.6,false,false,false); model._process(.40)
	check(models[1].held_snowball.visible and absf(models[1].body.rotation.z)>.001,"Four-argument reaction API works and walking waddles")
	var frozen: Transform3D=models[1].body.transform
	var frozen_hand: Vector3=models[1].release_position()
	models[1].set_motion(0,true,false)
	await create_timer(.05).timeout
	check(models[1].body.transform==frozen and models[1].release_position()==frozen_hand,"set_process(false) freezes the pose even if another motion snapshot arrives")
	title.text="WADDLE / OFFSET SNOW FEET AND SCARF SWAY"
	camera.position=Vector3(0,2.8,10.2); camera.look_at(Vector3(0,1.05,0)); await capture("waddle")
	print("SNOWMAN_PREVIEW failures=",failures)
	quit(1 if failures else 0)
