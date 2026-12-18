extends RefCounted
## Offline graph construction speeds up the first lobby and remote joins.
## Only plain values are saved. Each seat recreates its own bound callbacks,
## frontier queues, mutable search data and caches. A mismatch rebuilds live.
const PATH:="res://assets/navigation-layout.bin"
const SCHEMA:=1
const SOURCE_FILES:=["world.json","foliage/island_clearings.json","exploration.json","tower-house.json","navigation-edges.json"]
const FIELDS:=["width","depth","size","cell_size","origin","heights","blocked","links",
	"_offsets","distances","reachable","base_size","extras","lookup","neighbors",
	"crossings","deck_index","deck_planes"]
const Edges=preload("res://scripts/navigation_edge_cache.gd")

static func source_key() -> String:
	var keys: Array=[SCHEMA,Edges.SCHEMA]
	for path in SOURCE_FILES: keys.append(FileAccess.get_sha256("res://assets/"+path))
	return Edges.digest(keys)

static func capture(world: Node) -> Dictionary:
	var layout:={"bridges":world.exploration_data.bridges}
	for name in ["nav","wolf_nav"]:
		var graph: Dictionary={}
		for field in FIELDS: graph[field]=world.get(name).get(field)
		layout[name]=graph
	return layout

static func bake(world: Node,verify: bool) -> bool:
	var bytes:=var_to_bytes(capture(world))
	var hash:=Edges.digest(bytes)
	if verify:
		var saved:=read_layout()
		return not saved.is_empty() and Edges.digest(var_to_bytes(saved))==hash
	var file:=FileAccess.open_compressed(PATH,FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
	if not file: return false
	file.store_line(source_key())
	file.store_line(hash)
	file.store_buffer(bytes)
	file.close()
	return true

static func read_layout() -> Dictionary:
	if not FileAccess.file_exists(PATH): return {}
	var file:=FileAccess.open_compressed(PATH,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
	if not file or file.get_length()>67108864 or file.get_line()!=source_key(): return {}
	var hash:=file.get_line()
	var bytes:=file.get_buffer(file.get_length()-file.get_position())
	if Edges.digest(bytes)!=hash: return {}
	var decoded=bytes_to_var(bytes)
	return decoded if decoded is Dictionary else {}

static func restore(world: Node) -> bool:
	var layout:=read_layout()
	if layout.is_empty(): return false
	var identity: Array=[world.mob_exclusion_outline,world.WOLF_CABIN_BUFFER]
	for name in ["nav","wolf_nav"]:
		var graph:=preload("res://scripts/coastal_nav.gd").new()
		for field in FIELDS: graph.set(field,layout[name][field])
		graph._queue.resize(graph.size)
		if name=="wolf_nav":
			graph.excluded_region=world.is_mob_excluded
			if not graph.load_edge_validation("enemy",identity):return false
		elif not graph.load_edge_validation("player"):return false
		world.set(name,graph)
	world.exploration_data.bridges=layout.bridges
	return true
