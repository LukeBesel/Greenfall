extends GutTest
## The very first save of a new game cut off (power, a killed game) leaves half a slot_0.save.tmp and
## nothing else. The title showed CONTINUE for it, and pressing it only said the save could not be read.

const HELD: String = "A save file was damaged and could not be opened. It is kept, and a new game has started."
const AGAIN: String = "The first save of this game was cut short. The game will start from the beginning."
const UNREADABLE: String = "Couldn’t read this save. Your files are unchanged."

var _keep: Array
var _before: Dictionary
var _args: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet.get("name", "Verdance"), GameState.reload_in_memory]
	SaveManager.set_process(false)  # no autosave and no notice while a test waits for frames
	SaveManager.dev_dir = "wave_first_cut_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	SaveManager.damage_notice = ""
	CradleMode.profile = CradleMode.default_profile()
	GameState.reload_in_memory = false
	ProfileSlots.dev_summaries = {}


func after_each() -> void:
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.damage_notice = ""
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	Economy.planet["name"] = _keep[7]
	GameState.from_dict(_before)
	GameState.reload_in_memory = _keep[8]
	SaveManager.set_process(true)


func _raw(path: String, bytes: PackedByteArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()


func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


## A game with `cubes` cubes, big enough that half a file is not a whole compressed block.
func _play(cubes: float) -> void:
	GameState.new_game()
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.flags["intro_done"] = true
	var filler: Array = []
	for i: int in 4000:
		filler.append("%d:%d" % [i, hash(i)])
	GameState.world["filler"] = filler


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _forget_copies() -> void:
	SaveManager.remove_tree(SaveManager.save_dir().path_join(SaveManager.History.DIR))


## The first `share` of a real save, as a write that was cut off leaves it.
func _half(share: float = 0.5) -> PackedByteArray:
	var path := SaveManager.slot_path()
	_play(12.0)
	assert_true(SaveManager.save_game(false))
	var whole := _bytes(path)
	DirAccess.remove_absolute(path)
	_forget_copies()  # a first save has none yet
	return whole.slice(0, int(whole.size() * share))


## A new game in profile 1, its first save cut off, and the program started again.
func _cut_first_save() -> PackedByteArray:
	assert_true(ProfilePicker.start_new_game("Mika"))
	var half := _half()
	_raw(SaveManager.slot_path() + ".tmp", half)
	assert_false(FileAccess.file_exists(SaveManager.slot_path()) or FileAccess.file_exists(SaveManager.slot_path() + SaveManager.BACKUP_EXT))
	GameState.new_game()
	CradleMode.reload_for_profile()
	assert_true(ProfileSlots.played(1), "the title shows CONTINUE")
	assert_true(CradleMode.read_continue_save().is_empty(), "with nothing to continue")
	return half


func test_the_new_game_starts_again_and_the_half_file_is_kept() -> void:
	var half := _cut_first_save()
	var path := SaveManager.slot_path()
	assert_eq(SaveManager.title_damage(), tr(AGAIN), "the title says so before CONTINUE is pressed")
	assert_eq(ProfilePicker.summary_text(ProfileSlots.summary(1))[0], tr(AGAIN), "and so does the card on the Profiles page")
	assert_true(_bytes(path + ".tmp") == half, "and moves nothing for it")
	_play(500.0)  # what a game left a moment ago still holds in memory
	assert_true(CradleMode.select_world(0), "Continue starts the game")
	assert_almost_eq(_cubes(), 0.0, 0.001, "from the beginning")
	assert_false(GameState.flags.has("intro_done"), "with its opening")
	assert_false(GameState.world.has("filler"))
	assert_false(SaveManager.has_save())
	assert_true(_bytes(path + SaveManager.BROKEN_EXT) == half, "the half file is still there")
	assert_eq(str(CradleMode.profile.get("name", "")), "Mika")
	assert_eq(SaveManager.damage_notice, tr(HELD), "the player is told")

	_play(33.0)
	assert_true(SaveManager.save_game(false), "and this time the save is written")
	GameState.new_game()
	CradleMode.reload_for_profile()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 33.0, 0.01)


func test_a_second_cut_keeps_both_half_files() -> void:
	var half := _cut_first_save()
	var path := SaveManager.slot_path()
	assert_true(CradleMode.select_world(0))
	var second := _half(0.25)
	_raw(path + ".tmp", second)
	assert_true(CradleMode.select_world(0))
	assert_true(_bytes(path + SaveManager.BROKEN_EXT) == half)
	assert_true(_bytes(path + SaveManager.BROKEN_EXT + ".2") == second)


