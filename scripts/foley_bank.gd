extends RefCounted
## Original, nonmusical broadband Foley. Contact, grit and cloth use filtered
## deterministic noise, never pitched oscillators, notes or musical patterns.
## All PCM is built once and shared across split-screen worlds and voices.
const RATE := 24000
const VARIANTS := 4
const SURFACES := ["wood","grass","snow","rock"]
static var cache: Dictionary = {}

static func prepare() -> void:
	for surface in SURFACES:
		for prefix in ["step_","land_","body_"]:
			for variant in VARIANTS: sample(prefix+surface,variant)
	for kind in ["jump","mechanism"]:
		for variant in VARIANTS: sample(kind,variant)

static func sample(kind: String,variant: int) -> AudioStreamWAV:
	var key:=kind+str(posmod(variant,VARIANTS))
	if not cache.has(key): cache[key]=render(kind,posmod(variant,VARIANTS))
	return cache[key]

static func render(kind: String,variant: int) -> AudioStreamWAV:
	var surface:=kind.get_slice("_",1)
	if surface not in SURFACES: surface="grass"
	var step:=kind.begins_with("step_")
	var landing:=kind.begins_with("land_")
	var body:=kind.begins_with("body_")
	var mechanism:=kind=="mechanism"
	var duration:=.34 if step else .55 if landing else .85 if body else .30 if mechanism else .36
	if surface=="snow" and step: duration=.44
	var random:=RandomNumberGenerator.new()
	random.seed=abs(kind.hash())+variant*719+19631
	var count:=int(duration*RATE)
	var values:=PackedFloat32Array(); values.resize(count)
	var low:=0.0; var mid:=0.0; var dull:=0.0; var dc:=0.0
	var grains:=0.0
	var peak:=0.0
	var weight:=1.0 if step else 1.6 if landing else 2.6 if body else .1
	var low_alpha:=1-exp(-TAU*(145.0 if surface=="wood" else 210.0)/RATE)
	var mid_alpha:=1-exp(-TAU*(1100.0 if surface=="snow" else 1800.0)/RATE)
	var toe_at:=.075+random.randf_range(-.014,.016)
	for i in count:
		var t:=float(i)/RATE
		var noise:=random.randf_range(-1,1)
		low+=low_alpha*(noise-low)
		mid+=mid_alpha*(noise-mid)
		dull+=.013*(noise-dull)
		if i%96==0: grains=random.randf_range(.15,1.0)
		var heel:=exp(-t*(24 if step else 15))
		var toe:=exp(-maxf(0,t-toe_at)*30)*smoothstep(toe_at,toe_at+.008,t)
		var contact:=(low-dull*.5)*weight*(heel+toe*.55)*3.0
		var friction:=smoothstep(.025,.065,t)*exp(-maxf(0,t-.065)*12)*grains
		var grit:=(noise-mid)*friction
		var texture:=0.0
		match surface:
			"wood": texture=(mid-low)*(heel*.65+toe*.85)+grit*.08
			"rock": texture=(noise-mid)*(exp(-t*150)*.7+toe*.3)+(mid-low)*heel*.7
			"grass": texture=(mid-low)*friction*.9+grit*.18
			"snow": texture=(noise-low)*friction*.7+(mid-low)*toe*.7
		var cloth:=(mid-low)*smoothstep(.04,.09,t)*exp(-maxf(0,t-.09)*9)*.2
		var value:=contact+texture+cloth
		if body:
			# Broad hip/shoulder contacts separated by a brief fabric scrape.
			var shoulder:=smoothstep(.15,.16,t)*exp(-maxf(0,t-.16)*14)
			value+=(low-dull*.35)*shoulder*4.0+(mid-low)*shoulder*.7
		elif kind=="jump":
			value=(mid-low)*smoothstep(0,.04,t)*exp(-t*13)*1.1+(low-dull)*exp(-t*45)*1.2
		elif mechanism:
			var action:=exp(-maxf(0,t-.025)*190)*smoothstep(.025,.026,t)
			action+=exp(-maxf(0,t-.105)*130)*smoothstep(.105,.106,t)*.6
			action+=exp(-maxf(0,t-.172)*160)*smoothstep(.172,.173,t)*.25
			value=(noise-low)*action*.9+(mid-low)*exp(-t*16)*.06
		# Remove DC, soften the edges, and retain dynamics without clipping.
		dc+=.005*(value-dc)
		value=(value-dc)*smoothstep(0,.002,t)*(1-smoothstep(duration-.045,duration,t))
		values[i]=value
		peak=maxf(peak,absf(value))
	var data:=PackedByteArray(); data.resize(count*2)
	var gain:=.78/maxf(peak,.001)
	for i in count: data.encode_s16(i*2,roundi(values[i]*gain*32767))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS; stream.mix_rate=RATE; stream.data=data
	return stream
