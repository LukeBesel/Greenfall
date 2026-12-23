extends GutTest
## The very first save of a new game cut off (power, a killed game) leaves half a slot_0.save.tmp and
## nothing else. The title showed CONTINUE for it, and pressing it only said the save could not be read.

const HELD: String = "A save file was damaged and could not be opened. It is kept, and a new game has started."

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


## The first `share` of a real save, as a write that was cut off leaves it.
func _half(share: float = 0.5) -> PackedByteArray:
	var path := SaveManager.slot_path()
	_play(12.0)
	assert_true(SaveManager.save_game(false))
	var whole := _bytes(path)
	DirAccess.remove_absolute(path)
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


## The half file must stay where it is, and nothing be said of a new game.
func _refused(what: String, bytes: PackedByteArray) -> void:
	assert_false(CradleMode.set_aside_cut_landing(0), what)
	assert_false(CradleMode.select_world(0), what)
	assert_true(_bytes(SaveManager.slot_path() + ".tmp") == bytes, what + ": the file is unchanged")
	assert_eq(SaveManager.damage_notice, "", what)


func test_only_a_file_that_was_surely_cut_off_is_moved() -> void:
	_cut_first_save()
	var path := SaveManager.slot_path()
	DirAccess.remove_absolute(path + ".tmp")
	assert_true(SaveManager.write_dict(path + ".tmp", {"flags": "bad"}))
	_refused("a whole file of a shape this build does not know", _bytes(path + ".tmp"))
	var plain := JSON.stringify({"flags": {"intro_done": true}}).to_utf8_buffer()
	_raw(path + ".tmp", plain)
	_refused("a file that is not compressed", plain)
	assert_false(FileAccess.file_exists(path + SaveManager.BROKEN_EXT))

	var zeros := PackedByteArray()
	zeros.resize(4096)
	zeros.fill(0)
	_raw(path + ".tmp", zeros)
	assert_true(CradleMode.select_world(0), "only the zeros a power cut leaves")
	assert_true(_bytes(path + SaveManager.BROKEN_EXT) == zeros)
	DirAccess.remove_absolute(path + SaveManager.BROKEN_EXT)  # an older one beside it is refused

	_raw(path + ".tmp", PackedByteArray())
	assert_true(CradleMode.select_world(0), "a file cut off before its first byte")
	assert_true(FileAccess.file_exists(path + SaveManager.BROKEN_EXT))
	assert_false(FileAccess.file_exists(path + ".tmp"))


## A newer version's copy, the other window's copy, or a file kept before can hold a real game.
func test_a_side_copy_keeps_the_half_file_where_it_is() -> void:
	var half := _cut_first_save()
	var path := SaveManager.slot_path()
	for ext: String in [".v8", ".other", ".other.2", SaveManager.BROKEN_EXT, SaveManager.BROKEN_EXT + ".2"]:
		_raw(path + ext, half)
		_refused(ext + " beside it", half)
		assert_true(_bytes(path + ext) == half, ext)
		DirAccess.remove_absolute(path + ext)
	assert_true(CradleMode.select_world(0), "alone it is a first save again")


## A scanner or a sync program can hold the file: then it is not kept as .broken, and no game may start.
func test_a_file_that_cannot_be_moved_starts_nothing() -> void:
	var half := _cut_first_save()
	var path := SaveManager.slot_path()
	DirAccess.make_dir_absolute(path + SaveManager.BROKEN_EXT)  # the rename is refused on every system
	_refused("the rename refused", half)
	DirAccess.remove_absolute(path + SaveManager.BROKEN_EXT)

	var held := FileAccess.open(path + ".tmp", FileAccess.READ)  # Windows refuses to move an open file
	var moved := CradleMode.set_aside_cut_landing(0)
	held.close()
	assert_eq(moved, not FileAccess.file_exists(path + ".tmp"), "true only when the file is out of the way")
	assert_eq(SaveManager.damage_notice != "", moved)
	assert_true(_bytes(path + (SaveManager.BROKEN_EXT if moved else ".tmp")) == half)
	for e: Variant in get_errors():  # the engine may name a refused rename
		e.handled = true


func test_another_profile_with_a_cut_first_save_starts_too() -> void:
	_cut_first_save()
	SaveManager.set_profile(2)
	CradleMode.reload_for_profile()
	_play(500.0)
	var picker := ProfilePicker.new()
	add_child_autofree(picker)
	watch_signals(picker)
	picker._continue(1)
	assert_signal_emitted(picker, "go")
	assert_eq(SaveManager.profile_slot, 1)
	assert_almost_eq(_cubes(), 0.0, 0.001, "without the other profile's cubes")


func test_continue_on_the_title_starts_it() -> void:
	var half := _cut_first_save()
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
		button.pressed.emit()  # Enter and pad A together: the second asked for a name and a New Game
	var leaving := bool(title.get("_leaving"))
	var page := title.get("_picker") as Control
	var page_open := page != null and page.visible
	title.free()  # before its fade ends and loads the game
	assert_true(leaving, "the game starts")
	assert_false(page_open, "instead of the Profiles page")
	assert_false(SaveManager.has_save())
	assert_true(_bytes(SaveManager.slot_path() + SaveManager.BROKEN_EXT) == half, "the half file is kept")


class Stage extends Node:
	var intro: Intro


## The film's captions stand where the message comes, and the film marks itself as done (intro_done)
## while the pod still falls.
func test_the_message_waits_until_the_opening_film_is_over() -> void:
	var old: Node = get_tree().current_scene
	var stage := Stage.new()
	stage.intro = Intro.new()
	get_tree().root.add_child(stage)
	get_tree().current_scene = stage
	watch_signals(EventBus)
	GameState.new_game()
	SaveManager.damage_notice = tr(HELD)
	SaveManager._notice_wait = SaveManager.NOTICE_DELAY
	SaveManager._tell_damage(5.0)
	assert_signal_not_emitted(EventBus, "toast", "before the film")
	GameState.flags["intro_done"] = true
	stage.intro.running = true
	SaveManager._tell_damage(5.0)
	assert_signal_not_emitted(EventBus, "toast", "while the pod falls")
	stage.intro.running = false
	SaveManager._tell_damage(1.0)
	assert_signal_not_emitted(EventBus, "toast", "nor at once after it")
	SaveManager._tell_damage(1.5)
	assert_signal_emitted(EventBus, "toast", "then the player is told")
	assert_eq(SaveManager.damage_notice, "", "once")
	get_tree().current_scene = old
	stage.intro.free()
	stage.free()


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

	Homeward.make_planet_world(1)
	assert_false(CradleMode.select_world(0), "another planet in the profile")
	assert_true(_bytes(path + ".tmp") == half)

	for nm: String in DirAccess.get_files_at(SaveManager.save_dir()):
		if nm.begins_with(CradleMode.PROFILE_FILE):
			DirAccess.remove_absolute(SaveManager.save_dir().path_join(nm))
	CradleMode.reload_for_profile()
	assert_eq(CradleMode.worlds().size(), 1)
	assert_false(CradleMode.select_world(0), "the profile's own file lost")
	assert_true(_bytes(path + ".tmp") == half)
	assert_false(FileAccess.file_exists(path + SaveManager.BROKEN_EXT))
	assert_false(FileAccess.file_exists(CradleMode.profile_path()))
	assert_eq(SaveManager.damage_notice, "")
