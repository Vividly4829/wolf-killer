extends "res://tests/test_animal_visuals.gd"
func run() -> void:
	AudioServer.set_bus_mute(0,true)
	var game:=Game.new(); root.add_child(game)
	var boss=preload("res://scripts/headless_horseman.gd").new(); boss.game=game; game.add_child(boss); boss.set_physics_process(false); boss.reaction.set_process(false)
	var rider=boss.model.get_child(0); rider.set_process(false)
	check(rider.horse_legs.size()==4 and rider.horse.joints.has("LowerLeg_LF"),"horse has four complete articulated legs and separate lower joints")
	check(rider.joints.head.get_child_count()==0,"mounted boss remains headless")
	var horse_skins: Array=rider.horse.find_children("*","MeshInstance3D",true,false)
	check(horse_skins.size()==1 and horse_skins[0].skin!=null and rider.horse.skeleton.get_bone_count()==25,"natural horse uses one compact GPU skin with twenty-five anatomy and hair bones")
	rider.horse.update_motion(7,0); rider.horse.update_motion(7,.4)
	check(rider.horse.skeleton.get_bone_pose_rotation(rider.horse.bones.UpperLeg_LF).get_angle()>.1 and rider.horse.skeleton.get_bone_pose_rotation(rider.horse.bones.LowerLeg_RF).get_angle()>.1,"horse gallop bends upper and lower leg independently")
	var leg_pose: Quaternion=rider.horse.skeleton.get_bone_pose_rotation(rider.horse.bones.UpperLeg_LF)
	boss.dead=true; rider.horse.update_motion(10,.9)
	check(rider.horse.skeleton.get_bone_pose_rotation(rider.horse.bones.UpperLeg_LF).is_equal_approx(leg_pose),"dead mount freezes gait so ragdoll owns the skeleton")
	boss.dead=false
	var santa=preload("res://scripts/seasonal_enemy_model.gd").new(); santa.species="santa"; game.add_child(santa); santa.set_process(false)
	check(santa.deer_models.size()==4 and santa.deer_legs.size()==16,"Santa keeps four reindeer and sixteen actual skeletal leg anchors")
	var skin: Mesh
	for deer in santa.deer_models:
		var meshes: Array=deer.find_children("*","MeshInstance3D",true,false)
		var skins: Array=meshes.filter(func(mesh): return mesh.skin!=null)
		check(skins.size()==1 and deer.skeleton.get_bone_count()>=16,"reindeer uses one articulated shared GPU skin")
		if skin: check(skins[0].mesh==skin,"reindeer share immutable mesh resources")
		else: skin=skins[0].mesh
		deer.update_motion(.7)
		check(absf(deer.skeleton.get_bone_pose_rotation(deer.bones.UpperLeg_LF).get_angle())>.1 and absf(deer.skeleton.get_bone_pose_rotation(deer.bones.LowerLeg_RF).get_angle())>.1,"reindeer upper and lower leg bones deform the skin")
	check(santa.find_children("*","MeshInstance3D",true,false).size()<=34,"detailed Santa remains within original 34-mesh swarm budget")
	var crow=preload("res://scripts/crow_model.gd").new(); game.add_child(crow); crow.set_process(false)
	crow.set_flight_pose("orbit",.12)
	check(crow.wings.size()==2 and crow.tips.size()==2 and crow.find_children("*","MeshInstance3D",true,false).size()==5,"crow uses five meshes with separate primary and secondary feather joints")
	check(not is_zero_approx(crow.tips[0].rotation.z),"crow's primary feathers lag its main wing stroke")
	crow.set_flight_pose("grounded",0)
	check(absf(crow.wings[0].rotation.z)>1 and absf(crow.tips[0].rotation.z)>.5,"grounded crow folds both wing segments")
	var beast=preload("res://scripts/night_beast.gd").new(); game.add_child(beast); beast.set_process(false)
	beast.set_motion(6,false,false,true); beast._process(.12)
	check(beast.joints.size()==4 and beast.knees.size()==4,"werewolf retains its four damage-zone joints and four independent knees")
	check(absf(beast.joints.shoulderL.rotation.x)>.01 and beast.jaw.rotation.x<-.2,"werewolf retains articulated gallop and biting jaw")
	check(beast.get_meta("detailed_rig").joints.has("Head") and beast.get_meta("detailed_rig").joints.has("LowerLeg_LF"),"werewolf exposes its imported anatomy to ragdoll simulation")
	if OS.get_cmdline_user_args().has("--capture"):
		root.size=Vector2i(1600,1000)
		var environment:=WorldEnvironment.new(); var env:=Environment.new(); environment.environment=env; game.add_child(environment)
		env.tonemap_mode=Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure=.92; env.background_mode=Environment.BG_COLOR; env.background_color=Color("303b45"); env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("d8e6ee"); env.ambient_light_energy=.65
		var sun:=DirectionalLight3D.new(); game.add_child(sun); sun.rotation_degrees=Vector3(-45,-35,0); sun.light_energy=1.1; sun.shadow_enabled=true
		var ground:=MeshInstance3D.new(); var floor_mesh:=PlaneMesh.new(); floor_mesh.size=Vector2(20,13); ground.mesh=floor_mesh; game.add_child(ground)
		var material:=StandardMaterial3D.new(); material.albedo_color=Color("899799"); material.roughness=.95; ground.material_override=material
		boss.position=Vector3(-3,0,0); boss.rotation.y=PI-.5
		santa.position=Vector3(2,0,0); santa.rotation.y=.7
		crow.position=Vector3(-3,1,4); crow.scale=Vector3.ONE*2.8; crow.rotation.y=2.6; crow.set_flight_pose("orbit",.03)
		beast.position=Vector3(2,0,3); beast.scale=Vector3.ONE*1.5; beast.rotation.y=2.9
		var camera:=Camera3D.new(); game.add_child(camera); camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=13.5; camera.position=Vector3(-8,6,-12); camera.look_at(Vector3(0,1,0)); camera.current=true
		await process_frame; await process_frame; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/mounts-gallery.png")
	game.queue_free(); await process_frame; await process_frame
	print("MOUNT_VISUALS failures=",failures); quit(1 if failures else 0)
