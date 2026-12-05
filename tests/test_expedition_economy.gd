extends SceneTree
var failures := 0
var paths: Array[String] = []
func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	print("PASS " if ok else "FAIL ", label)
	if not ok: failures += 1
func run() -> void:
	var catalog = preload("res://scripts/weapon_catalog.gd")
	check(catalog.weapon(0).price == 188, "125-credit musket now costs188, rounded up")
	check(catalog.weapon(1).price == 450, "300-credit coach gun now costs450")
	check(catalog.weapon(33).price == 1500, "1000-credit drum Luger now costs1500")
	var first = preload("res://scripts/main.gd").new()
	first.progress.save_path = "user://economy_host_%d.cfg" % OS.get_process_id()
	paths.append(first.progress.save_path)
	first.progress.money = 1900; first.progress.resume_level = 29; first.progress.save_progress()
	root.add_child(first)
	var session = preload("res://scripts/split_session.gd").new()
	session.secondary_save_path = "user://economy_guest_%d.cfg" % OS.get_process_id()
	paths.append(session.secondary_save_path)
	root.add_child(session)
	await session.launch(first, 2, true)
	var host = session.games[0]
	var guest = session.games[1]
	for game in session.games:
		game.set_process(false); game.player.set_physics_process(false)
		game.campaign.set_process(false); game.supernatural.set_process(false)
		host.health = host.maximum_health()
	host.progress.money = 1900; guest.progress.money = 2700
	host.level = 29; host.campaign.running = true
	host.campaign.job = preload("res://scripts/campaign_catalog.gd").wave(29, 2)
	host.wave_total = 1; host.wave_kills = 1; host.intermission = false
	host.complete_wave()
	check(host.progress.money > 1900 and guest.progress.money > 2700, "Ordinary wave completion rewards both wallets")
	host.set_mode("playing"); host.level = 30; host.campaign.running = true
	host.campaign.job = preload("res://scripts/campaign_catalog.gd").wave(30, 2)
	host.wave_total = 30; host.wave_kills = 30; host.intermission = false
	host.complete_wave()
	check(host.mode == "victory" and guest.mode == "victory", "Host finale reliably completes both players")
	for game in session.games:
		check(game.progress.money == 0 and game.progress.resume_level == 0, "Victory clears each wallet and checkpoint")
		var saved = preload("res://scripts/progress_store.gd").new()
		saved.save_path = game.progress.save_path; saved.load_progress()
		check(saved.money == 0 and saved.resume_level == 0, "Zero wallet persists to disk")
		var backup := ConfigFile.new()
		check(backup.load(game.progress.save_path + ".bak") == OK and int(backup.get_value("progress", "money", -1)) == 0, "Recovery backup cannot restore the finished wallet")
	guest.coop.grant_money(999, guest.coop.received_reward_serial + 1)
	host.coop.award(999)
	check(host.progress.money == 0 and guest.progress.money == 0, "Late rewards cannot refill completed-run wallets")
	host.start_run()
	host.coop.award(25)
	check(host.progress.money == 25 and guest.progress.money == 25, "New co-op expedition earns money again")
	host.coop.leave(); guest.coop.leave()
	host.set_mode("victory"); host.coop.finish_expedition_for_all()
	host.start_run(); host.coop.award(25)
	check(host.progress.money == 25, "Solo victory then restart earns rewards again")
	host.progress.money = 449
	check(not host.progress.buy(1, catalog.weapon(1).price), "Shop rejects balance below increased price")
	host.progress.money = 450
	check(host.progress.buy(1, catalog.weapon(1).price) and host.progress.money == 0, "Shop charges increased price exactly")
	host.progress.money = 333; host._apply_health_damage(10000)
	check(host.progress.money == 333, "Defeat preserves money; only full completion resets it")
	session.queue_free(); await process_frame
	for path in paths:
		for suffix in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(path + suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	print("EXPEDITION_ECONOMY failures=", failures)
	quit(1 if failures else 0)
