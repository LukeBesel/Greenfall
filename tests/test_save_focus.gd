extends GutTest
## An alt-tab saves once and off the main thread, and the autosave never waits for the one before it.

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "save_focus_test"  # its own folder: never the player's saves
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	GameState.new_game()


func after_each() -> void:
	SaveManager._late_save = false
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.from_dict(_before)


func test_an_alt_tab_saves_once_and_off_the_main_thread() -> void:
	watch_signals(EventBus)
	GameState.currencies["cubes"] = BigNum.from_float(100.0)
	SaveManager._gathered_path = ""
	SaveManager.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	assert_gt(SaveManager._write_task, -1, "written on the save thread")
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	SaveManager.finish_write()
	assert_false(SaveManager._late_save, "one alt-tab, one save")
	SaveManager.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)  # and out again at once
	SaveManager.finish_write()
	assert_signal_emit_count(EventBus, "game_saved", 1)
	assert_true(FileAccess.file_exists(SaveManager.slot_path()))
	SaveManager._gathered_ms -= SaveManager.FOCUS_GAP_MS
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	SaveManager.finish_write()
	assert_signal_emit_count(EventBus, "game_saved", 2, "later it saves again")
	SaveManager.write_failed = true
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	SaveManager.finish_write()
	assert_signal_emit_count(EventBus, "game_saved", 3, "a save that failed is tried again at once")
	SaveManager.slot = 1
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	SaveManager.finish_write()
	assert_signal_emit_count(EventBus, "game_saved", 4, "another planet's file is another save")
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_eq(SaveManager._write_task, -1, "a phone's pause still waits for the file")
	assert_signal_emit_count(EventBus, "game_saved", 5)


func test_an_autosave_never_waits_for_the_one_before() -> void:
	SaveManager._write_task = WorkerThreadPool.add_task(func() -> void: OS.delay_msec(400))
	SaveManager._write_box = [true, false]
	SaveManager._write_path = SaveManager.slot_path()
	var keep := SaveManager._timer
	SaveManager._timer = SaveManager.AUTOSAVE_INTERVAL
	var t := Time.get_ticks_msec()
	SaveManager._process(0.0)
	assert_lt(Time.get_ticks_msec() - t, 200, "the frame goes on")
	assert_gte(SaveManager._timer, SaveManager.AUTOSAVE_INTERVAL, "and the autosave is still due")
	SaveManager.finish_write()
	SaveManager._timer = keep


func _cubes_on_disk() -> float:
	return BigNum.from_serialized(SaveManager.read_world(SaveManager.slot_path())["currencies"]["cubes"]).to_float()


## The Start menu, Shut down: Windows ends the game without a word. What was bought 4 s after the last
## save was gone, because the save at the loss of the focus was left out as too soon.
func test_what_was_played_since_a_young_save_is_saved_too() -> void:
	var keep := SaveManager._timer
	SaveManager._timer = 0.0
	GameState.currencies["cubes"] = BigNum.from_float(100.0)
	SaveManager._gathered_path = ""
	assert_true(SaveManager.save_game(false))
	SaveManager._gathered_ms -= 1000
	GameState.currencies["cubes"] = BigNum.from_float(40.0)
	SaveManager.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	SaveManager._process(0.0)
	assert_eq(SaveManager._write_task, -1, "not at once")
	SaveManager._gathered_ms -= SaveManager.LATE_SAVE_MS
	SaveManager._process(0.0)
	assert_gt(SaveManager._write_task, -1, "but a moment later, on the save thread")
	SaveManager.finish_write()
	assert_almost_eq(_cubes_on_disk(), 40.0, 0.001)
	SaveManager._gathered_ms -= SaveManager.LATE_SAVE_MS
	SaveManager._process(0.0)
	assert_eq(SaveManager._write_task, -1, "once")
	SaveManager._timer = keep


func test_who_comes_back_at_once_costs_no_second_save() -> void:
	SaveManager._gathered_path = ""
	assert_true(SaveManager.save_game(false))
	SaveManager._gathered_ms -= 1000
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(SaveManager._late_save)
	SaveManager.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_false(SaveManager._late_save)
