extends Node
const Catalog = preload("res://scripts/campaign_catalog.gd")
const Item = preload("res://scripts/mission_item.gd")
const Threat = preload("res://scripts/campaign_threat.gd")
var game: Node3D
var rng := RandomNumberGenerator.new()
var job: Dictionary = {}
var done: Dictionary = {}
var items: Array[Node3D] = []
var next_id := 1
var running := false
var finished := false
var elapsed := 0.0
var event := "none"
var last_event := "none"
var event_at := 90.0
var warned := false
var event_started := false
var defense := preload("res://scripts/island_defense.gd").new()
var approach := preload("res://scripts/wave_approach.gd").new()
var event_origin := Vector3.ZERO
var fever := false
var weather_effect := ""
var wind := Vector3.ZERO
var repair_timer := 0.0
var shots := 0
var last_shot := Vector3.ZERO
var last_carcass := Vector3.ZERO
var pack_serial := 0
var round_wolves_spawned:=0
var selected_houses: Array[Vector3] = []
var round_revision := 0
var completion_pending := false
var rain: CPUParticles3D

func _ready() -> void: rng.randomize()
func reset() -> void:
	clear_round(); last_event="none"; finished=false; rng.randomize()
func clear_round() -> void:
	defense.reset()
	approach.reserved.clear()
	approach.slots.clear()
	running=false
	for bolt in game.nodes_in_group("enemy_bolts"): bolt.queue_free()
	for item in items:
		if is_instance_valid(item): item.queue_free()
	items.clear(); done.clear(); selected_houses.clear()
	round_revision+=1
	for threat in game.nodes_in_group("campaign_threats"): threat.queue_free()
	for wolf in game.wolves:
		if is_instance_valid(wolf): wolf.queue_free()
	game.wolves.clear()
	for corpse in game.nodes_in_group("wolf_corpses"): corpse.queue_free()
	for animal in game.nodes_in_group("wildlife"): animal.queue_free()
	for clue in game.nodes_in_group("campaign_clues"): clue.queue_free()
	fever=false; weather_effect=""; wind=Vector3.ZERO
	if is_instance_valid(rain): rain.queue_free()
	game.world.weather.set_encounter_weather("")
	completion_pending=false
func preview() -> Dictionary:
	return Catalog.wave(game.level,1+game.coop.avatars.size())
