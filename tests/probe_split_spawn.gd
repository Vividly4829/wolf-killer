extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game=preload("res://scripts/main.gd").new(); game.progress.transient=true; game.progress.save_path="user://spawn_probe_unused.cfg"
	root.add_child(game); game.set_process(false); game.player.set_physics_process(false); game.campaign.set_process(false); game.supernatural.set_process(false)
	game.coop.slots={2:1,3:2,4:3}
	await physics_frame; await physics_frame
	print("WORLD_SPAWN ",game.world.spawn_position," BED_WAKE ",game.world.bed_wake_position," YAW ",game.world.bed_wake_yaw)
	for id in [1,2,3,4]:
		var p: Vector3=game.coop.spawn_point(id); var eye:=p+Vector3.UP*1.78
		var shape:=SphereShape3D.new(); shape.radius=.08
		var query:=PhysicsShapeQueryParameters3D.new(); query.shape=shape; query.collision_mask=1; query.transform=Transform3D(Basis.IDENTITY,eye)
		var hits=game.get_world_3d().direct_space_state.intersect_shape(query,20)
		var forward:=Basis(Vector3.UP,game.coop.spawn_yaw(id))*Vector3.FORWARD
		var ray:=PhysicsRayQueryParameters3D.create(eye,eye+forward*2.0,1)
		var hit=game.get_world_3d().direct_space_state.intersect_ray(ray)
		print("SEAT ",id," FEET ",p," CAMERA ",eye," OVERLAPS ",hits.map(func(item):return str(item.collider.get_path()))," FORWARD_HIT ",str(hit.get("position",Vector3.INF))," COLLIDER ",str(hit.get("collider",null)))
	game.queue_free(); await process_frame; quit()
