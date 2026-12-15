extends GutTest
## [F126] The paid rocket drive against every short order of: build it, build it again, lose
## power between its two file writes, launch, launch with boarding broken off, pick a second
## destination, and Continue. Real files in an isolated profile folder (the fixture of
## tests/test_campaign_parts.gd); the game's own Homeward, CradleMode and SaveManager code.
## docs/fable/F126.md.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const EVENTS: Array[String] = ["build", "cut1", "cut2", "launch1", "broken1", "launch2", "continue", "home"]
const SPARE_CUBES: float = 31.0
const SPARE_PARTS: float = 9.0

var _state: Dictionary
var _previous: Array
var _cost: Dictionary
var _flights: int = 0          # launches that reported success in this run
var _builds: int = 0           # builds that reported success in this run
var _log: PackedStringArray = []
var _second: int = 0           # flights to a second planet, over all runs
var _returns: int = 0          # returns to Verdance, over all runs
var _recovered: int = 0        # purchases finished from the staged order after a cut


func before_all() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override, PlanetCfg.current]
	SaveManager.dev_dir = "test_fable_126_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false


func after_all() -> void:
	_wipe()
	DirAccess.remove_absolute(SaveManager.root_dir())
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	PlanetCfg.current = _previous[9]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _wipe() -> void:
	SaveManager.finish_write()
	var dir: String = SaveManager.profile_dir(1)
	if DirAccess.dir_exists_absolute(dir):
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		for d: String in DirAccess.get_directories_at(dir):
			for f: String in DirAccess.get_files_at(dir.path_join(d)):
				DirAccess.remove_absolute(dir.path_join(d).path_join(f))
			DirAccess.remove_absolute(dir.path_join(d))
		DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(SaveManager.root_dir().path_join(SaveManager.PROFILES_CFG))


func _load() -> void:
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if SaveManager.has_save():
		SaveManager.load_game()


## A new profile on Verdance, ready to leave, with the drive's price and a little over.
func _fresh() -> void:
	_wipe()
	_load()
	Homeward.hud_override = Homeward.leave_pct(0)
	_cost = Homeward.next_drive()["cost"]
	GameState.add_currency("cubes", BigNum.from_float(float(_cost.cubes) + SPARE_CUBES))
	GameState.add_currency("parts", BigNum.from_float(float(_cost.parts) + SPARE_PARTS))
	SaveManager.save_game(false)
	_flights = 0
	_builds = 0
	_log = []


func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


func _put(path: String, data: PackedByteArray) -> void:
	if data.is_empty():
		DirAccess.remove_absolute(path)
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()


## The game's launch for planet k without the scene: the map's and the pad's checks, the save
## before boarding, then boarding (which `boards` decides) and the world switch.
func _launch(k: int, boards: bool) -> bool:
	if SystemMap.launch_blocker(null, k) != "" or not Homeward.first_launch_allowed(k):
		return false
	if not SaveManager.save_game():
		return false
	if not boards:
		return false  # hop.depart_with came back false: nothing else runs
	return Homeward.travel_to_planet(k, null)


func _do(ev: String) -> void:
	_log.append(ev)
	match ev:
		"build":
			if Homeward.current_planet() == 0 and Homeward.buy_drive():
				_builds += 1
		"cut1", "cut2":
			# Power lost during the purchase: after the profile holds the order ("cut1"), or
			# after the world holds the payment too but before the profile holds the tier ("cut2").
			if Homeward.current_planet() != 0:
				return
			var world_path: String = SaveManager.slot_path()
			var profile_path: String = CradleMode.profile_path()
			var world_before: PackedByteArray = _bytes(world_path)
			var world_bak_before: PackedByteArray = _bytes(world_path + SaveManager.BACKUP_EXT)
			var ok: bool = Homeward.buy_drive()
			if not ok:
				return
			var staged: PackedByteArray = _bytes(profile_path + SaveManager.BACKUP_EXT)  # the profile with the order
			_put(profile_path, staged)
			if ev == "cut1":
				_put(world_path, world_before)
				_put(world_path + SaveManager.BACKUP_EXT, world_bak_before)
			else:
				_builds += 1  # the world file has the payment: it must count
			_load()
			if ev == "cut2" and Homeward.drive() == 5:
				_recovered += 1
		"launch1":
			if _launch(1, true):
				_flights += 1
		"broken1":
			_launch(1, false)
		"launch2":
			if _launch(2, true):
				_flights += 1
				_second += 1
		"continue":
			_load()
		"home":
			var wi: int = Homeward.world_of(0)
			if Homeward.current_planet() != 0 and wi >= 0:
				if CradleMode.switch_world(wi, null):
					_returns += 1


