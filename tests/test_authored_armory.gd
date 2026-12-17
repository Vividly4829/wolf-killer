extends SceneTree
var failures:=0
var checks:=0
func _initialize() -> void:call_deferred("run")
func check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:failures+=1;push_error(label)
func run() -> void:
	var builder=preload("res://scripts/weapon_model_builder.gd")
	var before: Array=[]
	builder.use_authored_art=false
	for index in 38:before.append(builder.new().build(index))
	builder._model_cache.clear();builder.use_authored_art=true
	var imported:=0;var source_triangles:=0;var finished_triangles:=0
	for index in 38:
		var prior: Dictionary=before[index];var current: Dictionary=builder.new().build(index)
		check(current.muzzle==prior.muzzle and current.sight==prior.sight and current.secondary_muzzle==prior.secondary_muzzle,"item %d exact attachment coordinates"%index)
		check(current.action==prior.action and current.actions.keys()==prior.actions.keys(),"item %d exact mechanism identity"%index)
		var pivots:=true
		for key in prior.actions:
			pivots=pivots and current.actions[key].name==prior.actions[key].name and current.actions[key].transform==prior.actions[key].transform and current.actions[key].get_meta("rest")==prior.actions[key].get_meta("rest")
		check(pivots,"item %d exact local action pivots and reset poses"%index)
		var old_parts: Array=prior.root.find_children("*","MeshInstance3D",true,false)
		var new_parts: Array=current.root.find_children("*","MeshInstance3D",true,false)
		var replaced:=old_parts.size()==new_parts.size();var finishes:=true
		for part in old_parts.size():
			replaced=replaced and old_parts[part].mesh!=new_parts[part].mesh and old_parts[part].transform==new_parts[part].transform
			for surface in new_parts[part].mesh.get_surface_count():
				var material: Material=new_parts[part].mesh.surface_get_material(surface)
				finishes=finishes and material is StandardMaterial3D
		check(replaced and finishes,"item %d uses Blender geometry with preserved visual slots and PBR finishes"%index)
		if replaced:imported+=1
		source_triangles+=prior.triangles;finished_triangles+=current.triangles
		prior.root.free();current.root.free()
	check(imported==38,"all inventory models receive the Blender art pass")
	print("AUTHORED_ARMORY checks=",checks," failures=",failures," items=",imported," source_triangles=",source_triangles," finished_triangles=",finished_triangles)
	quit(1 if failures else 0)
