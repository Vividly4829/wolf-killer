extends "res://scripts/campaign_threat.gd"
## Heavy winter predator: real plate hitboxes protect its trunk, not its head or legs.
const PLATES := [
	{"p":Vector3(-.53,1.02,-.12),"size":Vector3(.13,.68,1.58)},
	{"p":Vector3(.53,1.02,-.12),"size":Vector3(.13,.68,1.58)},
	{"p":Vector3(0,1.48,-.12),"size":Vector3(.91,.13,1.58)},
	{"p":Vector3(0,.76,1.01),"size":Vector3(.72,.43,.15)}
]
const ARMOURED_HEALTH := 520.0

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
	var protected:=zone=="armor"
	var pierced:=protected and penetration>=.9
	var reduction:=.35 if pierced else .65 if protected else 0.0
	var report: Dictionary=super(amount*(1.0-reduction),point,direction,"body" if protected else zone,force,vital_bonus,maxf(.05,penetration-(.15 if pierced else .25)) if protected else penetration)
	if report.is_empty(): return report
	report.species=species
	report.armor_reduction=reduction; report.armor_penetrated=pierced
	if protected:
		report.zone="STEEL PLATE / "+("PENETRATED" if pierced else "ABSORBED")
		report.multiplier=float(report.calculated_damage)/maxf(amount,.001)
	return report

func hear(origin: Vector3) -> void:
	if dead: return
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