func begin() -> void:
	clear_round()
	job=preview(); running=true; finished=false; elapsed=0; shots=0; round_wolves_spawned=0
	last_carcass=Vector3.ZERO; warned=false; event_started=false
	for key in job.hunt: done["hunt_"+key]=0
	for key in job.kill: done["kill_"+key]=0
	done.sites=0; done.search=0
	game.wave_total=Catalog.total(job); game.wave_kills=0; game.pending_spawns=0
	event="none"
	if job.get("defense",false):
		defense.prepare(self)
		return
	game._spawn_wildlife()
	if game.level in [6,7,13,17,24,29]:
		for animal in game.nodes_in_group("wildlife"):
			if not animal.is_queued_for_deletion() and animal.species=="goose": place_waterbird(animal)
	var houses: Array = game.world.houses.positions.duplicate()
	# Seeded Fisher-Yates keeps a run reproducible in tests.
	for i in range(houses.size()-1,0,-1):
		var j:=rng.randi_range(0,i); var swap=houses[i]; houses[i]=houses[j]; houses[j]=swap
	for p in houses:
		var candidate:=reachable(p)
		if distant_from_hunters(candidate,25): selected_houses.append(candidate)
	if selected_houses.is_empty(): selected_houses.append(random_point(40))
	for i in int(job.sites):
		var caption := "HUNTER'S PACK" if game.level in [5,8,25] else ("FIREWOOD & FOOD" if game.level==26 else ("FIREWOOD" if game.level==13 else "SUPPLY CACHE"))
		add_item(site(i),"cache","sites",caption)
	for i in int(job.search): add_item(site(i),"search","search","SEARCH CABIN")
	var groups := 3 if game.level==4 or game.level>=20 else 2
	var pack_centers: Array[Vector3]=[]
	for i in groups:
		var count: int = int(job.wolves)/groups + (1 if i<int(job.wolves)%groups else 0)
		if count==0: continue
		var center:=encounter_point()
		if not pack_centers.is_empty():
			# Several small groups offer a choice of hunting grounds, not one mob.
			for attempt in 8:
				if pack_centers.all(func(p): return p.distance_to(center)>=40): break
				center=encounter_point()
		pack_centers.append(center)
		if count>0 and game.level>10 and game.level!=30: count=maxi(count,Catalog.pack_size(game.level,rng))
		spawn_pack(count,center,job.kill.has("wolf"))
	for i in int(job.bosses):
		spawn_wolf(approach.take(encounter_point()),true,true,100+i,true)
	for i in int(job.kill.get("bear",0)):
		var center: Vector3=approach.choose(game,rng,site(0)) if game.level==27 else encounter_point()
		var bear=spawn_threat("bear",center,true,true)
		if game.level==16:
			bear.health=210; bear.wounded=true
			var route=preload("res://scripts/animal_route.gd").plan(game.world.wolf_nav,site(0),bear.position)
			for p in route: game.gore.blood_pool(p,.12)
	for i in int(job.kill.get("troll",0)): spawn_threat("troll",encounter_point(),true,true)
	for i in int(job.kill.get("headless_horseman",0)):
		advance(spawn_threat("headless_horseman",encounter_point(),true,true))
	if int(job.raiders)>0:
		var camp:=approach.choose(game,rng,site(0))
		for i in int(job.raiders):
			spawn_threat("raider",camp+Vector3((i%3-1)*4,0,(i/3)*4),job.kill.has("raider"),true)
	if game.level==21:
		for animal in game.nodes_in_group("wildlife"):
			if animal.is_queued_for_deletion(): continue
			if game.level==21: animal.set_meta("skittish",true)
	# Optional threats can appear in any round, including the opening hunts and moons.
	# Population and quota are independent; extra animals remain valid wolf targets.
	if int(job.wolves)==0 and rng.randf()<lerpf(.10,.45,(game.level-1)/29.0):
		spawn_pack(Catalog.pack_size(game.level,rng),encounter_point(),false)
	event="none"
	if game.level!=30 and rng.randf()<Catalog.encounter_chance(game.level):
		var choices: Array=encounter_choices(game.level)
		choices.erase(last_event)
		event=choices[rng.randi_range(0,choices.size()-1)]
	game.supernatural.round_angel(false)
	last_event=event
	event_at=rng.randf_range(12,36)
	repair_timer=10
	game.show_notice("%02d / %s — %s" % [game.level,job.title,objective_text()],9)
	if job.kill.has("headless_horseman"):
		announce("Hooves thunder beneath the blood moon. Defeat the Headless Horseman! Dodge its charge.")

static func encounter_choices(level: int) -> Array:
	var choices: Array=["wolves","wolves","patrol","bear","sinterklaas","santa","zombies","crows"]
	if level>=2 and level<30: choices.append("snowmen")
	if level>=3: choices.append("pumpkins")
	if level>=4: choices.append("creepers")
	if level>=5: choices.append("gringes")
	if level>=6: choices.append_array(["werewolf","wererabbit"])
	if level>=8 and level<30: choices.append("unicorns")
	if level>=18: choices.append("armoured_polar_bears")
	if level>=20: choices.append_array(["confederates","nazis"])
	if level>10: choices.append_array(["legionaries","musketeers"])
	return choices

static func gringe_army_size(level: int,players: int) -> int:
	return mini(12,6+maxi(0,level-5)/6+maxi(0,players-1))

