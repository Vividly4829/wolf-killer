extends RefCounted
## A local visual simulation. No network physics bodies, movement or revival
## hitboxes are created. The host still owns the actor's position and health.
const DT := 1.0 / 60.0
const MAX_STEPS := 6

class Link:
	var joint: Node3D
	var rest: Transform3D
	var offset: Vector3
	var tip: Vector3
	var last: Vector3
	var limit: float

var pivot: Node3D
var game: Node
var rest := Transform3D.IDENTITY
var links: Array[Link] = []
var bones: Array = []
var driven_skin: Node3D
var slope := Basis.IDENTITY
var floor_plane := Plane(Vector3.UP, 0)
var height := .9
var radius := .26
var lift := 0.0
var velocity := 0.0
var roll := 0.0
var spin := 1.8
var side := 1.0
var age := 0.0
var accumulator := 0.0
var landed_at := -1.0
var sleeping := false
var ground_point := Vector3.ZERO

func start(root: Node3D, context: Node, neutral: Transform3D, h: float, width: float, direction: float) -> void:
	pivot = root
	game = context
	rest = neutral
	height = h
	radius = width
	side = direction
	var actor: Node3D = pivot.get_parent()
	var center := Vector3.UP * height
	var start_pose := pivot.transform * rest.affine_inverse()
	var axis := start_pose.basis.orthonormalized().y
	if absf(axis.x) > .1: side = -signf(axis.x)
	roll = acos(clampf(axis.y,0,1))
	ground_point = actor.global_position
	var normal := Vector3.UP
	if actor.is_inside_tree():
		var ray := PhysicsRayQueryParameters3D.create(ground_point + .35 * Vector3.UP, ground_point + Vector3.DOWN * 90, 1)
		var hit := actor.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit and hit.normal.y > .55:
			ground_point = hit.position
			normal = hit.normal
	floor_plane = Plane(normal, ground_point)
	slope = Basis(Quaternion(Vector3.UP,(actor.global_basis.inverse() * normal).normalized()))
	lift = maxf(radius, (start_pose * center).y + actor.global_position.y - ground_point.y)
	var nodes: Dictionary = {}
	var rig = root.get_meta("detailed_rig") if root.has_meta("detailed_rig") else null
	if is_instance_valid(rig):
		nodes = rig.get_ragdoll_joints()
		if rig.has_method("sync_skin") and rig.skin: driven_skin=rig
	var character := root
	if root.get("joints") == null and root.get_child_count() > 0 and root.get_child(0) is Node3D:
		character = root.get_child(0)
	if nodes.is_empty() and character.get("joints") is Dictionary:
		nodes = character.joints
		character.set_process(false)
	for suffix in ["L","R"]:
		_link(nodes,"shoulder"+suffix,"elbow"+suffix,.30,1.6)
		_link(nodes,"elbow"+suffix,"",.36,1.24)
		_link(nodes,"hip"+suffix,"knee"+suffix,.4,.78)
		_link(nodes,"knee"+suffix,"",.40,.9)
		_link(nodes,"Wing_"+suffix,"",.26,1.2)
		for code in [suffix+"F",suffix+"R"]:
			_link(nodes,"UpperLeg_"+code,"LowerLeg_"+code,h*.48,.95)
			_link(nodes,"LowerLeg_"+code,"Paw_"+code,h*.38,1.05)
	_link(nodes,"head","",-.14,.54)
	_link(nodes,"Neck","Head",-h*.36,.69)
	_link(nodes,"Head","",-.14,.45)
	for skeleton: Skeleton3D in root.find_children("*","Skeleton3D",true,false):
		if driven_skin and driven_skin.skin==skeleton:continue
		for i in skeleton.get_bone_count():
			var label := skeleton.get_bone_name(i).to_lower()
			if "leg" in label or "neck" in label or "tail" in label or "head" in label:
				bones.append([skeleton,i,skeleton.get_bone_pose_rotation(i),(-1.0 if label.ends_with("l") else 1.0)*(.25 if "leg" in label else .14)])

