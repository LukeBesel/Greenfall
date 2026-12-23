extends GutTest
## Damaged save files (autoload/SaveManager.gd): a zero-byte, cut-off or scrambled save must never
## stop a script or cost the player the game: the save before it (.bak) loads instead, the title
## still shows the profile as played, and an erased game stays erased.

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "damage_test"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.profile = CradleMode.default_profile()
	ProfileSlots.dev_summaries = {}


func after_each() -> void:
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.from_dict(_before)
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _raw(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


## The engine names a corrupt file on the console (ERR_FILE_CORRUPT, a JSON parse error): expected here.
func _engine_errors_expected() -> void:
	for e: Variant in get_errors():
		e.handled = true


## A game with `cubes` cubes, big enough that half a file is not a whole compressed block.
func _play(cubes: float) -> void:
	GameState.new_game()
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.flags["damage_test"] = "kept"
	var filler: Array = []
	for i: int in 4000:
		filler.append("%d:%d" % [i, hash(i)])
	GameState.world["filler"] = filler


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _damaged(whole: PackedByteArray) -> Dictionary:
	var scrambled: PackedByteArray = whole.duplicate()
	for i: int in range(40, scrambled.size() - 40):
		scrambled[i] = scrambled[i] ^ 0x5a
	return {
		"zero bytes": PackedByteArray(),
		"plain text": "hello".to_utf8_buffer(),
		"header only": whole.slice(0, 8),
		"cut in half": whole.slice(0, whole.size() / 2),
		"scrambled": scrambled,
	}


func test_unreadable_files_read_as_empty() -> void:
	_play(4321.0)
	assert_true(SaveManager.save_game(false))
	var cases: Dictionary = _damaged(FileAccess.get_file_as_bytes(SaveManager.slot_path()))
	for nm: String in cases:
		var p: String = SaveManager.save_dir().path_join("case.save")
		_raw(p, cases[nm])
		var d: Dictionary = SaveManager.read_dict(p)
		assert_true(d.is_empty(), "%s reads as no save (got %d keys)" % [nm, d.size()])
	_engine_errors_expected()


func test_the_save_before_is_kept_as_a_backup() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	_play(200.0)
	assert_true(SaveManager.save_game(false))
	var bak: Dictionary = SaveManager.read_dict(SaveManager.slot_path() + SaveManager.BACKUP_EXT)
	assert_false(bak.is_empty(), "the first save is still on disk")
	assert_almost_eq(BigNum.from_serialized(bak["currencies"]["cubes"]).to_float(), 100.0, 0.01)
	assert_false(FileAccess.file_exists(SaveManager.slot_path() + ".tmp"), "no temp file left behind")


func test_a_damaged_save_loads_the_save_before_it() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	_play(200.0)
	assert_true(SaveManager.save_game(false))
	var cases: Dictionary = _damaged(FileAccess.get_file_as_bytes(SaveManager.slot_path()))
	var good_bak: PackedByteArray = FileAccess.get_file_as_bytes(SaveManager.slot_path() + SaveManager.BACKUP_EXT)
	for nm: String in cases:
		_raw(SaveManager.slot_path(), cases[nm])
		_raw(SaveManager.slot_path() + SaveManager.BACKUP_EXT, good_bak)
		GameState.new_game()
		assert_true(SaveManager.has_save(), nm)
		assert_true(SaveManager.load_game(), "%s: a game loads" % nm)
		assert_almost_eq(_cubes(), 100.0, 0.01, "%s: the save before the damaged one" % nm)
		assert_eq(str(GameState.flags.get("damage_test", "")), "kept", nm)
		# Playing on and saving must leave a readable save and a readable backup.
		GameState.add_currency("cubes", BigNum.from_float(5.0))
		assert_true(SaveManager.save_game(false), nm)
		assert_true(SaveManager.save_game(false), nm)
		assert_false(SaveManager.read_dict(SaveManager.slot_path()).is_empty(), "%s: the new save reads" % nm)
		assert_false(SaveManager.read_dict(SaveManager.slot_path() + SaveManager.BACKUP_EXT).is_empty(), "%s: the backup reads" % nm)
	_engine_errors_expected()


func test_a_crash_between_the_renames_loads_the_new_file() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	_play(200.0)
	assert_true(SaveManager.save_game(false))
	# The old save moved away, the new one still under its temp name.
	DirAccess.rename_absolute(SaveManager.slot_path(), SaveManager.slot_path() + ".tmp")
	GameState.new_game()
	assert_true(SaveManager.has_save())
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 200.0, 0.01)


