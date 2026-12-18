extends "res://tests/test_pumpkin_man.gd"
const TYPES: Array[String]=["rabbit","wererabbit","duck","goose","moose","bear","armoured_polar_bear","guardian_cat","guardian_cat","wolf","deer","mink"]
func bounds(node: Node3D) -> AABB:
	var result:=AABB(); var first:=true
	for mesh in node.find_children("*","MeshInstance3D",true,false):
		var box: AABB=(node.global_transform.affine_inverse()*mesh.global_transform)*mesh.mesh.get_aabb()
		if mesh.skin:
			var skeleton: Skeleton3D=mesh.get_node_or_null(mesh.skeleton) if not mesh.skeleton.is_empty() else null
			# Godot 4.8 stores an empty path for automatic ancestor-skeleton binding.
			var ancestor: Node=mesh.get_parent()
			while skeleton==null and ancestor!=null:
				if ancestor is Skeleton3D: skeleton=ancestor
				ancestor=ancestor.get_parent()
			if skeleton==null:
				check(false,"skinned mesh resolves its explicit or ancestor skeleton")
				return AABB()
			skeleton.force_update_all_bone_transforms()
			var transforms: Array[Transform3D]=[]
			for bind in mesh.skin.get_bind_count():
				var bone: int=mesh.skin.get_bind_bone(bind)
				if bone<0: bone=skeleton.find_bone(mesh.skin.get_bind_name(bind))
				transforms.append(node.global_transform.affine_inverse()*skeleton.global_transform*skeleton.get_bone_global_pose(bone)*mesh.skin.get_bind_pose(bind))
			var first_vertex:=true
			for surface in mesh.mesh.get_surface_count():
				var arrays: Array=mesh.mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
				var bones=arrays[Mesh.ARRAY_BONES]; var weights=arrays[Mesh.ARRAY_WEIGHTS]
				var stride: int=bones.size()/vertices.size()
				for vertex in vertices.size():
					var point:=Vector3.ZERO
					for influence in stride:
						var at:=vertex*stride+influence
						if weights[at]>0: point+=(transforms[bones[at]]*vertices[vertex])*weights[at]
					box=AABB(point,Vector3.ZERO) if first_vertex else box.expand(point); first_vertex=false
		result=box if first else result.merge(box); first=false
	return result
