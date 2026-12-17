extends SceneTree
var failures:=0
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func find_slope(game: Node3D,boss: Node3D,uphill: bool) -> Dictionary:
	var nav=game.world.wolf_nav
	var stride:=maxi(1,nav.reachable.size()/500)
	for index in range(0,nav.reachable.size(),stride):
		var p: Vector3=nav.point(nav.reachable[index])
		if game.world.is_mob_excluded(p): continue
		for direction in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			var next: Vector3=nav.move_position(p,direction.x*.5,direction.z*.5)
			var flat:=Vector3(next.x-p.x,0,next.z-p.z)
			if flat.length()<.45 or flat.normalized().dot(direction)<.99: continue
			var rise: float=next.y-p.y
			if absf(rise)<.04 or absf(rise)>.17 or (rise>0)!=uphill: continue
			boss.position=p; boss.rotation.y=atan2(direction.x,direction.z)
			if boss.safe_fraction(p,next)>.999: return {"start":p,"direction":direction,"rise":rise}
	return {}
func run() -> void:
	create_timer(120).timeout.connect(func(): quit(2))
	var game=preload("res://scripts/main.gd").new(); game.progress.transient=true; root.add_child(game)
	game.start_free_play(); game.set_process(false); game.player.set_physics_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.coop.set_process(false)
	for creature in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"): creature.set_physics_process(false)
	var boss=preload("res://scripts/headless_horseman.gd").new(); boss.game=game; game.add_child(boss)
	boss.set_physics_process(false)
	await physics_frame; await physics_frame
	for uphill in [true,false]:
		var stage:=find_slope(game,boss,uphill)
		var label:="uphill" if uphill else "downhill"
		check(not stage.is_empty(),"actual island provides a clear mounted "+label+" slope")
		if stage.is_empty(): continue
		boss.position=stage.start; boss.rush_direction=stage.direction
		boss.rotation.y=atan2(stage.direction.x,stage.direction.z)
		boss.rush_left=10; boss.rush_hit=false; boss.attack_victim=game.player
		boss.advance_rush(.0625)
		var moved: Vector3=boss.position-stage.start
		check(Vector2(moved.x,moved.z).length()>.45 and absf(moved.y)>.04 and (moved.y>0)==uphill,"boss gallop follows actual "+label+" terrain without cancellation")
		print("ISLAND HORSEMAN ",label," start=",stage.start," movement=",moved)
	game.queue_free(); await process_frame; await process_frame
	print("HORSEMAN ISLAND SLOPES failures=",failures); quit(1 if failures else 0)
