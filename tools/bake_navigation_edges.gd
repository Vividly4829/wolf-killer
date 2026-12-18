extends SceneTree
## Run with the release Godot version after changing navigation or island data:
## godot --headless --path . --script res://tools/bake_navigation_edges.gd
func _initialize() -> void:call_deferred("run")
func run() -> void:
	var world:=IslandWorld.new()
	world.world_data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/world.json"))
	world.exploration_data=JSON.parse_string(FileAccess.get_file_as_string("res://assets/exploration.json"))
	for sample in world.exploration_data.deck_samples:world.world_data.grid.heights[int(sample[0])]=float(sample[1])
	preload("res://scripts/island_clearings.gd").apply_navigation(world.world_data.grid)
	preload("res://scripts/tower_house.gd").apply_navigation(world.world_data)
	world._read_cabin_footprint()
	preload("res://scripts/cabin_portal.gd").open_navigation(world.world_data.grid)
	world.nav=preload("res://scripts/coastal_nav.gd").new();world.nav.setup(world.world_data.grid)
	world._create_wolf_navigation()
	world.nav.extend_coast(world.exploration_data);world.wolf_nav.extend_coast(world.exploration_data)
	world._rebuild_bridge_approaches()
	world.wolf_nav.block_zone(world.is_mob_excluded)
	var cache=preload("res://scripts/navigation_edge_cache.gd")
	var graphs: Dictionary={}
	var check_only: bool="--check" in OS.get_cmdline_user_args()
	for name in ["player","enemy"]:
		var nav: RefCounted=world.nav if name=="player" else world.wolf_nav
		var identity: Variant=null if name=="player" else [world.mob_exclusion_outline,world.WOLF_CABIN_BUFFER]
		graphs[name]=cache.bake(nav,identity)
		print("BAKED ",name," checked=",graphs[name].checked_edges," rejected=",graphs[name].invalid_edges.size()," fingerprint=",graphs[name].fingerprint)
	var encoded:=JSON.stringify({"schema":cache.SCHEMA,"graphs":graphs},"",true)
	if check_only:
		var matches: bool=FileAccess.file_exists(cache.PATH) and FileAccess.get_file_as_string(cache.PATH)==encoded
		if not matches:push_error("Stale or corrupt navigation cache. Run: godot --headless --path . --script res://tools/bake_navigation_edges.gd")
		else:print("VERIFIED deterministic navigation cache; no files changed")
		world.free(); finish_layout(matches,true); return
	var file:=FileAccess.open(cache.PATH,FileAccess.WRITE)
	if file==null:push_error("Cannot write navigation edge cache");quit(1);return
	file.store_string(encoded);file.close()
	world.free();finish_layout(true,false)

func finish_layout(success: bool,verify: bool) -> void:
	if not success: quit(1);return
	var world:=IslandWorld.new()
	world._navigation_layout(false)
	var ok:=preload("res://scripts/navigation_layout_cache.gd").bake(world,verify)
	if ok: print("VERIFIED navigation layout" if verify else "BAKED navigation layout")
	else: push_error("Navigation layout mismatch. Run tools/bake_navigation_edges.gd to refresh.")
	world.free()
	quit(0 if ok else 1)
