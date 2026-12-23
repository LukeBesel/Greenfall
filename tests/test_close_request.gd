extends GutTest
## The window's close button and Cmd+Q (autoload/SaveManager.gd): a game that could not be written
## stays open once and says so; the second request, or the box's own button, leaves.

var _keep: Array
var _before: Dictionary
var _block: String


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, get_tree().auto_accept_quit]
	SaveManager.dev_dir = "close_test"
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	GameState.new_game()
	_block = SaveManager.slot_path() + ".tmp"
	DirAccess.make_dir_recursive_absolute(SaveManager.slot_path().get_base_dir())


func after_each() -> void:
	if _box():
		_box().free()
	DirAccess.remove_absolute(_block)
	SaveManager.save_game(false)
	SaveManager.write_failed = false
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	get_tree().auto_accept_quit = _keep[4]
	get_tree().paused = false
	GameState.from_dict(_before)


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _box() -> Node:
	for n: Node in get_tree().root.get_children():
		if n.has_signal("chosen") and not n.is_queued_for_deletion():
			return n
	return null


## What the window's close button does. True: the engine quits now.
func _close() -> bool:
	SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	for e: Variant in get_errors():
		e.handled = true
	return get_tree().auto_accept_quit


func test_a_good_save_leaves_at_once() -> void:
	assert_true(_close())
	assert_null(_box())


func test_a_failed_save_stays_once_and_the_second_close_leaves() -> void:
	DirAccess.make_dir_absolute(_block)
	assert_false(_close(), "nothing was saved: the window stays")
	assert_not_null(_box(), "and says why")
	assert_true(get_tree().paused, "the game waits")
	assert_true(_close(), "asked again, it leaves")


func test_keep_playing_goes_on_and_the_next_close_asks_again() -> void:
	DirAccess.make_dir_absolute(_block)
	assert_false(_close())
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	await get_tree().process_frame
	esc.pressed = false
	Input.parse_input_event(esc)
	assert_null(_box(), "Esc or B keeps playing")
	assert_false(get_tree().paused)
	assert_false(_close(), "a later close tries the save again, and warns again")
	DirAccess.remove_absolute(_block)
	assert_true(_close(), "the disk has room again")
	assert_false(SaveManager.write_failed)


func test_the_title_and_the_loading_screen_never_hold_the_window() -> void:
	DirAccess.make_dir_absolute(_block)
	assert_false(SaveManager.save_game(false))
	for e: Variant in get_errors():
		e.handled = true
	Loader.active = true
	assert_true(_close(), "loading")
	Loader.active = false
	SaveManager.enabled = false
	SaveManager.dev_dir = ""
	assert_true(_close(), "title")
	SaveManager.dev_dir = "close_test"
