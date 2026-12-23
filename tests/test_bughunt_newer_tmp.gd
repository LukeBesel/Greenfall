extends GutTest
## Bug hunt, 23 Dec: a save whose last rename is refused (the slot file held open by a virus scanner
## or a sync client on Windows, or the game killed just before the rename) leaves the new save,
## whole and checked, as slot_N.save.tmp beside the older slot_N.save. Continue loaded the older
## file and the next save wrote over the newer one.

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "bughunt_tmp_test"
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
	GameState.flags["bughunt_tmp_test"] = "kept"
	var filler: Array = []
	for i: int in 4000:
		filler.append("%d:%d" % [i, hash(i)])
	GameState.world["filler"] = filler


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()



func _leave_newer_tmp() -> void:
	_play(100.0)
	assert_true(SaveManager.save_game(false))
	_play(250.0)
	# What write_dict leaves when the two renames are refused: the new save under its temp name.
	var d: Dictionary = GameState.to_dict()
	var side: String = SaveManager.slot_path() + ".side"
	assert_true(SaveManager.write_dict(side, d))
	assert_eq(DirAccess.rename_absolute(side, SaveManager.slot_path() + ".tmp"), OK)
	GameState.new_game()


func test_a_whole_newer_temp_file_is_the_save_that_loads() -> void:
	_leave_newer_tmp()
	assert_almost_eq(BigNum.from_serialized(SaveManager.read_world(SaveManager.slot_path())["currencies"]["cubes"]).to_float(), 250.0, 0.01,
		"the title shows the newest game")
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 250.0, 0.01, "Continue loads the newest game")
	assert_eq(SaveManager.damage_notice, "", "nothing was damaged")
	assert_almost_eq(BigNum.from_serialized(SaveManager.read_dict(SaveManager.slot_path() + SaveManager.BACKUP_EXT)["currencies"]["cubes"]).to_float(), 100.0, 0.01,
		"the save before it is the backup")
	GameState.add_currency("cubes", BigNum.from_float(1.0))
	assert_true(SaveManager.save_game(false))
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 251.0, 0.01)


func test_an_older_temp_file_is_left_alone() -> void:
	_play(100.0)
	var old: Dictionary = GameState.to_dict()
	var side: String = SaveManager.slot_path() + ".side"
	assert_true(SaveManager.write_dict(side, old))
	_play(250.0)
	assert_true(SaveManager.save_game(false))
	assert_eq(DirAccess.rename_absolute(side, SaveManager.slot_path() + ".tmp"), OK)
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 250.0, 0.01, "a stale temp file never replaces a newer save")