func test_another_profile_with_a_cut_first_save_starts_too() -> void:
	_cut_first_save()
	SaveManager.set_profile(2)
	CradleMode.reload_for_profile()
	assert_eq(ProfilePicker.summary_text(ProfileSlots.summary(1))[0], tr(AGAIN), "its card says so from another profile")
	_play(500.0)
	var picker := ProfilePicker.new()
	add_child_autofree(picker)
	watch_signals(picker)
	picker._continue(1)
	assert_signal_emitted(picker, "go")
	assert_eq(SaveManager.profile_slot, 1)
	assert_almost_eq(_cubes(), 0.0, 0.001, "without the other profile's cubes")


func test_continue_on_the_title_starts_it() -> void:
	_cut_first_save()
	DevHooks.args["menu"] = "1"  # the title stays, whatever this run was started with
	var title: Node = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(title)
	var t0: int = Time.get_ticks_msec()
	while (title.get("_ui") == null or bool(title.get("building"))) and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	var button := title.get("_continue") as Button
	assert_not_null(button, "the title shows CONTINUE")
	if button != null:
		button.pressed.emit()
	var leaving := bool(title.get("_leaving"))
	var page := title.get("_picker") as Control
	var page_open := page != null and page.visible
	title.free()  # before its fade ends and loads the game
	assert_true(leaving, "the game starts")
	assert_false(page_open, "instead of the Profiles page")
	assert_false(SaveManager.has_save())


## A backup means a whole save was there once: it is loaded, and never pushed aside for a new game.
func test_a_whole_backup_is_continued() -> void:
	assert_true(ProfilePicker.start_new_game("Mika"))
	var half := _half()
	var path := SaveManager.slot_path()
	_play(40.0)
	assert_true(SaveManager.save_game(false))
	DirAccess.rename_absolute(path, path + SaveManager.BACKUP_EXT)
	_raw(path + ".tmp", half)
	GameState.new_game()
	CradleMode.reload_for_profile()
	assert_false(CradleMode.read_continue_save().is_empty())
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 40.0, 0.01)


## Everything that is not surely a first save stays refused, with every file as it was.
func test_other_unreadable_saves_stay_untouched() -> void:
	var half := _cut_first_save()
	var path := SaveManager.slot_path()
	_raw(path + SaveManager.BACKUP_EXT, half)
	assert_false(CradleMode.select_world(0), "a damaged backup beside it")
	assert_true(_bytes(path + ".tmp") == half and _bytes(path + SaveManager.BACKUP_EXT) == half)
	DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)

	DirAccess.rename_absolute(path + ".tmp", path)
	assert_false(CradleMode.select_world(0), "a cut file under its own name may be a long game")
	assert_true(_bytes(path) == half)
	assert_eq(SaveManager.title_damage(), tr(UNREADABLE), "and the title promises no new start")
	assert_eq(ProfilePicker.summary_text(ProfileSlots.summary(1))[0], tr(UNREADABLE), "nor does the card")
	DirAccess.rename_absolute(path, path + ".tmp")

	Homeward.make_planet_world(1)
	assert_false(CradleMode.select_world(0), "another planet in the profile")
	assert_true(_bytes(path + ".tmp") == half)

	for nm: String in DirAccess.get_files_at(SaveManager.save_dir()):
		if nm.begins_with(CradleMode.PROFILE_FILE):
			DirAccess.remove_absolute(SaveManager.save_dir().path_join(nm))
	_forget_copies()
	CradleMode.reload_for_profile()
	assert_eq(CradleMode.worlds().size(), 1)
	assert_false(CradleMode.select_world(0), "the profile's own file lost")
	assert_true(_bytes(path + ".tmp") == half)
	assert_false(FileAccess.file_exists(path + SaveManager.BROKEN_EXT))
	assert_false(FileAccess.file_exists(CradleMode.profile_path()))
	assert_ne(SaveManager.damage_notice, tr(HELD), "no new game has started")


## The dated copies come before a new start: with one of them there, that game goes on.
func test_a_dated_copy_is_continued() -> void:
	assert_true(ProfilePicker.start_new_game("Mika"))
	var half := _half()
	var path := SaveManager.slot_path()
	_play(41.0)
	assert_true(SaveManager.save_game(false))
	assert_false(SaveManager.History.copies(path).is_empty(), "the session's first save keeps a copy")
	DirAccess.remove_absolute(path)
	_raw(path + ".tmp", half)
	GameState.new_game()
	CradleMode.reload_for_profile()
	assert_true(CradleMode.select_world(0))
	assert_true(SaveManager.load_game())
	assert_almost_eq(_cubes(), 41.0, 0.01)
