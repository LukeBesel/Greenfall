extends GutTest
## autoload/Settings.gd: a full-screen game that was minimized while it started put itself back in
## front of the player's other programs, because a minimized window reports neither full screen nor
## window. (Tests have no window, so this asks only for the decision.)


## The settings with a window that reports `fake_modes` one after the other (the last one stays).
class Stub extends "res://autoload/Settings.gd":
	var fake_modes: Array[int] = []
	var applied: int = 0

	func _ready() -> void:
		pass

	func window_mode() -> int:
		return fake_modes.pop_front() if fake_modes.size() > 1 else fake_modes[0]

	func apply_display() -> void:
		applied += 1


func test_full_screen_switched_while_minimized_is_done_on_return() -> void:
	var s := Stub.new()
	add_child_autofree(s)
	assert_true(s.has_method("_on_return"), "the settings look again when the player is back")
	if not s.has_method("_on_return"):
		return
	var down: int = DisplayServer.WINDOW_MODE_MINIMIZED
	s.fullscreen = false
	s.fake_modes = [down, down, down, DisplayServer.WINDOW_MODE_FULLSCREEN]  # the focus comes first
	s.call("_on_return")
	assert_eq(s.applied, 0, "the window has not opened yet")
	for i: int in 6:
		await get_tree().process_frame
	assert_eq(s.applied, 1, "back in full screen, which was switched off meanwhile")
	s.fake_modes = [DisplayServer.WINDOW_MODE_WINDOWED]
	s.call("_on_return")
	assert_eq(s.applied, 1, "nothing was switched: nothing is done")
	s.fullscreen = true
	s.call("_on_return")
	assert_eq(s.applied, 2, "switched on meanwhile")


func _differs(now: int, want_full: bool) -> bool:
	return bool(Settings.call("mode_differs", now, want_full))


func test_a_minimized_window_is_left_alone() -> void:
	assert_true(Settings.has_method("mode_differs"), "the decision has its own function")
	if not Settings.has_method("mode_differs"):
		return
	assert_false(_differs(DisplayServer.WINDOW_MODE_MINIMIZED, true), "minimized in full screen: it stays down")
	assert_false(_differs(DisplayServer.WINDOW_MODE_MINIMIZED, false), "minimized as a window: it stays down")


func test_the_switch_still_works_both_ways() -> void:
	assert_true(Settings.has_method("mode_differs"), "the decision has its own function")
	if not Settings.has_method("mode_differs"):
		return
	for full: int in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]:
		assert_false(_differs(full, true), "already full screen")
		assert_true(_differs(full, false), "back to a window")
	for window: int in [DisplayServer.WINDOW_MODE_WINDOWED, DisplayServer.WINDOW_MODE_MAXIMIZED]:
		assert_true(_differs(window, true), "to full screen")
		assert_false(_differs(window, false), "a maximized window stays maximized")
