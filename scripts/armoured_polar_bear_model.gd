extends RefCounted
## Imported beveled plates, rivets and leather harness share the polar bear rig.
func build(actor: Node3D) -> void:
	var rig=preload("res://scripts/animal_visual.gd").new()
	actor.model.add_child(rig); rig.build(actor,"armoured_polar_bear")
