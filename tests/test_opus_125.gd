extends GutTest
## O125 (docs/opus/O125.md): the title card, Continue and Rename after a torn profile,
## with a good, a stale (one planet behind) or no usable profile backup. Fixture: a real
## Verdance -> Ochre campaign in profile 2 (SaveManager.save_game, Homeward.travel_to_planet);
## profile 1 is the active profile when the title reads or renames profile 2.
## Base 6762a034: a missing or wrong-typed profile.save hid a good backup from all three, and a
## rename then wrote a one-world profile (missing) or rotated the wrong-typed file over the
## only good backup (wrong-typed). O012 part 1 fixes those; the unreadable-only cases need
## the O125 rename guard (a rename must never write over copies that do not read).

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const P := 2
const Q := 1

var _state: Dictionary
var _previous: Array
var _current: PackedByteArray
var _stale: PackedByteArray


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_125_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2, 3]:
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


func _activate(n: int) -> void:
	SaveManager.finish_write()
	SaveManager.set_profile(n)
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	GameState.new_game()


func _pfile() -> String:
	return ProfileSlots.profile_file(P)


## Profile 2: Verdance (heirloom 3, profile image STALE) -> Ochre (heirloom 5, image CURRENT).
func _campaign() -> void:
	_activate(P)
	CradleMode.profile["name"] = "Pilot"
	(CradleMode.profile["heirlooms"] as Dictionary)["o125"] = 3
	GameState.add_currency("parts", BigNum.from_float(37.25))
	GameState.stats["time_played"] = 3600.0
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	_stale = FileAccess.get_file_as_bytes(_pfile())
	assert_true(Homeward.travel_to_planet(1, null))
	GameState.add_currency("cubes", BigNum.from_float(12.0))
	GameState.stats["time_played"] = 1800.0
	(CradleMode.profile["heirlooms"] as Dictionary)["o125"] = 5
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	_current = FileAccess.get_file_as_bytes(_pfile())
	assert_eq((SaveManager.read_dict(_pfile()).get("worlds", []) as Array).size(), 2)


func _put(path: String, bytes: PackedByteArray) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_buffer(bytes)


