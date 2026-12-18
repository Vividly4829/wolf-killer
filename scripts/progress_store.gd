extends RefCounted
class_name IslandProgress
const WeaponCatalog = preload("res://scripts/weapon_catalog.gd")

var transient := false
const STARTING_CREDITS := 0
const WALLET_RESET_REVISION := 1
var money: int = STARTING_CREDITS
var owned: Array[int] = [0]
var stowed: Array[int] = []
var best_level: int = 1
var total_kills: int = 0
# Resolve the default at construction, before the first load. Scripted
# SceneTrees include direct --script launches that bypass the test runner.
static var sandbox := ""
static func profile_path(requested: String) -> String:
	var tree:=Engine.get_main_loop()
	var scripted:=tree!=null and tree.get_script()!=null
	var args:=OS.get_cmdline_user_args()
	if not (scripted or "--script" in OS.get_cmdline_args() or DisplayServer.get_name()=="headless" or "--qa" in args or "--capture" in args or "--benchmark-split" in args):
		return requested
	if sandbox.is_empty():
		sandbox="user://test-runs/"+Crypto.new().generate_random_bytes(16).hex_encode()
		# Failure must leave writes inside the unavailable sandbox, never
		# fall back to the real save directory.
		if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(sandbox))!=OK:
			push_error("Cannot create isolated test profile directory")
	return sandbox.path_join(requested.replace("\\","/").get_file().validate_filename())

var save_path: String = profile_path("user://progress.cfg"):
	set(value): save_path=profile_path(value)
var last_save_ok: bool = true
var ritual_boons: Dictionary = {}
var resume_level := 0
var resume_players := 1

func load_progress() -> void:
	var config := ConfigFile.new()
	var result := config.load(save_path)
	if result != OK:
		result = config.load(save_path + ".bak")
	if result != OK:
		return
	resume_level=clampi(int(config.get_value("progress","resume_level",0)),0,30)
	resume_players=clampi(int(config.get_value("progress","resume_players",1)),1,4)
	money = clampi(int(config.get_value("progress", "money", STARTING_CREDITS)), 0, 2000000000)
	var reset_wallet := int(config.get_value("progress","wallet_reset_revision",0)) < WALLET_RESET_REVISION
	if reset_wallet: money=0
	best_level = maxi(1, int(config.get_value("progress", "best_level", 1)))
	total_kills = maxi(0, int(config.get_value("progress", "total_kills", 0)))
	owned = []
	var loaded: Variant = config.get_value("progress", "owned", [0])
	var starter_seen:=false
	if loaded is Array:
		for value in loaded:
			if not value is int:
				continue
			var index := int(value)
			if index==0 and not starter_seen:
				starter_seen=true; owned.append(0); continue
			if index >= 0 and index < WeaponCatalog.WEAPONS.size() and (not owned.has(index) or WeaponCatalog.is_gun(index)):
				owned.append(index)
	if not starter_seen: owned.push_front(0)
	stowed.clear()
	for value in config.get_value("progress","stowed",[]):
		if value is int and owned.has(value) and not stowed.has(value): stowed.append(value)
	ritual_boons.clear()
	var saved_boons: Variant = config.get_value("progress", "ritual_boons", {})
	if saved_boons is Dictionary:
		for key in saved_boons:
			if key is String and saved_boons[key] is int and saved_boons[key] > 0:
				ritual_boons[key] = clampi(saved_boons[key], 1, 100000)
	if owned.all(func(index): return stowed.has(index)): stowed.erase(0)
	if reset_wallet: save_progress()

func save_progress() -> bool:
	if transient: return true
	var config := ConfigFile.new()
	config.set_value("progress", "version", 5)
	config.set_value("progress", "ritual_boons", ritual_boons)
	config.set_value("progress","wallet_reset_revision",WALLET_RESET_REVISION)
	config.set_value("progress","resume_level",resume_level)
	config.set_value("progress","resume_players",resume_players)
	config.set_value("progress", "money", money)
	config.set_value("progress", "starter_allowance", true)
	config.set_value("progress", "owned", owned)
	config.set_value("progress", "stowed", stowed)
	config.set_value("progress", "best_level", best_level)
	config.set_value("progress", "total_kills", total_kills)
	var temporary := save_path + ".tmp"
	if config.save(temporary) != OK:
		last_save_ok = false
		return false
	var absolute := ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(absolute, absolute + ".bak")
	last_save_ok = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), absolute) == OK
	return last_save_ok

func begin_expedition(credits: int = 0) -> bool:
	money=clampi(credits,0,2000000000)
	ritual_boons.clear()
	resume_level=0
	return seal_progress()

func complete_expedition() -> bool:
	money = 0
	ritual_boons.clear()
	resume_level = 0
	return seal_progress()

func seal_progress() -> bool:
	if not save_progress(): return false
	if transient: return true
	# Recovery from a damaged primary save must not resurrect resources from an earlier run.
	var absolute := ProjectSettings.globalize_path(save_path)
	return DirAccess.copy_absolute(absolute, absolute + ".bak") == OK

static func surviving_weapon_slots(inventory: Array) -> Array[int]:
	# Copies and stored weapons count separately. Round losses up, preserving
	# one starter and then the oldest acquisitions. -1 supplies a missing starter.
	var kept: Array[int]=[inventory.find(0)]
	var count:=maxi(1,floori(inventory.size()/2.0))
	for slot in inventory.size():
		if kept.size()>=count: break
		if not kept.has(slot): kept.append(slot)
	return kept

func lose_half_weapons() -> Array[int]:
	var kept:=surviving_weapon_slots(owned)
	var survivors: Array[int]=[]
	for slot in kept: survivors.append(owned[slot] if slot>=0 else 0)
	owned=survivors
	stowed.assign(stowed.filter(func(index):return owned.has(index)))
	stowed.erase(0)
	# Corrupt-primary recovery must not bring lost equipment back.
	seal_progress()
	return kept

func earn(amount: int) -> void:
	money = mini(2000000000, money + maxi(0, amount))
	total_kills += 1
	save_progress()

func buy(index: int, cost: int) -> bool:
	if index < 0 or index >= WeaponCatalog.WEAPONS.size() or (owned.has(index) and not WeaponCatalog.is_gun(index)) or cost < 0 or money < cost:
		return false
	money -= cost
	owned.append(index)
	save_progress()
	return true
