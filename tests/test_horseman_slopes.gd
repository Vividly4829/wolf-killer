extends "res://tests/test_pumpkin_man.gd"
## Ground navigation follows the ramp; the mounted volume must avoid obstacles
## without treating the supporting ground as an obstacle to its own gallop.
class SlopedNav extends Nav:
	var gradient:=Vector2.ZERO
	var height:=0.0
	func recover_position(p: Vector3) -> Vector3:
		return Vector3(p.x,height+p.x*gradient.x+p.z*gradient.y,p.z)
	func move_position(p: Vector3,dx: float,dz: float) -> Vector3:
		return recover_position(p+Vector3(dx,0,dz))
func run() -> void:
	var game:=Game.new(); root.add_child(game)
	var nav:=SlopedNav.new(); game.world.wolf_nav=nav
	var boss=preload("res://scripts/headless_horseman.gd").new(); boss.game=game; game.add_child(boss)
	boss.set_physics_process(false)
	for slope in [Vector2(5,0),Vector2(15,0),Vector2(-5,0),Vector2(-15,0),Vector2(0,10),Vector2(0,-10)]:
		var floor:=wall(game,Vector3(0,-.5,0),Vector3(80,1,80))
		floor.rotation_degrees=Vector3(-slope.x,0,slope.y)
		var normal:=floor.basis.y
		nav.gradient=Vector2(-normal.x/normal.y,-normal.z/normal.y)
		nav.height=-.5+.5/normal.y
		boss.position=nav.recover_position(Vector3(0,0,-4)); boss.rotation=Vector3.ZERO
		game.player.position=nav.recover_position(Vector3(0,0,20))
		boss.warning=0; boss.cooldown=0; boss.recovery_left=0
		await physics_frame; await physics_frame
		var start: Vector3=boss.position
		var next:=nav.move_position(start,0,.1)
		check(boss.safe_fraction(start,next)>.999,"mounted body clears supporting slope "+str(slope))
		boss.begin_rush_warning(game.player); boss._physics_process(1.41)
		for tick in 20: boss._physics_process(.0625)
		check(is_equal_approx(boss.position.z-start.z,10.0) and boss.recovery_left>0,"full ten-metre gallop follows slope "+str(slope))
		if slope==Vector2(15,0):
			var barrier:=wall(game,Vector3(0,5,2),Vector3(10,10,.1))
			await physics_frame; await physics_frame
			boss.position=start; boss.rotation=Vector3.ZERO
			boss.attack_victim=game.player; boss.rush_direction=Vector3.BACK; boss.rush_left=10; boss.rush_hit=false
			boss.advance_rush(1.0)
			check(boss.position.z<.7 and boss.rush_left==0,"full mounted length still stops before a wall on an uphill charge")
			barrier.queue_free()
		floor.queue_free(); await physics_frame; await physics_frame
	game.queue_free(); await process_frame; await process_frame
	print("HORSEMAN SLOPES failures=",failures); quit(1 if failures else 0)