static func snowman_army_size(level: int,players: int) -> int:
	return mini(10,5+maxi(0,level-2)/8+maxi(0,players-1))

static func polar_bear_patrol_size(level: int,players: int) -> int:
	return 2+(1 if level>=24 else 0)+(1 if players>=3 else 0)

func encounter_point() -> Vector3:
	return approach.choose(game,rng)

func advance(actor,rally:=Vector3.INF) -> void:
	var goal: Vector3=rally if rally.is_finite() else game.world.exterior_rally_point
	var distance:=INF
	for candidate in [game.player]+game.coop.avatars.values():
		if not actor.combat_target_valid(candidate): continue
		var d: float=actor.position.distance_squared_to(candidate.position)
		if d<distance:
			distance=d
			goal=candidate.position
	actor.hear(goal)
	actor.memory_left=maxf(actor.memory_left,90.0)

func site(index: int) -> Vector3:
	return selected_houses[index%selected_houses.size()] if not selected_houses.is_empty() else random_point(30)
func place_waterbird(animal: Node3D) -> void:
	for attempt in 100:
		var shore:=random_point(70 if game.level==24 else 30)
		if shore.y>2: continue
		for direction in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var p: Vector3=shore+direction*3.0; p.y=-.1
			animal.water_home=p
			if animal.water_clear(p):
				animal.aquatic=true; animal.position=p; animal.goal=p
				return
	# The known southern cove remains a reachable fallback.
	animal.aquatic=true; animal.position=Vector3(11,-.1,35+rng.randf_range(-3,3)); animal.water_home=animal.position
func reachable(p: Vector3) -> Vector3:
	var nav=game.world.wolf_nav
	var cell: int=nav.nearest(p.x,p.z,8)
	return nav.point(cell) if cell>=0 and nav.distances[cell]>=0 else random_point(25)
func random_point(minimum: float = 30) -> Vector3:
	var nav=game.world.wolf_nav
	var fallback: Vector3=game.world.exterior_rally_point
	var best := -1.0
	for i in 180:
		var p: Vector3=nav.point(nav.reachable[rng.randi_range(0,nav.reachable.size()-1)])
		if game.world.is_safe_position(p): continue
		var distance:=p.distance_to(game.player.position)
		for avatar in game.coop.avatars.values(): distance=minf(distance,p.distance_to(avatar.position))
		if distance>best: best=distance; fallback=p
		if distance>=minimum: return p
	return fallback
func spawn_wolf(p: Vector3,boss: bool,mission: bool,pack_id: int,exact:=false) -> Node3D:
	var wolf=game.WolfScript.new()
	wolf.set_meta("campaign_pack",pack_id)
	# Any ordinary wolf can satisfy the introductory cull, including a surprise
	# arrival. Eligibility never increases the number of kills required.
	wolf.set_meta("mission",mission or (not boss and job.kill.has("wolf")))
	wolf.configure(game,game.world.wolf_nav,mini(game.level,12),rng.randi())
	game.add_child(wolf); wolf.position=p if exact else reachable(p)
	if boss: wolf.make_werewolf()
	game.wolves.append(wolf)
	return wolf
func spawn_pack(count: int,center: Vector3,mission: bool) -> void:
	pack_serial+=1
	var remaining:=maxi(0,Catalog.wolf_budget(game.level,1+game.coop.avatars.size())-round_wolves_spawned)
	if approach.slots.size()<mini(count,remaining):
		center=approach.choose(game,rng,center)
	for i in mini(count,remaining):
		spawn_wolf(approach.take(center+Vector3(rng.randf_range(-6,6),0,rng.randf_range(-6,6))),false,mission,pack_serial,true)
		round_wolves_spawned+=1
