extends "res://tests/test_pumpkin_man.gd"
func run() -> void:
	AudioServer.set_bus_mute(0,true)
	var game:=Game.new(); root.add_child(game)
	wall(game,Vector3(0,-.5,0),Vector3(200,1,200))
	var actor=preload("res://scripts/unicorn.gd").new(); actor.game=game; game.add_child(actor)
	actor.set_physics_process(false); actor.position=Vector3(0,0,-9); actor.warning=0; actor.cooldown=0
	await physics_frame; await physics_frame
	check(actor.species=="unicorn" and actor.health==680,"rainbow unicorn has distinct identity and 680 HP")
	check(actor.limbs.parts.size()==4,"all four unicorn legs have independent skeletal wound zones")
	var rig=actor.model.get_child(0)
	check(rig.skeleton.get_bone_count()>=24 and rig.bones.has("Mane2") and rig.bones.has("Tail3"),"Blender rig contains full anatomy and blended flowing mane and tail")
	var meshes: Array=rig.find_children("*","MeshInstance3D",true,false)
	check(meshes.size()==1 and meshes[0].mesh.get_surface_count()==4,"detailed unicorn uses one skin and four opaque material surfaces")
	var choices=preload("res://scripts/campaign_director.gd")
	check(not choices.encounter_choices(7).has("unicorns") and choices.encounter_choices(8).has("unicorns") and not choices.encounter_choices(30).has("unicorns"),"optional patrol begins at level 8 and leaves finale unchanged")
	actor.route=PackedVector3Array([game.player.position])
	actor.move_ground_path(2.0,.05)
	check(is_equal_approx(actor.ground_motion_speed,18.0),"unicorn gallops at 18 m/s even on an approach route")
	actor.position=Vector3(0,0,-9)
	actor.clear_ground_path()
	check(actor.begin_charge(game.player),"unicorn locks onto a visible hunter")
	var heading: Vector3=actor.rush_direction; var start: Vector3=actor.position
	actor._physics_process(.7)
	check(actor.position==start and game.health==100 and actor.attack_windup>0,"planted horn warning provides a real dodge window")
	game.player.position.x=4; actor._physics_process(.26)
	check(actor.rush_left==18 and actor.position==start,"charge begins with eighteen metre travel budget")
	actor._physics_process(.2)
	check(actor.rush_direction==heading and is_equal_approx(actor.position.z,-2.6),"fast gallop moves at 32m per second without steering")
	for tick in 10: actor._physics_process(.15)
	check(game.health==100 and actor.recovery_left>0,"sidestepping avoids the horn and creates a recovery opening")
	game.health=200 # Measure all 102 damage without a lethal clamp.
	game.player.position=Vector3.ZERO; actor.position=Vector3(0,0,-4); actor.recovery_left=0
	actor.begin_charge(game.player); actor._physics_process(.96); actor._physics_process(.4)
	check(game.health==98 and actor.rush_hit,"charge strikes the chosen hunter once for 102 damage")
	actor.try_swept_hit(Vector3(0,0,-1),Vector3(0,0,1)); check(game.health==98,"same charge cannot damage a hunter twice")
	var barrier:=wall(game,Vector3(0,2,-2),Vector3(12,4,.1)); await physics_frame; await physics_frame
	actor.position=Vector3(0,0,-7); actor.attack_victim=game.player; actor.rush_direction=Vector3.BACK; actor.rush_left=18; actor.rush_hit=false
	actor.advance_rush(1)
	check(actor.position.z< -3.4 and game.health==98 and actor.rush_left==0,"whole horse stops before a wall during a long physics frame")
	barrier.queue_free(); await physics_frame
	actor.position=Vector3(0,0,-5); actor.recovery_left=0; actor.begin_charge(game.player)
	game.player.position.x=71; actor._physics_process(.1)
	check(actor.attack_windup==0 and actor.rush_left==0,"shelter entry cancels the locked charge")
	game.player.position=Vector3.ZERO; game.coop.guest=true; start=actor.position
	check(not actor.begin_charge(game.player),"client replicas cannot initiate attacks")
	actor.damage(9999,true); actor._physics_process(2)
	check(actor.position==start and actor.health==680 and not actor.dead,"replica cannot simulate motion, health or death")
	game.coop.guest=false; actor.cancel_attack()
	var hit: Dictionary=actor.receive_ballistic_hit(10,actor.to_global(Vector3(-.6,1.43,.44)),Vector3.RIGHT,"body",1,1,1.3)
	check(hit.species=="unicorn" and hit.organs.has("heart") and hit.damage>10,"unicorn has accurate equine vital anatomy and hit reaction")
	actor.health=680; actor.bleeding_rate=0; actor.reaction.down=0; actor.reaction.flinch=0
	rig.capture_pose(.4,8,"gallop")
	check(rig.skeleton.get_bone_pose_rotation(rig.bones.LowerLeg_LF).get_angle()>.05,"gallop flexes lower legs separately")
	rig.capture_pose(.4,actor.CHARGE_SPEED,"charge")
	check(rig.skeleton.get_bone_pose_rotation(rig.bones.Neck).get_angle()>.2,"charging visibly lowers the horn")
	if OS.get_cmdline_user_args().has("--capture"):
		actor.position=Vector3.ZERO; actor.rotation.y=-.5; actor.reaction.set_process(false); rig.set_process(false)
		root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1600,1000)
		var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("27383e");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("c7dce3");env.ambient_light_energy=.28;env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		var environment:=WorldEnvironment.new();environment.environment=env;game.add_child(environment)
		var sun:=DirectionalLight3D.new();game.add_child(sun);sun.rotation_degrees=Vector3(-38,-32,0);sun.light_energy=.72;sun.shadow_enabled=true
		var fill:=DirectionalLight3D.new();game.add_child(fill);fill.rotation_degrees=Vector3(-25,130,0);fill.light_energy=.3
		var ground:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(200,200);ground.mesh=plane;game.add_child(ground)
		var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.035,.065,.070);mat.roughness=.9;ground.material_override=mat
		var camera:=Camera3D.new();game.add_child(camera);camera.position=Vector3(4,2.6,5);camera.look_at(Vector3(0,1.45,0));camera.fov=43;camera.current=true
		rig.capture_pose(.22,0,"idle");await process_frame;await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/unicorn-portrait.png")
		rig.capture_pose(.46,actor.CHARGE_SPEED,"charge");await process_frame;await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/unicorn-charge.png")
	actor.damage(9999,true); await process_frame
	check(actor.dead and game.campaign.kills==1 and game.kill_board.kills==1,"unicorn death enters normal host objective and reward accounting once")
	actor.damage(9999,true);check(game.campaign.kills==1,"corpse cannot count twice")
	game.queue_free();await process_frame;await process_frame
	print("UNICORN failures=",failures);quit(1 if failures else 0)
