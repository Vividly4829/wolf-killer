extends "res://tests/test_flying_ai.gd"
## Budget regressions complement the full collision/combat flight suite.
class CountingNav extends Nav:
	var queries:=0
	var reachable:=false
	func nearest_reachable(_x: float,_z: float,_r: float) -> int:
		queries+=1
		return 0 if reachable else -1
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	var nav:=CountingNav.new(); game.world.wolf_nav=nav
	await physics_frame; await physics_frame
	var builder=preload("res://scripts/weapon_model_builder.gd").new()
	for kind in ["angel","santa"]:
		var actor=flyer(game,kind,Vector3(0,10,-8))
		var meshes: int=builder._count_meshes(actor.model)
		check(meshes<=(16 if kind=="angel" else 34),kind+" retains a bounded number of articulated mesh draws: "+str(meshes))
		var rig=actor.model.get_child(0)
		check(rig.joints.size()>=10,kind+" preserves articulated character joints")
		if kind=="santa": check(rig.deer_legs.size()==16,"all sixteen reindeer legs remain animated")
		else: check(actor.wings.size()==2 and is_instance_valid(actor.wings[0]),"both angel wing joints remain animated")
		var first=actor.flight_nav.query_at(actor.position)
		var next=actor.flight_nav.query_at(actor.position+Vector3.UP)
		check(first==next and next.motion==Vector3.ZERO,kind+" reuses cleared shape-query resource")
		nav.queries=0; nav.reachable=false
		actor.descend(1.0/60.0)
		check(nav.queries==61,kind+" first failed landing scans its bounded search area")
		for tick in 59: actor.descend(1.0/60.0)
		check(nav.queries==61,kind+" inaccessible landing is not rescanned every physics frame")
		nav.reachable=true
		for tick in 130: actor.descend(1.0/60.0)
		check(actor.landing_goal.is_finite() and actor.position.y<10,kind+" retries and descends when a landing becomes reachable")
		actor.queue_free(); await process_frame
	game.queue_free(); await process_frame; await process_frame
	print("FLYER SWARM BUDGET failures=",failures); quit(1 if failures else 0)