func _link(nodes: Dictionary, key: String, child: String, length: float, limit: float) -> void:
	var joint: Node3D = nodes.get(key)
	if not is_instance_valid(joint) or not joint.is_inside_tree() or not joint.is_visible_in_tree(): return
	var link := Link.new()
	link.joint = joint
	link.rest = joint.transform
	link.offset = Vector3.DOWN * length
	if nodes.has(child) and is_instance_valid(nodes[child]): link.offset = joint.to_local(nodes[child].global_position)
	if link.offset.length_squared() < .0001: return
	link.limit = limit
	link.tip = joint.to_global(link.offset)
	link.last = link.tip - Vector3(-side*.52,.16,sin(links.size()*3.9)*.75)*DT
	links.append(link)

func restore() -> void:
	if not is_instance_valid(pivot): return
	pivot.transform = rest
	for link in links:
		if is_instance_valid(link.joint): link.joint.transform = link.rest
	for bone in bones:
		if is_instance_valid(bone[0]): bone[0].set_bone_pose_rotation(bone[1],bone[2])
	if is_instance_valid(driven_skin): driven_skin.sync_skin()
	pivot.set_process(true)
	sleeping = true

func advance(delta: float) -> void:
	if sleeping or not is_instance_valid(pivot): return
	accumulator = minf(accumulator + delta, DT * MAX_STEPS)
	while accumulator >= DT and not sleeping:
		accumulator -= DT
		_step()

	if is_instance_valid(driven_skin): driven_skin.sync_skin()

func _step() -> void:
	age += DT
	velocity -= 9.81 * DT
	lift += velocity * DT
	spin += (11.0 * sin(roll+.38) if roll < PI*.49 else 0.0) * DT
	roll += spin * DT
	if roll > PI*.5:
		roll = PI*.5
		spin = -.16*spin if spin>.4 else 0.0
	var bottom := radius + (height-radius) * maxf(0,cos(roll))
	if lift <= bottom:
		lift = bottom
		if roll > 1.15 and landed_at < 0:
			landed_at = age
			if game and game.get("sounds") and game.sounds.has_method("surface_at"):
				game.sounds.body_fall(ground_point,game.sounds.surface_at(game.get("world"),ground_point),height)
		velocity = -.19 * velocity if velocity < -1.4 and roll > 1.15 else 0.0
	var actor: Node3D = pivot.get_parent()
	var rot := slope.slerp(Basis.IDENTITY,1.0-smoothstep(.0,1.3,roll)) * Basis(Vector3.BACK,roll*side)
	var p := actor.to_local(ground_point) + rot.z * (.09*sin(roll)) + slope.y*lift
	pivot.transform = Transform3D(rot,p-rot.y*height) * rest
	for link in links:
		if not is_instance_valid(link.joint): continue
		var base := (link.joint.get_parent() as Node3D).global_transform * link.rest
		var axis := base.basis * link.offset
		if axis.length_squared()<.000001: continue
		var next := link.tip + (link.tip-link.last)*.94 + Vector3.DOWN*(9.81*DT*DT)
		var distance := floor_plane.distance_to(next)
		if distance < .07: next += floor_plane.normal*(.07-distance)
		var aim := (next-base.origin).normalized()
		if aim == Vector3.ZERO: continue
		var change := Quaternion(axis.normalized(),aim)
		if change.get_angle()>link.limit: change = Quaternion.IDENTITY.slerp(change,link.limit/change.get_angle())
		link.last = link.tip
		link.tip = base.origin + change*axis
		link.joint.global_basis = Basis(change) * base.basis
	for bone in bones:
		var flex: float = bone[3]*(sin(roll)+spin*.075)
		if is_instance_valid(bone[0]): bone[0].set_bone_pose_rotation(bone[1],bone[2]*Quaternion(Vector3.RIGHT,flex))
	if (landed_at >= 0 and age-landed_at > .96) or age > 5.5: sleeping = true
