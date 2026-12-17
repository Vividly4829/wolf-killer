extends SceneTree
var failures:=0
class World extends Node3D:
	func _solid_material(color: Color) -> StandardMaterial3D:
		var material:=StandardMaterial3D.new();material.albedo_color=color;return material
func _initialize() -> void:call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run() -> void:
	var world:=World.new();root.add_child(world)
	var comfort=preload("res://scripts/cabin_comfort.gd").new();comfort.world=world;world.add_child(comfort);comfort.set_process(false)
	var positions: Array[Vector3]=[]
	for i in 8:
		var point:=Vector3(i*2,1,0);positions.append(point);comfort.add_coffee(point)
	var cups:=comfort.find_children("CoffeeCup*","MeshInstance3D",true,false)
	var aligned:=cups.size()==8
	for i in cups.size():aligned=aligned and cups[i].global_position.distance_to(positions[i])<.001
	check(aligned,"eight authored cups retain their exact visible interaction markers")
	check(comfort.find_children("CoffeeSteam*","GPUParticles3D",true,false).size()==8,"every authored coffee set retains its original steam emitter")
	check(comfort.find_children("*","CollisionObject3D",true,false).is_empty(),"coffee art adds no new interaction-blocking collision")
	var table: Node3D=preload("res://assets/models/props/supply_table.glb").instantiate();world.add_child(table)
	var second: Node3D=preload("res://assets/models/props/supply_table.glb").instantiate();world.add_child(second)
	var parts:=table.find_children("*","MeshInstance3D",true,false);var other:=second.find_children("*","MeshInstance3D",true,false)
	var shared:=parts.size()==other.size();var bounds:=AABB();var first:=true
	for i in parts.size():
		shared=shared and parts[i].mesh==other[i].mesh
		var box: AABB=parts[i].transform*parts[i].get_aabb();bounds=box if first else bounds.merge(box);first=false
	check(shared and parts.size()<=4,"supply tables share batched mesh/material resources")
	check(absf(bounds.position.y+.35)<.012 and bounds.end.y<.071 and bounds.size.x<=1.01 and bounds.size.z<=.61,"table retains the old surface/footprint and reaches the cabin floor")
	check(table.find_children("*","CollisionObject3D",true,false).is_empty(),"furniture art leaves the existing walkable collision unchanged")
	world.queue_free();await process_frame;await process_frame
	print("CABIN_PROP_ART failures=",failures);quit(1 if failures else 0)