func spawn_threat(species: String,p: Vector3,mission: bool,wave:=false) -> Node3D:
	var actor: Node3D
	match species:
		"unicorn": actor=preload("res://scripts/unicorn.gd").new()
		"snowman": actor=preload("res://scripts/snowman.gd").new()
		"armoured_polar_bear": actor=preload("res://scripts/armoured_polar_bear.gd").new()
		"headless_horseman": actor=preload("res://scripts/headless_horseman.gd").new()
		"gringe": actor=preload("res://scripts/gringe.gd").new()
		"creeper": actor=preload("res://scripts/creeper_enemy.gd").new()
		"pumpkin_man": actor=preload("res://scripts/pumpkin_man.gd").new()
		"crow": actor=preload("res://scripts/crow_enemy.gd").new()
		_:
			const Seasonal = preload("res://scripts/seasonal_enemy.gd")
			actor=Seasonal.new() if species in Seasonal.SPECIES else Threat.new()
	actor.game=game; actor.species=species; actor.set_meta("mission",mission)
	game.add_child(actor); actor.position=approach.take(p) if wave else reachable(p); actor.home=actor.position
	if species=="santa" and not actor.place_in_clear_air(actor.position+Vector3.UP*13.0):
		actor.set_physics_process(false); actor.hide(); actor.queue_free()
	if species=="crow" and not actor.place_in_clear_air(actor.position):
		actor.set_physics_process(false); actor.hide(); actor.queue_free()
	return actor
func add_item(p: Vector3,kind: String,key: String,caption: String,id: int = -1) -> Node3D:
	var item=Item.new(); item.game=game; item.item_id=next_id if id<0 else id; next_id+=1
	item.kind=kind; item.key=key; item.caption=caption
	game.add_child(item); item.position=p; items.append(item)
	return item
func species_key(species: String) -> String:
	return "waterbird" if species in ["duck","goose"] and job.hunt.has("waterbird") else species
func needs_hunt(key: String) -> bool:
	return int(done.get("hunt_"+key,0))<int(job.get("hunt",{}).get(key,0))
func animal_killed(animal: Node3D,paid: bool = true) -> void:
	if not running or game.coop.client() or not paid or not animal.dead or animal.get_meta("mission_counted",false): return
	animal.set_meta("mission_counted",true)
	var species: String=animal.get("species") if animal.get("species")!=null else ("werewolf" if animal.werewolf else "wolf")
	last_carcass=animal.position
	if job.kill.has(species) and animal.get_meta("mission",false):
		done["kill_"+species]=mini(int(job.kill[species]),int(done.get("kill_"+species,0))+1)
	var key:=species_key(species)
	if needs_hunt(key):
		done["hunt_"+key]=int(done.get("hunt_"+key,0))+1
	refresh_progress()
func refresh_progress() -> void:
	game.wave_kills=0
	for n in done.values(): game.wave_kills+=int(n)
	if job_ready() and not completion_pending:
		completion_pending=true
		_complete_if_ready.call_deferred(round_revision)
func _complete_if_ready(revision: int) -> void:
	# Finish after the hit/interaction has resolved; never reward a same-frame wipe
	# or a stale callback from a restarted expedition.
	if revision!=round_revision: return
	completion_pending=false
	if job_ready() and game.is_playing(): game.complete_wave()
func job_ready() -> bool:
	return running and game.wave_kills>=game.wave_total
func objective_text() -> String:
	var data: Dictionary=job if running else preview()
	if data.get("defense",false):
		return defense.status() if running else "Defend the island / one assault"
	var parts: Array[String]=[]
	for key in data.hunt: parts.append("Hunt %s %d/%d" %[key,int(done.get("hunt_"+key,0)),data.hunt[key]])
	for key in data.kill:
		var label: String="Any wolves" if int(data.number)==4 and key=="wolf" else "Kill "+str(key).replace("_"," ")
		parts.append("%s %d/%d" %[label,int(done.get("kill_"+key,0)),data.kill[key]])
	for key in ["sites","search"]:
		if int(data[key])>0: parts.append("%s %d/%d" %[{"sites":"Find supplies","search":"Search cabins"}[key],int(done.get(key,0)),data[key]])
	return " / ".join(parts)