## What must hold after every event. "" when it does.
func _broken() -> String:
	var tier: int = Homeward.drive()
	if tier != 0 and tier != 5:
		return "drive tier %d" % tier
	if _builds > 1:
		return "%d builds paid for one tier" % _builds
	if _flights > 0 and tier < 5:
		return "a flight without the drive"
	if _flights > 0 and _builds != 1:
		return "%d flights on %d payments" % [_flights, _builds]
	if (tier == 5) != (_builds == 1):
		return "drive %d after %d paid builds" % [tier, _builds]
	if Homeward.current_planet() == 0:
		var cubes: float = GameState.get_currency("cubes").to_float()
		var parts: float = GameState.get_currency("parts").to_float()
		var want_c: float = SPARE_CUBES + (0.0 if _builds == 1 else float(_cost.cubes))
		var want_p: float = SPARE_PARTS + (0.0 if _builds == 1 else float(_cost.parts))
		if absf(cubes - want_c) > 0.001:
			return "Verdance cubes %.2f, expected %.2f" % [cubes, want_c]
		if absf(parts - want_p) > 0.001:
			return "parts %.2f, expected %.2f" % [parts, want_p]
		var ups: float = float(GameState.stats.get("drive_upgrades", 0.0))
		if int(ups) != _builds:
			return "drive_upgrades %d after %d paid builds" % [int(ups), _builds]
	return ""


func _run(seq: Array) -> String:
	_fresh()
	for ev: String in seq:
		_do(ev)
		var why: String = _broken()
		if why != "":
			return "%s after [%s]" % [why, ", ".join(_log)]
	return ""


func test_the_plain_trip_charges_once_and_flies_once() -> void:
	assert_eq(_run(["build", "launch1"]), "")
	assert_eq(_builds, 1)
	assert_eq(_flights, 1, "the flight to Ochre went")
	assert_eq(Homeward.current_planet(), 1)
	assert_eq(_run(["launch1"]), "")
	assert_eq(_flights, 0, "no drive, no flight")
	assert_eq(_run(["build", "broken1"]), "")
	assert_eq(_flights, 0, "boarding broken off: still on Verdance")
	assert_eq(Homeward.current_planet(), 0)


func test_every_order_of_four_events() -> void:
	var n: int = EVENTS.size()
	var bad: PackedStringArray = []
	var flown: int = 0
	var paid: int = 0
	var runs: int = 0
	for code: int in n * n * n * n:
		var seq: Array = [EVENTS[code % n], EVENTS[(code / n) % n], EVENTS[(code / (n * n)) % n], EVENTS[(code / (n * n * n)) % n]]
		var why: String = _run(seq)
		runs += 1
		flown += 1 if _flights > 0 else 0
		paid += _builds
		if why != "" and bad.size() < 12:
			bad.append(why)
	gut.p("[f126] %d orders of 4 events: %d paid the drive, %d flew, %d broke a rule; %d flights on to a second planet, %d returns to Verdance, %d purchases finished from a staged order" % [
		runs, paid, flown, bad.size(), _second, _returns, _recovered])
	for b: String in bad:
		gut.p("[f126]   " + b)
	assert_eq(bad.size(), 0, "one charge per tier, no flight without it, no payment lost or doubled")
	assert_gt(flown, 100, "many of the orders do fly")


func test_long_random_orders() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 126
	var bad: PackedStringArray = []
	for i: int in 300:
		var seq: Array = []
		for k: int in 9:
			seq.append(EVENTS[r.randi() % EVENTS.size()])
		var why: String = _run(seq)
		if why != "" and bad.size() < 12:
			bad.append(why)
	for b: String in bad:
		gut.p("[f126]   " + b)
	assert_eq(bad.size(), 0, "300 random orders of 9 events")


## The checker is not blind: a payment in the world file with no order and no tier in the
## profile (a state the game's write order cannot leave, made here by hand) is reported.
func test_the_rules_catch_a_payment_without_its_drive() -> void:
	_fresh()
	var profile_before: PackedByteArray = _bytes(CradleMode.profile_path())
	assert_true(Homeward.buy_drive())
	_builds += 1
	assert_eq(_broken(), "")
	_put(CradleMode.profile_path(), profile_before)
	DirAccess.remove_absolute(CradleMode.profile_path() + SaveManager.BACKUP_EXT)
	_load()
	assert_eq(Homeward.drive(), 0, "nothing in the profile says the drive was bought")
	assert_string_contains(_broken(), "drive 0 after 1 paid builds")
	_builds = 0  # and counted the other way round, the money is seen to be gone
	assert_string_contains(_broken(), "Verdance cubes")