func test_a_half_written_temp_file_changes_nothing() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	var whole: PackedByteArray = FileAccess.get_file_as_bytes(SaveManager.slot_path())
	_raw(SaveManager.slot_path() + ".tmp", whole.slice(0, whole.size() / 2))  # the game was killed mid-write
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 100.0, 0.01)
	GameState.add_currency("cubes", BigNum.from_float(1.0))
	assert_true(SaveManager.save_game(false), "the next save goes through")
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 101.0, 0.01)


func test_the_title_shows_a_damaged_profile_as_played() -> void:
	_play(100.0)
	GameState.stats["hexes_cleaned"] = 7
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	_raw(SaveManager.slot_path(), PackedByteArray())
	var sum: Dictionary = ProfileSlots.summary(1)
	assert_false(bool(sum.get("empty", true)), "PLAY on an 'empty' profile would start a new game over the backup")
	assert_false(SaveManager.read_save(SaveManager.slot_path()).is_empty(), "what the title's Continue line reads")
	_engine_errors_expected()


func test_a_damaged_profile_file_keeps_its_worlds() -> void:
	CradleMode.profile["name"] = "Mika"
	assert_true(CradleMode.save_profile())
	assert_true(CradleMode.save_profile())
	_raw(CradleMode.profile_path(), PackedByteArray())
	CradleMode.profile = {}
	CradleMode.load_profile()
	assert_eq(str(CradleMode.profile.get("name", "")), "Mika")
	_engine_errors_expected()


func test_an_erased_game_stays_erased() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	_raw(SaveManager.slot_path() + ".tmp", "left over".to_utf8_buffer())
	SaveManager.delete_save()
	assert_false(SaveManager.has_save(), "Start over / New Game: no save")
	GameState.new_game()
	assert_false(SaveManager.load_game(), "and nothing comes back from an older copy")
	assert_true(SaveManager.read_save(SaveManager.slot_path()).is_empty())
	for ext: String in ["", ".tmp", SaveManager.BACKUP_EXT]:
		assert_false(FileAccess.file_exists(SaveManager.slot_path() + ext), "no slot file '%s' left" % ext)


# --- Files that parse but are not a save the game can use ---------------------------------------

const WRONG: Array = ["text", 7.0, null, [1.0, "a"], {"a": "b"}, true, -1e300, 1e300]


## Any top-level key with a value of the wrong type: the file counts as damaged (the save before it
## loads), and no script stops half-way through a load.
func test_a_wrong_typed_key_loads_the_save_before_it() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	_play(200.0)
	var good: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var n: int = 0
	for key: String in good.keys():
		for bad: Variant in WRONG:
			var d: Dictionary = good.duplicate(true)
			d[key] = bad
			if SaveManager.well_formed(d):
				continue  # a number where a number belongs
			n += 1
			_play(100.0)
			assert_true(SaveManager.save_game(false))
			assert_true(SaveManager.write_dict(SaveManager.slot_path(), d))  # the first save is the .bak now
			GameState.new_game()
			assert_true(SaveManager.load_game(), "%s = %s: a game loads" % [key, str(bad)])
			assert_almost_eq(_cubes(), 100.0, 0.01, "%s = %s: the save before it" % [key, str(bad)])
			assert_true(SaveManager.has_save(), "and it is the save now")
			assert_true(FileAccess.file_exists(SaveManager.slot_path() + SaveManager.BROKEN_EXT), "the odd file is kept aside, not written over")
	assert_gt(n, 60, "cases tried")
	assert_engine_error_count(0, "no script stopped")


## With no older copy the load fails cleanly, and the file is still there (as .broken).
func test_a_wrong_typed_save_alone_is_set_aside() -> void:
	_play(200.0)
	var d: Dictionary = GameState.to_dict()
	d["flags"] = "text"
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), d))
	GameState.new_game()
	assert_false(SaveManager.load_game())
	assert_false(SaveManager.has_save())
	assert_false(SaveManager.read_dict(SaveManager.slot_path() + SaveManager.BROKEN_EXT).is_empty())
	assert_engine_error_count(0, "no script stopped")


## Single unusable values, every migration step: the load goes through and the rest is kept.
func test_bad_values_inside_never_stop_a_load() -> void:
	_play(200.0)
	GameState.upgrades = {"scoop_width": 3, "chest": 2}
	var good: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	for version: Variant in [null, 0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0]:
		for bad: Variant in WRONG + [[null, 0.0], [1.0, null], [1.0], []]:
			var d: Dictionary = good.duplicate(true)
			if version == null:
				d.erase("version")
			else:
				d["version"] = version
			d["currencies"]["parts"] = bad
			d["upgrades"]["chest"] = bad
			d["stats"]["distance_m"] = null  # a NaN goes into JSON as null
			GameState.from_dict(SaveManager.migrate(d))
			assert_almost_eq(_cubes(), 200.0, 0.01, "v%s, %s: cubes kept" % [str(version), str(bad)])
			assert_eq(GameState.level_of("scoop_width"), 3, "v%s, %s: the other upgrade kept" % [str(version), str(bad)])
			assert_eq(str(GameState.flags.get("damage_test", "")), "kept")
			assert_true(GameState.get_currency("parts").to_float() >= 0.0, "v%s, %s: no balance below zero" % [str(version), str(bad)])
			assert_true(GameState.stats.get("distance_m", 0.0) != null)
	assert_engine_error_count(0, "no script stopped")


