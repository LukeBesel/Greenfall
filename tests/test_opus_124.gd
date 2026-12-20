extends GutTest
## O124 (docs/opus/O124.md): a profile rolled back to an older copy while both
## campaign worlds hold newer checkpoints that paid for drive tiers. Fixtures are
## built only through real production calls (save_game, travel_to_planet,
## buy_drive); the rollback writes an older profile generation that the game
## itself wrote earlier. An independent ledger records what was paid.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const FAR := 2  # Tidewell: Mk V reaches it, Mk VI is sold there

var _state: Dictionary
var _previous: Array
## Independent ledger: what the player paid, from GameState before and after each buy_drive.
var _paid: Array = []
## Profile generations the game wrote, by name.
var _gen: Dictionary = {}


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_124_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_paid = []
	_gen = {}
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _relaunch() -> void:
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


func _continue() -> bool:
	_relaunch()
	return not CradleMode.read_continue_save().is_empty() and SaveManager.load_game()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _snap(name: String) -> void:
	SaveManager.finish_write()
	_gen[name] = SaveManager.read_dict(CradleMode.profile_path())


## Pays the next tier on the current world through Homeward.buy_drive, funded
## with a known surplus; records the debit in the independent ledger.
func _buy(k: int) -> void:
	Homeward.hud_override = Homeward.leave_pct(k)
	var nd := Homeward.next_drive()
	var cost: Dictionary = nd["cost"]
	GameState.add_currency("cubes", BigNum.from_float(float(cost.cubes) + 31.75))
	GameState.add_currency("parts", BigNum.from_float(float(cost.parts) + 9.0))
	assert_eq(Homeward.drive_blocker(), "", "tier %d can be bought on planet %d" % [int(nd.tier), k])
	assert_true(SaveManager.save_game(false))
	var before := {"cubes": _cubes(), "parts": _parts()}
	assert_true(Homeward.buy_drive())
	_paid.append({"tier": int(nd.tier), "slot": SaveManager.slot, "planet": k,
		"cubes": before.cubes - _cubes(), "parts": before.parts - _parts()})
	Homeward.hud_override = -1.0


## Verdance and Tidewell both exist (profile "old", drive 0), then Mk V is paid on
## Verdance and Mk VI on Tidewell, and Lumi flies home and saves.
## Stops after step `stop` (1..7) and returns the profile's drive at that moment.
func _build(stop := 99) -> int:
	GameState.add_currency("parts", BigNum.from_float(37.25))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(FAR, null))
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(0, null))
	assert_true(SaveManager.save_game(false))
	_snap("old")
	if stop <= 1:
		return Homeward.drive()
	_buy(0)
	_snap("d5")
	if stop <= 2:
		return Homeward.drive()
	assert_true(Homeward.travel_to_planet(FAR, null))
	if stop <= 3:
		return Homeward.drive()
	assert_true(SaveManager.save_game(false))
	_snap("d5_far")
	if stop <= 4:
		return Homeward.drive()
	_buy(FAR)
	_snap("d6")
	if stop <= 5:
		return Homeward.drive()
	assert_true(Homeward.travel_to_planet(0, null))
	if stop <= 6:
		return Homeward.drive()
	assert_true(SaveManager.save_game(false))
	_snap("final")
	return Homeward.drive()


func _world(slot: int) -> Dictionary:
	var d := SaveManager.read_world(SaveManager.slot_path(slot))
	return {"cubes": BigNum.from_serialized(d.get("currencies", {}).get("cubes")).to_float(),
		"parts": BigNum.from_serialized(d.get("currencies", {}).get("parts")).to_float(),
		"rev": int(d.get(CradleMode.CampaignParts.KEY, {}).get("rev", 0)),
		"drive_tier": d.get("stats", {}).get("drive_tier"), "drive_upgrades": d.get("stats", {}).get("drive_upgrades"),
		"token": str(d.get("flags", {}).get("drive_payment", ""))}


func _ledger() -> Dictionary:
	return {"drive": Homeward.drive(), "slot": SaveManager.slot, "planet": Homeward.current_planet(),
		"parts": _parts(), "cubes": _cubes(), "worlds": CradleMode.worlds().size(),
		"rev": int(CradleMode.profile.get(CradleMode.CampaignParts.KEY, {}).get("rev", 0)),
		"w0": _world(0), "w1": _world(1)}


## Rolls profile.save back to a generation the game wrote earlier. "replace" is a
## sync or copy that restores the older file; "backup" is the file lost with the
## older generation left as profile.save.bak (the O012 part 1 read path).
func _rollback(gen: String, how: String) -> void:
	SaveManager.finish_write()
	var path := CradleMode.profile_path()
	if how == "replace":
		assert_true(SaveManager.write_dict(path, _gen[gen]))
	else:
		assert_true(SaveManager.write_dict(path + SaveManager.BACKUP_EXT, _gen[gen]))
		DirAccess.remove_absolute(path)


