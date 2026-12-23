extends GutTest
## autoload/Settings.gd: a full-screen game that was minimized while it started put itself back in
## front of the player's other programs, because a minimized window reports neither full screen nor
## window. (Tests have no window, so this asks only for the decision.)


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
