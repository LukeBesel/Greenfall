extends GutTest
## A save has to take its place under its own name while write_dict is still running. Windows refuses to
## rename a file that is open, and GDScript kept the checked file open until the function returned: every
## save stayed behind as .tmp, and the player was told that the disk is full. Only Windows can fail here.

const PATH := "user://test_save_takes_its_place.save"


func after_each() -> void:
	for ext: String in ["", ".tmp", SaveManager.BACKUP_EXT]:
		DirAccess.remove_absolute(PATH + ext)


func test_every_save_takes_its_place() -> void:
	for n: int in [1, 2, 3]:
		assert_true(SaveManager.write_dict(PATH, {"version": 1, "n": n}), "save %d is reported as written" % n)
		assert_false(FileAccess.file_exists(PATH + ".tmp"), "save %d: no temporary file is left" % n)
		assert_eq(int(SaveManager.read_dict(PATH).get("n", 0)), n, "save %d is the one on disk" % n)
	assert_eq(int(SaveManager.read_dict(PATH + SaveManager.BACKUP_EXT).get("n", 0)), 1,
			"saves seconds apart keep the older backup (SaveManager.spare_kept)")
