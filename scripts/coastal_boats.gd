extends Node3D
## Boats were retired. Keep a harmless endpoint for existing input and network code.
## No vessel nodes, physics bodies, map markers, or boarding state are created.
var game: Node3D
var fleet: Array[Dictionary] = []
func _ready() -> void:
	name="CoastalBoats"
	set_physics_process(false)
func local_id() -> int: return game.coop.peer_id() if game.coop.active else 1
func occupied(_peer: int) -> int: return -1
func nearby(_point: Vector3) -> int: return -1
func prompt() -> String: return ""
func interact() -> bool: return false
func request(_peer: int) -> bool: return false
func control(_peer: int,_axis: Vector2,_brake: bool) -> void: pass
func local_control(_axis: Vector2,_brake: bool,_delta: float) -> void: pass
func place_riders(_visual: bool=false) -> void: pass
func snapshot() -> Array: return []
func apply_snapshot(_data: Array) -> void:
	# Never reconstruct removed boats from an older peer's snapshot.
	pass
func release_all() -> void: pass
