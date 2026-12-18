extends "res://tests/test_ground_combat_ai.gd"

func run() -> void:
	var game:=Game.new()
	root.add_child(game)
	for kind in ["legionary","bear","armoured_polar_bear"]:
		var script: String=kind if kind!="bear" else "campaign_threat"
		var mob=actor(game,kind,script)
		game.health=100.0
		game.player.position=mob.position+Vector3.RIGHT*1.4
		mob.target=game.player
		mob.begin_swing()
		mob.finish_swing(.15)
		check(game.health==100 and mob.committed_swing>0,kind+" signals before contact")
		game.player.position=mob.position+Vector3.LEFT
		mob.finish_swing(.7)
		check(game.health==100,kind+" cannot turn a committed attack around")
		mob.begin_swing()
		mob.finish_swing(.7)
		check(game.health==100-{"bear":108,"armoured_polar_bear":129,"legionary":78}[kind],kind+" connects against a stationary target")
		check(mob.cooldown>1.5,kind+" leaves an opening after its sequence")
		mob.flank_rank=-1
		var destination: Vector3=mob.position+Vector3.RIGHT*8
		var left: Vector3=mob.intercept_goal(destination)
		mob.flank_rank=1
		check((left+mob.intercept_goal(destination)).is_equal_approx(destination*2) and left!=destination,kind+" can occupy opposing approach lanes")
		mob.free()
	game.queue_free()
	await process_frame
	quit(1 if failures else 0)
