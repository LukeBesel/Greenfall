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
