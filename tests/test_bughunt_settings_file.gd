extends GutTest
## The settings file survives a write that fails and damage part way through it.

var PATH: String = "user://test_settings_file_%d.cfg" % OS.get_process_id()
var _was: Array = []


func before_each() -> void:
	_was = [Settings.settings_path, Settings.fov, Settings.master_volume, Settings.language]
	Settings.settings_path = PATH


func after_each() -> void:
	Settings.settings_path = _was[0]
	Settings.fov = _was[1]
	Settings.master_volume = _was[2]
	Settings.language = _was[3]
	DirAccess.remove_absolute(PATH)
	DirAccess.remove_absolute(PATH + ".tmp")


func test_a_failed_write_keeps_the_settings_that_were_there() -> void:
	Settings.fov = 81.0
	Settings.save_settings()
	var before := FileAccess.get_file_as_string(PATH)
	assert_string_contains(before, "fov=81")
	DirAccess.make_dir_absolute(PATH + ".tmp")  # nothing can be written there, as on a full disk
	Settings.fov = 60.0
	Settings.save_settings()
	assert_eq(FileAccess.get_file_as_string(PATH), before, "the old file is whole")
	DirAccess.remove_absolute(PATH + ".tmp")
	Settings.save_settings()
	assert_string_contains(FileAccess.get_file_as_string(PATH), "fov=60", "and the next write goes through")
	assert_false(FileAccess.file_exists(PATH + ".tmp"), "no temp file left")


func test_a_file_cut_off_part_way_gives_what_is_left_of_it() -> void:
	Settings.fov = 81.0
	Settings.master_volume = 0.35
	Settings.save_settings()
	var whole := FileAccess.get_file_as_string(PATH)
	var cut := whole.left(whole.find("master=0.35") + 11) + "\nsfx=\"half a te"
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string(cut)
	f.close()
	if FileAccess.file_exists(PATH + SaveManager.BACKUP_EXT):  # a whole older copy would come first
		DirAccess.remove_absolute(PATH + SaveManager.BACKUP_EXT)
	Settings.fov = 70.0
	Settings.master_volume = 1.0
	Settings.load_settings()
	assert_almost_eq(Settings.fov, 81.0, 0.01)
	assert_almost_eq(Settings.master_volume, 0.35, 0.01)
	for e: Variant in get_errors():  # the engine reports the broken line
		e.handled = true
