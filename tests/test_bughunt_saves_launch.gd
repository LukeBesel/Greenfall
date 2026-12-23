extends GutTest
## Launch check of the saves: what an erase, a newer build and a change of profile leave behind.

const ROOT: String = "user://test_saves_launch"
const SCRATCH: String = "saves_launch_test"
var _keep: Array = []


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.persist, CradleMode.profile, CradleMode.path_override]
	SaveManager.dev_dir = SCRATCH
	SaveManager.profile_slot = 1
	SaveManager.slot = 0
	SaveManager.enabled = true
	SaveManager.damage_notice = ""
	CradleMode.path_override = ""
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())


func after_each() -> void:
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.remove_tree(ROOT)
	SaveManager.damage_notice = ""
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.profile = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.new_game()


## Delete also took the marks that say the demo's save was brought over, so the next start brought
## the deleted game back.
func test_a_deleted_profile_does_not_come_back_from_the_demo() -> void:
	var demo := ROOT.path_join("p1")
	DirAccess.make_dir_recursive_absolute(demo)
	var d := GameState.to_dict()
	assert_true(SaveManager.write_dict(demo.path_join("slot_0.save"), d))
	var full := SaveManager.root_dir()
	SaveManager.import_demo_tree(ROOT, full)
	var slot := SaveManager.slot_path()
	assert_true(FileAccess.file_exists(slot), "the demo's game comes along once")
	SaveManager.delete_profile(1)
	SaveManager.import_demo_tree(ROOT, full)  # the next start
	assert_false(FileAccess.file_exists(slot), "deleted stays deleted")
	d["saved_unix"] = Time.get_unix_time_from_system() + 60.0
	assert_true(SaveManager.write_dict(demo.path_join("slot_0.save"), d))
	SaveManager.import_demo_tree(ROOT, full)
	assert_true(FileAccess.file_exists(slot), "a demo played after that still comes along")


func test_a_save_from_a_newer_version_says_so() -> void:
	var d := GameState.to_dict()
	d["version"] = GameState.SAVE_VERSION + 1
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), d))
	assert_true(SaveManager.load_game())
	assert_string_contains(SaveManager.damage_notice, tr("This save is from a newer version of the game, so some of it may be missing here. A copy of it is kept."))
	SaveManager.damage_notice = ""
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.load_game())
	assert_eq(SaveManager.damage_notice, "", "said once")


func test_a_profile_from_a_newer_version_is_kept_aside() -> void:
	CradleMode.persist = true
	var d := CradleMode.default_profile()
	d["version"] = CradleMode.PROFILE_VERSION + 1
	d["new_thing"] = 5
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), d))
	CradleMode.load_profile()
	CradleMode.save_profile()
	CradleMode.save_profile()
	var kept := SaveManager.read_dict("%s.v%d" % [CradleMode.profile_path(), CradleMode.PROFILE_VERSION + 1])
	assert_eq(int(kept.get("new_thing", 0)), 5)
