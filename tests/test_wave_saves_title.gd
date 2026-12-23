extends GutTest
## A run with --save-dir saves without SaveManager.enabled, which the title switches off. On the title
## GameState holds the blank game of the start, and the autosave wrote that over the player's save.

var _keep: Array
var _before: Dictionary
var _args: Dictionary
var _title: Node


func before_each() -> void:
	_before = GameState.to_dict()
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, SaveManager._timer,
		CradleMode.persist, CradleMode.profile, CradleMode.path_override, get_tree().auto_accept_quit, get_tree().current_scene]
	SaveManager.dev_dir = "wave_title_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.profile_slot = 1
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.persist = false
	CradleMode.path_override = ""
	CradleMode.profile = CradleMode.default_profile()
	DevHooks.args["menu"] = "1"  # the title stays, whatever this run was started with
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())


func after_each() -> void:
	_leave_title()
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	SaveManager._timer = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.profile = _keep[6]
	CradleMode.path_override = _keep[7]
	get_tree().auto_accept_quit = _keep[8]
	GameState.from_dict(_before)


func _open_title() -> void:
	_title = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(_title)
	get_tree().current_scene = _title


func _leave_title() -> void:
	if not is_instance_valid(_title):
		return
	get_tree().current_scene = _keep[9]
	_title.free()


## The bytes of the save and of the one before it.
func _files() -> Array:
	return [FileAccess.get_file_as_bytes(SaveManager.slot_path()),
		FileAccess.get_file_as_bytes(SaveManager.slot_path() + SaveManager.BACKUP_EXT)]


func test_the_title_never_writes_over_the_save() -> void:
	GameState.new_game()
	GameState.add_currency("cubes", BigNum.from_float(77.0))
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	var kept := _files()
	assert_gt((kept[0] as PackedByteArray).size(), 0)
	assert_gt((kept[1] as PackedByteArray).size(), 0)

	GameState.new_game()  # as at a start: the save is not in memory yet
	_open_title()
	assert_false(SaveManager.loading(), "no loading screen is in the way")
	SaveManager._process(SaveManager.AUTOSAVE_INTERVAL)
	SaveManager.finish_write()
	assert_true(_files() == kept, "a minute on the title changes nothing on disk")
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(_files() == kept, "nor does a click on another window")
	SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert_true(_files() == kept, "nor does closing the game")
	assert_true(get_tree().auto_accept_quit, "and it closes at once")

	assert_true(SaveManager.load_game(), "Continue finds the game")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 77.0, 0.01)


## A save refused in the game just left (a full disk): the title has nothing to lose, so closing it
## must not ask "The game could not be saved" with "Keep playing".
func test_closing_the_title_never_asks_about_a_failed_save() -> void:
	_open_title()
	SaveManager.write_failed = true
	SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	SaveManager.write_failed = false
	var box: Variant = SaveManager.get("_quit_box")
	var asked := is_instance_valid(box) and not (box as Node).is_queued_for_deletion()
	if asked:
		(box as Node).free()
		get_tree().paused = false
	assert_true(get_tree().auto_accept_quit, "it closes at once")
	assert_false(asked, "without a question")


func test_a_game_after_the_title_saves_again() -> void:
	GameState.new_game()
	_open_title()
	_leave_title()
	GameState.add_currency("cubes", BigNum.from_float(5.0))
	SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	GameState.new_game()
	assert_true(SaveManager.load_game())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 5.0, 0.01)
