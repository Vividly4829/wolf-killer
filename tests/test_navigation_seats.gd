extends SceneTree

var failed:=0
func _initialize() -> void: call_deferred("run")
func check(value: bool, what: String) -> void:
	if not value:
		failed+=1
		printerr("FAIL ",what)
	else: print("PASS ",what)

func run() -> void:
	var first:=IslandWorld.new()
	var start:=Time.get_ticks_msec()
	first._navigation_layout()
	var ready:=Time.get_ticks_msec()
	var second:=IslandWorld.new()
	second._navigation_layout()
	print("NAV_LAYOUT cold_ms=",ready-start," next_ms=",Time.get_ticks_msec()-ready)
	for pair in [[first.nav,second.nav],[first.wolf_nav,second.wolf_nav]]:
		var a=pair[0]; var b=pair[1]
		check(a!=b and a.distances==b.distances and a.reachable==b.reachable,"matching reachability")
		check(a.links==b.links and a.blocked==b.blocked and a.heights==b.heights,"matching walkable map")
		check(a.crossings==b.crossings and a.deck_planes==b.deck_planes and a.neighbors==b.neighbors,"matching coast and bridge graph")
		var cell: int=a.reachable[10]
		a.blocked[cell]=1
		a.distances[cell]=-42
		check(b.blocked[cell]==0 and b.distances[cell]>=0,"actor search fields independent")
	first.nav.crossings[0].width=-100
	check(second.nav.crossings[0].width>0 and second.wolf_nav.crossings[0].width>0,"separate bridge data")
	check(second.wolf_nav.excluded_region.get_object()==second,"exclusion callback bound to own seat")
	var start_point:=second.spawn_position
	first.free()
	check(second.is_mob_excluded(start_point) and second.wolf_nav.excluded_region.call(start_point),"survives menu world closing")
	second.wolf_nav.field(second.exterior_rally_point.x,second.exterior_rally_point.z)
	var third:=IslandWorld.new()
	third._navigation_layout()
	check(third.wolf_nav.distances==second.wolf_nav.distances,"fresh field search identical to cache")
	second.free(); third.free()
	print("NAV_SEATS failed=",failed)
	quit(1 if failed else 0)
