extends RefCounted
static func organs(species: String) -> Array:
	if species=="creeper":
		return [
			{"id":"heart","center":Vector3(0,.91,0),"radii":Vector3(.08,.09,.08)},
			{"id":"brain","center":Vector3(0,1.54,0),"radii":Vector3.ONE*.12},
			{"id":"left lung","center":Vector3(-.10,.98,0),"radii":Vector3(.06,.12,.10)},
			{"id":"right lung","center":Vector3(.10,.98,0),"radii":Vector3(.06,.12,.10)}]
	if species=="crow":
		return [
			{"id":"heart","center":Vector3(0,.32,.10),"radii":Vector3(.045,.05,.055)},
			{"id":"brain","center":Vector3(0,.49,.32),"radii":Vector3.ONE*.055},
			{"id":"left lung","center":Vector3(-.065,.34,0),"radii":Vector3(.065,.09,.13)},
			{"id":"right lung","center":Vector3(.065,.34,0),"radii":Vector3(.065,.09,.13)}]
	var heart := Vector3(0,.82,.12)
	var brain := Vector3(0,1.38,.61)
	var heart_size := Vector3(.10,.12,.12)
	var brain_size := Vector3(.055,.06,.075)
	if species=="unicorn":
		heart=Vector3(0,1.43,.44); heart_size=Vector3(.13,.16,.18)
		brain=Vector3(0,2.25,1.12); brain_size=Vector3(.075,.085,.10)
	elif species=="moose":
		heart=Vector3(0,1.55,.44); heart_size=Vector3(.16,.18,.19)
		brain=Vector3(0,2.0,1.34); brain_size=Vector3(.09,.085,.105)
	elif species in ["bear","armoured_polar_bear"]:
		heart=Vector3(0,.92,.48); heart_size=Vector3(.15,.17,.18)
		brain=Vector3(0,1.05,1.02); brain_size=Vector3(.13,.13,.14)
	elif species in ["duck","goose"]:
		heart=Vector3(0,.25,.08); heart_size=Vector3(.055,.065,.065)
		brain=Vector3(0,.72 if species=="goose" else .46,.24); brain_size=Vector3(.065,.065,.07)
	elif species in ["rabbit","wererabbit"]:
		var k:=2.2 if species=="wererabbit" else 1.0
		heart=Vector3(0,.40,.20)*k; heart_size=Vector3(.065,.075,.08)*k
		brain=Vector3(0,.62,.45)*k; brain_size=Vector3(.05,.055,.065)*k
	elif species=="mink":
		heart=Vector3(0,.13,.06); heart_size=Vector3(.045,.045,.055)
		brain=Vector3(0,.19,.24); brain_size=Vector3(.045,.04,.05)
	return [{"id":"heart","center":heart,"radii":heart_size},{"id":"brain","center":brain,"radii":brain_size},{"id":"lungs","center":heart+Vector3(0,.045,-heart_size.z*.65),"radii":heart_size*Vector3(1.6,1.2,1.5)}]
static func trace(species: String,entry: Vector3,direction: Vector3, penetration: float = .65) -> Dictionary:
	var definitions:=organs(species)
	var torso:=Vector3(.55,.59,1.1) if species=="moose" else Vector3(.30,.32,.72) if species=="deer" else Vector3(.52,.55,1.03) if species in ["bear","armoured_polar_bear"] else Vector3(.18,.18,.33) if species in ["duck","goose"] else Vector3(.12,.12,.35)
	var center:=Vector3(0,1.55,0) if species=="moose" else Vector3(0,.82,0) if species=="deer" else Vector3(0,.9,0) if species in ["bear","armoured_polar_bear"] else Vector3(0,.24,0) if species in ["duck","goose"] else Vector3(0,.14,0)
	if species=="unicorn": torso=Vector3(.465,.55,1.10); center=Vector3(0,1.40,-.10)
	if species=="creeper": torso=Vector3(.21,.43,.19); center=Vector3(0,.84,0)
	if species=="crow": torso=Vector3(.18,.20,.36); center=Vector3(0,.30,0)
	if species in ["rabbit","wererabbit"]:
		var k:=2.2 if species=="wererabbit" else 1.0
		torso=Vector3(.36,.34,.51)*k; center=Vector3(0,.40,0)*k
	penetration=preload("res://scripts/wolf_anatomy.gd").tissue_length(entry,direction,penetration,[{"center":center,"radii":torso},{"center":definitions[1].center,"radii":definitions[1].radii*1.6}])
	var hit: Array[String] = []
	for organ in organs(species):
		if preload("res://scripts/wolf_anatomy.gd").intersect_ellipsoid(entry,direction,organ.center,organ.radii,penetration)<INF: hit.append(organ.id)
	return {"entry":entry,"end":entry+direction*penetration,"organs":hit,"zone":"BODY","species":species,"multiplier":3.0 if not hit.is_empty() else 1.0,"instant_fatal":hit.has("heart") or hit.has("brain")}
