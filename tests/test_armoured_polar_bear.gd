extends "res://tests/test_pumpkin_man.gd"
func polar(game: Node3D,point: Vector3=Vector3.ZERO) -> Node3D:
	var actor=preload("res://scripts/armoured_polar_bear.gd").new(); actor.game=game
	game.add_child(actor); actor.position=point; actor.set_physics_process(false)
	return actor
func reset_bear(actor: Node3D) -> void:
	actor.health=actor.max_health; actor.bleeding_rate=0; actor.reaction.down=0; actor.reaction.flinch=0
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	var bear=polar(game)
	await physics_frame; await physics_frame
	check(bear.species=="armoured_polar_bear" and bear.max_health==520 and bear.scale.is_equal_approx(Vector3.ONE*1.15),"armoured polar bear has distinct identity, fixed 520HP and large matching anatomy")
	check(bear.legs.size()==4 and bear.limbs.parts.size()==4,"polar bear retains four independently injured legs")
	check(bear.get_node("SteelArmor").get_child_count()==4,"visible plate regions have four actual shootable armor volumes")
	var metal_visible:=false
	for mesh in bear.model.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var material: Material=mesh.get_active_material(surface)
			if material is StandardMaterial3D and material.metallic>.7: metal_visible=true
	check(metal_visible,"polar model has reflective steel alongside white fur")
	var ray:=PhysicsRayQueryParameters3D.create(bear.to_global(Vector3(2,1.02,-.4)),bear.to_global(Vector3(-2,1.02,-.4)),2)
	ray.collide_with_areas=true
	var hit:=game.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and hit.collider.get_meta("hit_zone","")=="armor","side bullet hits physical plate before the underlying body")
	if not hit.is_empty():
		var report: Dictionary=bear.receive_ballistic_hit(100,hit.position,Vector3.LEFT,"armor",1,1,.65)
		check(is_equal_approx(report.damage,35) and report.armor_reduction==.65 and report.zone=="STEEL PLATE / ABSORBED","ordinary penetrating round loses65percent of damage on armor")
		check(report.species=="armoured_polar_bear" and report.entry.is_finite() and report.end.is_finite(),"armor hit report preserves species and finite local trajectory")
		reset_bear(bear)
		report=bear.receive_ballistic_hit(100,hit.position,Vector3.LEFT,"armor",1,1,.95)
		check(is_equal_approx(report.damage,65) and report.armor_penetrated,"heavy penetration retains65percent damage through armor")
	reset_bear(bear)
	var rear: Dictionary=bear.receive_ballistic_hit(100,bear.to_global(Vector3(0,.92,-1.08)),Vector3.BACK,"body",1,1,.65)
	check(is_equal_approx(rear.damage,100) and is_zero_approx(rear.armor_reduction),"uncovered rear receives full damage")
	reset_bear(bear)
	var head: Dictionary=bear.receive_ballistic_hit(100,bear.to_global(Vector3(0,1.05,1.22)),Vector3.FORWARD,"body",1,1,.65)
	check(head.organs.has("brain") and head.damage>100 and is_zero_approx(head.armor_reduction),"exposed head remains a real vital weak point")
	reset_bear(bear)
	var leg: Dictionary=bear.receive_ballistic_hit(100,bear.to_global(Vector3(-.34,.4,.59)),Vector3.RIGHT,"front_left_leg",1,1,.65)
	check(bear.limbs.injuries.has("front_left_leg") and bear.limbs.speed_factor()<1 and is_zero_approx(leg.armor_reduction),"exposed legs retain wound and movement penalties")
	game.coop.guest=true
	var hp: float=bear.health; bear.damage(9999,true)
	check(bear.health==hp and not bear.dead,"replicas cannot decide polar bear health or death")
	game.coop.guest=false; bear.health=20; bear.reaction.hold_incapacitated()
	check(bear.reaction.incapacitated(),"severely wounded polar bear becomes incapacitated")
	bear.reaction._process(.2)
	check(bear.get_node("SteelArmor").transform.is_equal_approx(bear.reaction.pose),"armor hitboxes follow the visible incapacitated fall pose")
	bear.damage(9999,true); bear.damage(9999,true)
	await process_frame; await physics_frame
	check(bear.dead and game.coop.money==60 and game.kill_board.kills==1,"polar bear awards the standard bear bounty exactly once")
	check(bear.find_children("*","Area3D",true,false).all(func(area):return area.collision_layer==0),"dead armor and limb hitboxes no longer block bullets")
	var director=preload("res://scripts/campaign_director.gd")
	check(not director.encounter_choices(17).has("armoured_polar_bears") and director.encounter_choices(18).has("armoured_polar_bears"),"optional polar patrol enters the pool at level18")
	check(director.polar_bear_patrol_size(18,1)==1 and director.polar_bear_patrol_size(24,1)==2 and director.polar_bear_patrol_size(29,4)==3,"later-level polar patrols scale from one to a maximum of three")
	game.queue_free(); await process_frame; await process_frame
	print("ARMOURED_POLAR_BEAR failures=",failures); quit(1 if failures else 0)