## Rebuild profile 2's profile copies. main: missing | shape | garbage | tmp_junk ; bak: current | stale | missing | damaged
func _tear(main: String, bak: String) -> void:
	SaveManager.finish_write()
	var p := _pfile()
	for ext: String in ["", ".tmp", ".bak", ".broken"]:
		DirAccess.remove_absolute(p + ext)
	match main:
		"shape":
			var f := FileAccess.open_compressed(p, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
			f.store_string(JSON.stringify({"version": 1, "name": "Pilot", "worlds": 3, "current": "x"}))
		"garbage":
			_put(p, "not a profile, not zstd either".to_utf8_buffer())
		"tmp_junk":  # a .tmp left by a cut write. Not a truncated copy of _current: Godot 4.7.2 can read a
			# truncated ZSTD file back whole from a freed buffer of the same bytes (tools/opus/o125/torn_read_probe.gd)
			_put(p + ".tmp", "half a profile".to_utf8_buffer())
	match bak:
		"current": _put(p + ".bak", _current)
		"stale": _put(p + ".bak", _stale)
		"damaged": _put(p + ".bak", "torn".to_utf8_buffer())


func _card(s: Dictionary) -> Array:
	return [int(s["worlds"]), str(s["world"]), float(s.get("cubes", 0.0)), float(s.get("parts", 0.0)), float(s["time_s"])]


## What Continue loads, and the Continue line's numbers from the same reads.
func _continue() -> Dictionary:
	_activate(P)
	var saved := CradleMode.read_continue_save()
	var card := _card(ProfileSlots.summary_from(CradleMode.profile, saved, P))
	assert_true(not saved.is_empty() and SaveManager.load_game(), "Continue loads")
	return {"card": card, "worlds": CradleMode.worlds().size(), "world": CradleMode.world_name(),
		"heirloom": int((CradleMode.profile["heirlooms"] as Dictionary).get("o125", 0)), "name": str(CradleMode.profile.get("name", ""))}


func _profile_bytes() -> Dictionary:
	var out := {}
	for nm: String in DirAccess.get_files_at(SaveManager.profile_dir(P)):
		out[nm] = FileAccess.get_file_as_bytes(SaveManager.profile_dir(P).path_join(nm))
	return out


func test_the_title_card_shows_what_continue_loads(c: Array = use_parameters([
		["missing", "current", 2], ["shape", "current", 2], ["garbage", "current", 2],
		["missing", "stale", 1], ["garbage", "stale", 1], ["tmp_junk", "stale", 1]])) -> void:
	_campaign()
	_tear(c[0], c[1])
	_activate(Q)
	var title := _card(ProfileSlots.summary(P))
	var cont := _continue()
	assert_eq(title, cont["card"], "the title card and Continue read the same profile")
	assert_eq(cont["worlds"], c[2], "every world in the newest readable profile copy")
	assert_eq(title[0], c[2])
	assert_eq(cont["heirloom"], 5 if c[1] == "current" else 3, "heirlooms of that copy")


func test_a_rename_from_another_profile_keeps_every_world(c: Array = use_parameters([
		["missing", "current"], ["shape", "current"], ["garbage", "current"], ["tmp_junk", "current"]])) -> void:
	_campaign()
	_tear(c[0], c[1])
	_activate(Q)
	assert_true(ProfileSlots.rename(P, "Renamed"))
	var raw := SaveManager.read_dict(_pfile())
	assert_true(raw.get("worlds") is Array and (raw["worlds"] as Array).size() == 2, "the renamed file keeps Ochre")
	assert_true(raw.has("locker") and raw.has(CradleMode.CampaignParts.KEY), "the locker and the Parts receipt stay")
	var cont := _continue()
	assert_eq(cont["worlds"], 2)
	assert_eq(cont["world"], "Ochre")
	assert_eq(cont["heirloom"], 5)
	assert_eq(cont["name"], "Renamed")


func test_a_rename_of_the_active_profile_keeps_every_world(c: Array = use_parameters([
		["missing", "current"], ["shape", "current"]])) -> void:
	_campaign()
	_tear(c[0], c[1])
	_activate(P)
	assert_true(ProfileSlots.rename(P, "Renamed"))
	var cont := _continue()
	assert_eq(cont["worlds"], 2, "the good backup was not replaced by a blank profile")
	assert_eq(cont["heirloom"], 5)
	assert_eq(cont["name"], "Renamed")


func test_a_rename_after_a_stale_recovery_changes_only_the_name() -> void:
	_campaign()
	_tear("missing", "stale")
	var slots := {}
	for nm: String in DirAccess.get_files_at(SaveManager.profile_dir(P)):
		if nm.begins_with("slot_"):
			slots[nm] = FileAccess.get_file_as_bytes(SaveManager.profile_dir(P).path_join(nm))
	_activate(Q)
	assert_true(ProfileSlots.rename(P, "Renamed"))
	var cont := _continue()
	assert_eq(cont["worlds"], 1, "the stale copy is all there was")
	assert_eq(cont["heirloom"], 3, "with its heirlooms, not a blank profile's")
	assert_eq(cont["name"], "Renamed")
	for nm: String in slots:  # the orphaned Ochre slot is still there for an explicit recovery
		assert_eq(FileAccess.get_file_as_bytes(SaveManager.profile_dir(P).path_join(nm)), slots[nm], nm + " untouched")


func test_a_rename_never_writes_over_copies_that_do_not_read(c: Array = use_parameters([
		["garbage", "damaged", false], ["shape", "missing", false], ["tmp_junk", "missing", false], ["missing", "damaged", false],
		["garbage", "damaged", true], ["shape", "missing", true]])) -> void:
	_campaign()
	_tear(c[0], c[1])
	_activate(P if c[2] else Q)
	var before := _profile_bytes()
	assert_false(ProfileSlots.rename(P, "Renamed"), "nothing to rename: no profile copy reads")
	SaveManager.finish_write()
	assert_eq(_profile_bytes(), before, "every file kept byte for byte for a later recovery")


func test_a_new_empty_profile_can_still_be_named() -> void:
	_activate(Q)
	assert_true(ProfileSlots.rename(3, "Fresh"))
	assert_eq(ProfileSlots.summary(3)["name"], "Fresh")
