extends GutTest
## [O126] An older damaged save (<slot>.broken, moved aside by an earlier load) must survive a
## second damaged file of the same slot. Base 6762a034: SaveManager.load_game removes the old
## .broken before moving the new unreadable file there (and O011's set_aside_cut_landing does the
## same for a cut first landing). The proposed SaveManager.set_aside keeps both. The patched
## expectation runs only when SaveManager.set_aside exists; on base the test records the loss.
## Fixture pattern from tests/test_save_damage.gd.

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "opus_126_test"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.profile = CradleMode.default_profile()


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


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(d))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _raw(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _patched() -> bool:
	for m: Dictionary in (load("res://autoload/SaveManager.gd") as Script).get_script_method_list():
		if m.name == "set_aside":
			return true
	return false


## Every file next to the slot that holds exactly these bytes.
func _holders(bytes: PackedByteArray) -> Array:
	var out: Array = []
	var dir := SaveManager.slot_path().get_base_dir()
	for nm: String in DirAccess.get_files_at(dir):
		if FileAccess.get_file_as_bytes(dir.path_join(nm)) == bytes:
			out.append(nm)
	return out


func test_a_second_unreadable_save_keeps_the_first_broken_copy() -> void:
	GameState.add_currency("cubes", BigNum.from_float(100.0))
	assert_true(SaveManager.save_game(false))
	GameState.add_currency("cubes", BigNum.from_float(5.0))
	assert_true(SaveManager.save_game(false))  # main 105, .bak 100
	var path := SaveManager.slot_path()
	var first := "O126 first damaged copy".to_utf8_buffer()
	var second := "O126 second damaged copy".to_utf8_buffer()
	_raw(path + SaveManager.BROKEN_EXT, first)  # moved aside by an earlier load
	_raw(path, second)  # the main file is damaged again
	assert_true(SaveManager.load_game(), "the backup loads")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 100.0, 0.001)
	assert_eq(_holders(second).size(), 1, "the new damaged file is kept")
	if _patched():
		assert_eq(_holders(first).size(), 1, "the older damaged copy is kept too")
		assert_eq(_holders(first), [path.get_file() + SaveManager.BROKEN_EXT])
	else:
		gut.p("[O126] base: older .broken kept = %s (expected false on 6762a034)" % str(not _holders(first).is_empty()))
		pending("base 6762a034 deletes the older .broken; patched expectation needs SaveManager.set_aside")


func test_delete_save_removes_every_broken_copy() -> void:
	if not _patched():
		pending("needs SaveManager.set_aside (numbered .broken copies)")
		return
	assert_true(SaveManager.save_game(false))
	var path := SaveManager.slot_path()
	_raw(path + SaveManager.BROKEN_EXT, "a".to_utf8_buffer())
	_raw(path + SaveManager.BROKEN_EXT + ".2", "b".to_utf8_buffer())
	SaveManager.delete_save()
	assert_false(FileAccess.file_exists(path + SaveManager.BROKEN_EXT))
	assert_false(FileAccess.file_exists(path + SaveManager.BROKEN_EXT + ".2"), "an erased game leaves no numbered copy")
	assert_false(SaveManager.has_save())
