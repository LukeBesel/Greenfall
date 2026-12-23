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


## The world's file is gone but its backup is whole: the title said "Empty slot" and PLAY started a
## new game, which erased the backup too.
func test_a_missing_save_comes_back_from_its_backup() -> void:
	GameState.add_currency("cubes", BigNum.from_float(77.0))
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	var path := SaveManager.slot_path()
	DirAccess.remove_absolute(path)
	SaveManager._from_backup = SaveManager.restore_missing(SaveManager.save_dir())  # as at a start
	assert_true(ProfileSlots.played(1), "the title offers Continue")
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 77.0, 0.01)
	assert_eq(SaveManager.damage_notice, tr("A save file was missing. The copy saved before it was loaded."))
	assert_eq(SaveManager.restore_missing(SaveManager.save_dir()).size(), 0, "a save that is there is left alone")


func test_an_erased_game_is_not_put_back_from_a_backup() -> void:
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	var bak := SaveManager.slot_path() + SaveManager.BACKUP_EXT
	var bytes := FileAccess.get_file_as_bytes(bak)
	SaveManager.delete_save()
	var f := FileAccess.open(bak, FileAccess.WRITE)  # as a cloud or a backup tool would bring it back
	f.store_buffer(bytes)
	f.close()
	assert_eq(SaveManager.restore_missing(SaveManager.save_dir()).size(), 0)
	assert_false(SaveManager.has_save())


## Both copies of the profile gone: the worlds were found again, but the drive the player had paid
## for was not, although every world's save names it.
func test_a_lost_profile_keeps_the_drive_its_worlds_name() -> void:
	CradleMode.persist = true
	CradleMode.profile = CradleMode.default_profile()
	GameState.stats["drive_tier"] = 5
	assert_true(SaveManager.save_game(false))
	assert_true(FileAccess.file_exists(SaveManager.slot_path()))
	for f: String in DirAccess.get_files_at(SaveManager.save_dir()):
		if f.begins_with("profile."):
			DirAccess.remove_absolute(SaveManager.save_dir().path_join(f))
	CradleMode.load_profile()
	assert_eq(Homeward.drive(), 5)


## A new game on a full disk said the name was the trouble.
func test_a_new_game_that_cannot_be_written_names_the_disk() -> void:
	CradleMode.persist = true
	CradleMode.profile = CradleMode.default_profile()
	var block := CradleMode.profile_path() + ".tmp"
	DirAccess.make_dir_recursive_absolute(block)  # nothing can be written there, as on a full disk
	var picker := ProfilePicker.new()
	add_child_autofree(picker)
	picker.open_picker()
	picker._ask_name(1)
	(picker.find_child("PilotName", true, false) as LineEdit).text_submitted.emit("Mika")
	var said: Array = picker.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()) \
		.map(func(l: Label) -> String: return l.text)
	assert_has(said, tr("The game could not be saved. Check for free disk space."))
	DirAccess.remove_absolute(block)
	for e: Variant in get_errors():  # the engine reports the refused write
		e.handled = true


## Two looks earned just before Quit: the second card came up on the title, or in the next profile.
func test_the_title_drops_the_unlock_cards_of_the_game_just_left() -> void:
	var was := SaveManager.enabled
	var music := Tunes.context()
	Designs.pending_toasts.append("sprout")
	var title := (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(title)
	assert_eq(Designs.pending_toasts.size(), 0)
	title.free()
	Tunes.set_context(music)  # the title put its own song on, which would play into the next tests
	Designs.pending_toasts.clear()
	SaveManager.enabled = was