## Missing keys are an old or cut-down save, not a damaged one.
func test_missing_keys_load() -> void:
	_play(200.0)
	var good: Dictionary = GameState.to_dict()
	for key: String in good.keys():
		var d: Dictionary = good.duplicate(true)
		d.erase(key)
		assert_true(SaveManager.well_formed(d), key)
		GameState.from_dict(SaveManager.migrate(d))
	assert_true(SaveManager.well_formed({}))
	GameState.from_dict(SaveManager.migrate({}))
	assert_engine_error_count(0, "no script stopped")


## A save from a newer build loads what this build knows; the newer file is kept before this
## build's next save drops what it does not know.
func test_a_newer_save_is_kept_aside() -> void:
	_play(200.0)
	var d: Dictionary = GameState.to_dict()
	d["version"] = GameState.SAVE_VERSION + 3
	d["from_the_future"] = {"moons": 4}
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), d))
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 200.0, 0.01)
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	var kept: Dictionary = SaveManager.read_dict("%s.v%d" % [SaveManager.slot_path(), GameState.SAVE_VERSION + 3])
	assert_eq(int((kept.get("from_the_future", {}) as Dictionary).get("moons", 0)), 4)
	SaveManager.delete_save()
	var left := Array(DirAccess.get_files_at(SaveManager.save_dir())).filter(func(n: String) -> bool: return not n.begins_with(SaveManager.ERASED_FILE))
	assert_eq(left.size(), 0, "erasing the game erases the copies: %s" % str(left))
	assert_gt(SaveManager.erased_at(SaveManager.save_dir(), SaveManager.slot_path().get_file()), 0.0, "and records the deletion")


## A full disk, or a file another program holds: the save fails, the save before it stays, and the
## player is told (it used to fail without a word, so hours of play could be lost).
func test_a_failed_save_tells_the_player_and_keeps_the_last_one() -> void:
	_play(4321.0)
	assert_true(SaveManager.save_game(false))
	var block := SaveManager.slot_path() + ".tmp"
	DirAccess.make_dir_absolute(block)  # nothing can be written there
	SaveManager._fail_quiet_until = 0
	watch_signals(EventBus)
	GameState.currencies["cubes"] = BigNum.from_float(9999.0)
	assert_false(SaveManager.save_game(false))
	assert_signal_emit_count(EventBus, "toast", 1)
	assert_eq(get_signal_parameters(EventBus, "toast"), [tr("The game could not be saved. Check for free disk space."), "warn"])
	SaveManager.save_game(false)
	assert_signal_emit_count(EventBus, "toast", 1, "not again at every try")
	SaveManager._fail_quiet_until = 0
	assert_true(SaveManager.save_game(false, true), "the autosave starts on its thread")
	SaveManager.finish_write()
	assert_signal_emit_count(EventBus, "toast", 2, "the autosave says so too")
	_engine_errors_expected()
	DirAccess.remove_absolute(block)
	assert_true(SaveManager.load_game())
	assert_eq(_cubes(), 4321.0, "the last good save is still there")
	assert_true(SaveManager.save_game(false), "and saving works again")


## Quit from the pause menu used to leave for the title although nothing was saved.
func test_quit_stays_when_the_save_fails() -> void:
	_play(10.0)
	assert_true(SaveManager.save_game(false))
	var block := SaveManager.slot_path() + ".tmp"
	DirAccess.make_dir_absolute(block)
	var menu := PauseMenu.new()
	add_child_autofree(menu)
	menu.open_menu()
	menu._quit_to_title()
	_engine_errors_expected()
	assert_true(menu.is_open, "still here")
	assert_false(Loader.active, "and not on the way to the title")
	assert_eq(menu._title.text, tr("The game could not be saved. Check for free disk space."))
	assert_eq(menu._quit_btn.text, tr("Quit without saving"))
	DirAccess.remove_absolute(block)
	menu.close_menu()
	menu.open_menu()
	assert_eq(menu._quit_btn.text, tr("Quit"), "opened again, it tries again")
	menu.close_menu()
	assert_true(SaveManager.save_game(false))
	assert_false(SaveManager.write_failed)
