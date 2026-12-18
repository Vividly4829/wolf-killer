extends "res://scripts/campaign_threat.gd"
## Heavy winter predator: real plate hitboxes protect its trunk, not its head or legs.
const PLATES := [
	{"p":Vector3(-.53,1.02,-.12),"size":Vector3(.13,.68,1.58)},
	{"p":Vector3(.53,1.02,-.12),"size":Vector3(.13,.68,1.58)},
	{"p":Vector3(0,1.48,-.12),"size":Vector3(.91,.13,1.58)},
	{"p":Vector3(0,.76,1.01),"size":Vector3(.72,.43,.15)}
]
const ARMOURED_HEALTH := 520.0
const PLATE_REDUCTION := .95
const PIERCED_REDUCTION := .85
const PENETRATION_THRESHOLD := .90

# Test against the same four boxes used by the physics shapes, including
# the body's fall pose. Area attacks are evaluated from their actual origin.
func plate_between(source: Vector3,destination: Vector3) -> bool:
	for plate in PLATES:
		var box:=AABB(plate.p-plate.size*.5,plate.size)
		if box.has_point(source) or box.intersects_segment(source,destination)!=null: return true
	return false

func area_reduction(source: Vector3) -> float:
	var local_source: Vector3=reaction.anatomy_transform().affine_inverse()*source
	return PIERCED_REDUCTION if plate_between(local_source,Vector3(0,.95,0)) else 0.0

func _ready() -> void:
	species="armoured_polar_bear"
	super._ready()
	scale=Vector3.ONE*1.15; max_health=ARMOURED_HEALTH; health=max_health
	warning=3.0; cooldown=2.0
	var armor:=Area3D.new(); armor.name="SteelArmor"
	armor.collision_layer=2; armor.collision_mask=0
	armor.set_meta("wolf",self); armor.set_meta("hit_zone","armor"); add_child(armor)
	for plate in PLATES:
		var hit:=CollisionShape3D.new(); var box:=BoxShape3D.new()
		box.size=plate.size; hit.shape=box; hit.position=plate.p; armor.add_child(hit)

func build_bear() -> void:
	preload("res://scripts/armoured_polar_bear_model.gd").new().build(self)

func receive_ballistic_hit(amount: float,point: Vector3,direction: Vector3,zone: String,force: float,vital_bonus: float=1,penetration: float=.65) -> Dictionary:
	var inverse: Transform3D=reaction.anatomy_transform().affine_inverse()
	var entry:=inverse*point
	var ray: Vector3=(inverse.basis*direction).normalized()
	# An overlapping torso collider can win the raycast at plate edges.
	# Only check the incoming side of the contact, never the far side.
	if zone!="armor" and not (zone=="body" and plate_between(entry-ray*.25,entry)):
		var report: Dictionary=super(amount,point,direction,zone,force,vital_bonus,penetration)
		report.species=species
		report.armor_reduction=0.0
		report.armor_penetrated=false
		return report
	# Resolve steel before anatomy. Vital damage replaces the ordinary hit
	# with a fixed value, so reducing the input to an organ trace is unsafe.
	var pierced:=penetration>=PENETRATION_THRESHOLD
	var reduction:=PIERCED_REDUCTION if pierced else PLATE_REDUCTION
	var transferred:=amount*(1.0-reduction)
	var before:=health
	damage(transferred,true)
	if not dead: hear(point-direction*4)
	return {"species":species,"zone":"STEEL PLATE / "+("PENETRATED" if pierced else "ABSORBED"),
		"entry":entry,"end":entry+ray*(.13 if pierced else .015),"organs":[],"tissue":0.0,
		"armor_reduction":reduction,"armor_penetrated":pierced,"multiplier":1.0-reduction,
		"damage":before-health,"calculated_damage":transferred,"fatal":dead,
		"instant_fatal":false,"bleed":bleeding_rate}

# Only the host plans movement. Replicas receive the resulting poses.
var pack_members: Array[Node3D]=[]

static func form_pack(members: Array[Node3D]) -> void:
	for bear in members:
		bear.pack_members=members

# Reassign the lead on the next perception tick if it falls. The survivors
# use the same approach axis so two flankers cannot pick the same side.
func intercept_goal(point: Vector3) -> Vector3:
	if pack_members.is_empty(): return super(point)
	var lead: Node3D
	var rank:=0
	for bear in pack_members:
		if not is_instance_valid(bear) or bear.is_queued_for_deletion() or bear.dead or bear.reaction.incapacitated(): continue
		if lead==null: lead=bear
		if bear==self: break
		rank+=1
	var gap:=position.distance_to(point)
	if rank==0 or gap<3.6 or gap>22 or not is_instance_valid(lead): return point
	var axis:=point-lead.position
	axis.y=0
	axis=axis.normalized()
	var offset:=axis if rank==3 else Vector3(-axis.z,0,axis.x)*(1 if rank==1 else -1)
	var cut_off:=point+offset*minf(5.0,gap*.42)
	return point if game.world.is_mob_excluded(cut_off) else cut_off

func hear(origin: Vector3) -> void:
	if dead: return
	_remember(origin)
	# Relay a position once, never a live target through walls or a safe house.
	if game.world.is_mob_excluded(origin): return
	for bear in pack_members:
		if not is_instance_valid(bear) or bear==self or bear.dead or bear.is_queued_for_deletion(): continue
		if position.distance_squared_to(bear.position)>40*40 or is_instance_valid(bear.target): continue
		bear._remember(origin)

func _remember(origin: Vector3) -> void:
	memory=origin; memory_left=24
	if not alerted:
		alerted=true; warning=3.0; bear_voice()

func apply_network_motion(speed: float) -> void:
	if dead or reaction.down>0: return
	phase+=.08
	if model.has_meta("detailed_rig"): model.get_meta("detailed_rig").update_motion(speed,phase)
	else:
		for i in legs.size(): legs[i].rotation.x=sin(phase*10+i*PI)*(.24 if speed>.05 else 0.0)

func get_identification() -> String:
	return "ARMOURED POLAR BEAR / AIM FOR HEAD, LEGS OR REAR / "+("ALERTED" if alerted else "UNAWARE")
