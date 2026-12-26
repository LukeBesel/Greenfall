extends GutTest
## [ss-damage] systems/save_history.gd: a save with a flipped bit never loads as another game, and when
## the save and its backup are both gone or damaged an older dated copy loads, said in plain words.

const History := preload("res://systems/save_history.gd")
const SaveSum := preload("res://systems/save_sum.gd")

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "history_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	SaveManager.damage_notice = ""
	CradleMode.profile = CradleMode.default_profile()
	History._loaded.clear()
	History._source.clear()
	History._failed.clear()
	SaveManager._went_back.clear()
	SaveManager.build_begins(false)


func after_each() -> void:
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.damage_notice = ""
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	History._loaded.clear()
	History._source.clear()
	History._failed.clear()
	SaveManager._went_back.clear()
	SaveManager.build_begins(false)
	GameState.from_dict(_before)
	SteamService.detach()


func _raw(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


## The engine names a corrupt file or bad JSON on the console: expected here.
func _engine_errors_expected() -> void:
	for e: Variant in get_errors():
		e.handled = true


func _play(cubes: float) -> void:
	GameState.new_game()
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	var filler: Array = []
	for i: int in 3000:
		filler.append("%d:%d" % [i, hash(i)])
	GameState.world["filler"] = filler


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _zero(path: String) -> void:
	_raw(path, PackedByteArray())


# --- Checksum --------------------------------------------------------------------------------------

func test_a_flipped_bit_never_loads_another_game() -> void:
	_play(1234.0)
	var p := SaveManager.save_dir().path_join("flip.save")
	assert_true(SaveManager.write_dict(p, GameState.to_dict()))
	var whole := FileAccess.get_file_as_bytes(p)
	var truth := JSON.stringify(SaveManager.read_dict(p))
	seed(3)
	var silent := 0
	for i: int in 150:
		var b := whole.duplicate()
		var at := randi() % b.size()
		b[at] = b[at] ^ (1 << (randi() % 8))
		_raw(p, b)
		var d := SaveManager.read_dict(p)
		assert_true(d.is_empty() or JSON.stringify(d) == truth, "bit flip at byte %d loaded other numbers" % at)
		var any := SaveManager.read_dict(p, true)
		silent += int(not any.is_empty() and JSON.stringify(any) != truth)
	assert_gt(silent, 20, "the engine's own reader lets such files through: the checksum is what stops them")
	_engine_errors_expected()


func test_files_without_a_checksum_still_load() -> void:
	var d := {"version": 1.0, "flags": {"m": "old"}, "saved_unix": 5.0}
	var p := SaveManager.save_dir().path_join("old.save")
	var f := FileAccess.open_compressed(p, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_buffer(JSON.stringify(d).to_utf8_buffer())
	f.close()
	assert_eq(SaveManager.read_dict(p), d)
	# An older build read a new file and wrote it back with the key it does not know, sorted to the front.
	var back: Dictionary = JSON.parse_string(SaveSum.seal(SaveManager.json_bytes(d)).get_string_from_utf8())
	assert_true(back.has(SaveSum.KEY), "a last key older builds skip over")
	back["flags"]["m"] = "older build"
	f = FileAccess.open_compressed(p, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_buffer(JSON.stringify(back).to_utf8_buffer())
	f.close()
	assert_eq(str(SaveManager.read_dict(p).get("flags", {}).get("m", "")), "older build")
	assert_false(SaveManager.read_dict(p).has(SaveSum.KEY), "the game never sees the key")


func test_a_wrong_checksum_is_the_last_resort_not_a_new_game() -> void:
	_play(50.0)
	var b := SaveSum.seal(SaveManager.json_bytes(GameState.to_dict()))
	b[b.size() - 5] = 0x30 if b[b.size() - 5] != 0x30 else 0x31
	var f := FileAccess.open_compressed(SaveManager.slot_path(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_buffer(b)
	f.close()
	assert_true(SaveManager.read_dict(SaveManager.slot_path()).is_empty())
	GameState.new_game()
	assert_false(SaveManager.read_world(SaveManager.slot_path()).is_empty(), "the title shows it")
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 50.0, 0.01)
	assert_ne(SaveManager.damage_notice, "")
	assert_true(FileAccess.file_exists(SaveManager.slot_path() + SaveManager.BROKEN_EXT))


# --- Dated copies ----------------------------------------------------------------------------------

func test_save_and_backup_damaged_loads_the_dated_copy_and_says_so() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.load_game())
	GameState.currencies["cubes"] = BigNum.from_float(200.0)
	assert_true(SaveManager.save_game(false))  # keeps the file the session started from
	assert_true(SaveManager.save_game(false))
	assert_eq(History.copies(SaveManager.slot_path()).size(), 1)
	_zero(SaveManager.slot_path())
	_zero(SaveManager.slot_path() + SaveManager.BACKUP_EXT)
	var title := SaveManager.read_world(SaveManager.slot_path())
	assert_string_contains(SaveManager.title_damage(), "Continue loads a copy from")
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 100.0, 0.01)
	assert_almost_eq(GameState.saved_unix, float(title["saved_unix"]), 0.01, "Continue loads what the title showed")
	assert_string_contains(SaveManager.damage_notice, "ago was loaded. The damaged file is kept.")
	assert_true(FileAccess.file_exists(SaveManager.slot_path() + SaveManager.BROKEN_EXT))
	assert_true(SaveManager.save_game(false))
	assert_false(SaveManager.read_dict(SaveManager.slot_path()).is_empty())
	_engine_errors_expected()


## A damaged save with a whole backup and a whole dated copy, saved at these times (seconds ago).
func _damaged_with(backup_age: float, dated_age: float) -> void:
	var path := SaveManager.slot_path()
	SaveManager.remove_tree(SaveManager.save_dir())
	SaveManager.damage_notice = ""
	DirAccess.make_dir_recursive_absolute(History.folder(path))
	var now := Time.get_unix_time_from_system()
	for c: Array in [[path + SaveManager.BACKUP_EXT, 100.0, now - backup_age],
			[History._name(path, now - dated_age, "play"), 200.0, now - dated_age]]:
		_play(c[1])
		var d := GameState.to_dict()
		d["saved_unix"] = c[2]
		assert_true(SaveManager.write_dict(c[0], d))
	_zero(path)
	GameState.new_game()


func test_a_damaged_save_goes_on_from_the_newest_copy() -> void:
	var path := SaveManager.slot_path()
	# [age of the backup, age of the dated copy, cubes in the one to load]; below 0: a clock that was ahead
	for c: Array in [[2400.0, 60.0, 200.0], [60.0, 2400.0, 100.0], [60.0, -86400.0, 100.0]]:
		_damaged_with(c[0], c[1])
		var title := SaveManager.read_world(path)
		assert_string_contains(SaveManager.title_damage(), "Continue loads a copy from")
		assert_true(SaveManager.load_game())
		assert_almost_eq(_cubes(), c[2], 0.01, "backup %d s old, dated copy %d s" % [c[0], c[1]])
		assert_almost_eq(GameState.saved_unix, float(title["saved_unix"]), 0.01, "Continue loads what the title showed")
		assert_false(SaveManager.read_dict(path).is_empty(), "back under the save's name")
		assert_true(FileAccess.file_exists(path + SaveManager.BROKEN_EXT), "the damaged file is kept")
		if c[2] == 200.0:
			assert_false(SaveManager.read_dict(path + SaveManager.BACKUP_EXT).is_empty(), "the older backup stays")
	_engine_errors_expected()


func test_a_lost_save_comes_back_from_the_newest_copy() -> void:
	for c: Array in [[2400.0, 60.0, 200.0], [60.0, 2400.0, 100.0]]:
		_damaged_with(c[0], c[1])
		DirAccess.remove_absolute(SaveManager.slot_path())
		assert_gt(History.bring_back(SaveManager.slot_path()), 0.0)
		assert_true(SaveManager.load_game())
		assert_almost_eq(_cubes(), c[2], 0.01)


func test_a_damaged_profile_goes_on_from_the_newest_copy() -> void:
	var path := CradleMode.profile_path()
	for c: Array in [[2400.0, 60.0, 9.0], [60.0, 2400.0, 5.0]]:
		SaveManager.remove_tree(SaveManager.save_dir())
		DirAccess.make_dir_recursive_absolute(History.folder(path))
		var now := Time.get_unix_time_from_system()
		for f: Array in [[path + SaveManager.BACKUP_EXT, 5.0, now - float(c[0])], [History._name(path, now - float(c[1]), "play"), 9.0, now - float(c[1])]]:
			var d := CradleMode.default_profile()
			d["starseeds"] = f[1]
			d["saved_unix"] = f[2]
			assert_true(SaveManager.write_dict(f[0], d))
		_zero(path)
		CradleMode.load_profile()
		assert_eq(float(CradleMode.profile["starseeds"]), c[2])


func test_copies_thin_out_with_age() -> void:
	var have: Array[Dictionary] = []
	var t := 1000000000.0
	for i: int in 3 * 144:  # three days of play, a copy every ten minutes
		t += 600.0
		have.push_front({"file": str(int(t)), "stamp": t, "tag": "start" if i % 40 == 0 else "play"})
		var stay := History.keepers(have)
		have = have.filter(func(c: Dictionary) -> bool: return stay.has(c["file"]))
		assert_lte(have.size(), 9)
	var ages := have.map(func(c: Dictionary) -> float: return t - float(c["stamp"]))
	assert_eq(ages[0], 0.0)
	assert_true(ages.any(func(a: float) -> bool: return a >= 600.0 and a <= 7200.0), "one within two hours: %s" % str(ages))
	assert_true(ages.any(func(a: float) -> bool: return a > 43200.0), "one from an earlier day: %s" % str(ages))


func test_autosaves_make_a_copy_every_ten_minutes_only() -> void:
	_play(1.0)
	assert_true(SaveManager.save_game(false, true))
	SaveManager.finish_write()
	assert_true(SaveManager.save_game(false, true))
	SaveManager.finish_write()
	assert_eq(History.copies(SaveManager.slot_path()).size(), 1)
	GameState.saved_unix += History.EVERY_S
	assert_true(SaveManager.save_game(false, true))
	SaveManager.finish_write()
	assert_eq(History.copies(SaveManager.slot_path()).size(), 2)


func test_an_erased_game_has_no_copies_left() -> void:
	for how: String in ["slot", "profile", "new game"]:
		_play(9.0)
		assert_true(CradleMode.save_profile())
		assert_true(SaveManager.save_game(false, true))
		SaveManager.finish_write()
		assert_gt(History.copies(SaveManager.slot_path()).size(), 0, how)
		assert_gt(History.copies(CradleMode.profile_path()).size(), 0, how)
		var copy := FileAccess.get_file_as_bytes(History.copies(SaveManager.slot_path())[0]["file"])
		var at: String = History.copies(SaveManager.slot_path())[0]["file"]
		match how:
			"slot": SaveManager.delete_save()
			"profile": SaveManager.delete_profile(1)
			"new game": CradleMode.reset_all()
		assert_eq(History.copies(SaveManager.slot_path()).size(), 0, how)
		if how != "slot":
			assert_eq(History.copies(CradleMode.profile_path()).size(), 0, how)
		# Even a copy that would not go (held open by another program) stays dead.
		DirAccess.make_dir_recursive_absolute(at.get_base_dir())
		_raw(at, copy)
		CradleMode.load_profile()
		CradleMode.apply_current()
		assert_true(CradleMode.read_continue_save().is_empty(), how)
		assert_false(SaveManager.has_save(), how)
		SaveManager.remove_tree(SaveManager.save_dir().path_join(History.DIR))


# --- The profile -----------------------------------------------------------------------------------

func test_a_damaged_profile_never_becomes_the_backup() -> void:
	CradleMode.profile["name"] = "Mika"
	assert_true(CradleMode.save_profile())
	assert_true(CradleMode.save_profile())
	SaveManager.remove_tree(SaveManager.save_dir().path_join(History.DIR))
	_zero(CradleMode.profile_path())
	CradleMode.load_profile()
	assert_string_contains(SaveManager.damage_notice, "Your profile was damaged. A copy from")
	assert_true(CradleMode.save_profile())
	assert_eq(str(SaveManager.read_dict(CradleMode.profile_path() + SaveManager.BACKUP_EXT).get("name", "")), "Mika", "the good copy is still there")
	assert_true(FileAccess.file_exists(CradleMode.profile_path() + SaveManager.BROKEN_EXT))


func test_both_profile_files_damaged_loads_the_dated_one() -> void:
	CradleMode.profile["starseeds"] = 7.0
	assert_true(CradleMode.save_profile())
	assert_true(CradleMode.save_profile())
	_zero(CradleMode.profile_path())
	_zero(CradleMode.profile_path() + SaveManager.BACKUP_EXT)
	CradleMode.load_profile()
	assert_eq(float(CradleMode.profile["starseeds"]), 7.0)
	assert_string_contains(SaveManager.damage_notice, "Your profile was damaged. A copy from")


# --- Files that are gone, swapped or folders ------------------------------------------------------

func test_a_lost_save_comes_back_from_its_backup() -> void:
	_play(100.0)
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	DirAccess.remove_absolute(SaveManager.slot_path())
	CradleMode.load_profile()
	assert_true(SaveManager.has_save(), "nobody erased it")
	assert_string_contains(SaveManager.damage_notice, "missing")
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 100.0, 0.01)


func test_another_planets_file_is_set_aside_not_written_over() -> void:
	_play(100.0)
	GameState.orbit = {"planet_id": "verdance"}
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.load_game())
	assert_true(SaveManager.save_game(false))
	_play(999.0)
	GameState.orbit = {"planet_id": "ochre"}
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), GameState.to_dict()))
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 100.0, 0.01, "Verdance's own save")
	assert_eq(str(SaveManager.read_dict(SaveManager.slot_path() + SaveManager.BROKEN_EXT)["orbit"]["planet_id"]), "ochre")


