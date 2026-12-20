extends GutTest
## O019 (docs/opus/O019.md): a save write that the disk refuses (full disk,
## permission) must keep the last whole save and report false. These pin the
## two refusal shapes the sweep (tools/opus/o019/run.py) found safe, so a later
## change to SaveManager.write_dict cannot quietly lose them. Running as root
## here, so a refused write is made by putting a directory where the file goes.

var _dir: String


func before_each() -> void:
	_dir = "user://opus_o019_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	DirAccess.make_dir_recursive_absolute(_dir)


func after_each() -> void:
	_wipe(_dir)


func _expected_errors() -> void:  # the refusals push_error by design
	for e: Variant in get_errors():
		e.handled = true


func _wipe(d: String) -> void:
	if not DirAccess.dir_exists_absolute(d):
		return
	for sub: String in DirAccess.get_directories_at(d):
		_wipe(d.path_join(sub))
	for f: String in DirAccess.get_files_at(d):
		DirAccess.remove_absolute(d.path_join(f))
	DirAccess.remove_absolute(d)


func test_tmp_that_cannot_open_keeps_the_old_save() -> void:
	var path := _dir.path_join("slot_0.save")
	assert_true(SaveManager.write_dict(path, {"cubes": 1.0}))
	DirAccess.make_dir_absolute(path + ".tmp")  # open(tmp, WRITE) now fails, like EACCES
	assert_false(SaveManager.write_dict(path, {"cubes": 2.0}), "refused write reports false")
	_expected_errors()
	assert_eq(float(SaveManager.read_dict(path).get("cubes", -1.0)), 1.0, "old save is untouched")
	assert_false(FileAccess.file_exists(path + SaveManager.BACKUP_EXT), "no rotation happened")


func test_final_rename_refused_leaves_a_readable_newest_copy() -> void:
	var path := _dir.path_join("slot_0.save")
	assert_true(SaveManager.write_dict(path, {"cubes": 1.0}))
	# A directory at <path>.bak with a file inside cannot be removed or replaced,
	# so the main save cannot rotate; write_dict then deletes the main file and
	# renames the .tmp in. Whatever happens, read_save must give a whole save.
	DirAccess.make_dir_absolute(path + SaveManager.BACKUP_EXT)
	var pin := FileAccess.open(path + SaveManager.BACKUP_EXT + "/pin", FileAccess.WRITE)
	pin.store_string("x")
	pin = null
	SaveManager.write_dict(path, {"cubes": 2.0})
	_expected_errors()
	var got: float = float(SaveManager.read_save(path).get("cubes", -1.0))
	assert_true(got == 1.0 or got == 2.0, "read_save gives a whole save (got %s)" % got)