func target_nodes() -> Array[Node3D]:
	var targets: Array[Node3D]=[]
	if not running: return targets
	for actor in game.wolves+game.nodes_in_group("campaign_threats"):
		if is_instance_valid(actor) and not actor.is_queued_for_deletion() and not actor.dead and actor.get_meta("mission",false): targets.append(actor)
	for animal in game.nodes_in_group("wildlife"):
		if not animal.dead and not animal.is_queued_for_deletion() and needs_hunt(species_key(animal.species)): targets.append(animal)
	for item in items:
		if not item.taken: targets.append(item)
	return targets
func hunter(id: int) -> Node3D:
	if game.coop.client(): return game.player if id==peer() else game.coop.avatars.get(id)
	return game.player if id==1 else game.coop.avatars.get(id)
func peer() -> int: return game.coop.peer_id() if game.coop.active else 1
func nearby(id: int) -> Node3D:
	var actor=hunter(id)
	if not is_instance_valid(actor): return null
	var result: Node3D
	var distance:=2.8
	for item in items:
		if item.taken: continue
		var d: float=actor.position.distance_to(item.position)
		if d>=distance: continue
		var ray=PhysicsRayQueryParameters3D.create(actor.position+Vector3.UP,item.position+Vector3.UP*.4,1)
		if not game.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): continue
		distance=d; result=item
	return result
func prompt() -> String:
	if not running: return ""
	var item=nearby(peer())
	return "[ E / Y ] SEARCH "+item.caption if item else ""
func interact(id: int) -> bool:
	if not running or game.coop.client(): return false
	var actor=hunter(id)
	if not is_instance_valid(actor) or (game.health if id==1 else actor.health)<=0: return false
	var item=nearby(id)
	if not item: return false
	item.taken=true
	item.visible=false
	done[item.key]=mini(int(job.get(item.key,0)),int(done.get(item.key,0))+1)
	game.show_notice("FOUND / "+item.caption,3)
	refresh_progress()
	return true
func shot_fired(origin: Vector3) -> void:
	if not running: return
	shots+=1; last_shot=origin
	for threat in game.nodes_in_group("campaign_threats"):
		if not threat.dead and threat.position.distance_to(origin)<100: threat.hear(origin)
func _process(delta: float) -> void:
	if is_instance_valid(rain): rain.emitting=running and not game.is_player_safe()
	if not running or game.coop.client() or not game.is_playing(): return
	elapsed+=delta
	if job.get("defense",false):
		defense.tick(self,delta)
		return
	if event!="none" and not event_started:
		var armed := elapsed>=event_at or (shots>=2 and elapsed>8)
		if event in ["carcass_pack","bear_claim","scent_pack"]: armed=armed and (last_carcass!=Vector3.ZERO or elapsed>180)
		if armed and not warned: warn_event()
		elif warned and elapsed>=event_at+6: launch_event()
	repair_timer-=delta
	if repair_timer<=0: repair_timer=12; ensure_huntable()
