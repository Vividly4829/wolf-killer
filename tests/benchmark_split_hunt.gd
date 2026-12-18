extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game:=preload("res://scripts/main.gd").new()
	game.progress.transient=true
	root.add_child(game)
	game.run_split_benchmark()
