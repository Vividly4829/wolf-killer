extends SceneTree
## Exercise the actual shop, coffee, and player routes after the tower remodel.
var failures := 0
var route_checks := 0
var game: Node3D
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func walk_to(target: Vector3,label: String) -> void:
	var nav: RefCounted=game.world.nav
	var cell: int=nav.nearest(target.x,target.z,.4)
	if cell<0:
		check(false,label+" has a walkable destination")
		return
	var destination: Vector3=nav.point(cell)
	nav.field(destination.x,destination.z)
	var reached:=false
	var blocked:=""
	for step in 2400:
		var current: Vector3=game.player.position
		if Vector2(current.x-destination.x,current.z-destination.z).length()<.18:
			reached=true; break
		var next: Vector3=nav.next_point(current.x,current.z)
		if not next.is_finite(): blocked="no route at "+str(current); break
		var move: Vector3=next-current; move.y=0; move=move.limit_length(.07)
		var moved: Vector3=game.player.move_ground(current,move.x,move.z)
		if moved.distance_to(current)<.0001: blocked="player stalled at "+str(current)+" toward "+str(next); break
		if not game.player.cabin_step_allowed(moved): blocked="house reentry rejected at "+str(moved); break
		for height in [.65,1.4,1.72]:
			var ray:=PhysicsRayQueryParameters3D.create(current+Vector3.UP*height,moved+Vector3.UP*height,1)
			var hit: Dictionary=game.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty():
				blocked="physical collision at "+str(hit.position)+" with "+str(hit.collider.get_path())
				break
		if not blocked.is_empty(): break
		game.player.position=moved; route_checks+=1
	if not reached: print("ROUTE_DIAGNOSTIC ",label," / ",blocked," / stopped=",game.player.position," target=",destination)
	check(reached,label+" is traversable by the player with clear torso and eye rays")
func run() -> void:
	game=load("res://scripts/main.gd").new()
	game.progress.transient=true
	game.progress.save_path="user://tower_armory_%d.cfg"%OS.get_process_id()
	root.add_child(game)
	game.progress.money=10000; game.progress.owned.assign([0]); game.progress.stowed.clear()
	game.start_run(false,false,1)
	game.set_process(false); game.player.set_physics_process(false); game.coop.set_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.world.weather.set_process(false)
	for actor in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"): actor.set_physics_process(false)
	await physics_frame; await physics_frame
	var world: Node3D=game.world
	var services: Node3D=world.services
	var armory: Vector3=world.shop_position+Vector3(-1,0,0)
	var former_kiosk:=Vector3(-7.75,3.75,5.25)
	check(services.near_store(armory),"Tower room grants armory access")
	check(not services.near_store(world.spawn_position),"Living room no longer grants main-house shopping")
	check(not services.near_store(world.bed_wake_position),"Recovery bed no longer grants main-house shopping")
	check(not services.near_store(former_kiosk),"Former outdoor kiosk no longer grants shopping")
	check(not services.near_store(armory+Vector3.UP*4),"Tower shop cannot be opened from a different floor")
	check(world.has_node("TowerArmory") and not world.has_node("WeaponStore"),"Tower armory replaces the old kiosk node")
	var rack: Node3D=world.shop.get_node("ArmoryWallRack")
	check(rack.find_children("*","CollisionObject3D",true,false).is_empty(),"Wall rack has no blocking collision")
	check(world.shop.find_children("*","CollisionObject3D",true,false).is_empty(),"Armory shelves and displays do not block circulation")
	var distant:=0
	for cabin: Dictionary in services.cabins:
		if cabin.id=="Cabin": continue
		var point:=Vector3(cabin.cup.x,float(cabin.floor),cabin.cup.z)
		check(services.near_store(point),"Outlying supply room remains usable: "+str(cabin.id))
		distant+=1
	check(distant>=2,"More than one outlying supply room remains available")
	var home: Dictionary={}
	for cabin: Dictionary in services.cabins:
		if cabin.id=="Cabin": home=cabin; break
	check(not home.is_empty(),"Main-house coffee service exists")
	if not home.is_empty():
		var shelf: MeshInstance3D=world.shop.get_node("SupplyShelf")
		var cup: Vector3=world.shop.to_local(home.cup)
		var size: Vector3=shelf.mesh.get_aabb().size
		var supported: bool=absf(cup.x-shelf.position.x)<size.x*.5-.066 and absf(cup.z-shelf.position.z)<size.z*.5-.066
		var shelf_top: float=shelf.position.y+shelf.mesh.get_aabb().end.y
		check(supported and cup.y-.055>=shelf_top-.01 and cup.y-.055<=shelf_top+.03,"Coffee cup rests on the tower supply shelf")
		check(world.get_node("CabinComfort").find_children("CoffeeCup*","MeshInstance3D",true,false).any(func(node): return node.global_position.distance_to(home.cup)<.01),"Visible cup matches the tower coffee interaction")
	game.player.reset_at(world.spawn_position)
	game.player.cabin_exited=true
	check(game.player.cabin_step_allowed(world.spawn_position) and game.player.cabin_step_allowed(armory),"Leaving the house does not lock out returning players")
	var wing:=Vector3(-8.5,3.87,7.5)
	walk_to(wing,"Spawn to connecting wing")
	walk_to(armory,"Connecting wing to tower armory")
	check(services.nearby_coffee(game.player.position)>=0,"Tower coffee can be reached and used from the walking route")
	game.health=40; game.drink_coffee()
	check(game.health==70,"Tower coffee interaction heals thirty HP")
	game.interact_shop()
	check(game.mode=="shop","Walking into the tower permits opening its armory")
	var money: int=game.progress.money
	var cost: int=game.WEAPONS[1].price
	game.purchase_weapon(1)
	check(game.progress.owned.has(1) and game.current_weapon==1 and game.progress.money==money-cost,"Tower armory purchase equips the weapon and charges its live price")
	game.close_shop()
	walk_to(wing,"Tower armory back to connecting wing")
	walk_to(world.spawn_position,"Connecting wing back to living room")
	if "--capture" in OS.get_cmdline_user_args():
		root.mode=Window.MODE_WINDOWED; root.size=Vector2i(1280,720)
		game.world.weather.hour=13; game.world.weather.condition="clear"; game.world.weather.blood_moon=false; game.world.weather.apply()
		game.player.reset_at(Vector3(-7.54,3.85,10.35))
		game.player.camera.current=true
		game.player.camera.look_at(world.shop_position+Vector3.UP*1.50)
		game.player.weapon.visible=false
		game.notice_left=0; game.dialogue_left=0
		await create_timer(.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://qa/tower-armory-interior.png")
	print("TOWER_ARMORY_FAILURES=",failures," physical_steps=",route_checks)
	game.queue_free(); await process_frame
	quit(1 if failures else 0)
