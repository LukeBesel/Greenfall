extends GutTest
## autoload/SaveManager.gd: switching to another program tells the game twice that it lost the focus
## (the window and the application). It saved both times, so the switch waited twice, and the .bak held
## the same moment as the save instead of the one before.

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override, Loader.active]
	SaveManager.dev_dir = "window_test"  # its own folder: never the player's saves
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	Loader.active = false
	GameState.new_game()
	_comes_back()


func after_each() -> void:
	_comes_back()
	Loader.active = _keep[7]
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
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _goes_away() -> void:
	SaveManager.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)


func _comes_back() -> void:
	SaveManager.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)


func _set_cubes(n: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(n)


func _cubes_in(path: String) -> float:
	var d: Dictionary = SaveManager.read_dict(path)
	return BigNum.from_serialized((d.get("currencies", {}) as Dictionary).get("cubes")).to_float()


func test_leaving_the_window_saves_once_and_keeps_the_save_before() -> void:
	var path: String = SaveManager.slot_path()
	_set_cubes(100.0)
	assert_true(SaveManager.save_game(false), "a game with 100 cubes is on disk")
	_set_cubes(200.0)
	watch_signals(EventBus)
	_goes_away()
	assert_signal_emit_count(EventBus, "game_saved", 1, "one save for one switch")
	assert_almost_eq(_cubes_in(path), 200.0, 0.01, "the save is what the player left")
	assert_almost_eq(_cubes_in(path + SaveManager.BACKUP_EXT), 100.0, 0.01, "the backup is the save before it")
	_comes_back()
	_set_cubes(300.0)
	_goes_away()
	assert_signal_emit_count(EventBus, "game_saved", 2, "the next switch saves again")
	assert_almost_eq(_cubes_in(path), 300.0, 0.01)


func test_a_return_nobody_reported_does_not_end_these_saves() -> void:
	_set_cubes(100.0)
	_goes_away()
	assert_almost_eq(_cubes_in(SaveManager.slot_path()), 100.0, 0.01)
	SaveManager.set("_timer", SaveManager.AUTOSAVE_INTERVAL)  # a minute later, and no notice of the return
	SaveManager._process(0.0)
	SaveManager.finish_write()
	_set_cubes(200.0)
	_goes_away()
	assert_almost_eq(_cubes_in(SaveManager.slot_path()), 200.0, 0.01, "leaving saves again")


func test_a_refused_save_does_not_count() -> void:
	_set_cubes(100.0)
	assert_true(SaveManager.save_game(false))
	_set_cubes(200.0)
	Loader.active = true  # the loading screen refuses the first one
	SaveManager.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	Loader.active = false
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_almost_eq(_cubes_in(SaveManager.slot_path()), 200.0, 0.01, "the second notice saves")