func test_a_folder_under_the_saves_name_does_not_stop_saving() -> void:
	assert_true(CradleMode.save_profile())
	for ext: String in ["", ".tmp", SaveManager.BACKUP_EXT]:
		DirAccess.make_dir_recursive_absolute(SaveManager.slot_path() + ext + "/x")
	CradleMode.load_profile()
	_play(5.0)
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	assert_false(SaveManager.read_dict(SaveManager.slot_path()).is_empty())
	assert_false(SaveManager.read_dict(SaveManager.slot_path() + SaveManager.BACKUP_EXT).is_empty())


# --- Values no script expects ---------------------------------------------------------------------

func test_a_half_built_world_is_never_saved() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	var whole := FileAccess.get_file_as_bytes(SaveManager.slot_path())
	SaveManager.build_begins(true)
	SaveManager._half_built = true  # as build_over, without waiting for a frame that would load the older copy
	GameState.new_game()
	assert_false(SaveManager.save_game(false))
	assert_eq(FileAccess.get_file_as_bytes(SaveManager.slot_path()), whole)
	SaveManager.build_begins(false)
	assert_true(SaveManager.save_game(false))


func test_a_load_that_lost_something_keeps_the_file_and_says_so() -> void:
	_play(100.0)
	var crew := []
	for i: int in 60:
		crew.append({"name": "r%d" % i, "type": "scoopie", "tier": 1})
	GameState.orbit = {"planet_id": "verdance", "robots": {"robots": crew}}
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.load_game())
	assert_true(SaveManager.save_game(false))  # the first run of this build: an update
	assert_true(SaveManager.load_game())
	assert_true(SaveManager.save_game(false))
	assert_eq(SaveManager.damage_notice, "", "nothing lost, nothing said")
	var file := FileAccess.get_file_as_bytes(SaveManager.slot_path())
	assert_true(SaveManager.load_game())
	GameState.orbit["robots"] = {"robots": []}
	assert_false(SaveManager.save_game(false), "the copy before it is tried first")
	assert_eq(FileAccess.get_file_as_bytes(SaveManager.slot_path()), file)
	assert_true(SaveManager._half_built, "the next frame loads it")
	SaveManager.build_begins(false)
	SaveManager._went_back[SaveManager.slot_path()] = true  # it came out the same: now the game goes on
	assert_true(SaveManager.load_game())
	GameState.orbit["robots"] = {"robots": []}
	assert_true(SaveManager.save_game(false))
	assert_string_contains(SaveManager.damage_notice, "Part of your save could not be read")
	var kept := History.copies(SaveManager.slot_path()).filter(func(c: Dictionary) -> bool: return c["tag"] == "kept")
	assert_eq(kept.size(), 2, "the loaded file and the backup this save replaced")
	assert_eq((SaveManager.read_dict(kept[0]["file"])["orbit"]["robots"]["robots"] as Array).size(), 60)


