extends GutTest
## systems/save_sum.gd: a save with a few wrong bits never loads as another game. The save before it loads
## instead and the player is told; saves from before the checksum load as they always did.

const SaveSum := preload("res://systems/save_sum.gd")

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "sum_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	SaveManager.damage_notice = ""
	CradleMode.profile = CradleMode.default_profile()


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
	GameState.from_dict(_before)
	SteamService.detach()


func _raw(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _packed(path: String, json: PackedByteArray) -> void:
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_buffer(json)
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


## `d` as a save whose contents were changed on the disk after it was written: it unpacks and parses.
func _changed(path: String, d: Dictionary) -> void:
	var b := SaveSum.seal(SaveManager.json_bytes(d))
	b[b.size() - 5] = 0x30 if b[b.size() - 5] != 0x30 else 0x31
	_packed(path, b)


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


func test_a_changed_save_loads_the_one_before_it_and_says_so() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	_play(200.0)
	assert_true(SaveManager.save_game(false))
	_play(999.0)
	_changed(SaveManager.slot_path(), GameState.to_dict())
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 100.0, 0.01, "the backup")
	assert_eq(SaveManager.damage_notice, tr("A save file was damaged, so the save before it was loaded. The damaged file is kept."))
	assert_true(FileAccess.file_exists(SaveManager.slot_path() + SaveManager.BROKEN_EXT))


func test_a_changed_profile_loads_the_one_before_it() -> void:
	CradleMode.profile["starseeds"] = 7.0
	assert_true(CradleMode.save_profile())
	CradleMode.profile["starseeds"] = 8.0
	assert_true(CradleMode.save_profile())
	CradleMode.profile["starseeds"] = 999.0
	_changed(CradleMode.profile_path(), CradleMode.to_dict())
	assert_eq(float(CradleMode.read_profile_copy(CradleMode.profile_path())["starseeds"]), 7.0)
	_changed(CradleMode.profile_path() + SaveManager.BACKUP_EXT, CradleMode.to_dict())
	assert_lt(float(CradleMode.read_profile_copy(CradleMode.profile_path())["starseeds"]), 9.0, "a dated copy comes before a damaged file")
	SaveManager.remove_tree(SaveManager.save_dir().path_join("history"))
	assert_eq(float(CradleMode.read_profile_copy(CradleMode.profile_path())["starseeds"]), 999.0, "better than losing every planet")


func test_files_without_a_checksum_still_load() -> void:
	var d := {"version": 1.0, "flags": {"m": "old"}, "saved_unix": 5.0}
	var p := SaveManager.save_dir().path_join("old.save")
	_packed(p, JSON.stringify(d).to_utf8_buffer())
	assert_eq(SaveManager.read_dict(p), d)
	# An older build read a new file and wrote it back with the key it does not know, sorted to the front.
	var back: Dictionary = JSON.parse_string(SaveSum.seal(SaveManager.json_bytes(d)).get_string_from_utf8())
	assert_true(back.has(SaveSum.KEY), "a last key older builds skip over")
	back["flags"]["m"] = "older build"
	_packed(p, JSON.stringify(back).to_utf8_buffer())
	assert_eq(str(SaveManager.read_dict(p).get("flags", {}).get("m", "")), "older build")
	assert_false(SaveManager.read_dict(p).has(SaveSum.KEY), "the game never sees the key")


func test_an_older_backup_without_a_checksum_is_still_the_way_back() -> void:
	_play(300.0)
	_packed(SaveManager.slot_path() + SaveManager.BACKUP_EXT, SaveManager.json_bytes(GameState.to_dict()))
	_play(999.0)
	_changed(SaveManager.slot_path(), GameState.to_dict())
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 300.0, 0.01)


func test_a_wrong_checksum_is_the_last_resort_not_a_new_game() -> void:
	_play(50.0)
	_changed(SaveManager.slot_path(), GameState.to_dict())
	assert_true(SaveManager.read_dict(SaveManager.slot_path()).is_empty())
	GameState.new_game()
	assert_false(SaveManager.read_world(SaveManager.slot_path()).is_empty(), "the title shows it")
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 50.0, 0.01)
	assert_ne(SaveManager.damage_notice, "")
	assert_true(FileAccess.file_exists(SaveManager.slot_path() + SaveManager.BROKEN_EXT))
	assert_false(SaveManager.read_dict(SaveManager.slot_path()).is_empty(), "whole again under its own name")
