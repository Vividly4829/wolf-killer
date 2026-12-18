extends SceneTree
const Progress=preload("res://scripts/progress_store.gd")
const Catalog=preload("res://scripts/weapon_catalog.gd")
var failures:=0
var paths: Array[String]=[]
func _initialize() -> void: call_deferred("run")
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok: failures+=1
func freeze(game: Node) -> void:
	game.set_process(false); game.player.set_physics_process(false); game.coop.set_process(false)
	game.campaign.set_process(false); game.supernatural.set_process(false); game.rituals.set_process(false)
	for actor in game.wolves+game.nodes_in_group("wildlife")+game.nodes_in_group("campaign_threats"): actor.set_physics_process(false)
func seed_inventory(game: Node,inventory: Array=[0,9,35,9,1,37]) -> void:
	game.progress.owned.assign(inventory); game.progress.stowed.clear()
	game.current_slot=0; game.current_weapon=inventory[0]
	game._replenish_ammunition(); game.weapon_loss_applied=false
	game.health=100; game.progress.money=5000; game.set_mode("playing")
	game._equip_slot(inventory.size()-1)
func check_backup(game: Node) -> void:
	for suffix in ["",".bak"]:
		var config:=ConfigFile.new()
		check(config.load(game.progress.save_path+suffix)==OK and config.get_value("progress","owned",[])==game.progress.owned and config.get_value("progress","stowed",[])==game.progress.stowed,"post-death inventory sealed in primary/recovery save "+suffix)
