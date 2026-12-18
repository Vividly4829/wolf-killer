extends SceneTree
const Clearings=preload("res://scripts/island_clearings.gd")
const World=preload("res://scripts/island_world.gd")
func _initialize() -> void: call_deferred("run")

func run() -> void:
	var island=World.ISLAND.instantiate()
	var counts: Dictionary={"solid":0,"scenery":0}
	var trees:=0
	for node in island.find_children("*","MeshInstance3D",true,false):
		var kind: String=node.get_meta("extras",{}).get("gameClass","")
		if not counts.has(kind): continue
		var source: Mesh=node.mesh
		var result: Mesh=Clearings.thin(source)
		counts[kind]+=(source.get_faces().size()-result.get_faces().size())/3
		if kind=="solid" and result.get_surface_count()>0:
			var split=preload("res://scripts/tree_collision.gd").split(result,true,false)
			if split[1]!=null: trees+=split[1].get_faces().size()/3
	island.free()
	var data=Clearings.manifest()
	print("Removed ",counts," retained bark ",trees," clusters ",data.clusters.size())
	if counts.solid!=data.counts.solid or counts.scenery!=data.counts.scenery or trees!=data.counts.kept_bark:
		print("FAIL unexpected mesh coverage")
		quit(1)
		return
	var world=World.new()
	world._navigation_layout()
	var restored:=0
	for raw in data.unblock:
		var cell:=int(raw)
		if world.nav.valid(cell) and world.wolf_nav.valid(cell) and world.wolf_nav.distances[cell]>=0: restored+=1
	print("Reopened ",restored," of ",data.unblock.size())
	world.free()
	var ok: bool=restored==data.unblock.size() and data.retained.size()==12 and data.clusters.size()==373
	print("PASS main island clearings" if ok else "FAIL main island clearings")
	quit(0 if ok else 1)