## Found with a real save: an emptied bag, and an older save's hex levels in this build's shorter form.
func test_what_play_makes_smaller_is_not_a_loss() -> void:
	_play(100.0)
	var many := range(400)
	GameState.orbit = {"planet_id": "verdance", "lumi": {"bag": many}, "hex_levels": {"0": many}, "hub_worlds": {"0": many}, "robots": many}
	for i: int in 2:  # the first run of this build, then one like any other
		assert_true(SaveManager.save_game(false))
		assert_true(SaveManager.load_game())
	for k: String in ["lumi", "hex_levels", "hub_worlds"]:
		GameState.orbit[k] = {}
	assert_true(SaveManager.save_game(false))
	assert_false(SaveManager._half_built)
	assert_eq(SaveManager.damage_notice, "")


## Found in a play: the hauler sold nearly every bale on the ground before the first save, and the game said
## that part of the save could not be read. A second start would have gone back to an older copy.
func test_sold_bales_are_not_a_loss() -> void:
	_play(100.0)
	var bales := []
	for i: int in 40:
		bales.append({"cell": i, "dir": [0.7, 0.1, -0.7], "units": 12.0, "value": 5.5})
	var robot := {"name": "Ratchet-44", "type": "haulbug", "role": "haul", "tier": 0, "hub": 9, "dir": [0.7, 0.1, -0.7],
		"heading": [0.0, -1.0, 0.0], "log": {"bales": 0, "cells": 0, "hauled": 68, "junk": 0.0, "planted": 0, "watered": 0,
		"dumps": 0, "idle_s": 0.0, "refills": 0, "stall_s": 8.0, "unstuck": 1}, "efficiency": 0.0, "hopper": 0.0, "unit_rate": 0.0, "carry": bales.duplicate(true)}
	robot["manual_raw"] = {}  # Lumi's own bales on his back: they go with the load
	robot["manual_info"] = {}
	for i: int in 40:
		robot["manual_raw"][str(i)] = 80.0
		robot["manual_info"][str(i)] = {"kind": "car", "units": 12.0, "color": "8a4b2c", "parts": ["door", "wheel", "glass"]}
	GameState.orbit = {"planet_id": "verdance", "robots": {"robots": [robot], "bales": bales}}
	for i: int in 2:  # the first run of this build, then one like any other
		assert_true(SaveManager.save_game(false))
		assert_true(SaveManager.load_game())
	GameState.orbit["robots"]["bales"] = []
	GameState.orbit["robots"]["robots"][0]["carry"] = []
	GameState.orbit["robots"]["robots"][0].erase("manual_raw")
	GameState.orbit["robots"]["robots"][0].erase("manual_info")
	assert_true(SaveManager.save_game(false))
	assert_false(SaveManager._half_built, "no older copy is loaded")
	assert_eq(SaveManager.damage_notice, "")
	var was := History.weights({"orbit": {"robots": {"robots": [robot]}}})
	assert_eq(History.shrunk(was, History.weights({"orbit": {"robots": {"robots": []}}})).size(), 1, "a lost robot is still seen")


