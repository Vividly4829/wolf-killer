extends RefCounted
## Only throttle decisions outside melee and charge range of EVERY hunter.
## Deterministic phases keep a whole distant pack from thinking on one tick.
static func step(actor: Node3D,delta: float) -> float:
	var game: Node=actor.game
	var distance_sq:=actor.position.distance_squared_to(game.player.position)
	if distance_sq>900.0:
		for hunter in game.coop.avatars.values():
			distance_sq=minf(distance_sq,actor.position.distance_squared_to(hunter.position))
	var elapsed: float=float(actor.get_meta("simulation_delta",0.0))+delta
	var stride:=1 if distance_sq<=900.0 else (2 if distance_sq<=2500.0 else (3 if distance_sq<=5625.0 else 7))
	if game.get("split_session") and distance_sq>900.:
		# Stagger expensive perception and planning outside engagement range.
		stride=3 if distance_sq<=1600. else 5 if distance_sq<=3600. else 7
	if stride>1 and elapsed<.12 and (Engine.get_physics_frames()+hash(actor.get_instance_id()))%stride!=0:
		actor.set_meta("simulation_delta",elapsed)
		return 0.0
	if elapsed>delta: actor.set_meta("simulation_delta",0.0)
	return elapsed