func run() -> void:
	AudioServer.set_bus_mute(0,true)
	create_timer(240).timeout.connect(func(): print("FAIL weapon death timeout"); quit(2))
	check(Catalog.WEAPONS[35].magazine==8 and Catalog.WEAPONS[35].reserve==25 and Catalog.full_magazines()[35]==8 and Catalog.full_reserves()[35]==25,"flamethrower clip and reserves use integer thirds8/25 everywhere")
	check(Catalog.weapon(35).damage==48 and Catalog.weapon(35).interval==.2 and Catalog.weapon(35).range==10,"flamethrower damage, cadence and range are unchanged")
	for count in range(1,10):
		var inventory: Array=range(count)
		var kept: Array=Progress.surviving_weapon_slots(inventory)
		check(kept.size()==maxi(1,floori(count/2.0)) and kept[0]==0,"odd/even weapon loss rounds up and protects starter: %d copies"%count)
	check(Progress.surviving_weapon_slots([])==[-1] and Progress.surviving_weapon_slots([15])==[-1],"empty or starterless legacy inventory receives one starter")
	var first=preload("res://scripts/main.gd").new()
	first.progress.save_path="user://weapon_death_solo_%d.cfg"%OS.get_process_id(); paths.append(first.progress.save_path)
	first.progress.transient=true; root.add_child(first); first.start_run(); freeze(first)
	seed_inventory(first)
	first.progress.stowed.assign([9,37])
	first.copy_magazines[0].loaded=0; first.ammo[0]=0; first.reserve_ammo[0]=0
	first.copy_magazines[1]={"loaded":4,"secondary":0}; first.copy_magazines[2].loaded=5
	first.reserve_ammo[9]=13; first.lemat_shot_reserve=7; first.reserve_ammo[35]=19
	first.progress.transient=false # This unique QA path alone exercises disk recovery.
	first._apply_health_damage(100000)
	check(first.progress.owned==[0,9,35] and first.progress.stowed==[9],"solo death halves all carried/stored copies and removes orphaned storage entries")
	check(first.copy_magazines.size()==3 and first.copy_magazines[1].loaded==4 and first.copy_magazines[1].secondary==0 and first.copy_magazines[2].loaded==5,"surviving copy magazines retain their exact ammunition")
	check(first.reserve_ammo[9]==6 and first.lemat_shot_reserve==3 and first.reserve_ammo[35]==19 and first.ammo[37]==0 and first.reserve_ammo[37]==0,"lost copies take proportional reserves, including LeMat secondary ammo")
	check(first.current_weapon==0 and first.current_slot==0 and first.current_ammo()==1 and not first.lemat_secondary and first.reload_left==0,"removed equipped weapon falls back to an unstowed usable starter")
	check_backup(first)
	first.lose_half_weapons_on_death(); first._apply_health_damage(100000)
	check(first.progress.owned==[0,9,35],"duplicate death handling does not remove more weapons")
	first.paid_revive()
	check(first.health==10 and first.progress.money==4000 and first.progress.owned==[0,9,35] and first.reserve_ammo[35]==19 and first.copy_magazines[2].loaded==5,"solo paid revive preserves survivors and ammunition without another penalty/refill")
	first._apply_health_damage(100000)
	check(first.progress.owned==[0],"death after resurrection halves the remaining three weapons again")
	seed_inventory(first); first._apply_health_damage(100000); first.start_run(); freeze(first)
	check(first.progress.owned==[0,9,35] and first.progress.money==5000,"new run keeps credits and death survivors without a second inventory wipe")
	first.progress.transient=true
	var session=preload("res://scripts/split_session.gd").new()
	session.secondary_save_path="user://weapon_death_split_%d.cfg"%OS.get_process_id(); paths.append(session.secondary_save_path)
	root.add_child(session); await session.launch(first,2)
	var host=session.games[0]; var guest=session.games[1]
	for game in session.games: game.progress.transient=true; freeze(game); seed_inventory(game)
	guest._apply_health_damage(100000)
	check(guest.progress.owned==[0,9,35] and host.progress.owned.size()==6,"split guest death charges only that hunter")
	host.coop.receive_local("report_down",[host.coop.generation,guest.coop.revive_revision],2)
	check(guest.progress.owned.size()==3,"duplicate authoritative down report cannot halve guest twice")
	guest.paid_revive()
	check(guest.progress.owned.size()==3 and guest.health==10 and host.coop.avatars[2].weapon_index==0,"split paid revival preserves inventory and synchronizes survivor weapon")
	guest.coop.weapon_death_loss(guest.coop.generation,guest.coop.revive_revision-1)
	check(guest.progress.owned.size()==3,"old-life loss RPC cannot charge a revived hunter")
	var point: Vector3=host.world.exterior_rally_point
	host.player.position=point; guest.player.position=point+Vector3(1,0,0); host.coop.avatars[2].position=guest.player.position
	guest._apply_health_damage(100000)
	check(guest.progress.owned==[0] and host.coop.revive_teammate(1,2) and guest.health==10,"guest can be rescued after a paid revive")
	check(guest.progress.owned==[0,9,35] and guest.progress.money==4000,"teammate rescue restores guest gear without undoing a prior paid loss")
	seed_inventory(guest,[0,1,2,3]); host.coop.avatars[2].health=100
	host.progress.stowed.assign([9])
	host.ammo[37]=1
	host.reserve_ammo[37]=3
	host.copy_magazines[3].loaded=2
	host.lemat_shot_reserve=2
	host.rituals.boons={"wolf":4}
	host.progress.transient=false
	host._apply_health_damage(100000)
	check(host.progress.owned==[0,9,35] and guest.progress.owned==[0,1,2,3],"split host death uses the same per-hunter penalty")
	host.coop.avatars[2].position=host.player.position+Vector3(1,0,0); guest.player.position=host.coop.avatars[2].position
	check(host.coop.revive_teammate(2,1) and host.progress.owned==[0,9,35,9,1,37],"guest rescue restores host weapons including duplicates")
	check(host.progress.stowed==[9] and host.current_weapon==37 and host.current_slot==5 and host.copy_magazines[3].loaded==2 and host.ammo[37]==1 and host.reserve_ammo[37]==3 and host.lemat_shot_reserve==2,"stored weapons, equipped copy, magazines and reserves restored exactly")
	check(host.progress.money==5000 and host.rituals.boons=={"wolf":2},"only powers are halved on teammate rescue")
	check_backup(host)
	host.progress.transient=true
	for game in session.games: game.coop.leave(); set_multiplayer(null,game.get_path())
	session.queue_free(); await process_frame; await process_frame
	for path in paths:
		for suffix in ["",".bak",".tmp"]:
			if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("WEAPON_DEATH failures=",failures); quit(1 if failures else 0)
