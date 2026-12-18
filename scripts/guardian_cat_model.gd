extends Node3D
## Articulated Blender tabbies; baked long coat, whiskers, ruff and toe detail.
const MODEL_SCALE := .18
var variant := 0
var moving := 0.0
var attacking := 0.0
var fallen := false
var airborne := false
var phase := 0.0
var legs: Array[Node3D]=[]
var tail: Node3D
var head: Node3D
var body: Node3D
var rig: Node3D
func _ready() -> void:
	scale=Vector3.ONE*MODEL_SCALE
	rig=preload("res://scripts/animal_visual.gd").new(); add_child(rig); rig.build(null,"guardian_cat",variant)
	body=rig.joints.Root; head=rig.joints.Head; tail=rig.joints.Tail
	for code in ["LF","LR","RF","RR"]: legs.append(rig.joints["UpperLeg_"+code])
func get_ragdoll_joints() -> Dictionary: return rig.get_ragdoll_joints()
func _process(delta: float) -> void:
	body.rotation.z=lerp_angle(body.rotation.z,1.4 if fallen else 0.0,1-exp(-delta*5))
	body.position.y=lerpf(body.position.y,-.65 if fallen else 0.0,1-exp(-delta*8))
	if fallen: rig.sync_skin(); return
	phase+=delta
	rig.update_motion(moving,phase,false,attacking>0,airborne)
	attacking=maxf(0,attacking-delta)