func run() -> void:
	AudioServer.set_bus_mute(0,true)
	var game:=Game.new(); root.add_child(game)
	var cast: Array[Node3D]=[]
	for index in TYPES.size():
		var species:=TYPES[index]
		var actor: Node3D
		if species in ["wolf","deer","mink"]:
			if species=="wolf":
				actor=preload("res://scripts/wolf.gd").new(); game.add_child(actor); actor.configure(game,game.world.wolf_nav,1,451)
			else:
				actor=preload("res://scripts/wildlife.gd").new(); actor.game=game; actor.species=species; actor.appearance_seed=451; game.add_child(actor)
			actor.set_physics_process(false); actor.set_process(false)
			if actor.get("reaction")!=null: actor.reaction.set_process(false)
			var skeleton: Skeleton3D=actor.model.find_children("*","Skeleton3D",true,false)[0]
			check(skeleton.get_bone_count()==(32 if species=="wolf" else 31 if species=="deer" else 12),species+" preserves every original skeleton bone")
			var fur_nodes: Array=actor.model.find_children("*FurSilhouette","MeshInstance3D",true,false)
			check(not fur_nodes.is_empty() and fur_nodes.all(func(mesh): return mesh.skin!=null and mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),species+" coat detail is skinned and avoids additional hair shadow passes")
			if species!="wolf":
				check(actor.animation.has_animation("Run") and actor.animation.has_animation(actor.idle_clip),species+" has actual imported idle and running clips")
				actor.animation.play("Run");actor.animation.seek(0,true)
				var poses: Array[Transform3D]=[]
				for bone in skeleton.get_bone_count(): poses.append(skeleton.get_bone_pose(bone))
				actor.animation.seek(.17,true)
				var changes:=0
				for bone in skeleton.get_bone_count():
					if not skeleton.get_bone_pose(bone).is_equal_approx(poses[bone]): changes+=1
				check(changes>=4,species+" imported run changes articulated limb poses")
				actor.animation.pause()
			else:
				check(actor.model.find_children("Dentition*","MeshInstance3D",true,false).size()==1,"wolf imports one skinned mouth")
				actor._animate(0.,false)
				actor._time+=.13
				actor._animate(0.,true)
				var jaw_index: int=skeleton.find_bone("Jaw2")
				check(skeleton.get_bone_pose_rotation(jaw_index).angle_to(actor._joints["Jaw2"][1])>.21,"wolf bite rotates mandible")
				check(actor._joints.has("FrontLeg1_L") and actor._joints.size()==32,"wolf manual gait still resolves its existing named skeleton")
			check(bounds(actor).size.is_finite(),species+" has finite skinned bounds")
			cast.append(actor); continue
		if species=="guardian_cat":
			actor=preload("res://scripts/guardian_cat_model.gd").new(); actor.variant=index-7
		else:
			actor=preload("res://scripts/armoured_polar_bear.gd").new() if species=="armoured_polar_bear" else preload("res://scripts/campaign_threat.gd").new() if species=="bear" else preload("res://scripts/wildlife.gd").new()
			actor.game=game; actor.species=species; actor.appearance_seed=451
		game.add_child(actor); actor.set_physics_process(false); actor.set_process(false)
		if actor.get("reaction")!=null: actor.reaction.set_process(false)
		var rig: Node3D=actor.rig if species=="guardian_cat" else actor.model.get_meta("detailed_rig")
		check(rig.joints.has("Head") and rig.joints.has("Spine") and rig.get_ragdoll_joints().size()>=8,species+" has articulated imported anatomy and ragdoll joints")
		var count:=actor.find_children("*","MeshInstance3D",true,false).size()
		check(count<40,species+" renders with bounded joint mesh count (%d)"%count)
		if species!="guardian_cat":
			check(actor.limbs.parts.size()==4,species+" retains four independently hittable original limb zones")
			for zone in actor.limbs.parts:
				check(actor.limbs.parts[zone].nodes.size()==2 and str(actor.limbs.parts[zone].nodes[0].name).begins_with("LimbAnchor_"),species+" preserves original hit-volume anchor and separate visible limb")
		rig.update_motion(4,0); rig.update_motion(4,.12)
		check(absf(rig.joints.UpperLeg_LF.rotation.x)>.01,species+" animates a real limb joint")
		if rig.joints.has("LowerLeg_LF"): check(absf(rig.joints.LowerLeg_LF.rotation.x)>.01,species+" bends its lower leg independently")
		if species in ["bear","armoured_polar_bear"]:
			var jaw_index: int=rig.skin.find_bone("Jaw")
			var eye_index: int=rig.skin.find_bone("Blink")
			check(jaw_index>=0 and eye_index>=0,species+" imports jaw and eyelid bones")
			for frame in 8:rig.update_motion(0,.15+frame*.03,false,true)
			check(absf(rig.joints.UpperLeg_LF.rotation.x)<.2 and absf(rig.joints.UpperLeg_RF.rotation.x)>.5,species+" braces one foreleg while swiping with the other")
			check(rig.skin.get_bone_pose_rotation(jaw_index).get_angle()>.63,species+" opens mandible during windup")
			for frame in 8:rig.update_motion(0,.4+frame*.03,false,false)
			check(rig.skin.get_bone_pose_rotation(jaw_index).get_angle()<.13,species+" relaxes jaw after strike")
			rig.update_motion(0,0.)
			check(rig.skin.get_bone_pose_scale(eye_index).y<.1,species+" eyelids close on blink")
		if species!="guardian_cat":
			actor.dead=true
			var pose: Transform3D=rig.joints.UpperLeg_LF.transform
			rig.update_motion(8,.3)
			check(rig.joints.UpperLeg_LF.transform==pose,species+" stops gait on death for ragdoll ownership")
			actor.dead=false
		var box:=bounds(actor)
		check(box.size.y>.2 and box.size.y<6 and box.size.x>0,species+" imported bounds remain finite and plausible")
		cast.append(actor)
	# Repeated imports share immutable GPU meshes rather than rebuilding detail.
	var extra=preload("res://scripts/wildlife.gd").new(); extra.game=game; extra.species="rabbit"; game.add_child(extra); extra.set_physics_process(false); extra.reaction.set_process(false)
	check(cast[0].model.get_meta("detailed_rig").find_children("*","MeshInstance3D",true,false)[0].mesh==extra.model.get_meta("detailed_rig").find_children("*","MeshInstance3D",true,false)[0].mesh,"repeated animals share imported mesh resources")
	extra.queue_free()
	if OS.get_cmdline_user_args().has("--capture"):
		root.size=Vector2i(1500,1100)
		var environment:=WorldEnvironment.new(); var env:=Environment.new(); environment.environment=env; game.add_child(environment)
		env.tonemap_mode=Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure=.92; env.background_mode=Environment.BG_COLOR; env.background_color=Color("303b45"); env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color("d8e6ee"); env.ambient_light_energy=.45
		var sun:=DirectionalLight3D.new(); game.add_child(sun); sun.rotation_degrees=Vector3(-45,-35,0); sun.light_energy=1.1; sun.shadow_enabled=true
		var fill:=DirectionalLight3D.new(); game.add_child(fill); fill.rotation_degrees=Vector3(-20,145,0); fill.light_energy=.55
		var ground:=MeshInstance3D.new(); var floor_mesh:=PlaneMesh.new(); floor_mesh.size=Vector2(18,23); ground.mesh=floor_mesh; game.add_child(ground)
		var material:=StandardMaterial3D.new(); material.albedo_color=Color("8d989b"); material.roughness=.95; ground.material_override=material
		for i in cast.size():
			var actor=cast[i]; var box:=bounds(actor); actor.scale=Vector3.ONE*2.2/box.size.y
			actor.position=Vector3((i%3-1)*4.5,-box.position.y*actor.scale.y,(int(i/3)-1.5)*5.4); actor.rotation.y=-.45
			var label:=Label3D.new(); game.add_child(label); label.text=TYPES[i].replace("_"," "); label.position=Vector3(actor.position.x,.08,actor.position.z+2.0); label.font_size=42; label.pixel_size=.007; label.billboard=BaseMaterial3D.BILLBOARD_ENABLED; label.modulate=Color("ffffff")
		var camera:=Camera3D.new(); game.add_child(camera); camera.projection=Camera3D.PROJECTION_ORTHOGONAL; camera.size=21.0; camera.position=Vector3(0,17,20); camera.look_at(Vector3(0,.7,0)); camera.current=true
		await process_frame; await process_frame; await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/wildlife-gallery.png")
	game.queue_free(); await process_frame; await process_frame
	print("ANIMAL_VISUALS failures=",failures); quit(1 if failures else 0)