func warn_event() -> void:
	approach.reserved.clear()
	warned=true; event_at=elapsed; event_origin=encounter_point()
	var cues={"creepers":"Green shapes creep through the trees. When they hiss, run or find solid cover.","pumpkins":"Lantern faces glow between the trees. Two pumpkin men approach; sidestep their charge.","crows":"A chorus of caws! Red-eyed crows circle overhead. Watch their wings before each dive.","sinterklaas":"Bells and boots! Sinterklaas and his Piet helpers are approaching.","santa":"Ho ho ho! A flying sleigh approaches. Watch for slow falling presents.","zombies":"Groans drift through the trees. A wave of zombies is approaching.","confederates":"Four grey-coated soldiers are moving through the woods.","nazis":"An enemy patrol is approaching. Four soldiers; find cover.","wererabbit":"Something heavy bounds through the undergrowth. Those are not ordinary rabbits.","musketeers":"Boots march in time. A line of shakos and musket barrels emerges from the trees.","legionaries":"Metal rattles beyond the trees. A line of red shields approaches.","werewolf":"A harsh, unnatural roar echoes through the trees.","wolves":"A distant howl. Something is moving beyond the trees.","carcass_pack":"Wolves are calling near the hunting grounds.","scent_pack":"Howls drift along your trail. Wolves are following the hunt.","migration":"Answering howls: the packs are moving.","crossfire":"Gunfire has drawn distant howls.","patrol":"Bootsteps and voices carry from another shore.","scout":"A returning scout whistles in the distance.","pursuit":"Shouts behind you. The camp has noticed the theft.","bear":"Heavy tracks and disturbed brush near the cabins.","bear_claim":"A low bellow carries from the carcass trail.","fog":"Mist is rolling in from the water.","rain":"Dark clouds gather. Rain is coming.","wind":"The wind is rising across the water.","fever":"A chill and a cough. You may be developing a fever."}
	cues["gringes"]="Crooked bells and marching boots! A Gringe army approaches with stolen gifts. Watch for raised arms, then dodge their swings."
	cues["unicorns"]="Rainbow manes flash through the trees. A unicorn patrol is charging! Watch for a lowered horn, then dodge sideways."
	cues["snowmen"]="Snowman army incoming! When they raise their mittens, sidestep the snowballs or duck behind cover."
	cues["armoured_polar_bears"]="%d armored bears! Watch the flanks."%polar_bear_patrol_size(game.level,1+game.coop.avatars.size())
	announce(approach.crossing+" / "+cues.get(event,"Something moves in the distance."))
	if event in ["wolves","carcass_pack","scent_pack","migration","crossfire"]:
		game.sounds.play_at("howl",event_origin,-8)
		if game.coop.active: game.coop.broadcast_voice("howl",event_origin,-8,1.0)
	# A visible clue remains at the approach; no enemy materialises beside a hunter.
	var clue:=Label3D.new(); clue.text="FRESH TRACKS" if event in ["bear","bear_claim"] else "DISTURBED GROUND"
	game.add_child(clue); clue.position=event_origin+Vector3.UP*.25; clue.font_size=24; clue.pixel_size=.006
	clue.billboard=BaseMaterial3D.BILLBOARD_ENABLED; clue.add_to_group("campaign_clues")
func announce(text: String) -> void:
	game.show_notice(text,9)
	if game.coop.active: game.coop.send_all("campaign_notice",[text])