func test_a_profile_value_no_script_can_use_loads_the_copy_before_it() -> void:
	var spoil: Array[Callable] = [func(d: Dictionary) -> void: d["worlds"][0]["claimed"] = null,
		func(d: Dictionary) -> void: d["unlocked"] = {}, func(d: Dictionary) -> void: d["worlds"][0] = "text",
		func(d: Dictionary) -> void: d["homeward"] = {"drive": null}, func(d: Dictionary) -> void: d["homeward"] = {"pct": {"ochre": []}}]
	for i: int in spoil.size():
		CradleMode.profile["starseeds"] = 7.0
		assert_true(CradleMode.save_profile())
		var d := CradleMode.to_dict()
		d["starseeds"] = 9.0
		spoil[i].call(d)
		assert_true(SaveManager.write_dict(CradleMode.profile_path(), d))
		CradleMode.load_profile()
		assert_eq(float(CradleMode.profile["starseeds"]), 7.0, "case %d" % i)
	assert_engine_error_count(0, "no script stopped")


func test_an_impossible_save_time_does_not_stick() -> void:
	_play(3.0)
	var d := GameState.to_dict()
	d["saved_unix"] = 1e300
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), d))
	assert_true(SaveManager.load_game())
	assert_true(SaveManager.save_game(false))
	assert_lt(GameState.saved_unix, SaveManager.STAMP_MAX)
	assert_eq(History.copies(SaveManager.slot_path()).size(), 1, "and the file it came from is kept")
