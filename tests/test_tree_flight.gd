extends "res://tests/test_flying_ai.gd"
## Real actor queries: trees remain visible/solid to damage and ground rays,
## while every flying body, including crow dives, ignores their collision RID.
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	var trunk:=wall(game,Vector3(0,8,0),Vector3(.6,16,.6))
	trunk.add_to_group(preload("res://scripts/tree_collision.gd").GROUP)
	wall(game,Vector3(8,8,0),Vector3(1,16,18))
	wall(game,Vector3(0,-.5,0),Vector3(50,1,50))
	await physics_frame; await physics_frame
	for kind in ["crow","angel","santa"]:
		var actor=flyer(game,kind,Vector3(-5,7,0))
		check(actor.flight_nav.tree_exclusions.size()==1,kind+" caches only tree collider exclusion")
		check(actor.flight_nav.safe_fraction(Vector3(-5,7,0),Vector3(5,7,0))>.999,kind+" sweeps freely through tree trunk")
		check(actor.flight_nav.clear_at(Vector3(0,7,0)),kind+" can escape/spawn overlapping tree")
		check(actor.flight_nav.safe_fraction(Vector3(-5,7,0),Vector3(12,7,0))<.8,kind+" still collides with building behind tree")
		check(actor.flight_nav.safe_fraction(Vector3(-5,7,0),Vector3(-5,-2,0))<.9,kind+" still collides with terrain")
		if kind=="crow":
			check(actor.safe_fraction(Vector3(-5,7,0),Vector3(5,7,0))>.999,"crow dive uses same tree-free sweep")
			check(actor.has_open_sky(Vector3.ZERO),"tree canopy does not count as a crow-proof roof")
			check(not actor.visible_to(Vector3(5,7,0)),"crow attack LOS still sees tree cover")
		var hit:=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-5,7,0),Vector3(5,7,0),1))
		check(not hit.is_empty() and hit.collider==trunk,kind+" does not change player or projectile tree collision")
		actor.queue_free(); await process_frame
	# Ensure color classification never strips architecture just because it shares
	# a combined batch; every triangle is preserved in exactly one shape.
	var splitter=preload("res://scripts/tree_collision.gd")
	for file in ["res://assets/island-realistic.glb","res://assets/surroundings.glb"]:
		var scene: Node=load(file).instantiate(); var total:=0; var tree_count:=0; var solid_count:=0
		var pending: Array[Node]=[scene]
		while not pending.is_empty():
			var node: Node=pending.pop_back()
			pending.append_array(node.get_children())
			if not node is MeshInstance3D: continue
			var coastal: bool=file.contains("surroundings")
			if not str(node.name).begins_with("context_timber" if coastal else "solid"): continue
			var parts: Array=splitter.split(node.mesh,true,coastal)
			var source_faces: int=node.mesh.get_faces().size()/3
			var solid_faces: int=parts[0].get_faces().size()/3 if parts[0]!=null else 0
			var tree_faces: int=parts[1].get_faces().size()/3 if parts[1]!=null else 0
			total+=source_faces; solid_count+=solid_faces; tree_count+=tree_faces
		check(tree_count==(10200 if file.contains("surroundings") else 16627),file.get_file()+" identifies the exact authored tree triangle count")
		check(total==solid_count+tree_count and solid_count>500,file.get_file()+" preserves every triangle and leaves architecture solid")
		print("TREE_SPLIT ",file.get_file()," tree_faces=",tree_count," solid_faces=",solid_count)
		scene.free()
	game.queue_free(); await process_frame; await process_frame
	print("TREE_FLIGHT failures=",failures); quit(1 if failures else 0)