func launch_event() -> void:
	event_started=true
	# Recheck distance after the warning in case a player approached the clue.
	var previous: String=approach.crossing
	event_origin=approach.choose(game,rng,event_origin)
	if not event_origin.is_finite(): return
	if previous!="" and previous!=approach.crossing: announce("Incoming / "+approach.crossing)
	match event:
		"unicorns":
			if game.level<8 or game.level>=30: return
			for i in (2 if game.level>=20 and game.coop.avatars.size()>=2 else 1):
				var unicorn=spawn_threat("unicorn",event_origin+Vector3(i*5,0,i*3),false,true)
				unicorn.cooldown=2.2+i*1.5; advance(unicorn)
		"snowmen":
			if game.level<2 or game.level>=30: return
			for i in snowman_army_size(game.level,1+game.coop.avatars.size()):
				var offset:=Vector3((i%3-1)*3.2,0,(i/3)*2.8)
				var snowman=spawn_threat("snowman",event_origin+offset,false,true)
				snowman.army_slot=i
				advance(snowman)
		"armoured_polar_bears":
			if game.level<18 or game.level==30: return
			var bears: Array[Node3D]=[]
			for i in polar_bear_patrol_size(game.level,1+game.coop.avatars.size()):
				var polar=spawn_threat("armoured_polar_bear",event_origin+Vector3(i*5,0,i*2),false,true)
				bears.append(polar)
				polar.cooldown=3.0+i; advance(polar)
			preload("res://scripts/armoured_polar_bear.gd").form_pack(bears)
		"gringes":
			if game.level<5: return
			pack_serial+=1
			for i in gringe_army_size(game.level,1+game.coop.avatars.size()):
				var gringe=spawn_threat("gringe",event_origin+Vector3((i%3-1)*3,0,(i/3)*3),false,true)
				gringe.army_id=pack_serial; gringe.army_slot=i; gringe.cooldown=3.5+i*.28
				advance(gringe)
		"creepers":
			if game.level<4: return
			for i in 2:
				var creeper=spawn_threat("creeper",event_origin+Vector3(i*4,0,0),false,true)
				creeper.cooldown=3.5+i*1.5
				advance(creeper)
		"pumpkins":
			if game.level<3: return
			for i in 2:
				var pumpkin=spawn_threat("pumpkin_man",event_origin+Vector3(i*4,0,0),false,true)
				pumpkin.cooldown=3.5+i*1.25
				advance(pumpkin)
		"crows":
			pack_serial+=1
			for i in mini(10,5+game.level/8+game.coop.avatars.size()):
				var bird=spawn_threat("crow",event_origin+Vector3((i%3-1)*3,0,(i/3)*3),false,true)
				bird.flock_id=pack_serial; bird.flock_slot=i; bird.flight_phase=i*1.15; bird.cooldown=3+i*.65
				advance(bird)
		"sinterklaas":
			advance(spawn_threat("sinterklaas",event_origin,false,true))
			for i in mini(5,2+game.level/10+game.coop.avatars.size()):
				var member=spawn_threat("piet",event_origin+Vector3((i%3-1)*3,0,3+(i/3)*3),false,true)
				member.flank_rank=[0,-1,1][i%3]
				advance(member)
		"santa":
			advance(spawn_threat("santa",event_origin,false,true))
		"zombies":
			for i in mini(14,4+game.level/4+game.coop.avatars.size()*2):
				var member=spawn_threat("zombie",event_origin+Vector3((i%4-1.5)*2.5,0,(i/4)*3),false,true)
				member.flank_rank=[0,-1,1][i%3]
				advance(member)
		"confederates","nazis":
			if game.level<20: return
			pack_serial+=1
			for i in 4:
				var soldier=preload("res://scripts/period_soldier.gd").new()
				soldier.game=game; soldier.species="confederate" if event=="confederates" else "nazi"
				soldier.squad=pack_serial; soldier.rank_index=i
				game.add_child(soldier); soldier.position=approach.take(event_origin+Vector3((i%2)*2.2,0,(i/2)*2.5))
				soldier.home=soldier.position; advance(soldier)
		"wererabbit":
			var rabbit=preload("res://scripts/were_rabbit.gd").new()
			rabbit.game=game; rabbit.species="wererabbit"; rabbit.position=approach.take(event_origin)
			game.add_child(rabbit)
		"musketeers":
			if game.level<=10: return
			pack_serial+=1
			for i in mini(10,5+(game.level-11)/5+game.coop.avatars.size()):
				var soldier=preload("res://scripts/musketeer.gd").new()
				soldier.game=game; soldier.species="musketeer"; soldier.squad=pack_serial; soldier.rank_index=i
				game.add_child(soldier); soldier.position=approach.take(event_origin+Vector3((i%3)*2.2,0,(i/3)*2.5))
				soldier.home=soldier.position; advance(soldier)
		"legionaries":
			if game.level<=10: return
			pack_serial+=1
			for i in mini(12,6+(game.level-11)/5+game.coop.avatars.size()):
				var soldier=preload("res://scripts/legionary.gd").new()
				soldier.game=game; soldier.species="legionary"; soldier.squad=pack_serial; soldier.rank_index=i
				game.add_child(soldier); soldier.position=approach.take(event_origin+Vector3((i%3)*1.3,0,(i/3)*1.6))
				soldier.home=soldier.position; advance(soldier)
		"werewolf":
			var beast=spawn_wolf(approach.take(event_origin),true,false,200+pack_serial,true)
			beast.join_wave(game.world.exterior_rally_point)
		"migration":
			for wolf in game.wolves: wolf.hear_pack_warning(last_shot if last_shot!=Vector3.ZERO else event_origin)
		"wolves","carcass_pack","scent_pack","crossfire":
			var before: int=game.wolves.size()
			spawn_pack(Catalog.pack_size(game.level,rng),event_origin,false)
			for wolf in game.wolves.slice(before): wolf.join_wave(game.world.exterior_rally_point)
		"patrol","scout","pursuit":
			for i in mini(6,1+game.level/7+game.coop.avatars.size()):
				var actor=spawn_threat("raider",event_origin+Vector3(i*3,0,0),false,true)
				actor.home=site(0) if event in ["scout","pursuit"] else random_point(45)
				advance(actor)
		"bear","bear_claim":
			var bear=spawn_threat("bear",event_origin,false,true)
			advance(bear)
			if game.level>=18 and rng.randf()<.5:
				for extra in (2 if game.level>=24 and rng.randf()<.5 else 1):
					advance(spawn_threat("bear",event_origin+Vector3(5+extra*4,0,3),false,true))
		"fog","rain","wind":
			weather_effect=event
			if event=="wind": wind=Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))*2
			apply_weather()
		"fever": fever=true; announce("FEVER / Stamina recovery reduced until the next completed round.")