## Each rollback case: (how, generation). "old" predates both drives, "d5" and
## "d5_far" predate Mk VI. Both world files are newer than each of them.
const ROLLBACKS := [["replace", "old"], ["replace", "d5"], ["replace", "d5_far"],
	["backup", "old"], ["backup", "d5"], ["backup", "d5_far"]]


func _paid_parts() -> float:
	var total := 0.0
	for r: Dictionary in _paid:
		total += float(r.parts)
	return total


func test_an_older_profile_keeps_every_drive_both_worlds_paid_for(p: Array = use_parameters(ROLLBACKS)) -> void:
	_build()
	var ref := _ledger()
	assert_eq(ref.drive, 6)
	assert_eq(_paid.size(), 2, "Mk V paid on Verdance, Mk VI on Tidewell")
	assert_almost_eq(_paid_parts(), 800.0, 0.00001)
	_rollback(str(p[1]), str(p[0]))
	assert_true(_continue())
	assert_eq(CradleMode.worlds().size(), 2, "both worlds stay listed")
	assert_eq(Homeward.drive(), 6, "%s %s: a paid drive tier is never lost" % p)
	assert_almost_eq(_parts(), float(ref.parts), 0.00001, "Parts neither refunded nor duplicated")
	var here := SaveManager.slot
	assert_almost_eq(_cubes(), float(ref.get("w%d" % here, {}).get("cubes", -1.0)), 0.00001)
	# The other world agrees.
	assert_true(Homeward.travel_to_planet(FAR if Homeward.current_planet() == 0 else 0, null))
	assert_ne(SaveManager.slot, here)
	assert_eq(Homeward.drive(), 6)
	assert_almost_eq(_parts(), float(ref.parts), 0.00001)
	assert_almost_eq(_cubes(), float(ref.get("w%d" % SaveManager.slot, {}).get("cubes", -1.0)), 0.00001)
	# No tier can be paid for a second time.
	for k: int in [0, FAR]:
		if Homeward.current_planet() != k:
			assert_true(Homeward.travel_to_planet(k, null))
		Homeward.hud_override = Homeward.leave_pct(k)
		GameState.add_currency("cubes", BigNum.from_float(2400000.0))
		GameState.add_currency("parts", BigNum.from_float(800.0))
		var parts := _parts()
		assert_false(Homeward.buy_drive(), "no second payment on planet %d" % k)
		assert_almost_eq(_parts(), parts, 0.00001)
		Homeward.hud_override = -1.0


## The game's own profile backup after every step of the build (file unreadable).
func test_a_damaged_profile_at_any_step_keeps_the_drive_and_parts(stop: int = use_parameters([1, 2, 3, 4, 5, 6, 7])) -> void:
	var drive := _build(stop)
	var ref := _ledger()
	SaveManager.finish_write()
	FileAccess.open(CradleMode.profile_path(), FileAccess.WRITE).store_string("not a save")
	assert_true(_continue())
	assert_eq(Homeward.drive(), drive)
	assert_almost_eq(_parts(), float(ref.parts), 0.00001)
	assert_eq(CradleMode.worlds().size(), 2)


## The adoption never trusts a world older than the profile, a tier that does
## not exist or a profile with no Parts receipt (a reset game).
func test_only_a_newer_checkpoint_can_restore_a_tier() -> void:
	_build()
	SaveManager.finish_write()
	# A world older than the profile that claims the Homeward drive.
	var far := SaveManager.read_world(SaveManager.slot_path(1))
	far.stats.drive_tier = 7
	far[CradleMode.CampaignParts.KEY].rev = 2
	assert_true(SaveManager.write_dict(SaveManager.slot_path(1), far))
	_rollback("d5", "replace")
	assert_true(_continue())
	assert_eq(Homeward.drive(), 5, "the stale Tidewell claim is ignored")
	# A newer checkpoint naming a tier that does not exist.
	far[CradleMode.CampaignParts.KEY].rev = 99
	far.stats.drive_tier = 9
	assert_true(SaveManager.write_dict(SaveManager.slot_path(1), far))
	var home := SaveManager.read_world(SaveManager.slot_path(0))
	home.stats.drive_tier = 5.5
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), home))
	_rollback("d5", "replace")
	assert_true(_continue())
	assert_eq(Homeward.drive(), 5)
	# A profile without a receipt adopts nothing.
	var bare: Dictionary = _gen["old"].duplicate(true)
	bare.erase(CradleMode.CampaignParts.KEY)
	far.stats.drive_tier = 6
	assert_true(SaveManager.write_dict(SaveManager.slot_path(1), far))
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), bare))
	_relaunch()
	assert_eq(Homeward.drive(), 0)
