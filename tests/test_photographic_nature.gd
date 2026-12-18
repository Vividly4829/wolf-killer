extends SceneTree
const Smoothing=preload("res://scripts/natural_terrain_normals.gd")
var failures: Array[String]=[]
var checks:=0
func _initialize() -> void:call_deferred("run")
func run() -> void:
	for surface in ["grass","forest","rock","snow","bark"]:
		for channel in ["albedo","normal","roughness"]:
			var texture=load("res://assets/environment/nature/%s_%s.jpg" % [surface,channel])
			check(texture is Texture2D and texture.get_width()==1024,"Imported photographed "+surface+" "+channel)
	for path in ["needles_albedo.png","broadleaf_albedo.png","needles_normal.jpg","broadleaf_normal.jpg","coastal_sky.hdr","ocean_normal.png"]:
		check(load("res://assets/environment/nature/"+path) is Texture2D,"Imported photograph/bake "+path)
	var input:=ArrayMesh.new()
	var original:=PlaneMesh.new();input.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,original.surface_get_arrays(0))
	var output:=Smoothing.smooth(input)
	var before:=input.surface_get_arrays(0);var after:=output.surface_get_arrays(0)
	check(before[Mesh.ARRAY_VERTEX]==after[Mesh.ARRAY_VERTEX] and before[Mesh.ARRAY_INDEX]==after[Mesh.ARRAY_INDEX],"Smoothing preserves every collision position and index")
	check(Smoothing.smooth(input)==output,"Split worlds reuse the cached normal mesh")
	var valid:=true
	for normal: Vector3 in after[Mesh.ARRAY_NORMAL]:valid=valid and normal.is_finite() and normal.length_squared()>.9
	check(valid,"Smoothed normals remain unit and finite")
	var forest:=preload("res://scripts/natural_forest.gd").new();root.add_child(forest)
	var total:=0;var shared: Dictionary={}
	for node: MultiMeshInstance3D in forest.get_children():
		total+=node.multimesh.instance_count;shared[node.multimesh.mesh]=true
	check(total==850 and shared.size()==4,"All850 authored trees use four shared prototypes")
	check(forest.get_child_count()<180,"Forest draw batches stay spatially bounded")
	check(forest.find_children("*","CollisionObject3D",true,false).is_empty(),"Forest introduces no collision objects")
	forest.queue_free();await process_frame
	for failure in failures:push_error(failure)
	print("PHOTOGRAPHIC_NATURE ",checks," checks, ",failures.size()," failed")
	quit(0 if failures.is_empty() else 1)
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures.append(label)
