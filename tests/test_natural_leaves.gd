extends SceneTree
## Visual repair regression; does not run the game or write saves.
const Leaves=preload("res://scripts/natural_leaf_details.gd")
var checks:=0
var failures: Array[String]=[]
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var source:=SurfaceTool.new(); source.begin(Mesh.PRIMITIVE_TRIANGLES)
	# One sampled foliage face and two unrelated fragments must be classified
	# by both connected size and palette, not indiscriminately re-coloured.
	source.set_normal(Vector3.UP)
	source.set_color(Color(.13,.19,.055))
	for p: Vector3 in [Vector3(-.1,1,0),Vector3(.1,1,0),Vector3(0,1,.15)]: source.add_vertex(p)
	source.set_color(Color(.12,.08,.035))
	for p: Vector3 in [Vector3(2,1,0),Vector3(2.2,1,0),Vector3(2,1,.1)]: source.add_vertex(p)
	source.set_color(Color(.39,.024,.02))
	for p: Vector3 in [Vector3(-.01,.8,0),Vector3(.01,.8,0),Vector3(0,1.1,0)]: source.add_vertex(p)
	source.set_color(Color(.13,.19,.055))
	for p: Vector3 in [Vector3(4,0,0),Vector3(8,0,0),Vector3(4,0,4)]: source.add_vertex(p)
	var mesh:=source.commit()
	var before:=var_to_bytes(mesh.surface_get_arrays(0))
	var result: Dictionary=Leaves.rebuild(mesh)
	check(result.count==1,"Only a tiny disconnected leaf face is rebuilt")
	check(var_to_bytes(mesh.surface_get_arrays(0))==before,"The source mesh arrays are never mutated")
	check(result.body.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()==9,"Brown wood, shrub twigs and larger green geometry remain intact")
	var vertices: PackedVector3Array=result.leaves.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(vertices.size()==18,"A source fragment becomes one complete six-sided folded leaf")
	var finite:=true
	for p in vertices: finite=finite and p.is_finite()
	check(finite and result.leaves.get_aabb().size.length()<.4,"Leaf geometry stays finite and tightly bounded")
	check(Leaves.on_twig(Vector3(100,100,100),Leaves.twig_grid(mesh))==Vector3.INF,"Unattached fragments are culled rather than hovering beyond branches")
	var first:=MeshInstance3D.new(); first.mesh=mesh
	var second:=MeshInstance3D.new(); second.mesh=mesh
	root.add_child(first); root.add_child(second)
	Leaves.attach(first,"test-source"); Leaves.attach(second,"test-source")
	check(first.mesh==second.mesh and first.get_child(0).mesh==second.get_child(0).mesh,"Split worlds reuse repaired visual meshes")
	check(first.get_child(0).material_override!=second.get_child(0).material_override,"Split worlds have independent seasonal leaf materials")
	check(first.find_children("*","CollisionObject3D",true,false).is_empty(),"Repair adds no collision or navigation objects")
	check(first.get_child(0).has_meta("natural_leaf_details"),"World preparation recognizes the separate leaf material")
	first.queue_free(); second.queue_free(); await process_frame
	var stem:=SurfaceTool.new();stem.begin(Mesh.PRIMITIVE_TRIANGLES);stem.set_normal(Vector3.UP);stem.set_color(Color(.39,.024,.02))
	var corners: Array[Vector3]=[Vector3(-.05,0,0),Vector3(.05,0,0),Vector3(0,0,.08),Vector3(.30,1.6,0)]
	for face in [[0,1,3],[1,2,3],[2,0,3],[0,2,1]]:
		for id in face:stem.add_vertex(corners[id])
	var shrub: Dictionary=Leaves.rebuild(stem.commit())
	check(shrub.shrubs.size()==1 and shrub.body.get_surface_count()==0,"Tall red source spikes become one shared shrub placement")
	check(absf(shrub.shrubs[0].base.y)<.001 and is_equal_approx(shrub.shrubs[0].height,1.6),"Replacement preserves the original plant root and measured height")
	# Run against the actual exporter output too: this catches a palette or
	# metadata mismatch that would let synthetic geometry pass without fixing it.
	var imported: Node3D=(load("res://assets/island-realistic.glb") as PackedScene).instantiate()
	var fragments:=0; var batches:=0; var shrubs:=0; var ms:=Time.get_ticks_msec()
	for instance: MeshInstance3D in imported.find_children("*","MeshInstance3D",true,false):
		var tags: Dictionary=instance.get_meta("extras",{})
		if tags.get("gameClass","")!="scenery" or tags.get("collision",false): continue
		var rebuilt: Dictionary=Leaves.rebuild(instance.mesh)
		fragments+=rebuilt.count; batches+=1;shrubs+=rebuilt.shrubs.size()
	check(batches>0 and fragments>100,"Actual scenery contains and repairs the sampled foliage fragments")
	check(shrubs>10 and shrubs<100,"Actual island red stems are replaced in a bounded number of placements")
	print("NATURAL_LEAF_REPAIR batches=",batches," fragments=",fragments," shrubs=",shrubs," first_world_ms=",Time.get_ticks_msec()-ms)
	imported.free()
	for failure in failures: push_error(failure)
	print("NATURAL_LEAVES ",checks," checks, ",failures.size()," failed")
	quit(0 if failures.is_empty() else 1)
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok: failures.append(label)