func distant_from_hunters(p: Vector3,minimum: float) -> bool:
	for id in [1]+game.coop.avatars.keys():
		var actor=hunter(id)
		if is_instance_valid(actor) and actor.position.distance_to(p)<minimum: return false
	return true
func apply_weather() -> void:
	if is_instance_valid(rain): rain.queue_free()
	game.world.weather.set_encounter_weather(weather_effect)
func ensure_huntable() -> void:
	# Predation or spoiled meat must never make an objective impossible.
	for key in job.hunt:
		if not needs_hunt(key): continue
		var count:=0
		for a in game.nodes_in_group("wildlife"):
			if not a.dead and not a.is_queued_for_deletion() and species_key(a.species)==key: count+=1
		if count<int(job.hunt[key])-int(done.get("hunt_"+key,0))+2:
			var a=preload("res://scripts/wildlife.gd").new(); a.game=game; a.species="goose" if key=="waterbird" else key
			game.add_child(a); a.position=random_point(45)
func snapshot() -> Dictionary:
	var records: Array=[]
	for item in items: records.append({"id":item.item_id,"p":item.position,"kind":item.kind,"key":item.key,"caption":item.caption,"taken":item.taken})
	return {"defense":defense.snapshot() if job.get("defense",false) else {},"job":job,"done":done,"items":records,"running":running,"finished":finished,"fever":fever,"weather":weather_effect,"wind":wind,"wake_weather":game.world.weather.snapshot()}
func apply_snapshot(data: Dictionary) -> void:
	if data.is_empty(): return
	defense.apply_snapshot(data.get("defense",{}))
	job=data.job; done=data.done; running=data.running; finished=data.finished; fever=data.fever
	wind=data.wind
	game.world.weather.apply_snapshot(data.get("wake_weather",{}))
	if weather_effect!=data.weather: weather_effect=data.weather; apply_weather()
	var seen: Array=[]
	for record in data.items:
		seen.append(record.id)
		var item: Node3D
		for existing in items:
			if existing.item_id==record.id: item=existing; break
		if not item: item=add_item(record.p,record.kind,record.key,record.caption,record.id)
		item.position=record.p; item.taken=record.taken
	for item in items.duplicate():
		if not seen.has(item.item_id): items.erase(item); item.queue_free()
