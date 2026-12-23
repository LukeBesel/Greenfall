extends GutTest
## autoload/Settings.gd: the game's own 1280x720 window opened with its lowest rows under the taskbar
## on screens with less room than that and a title bar. (Tests have no window: the numbers only.)

const EDGE := 8  # what Windows draws left, right and below
const TITLE := 31  # and above


## The window with its picture at `at`.
func _outer(inner: Rect2i) -> Rect2i:
	return inner.grow_individual(EDGE, TITLE, EDGE, EDGE)


func _fitted(inner: Rect2i, free: Rect2i) -> Rect2i:
	return Settings.call("fitted_window", inner, _outer(inner), free) as Rect2i


func _there() -> bool:
	assert_true(Settings.has_method("fitted_window"), "the window is measured against the screen")
	return Settings.has_method("fitted_window")


func test_a_window_too_large_for_the_screen_becomes_smaller() -> void:
	if not _there():
		return
	for free: Rect2i in [
		Rect2i(0, 0, 1366, 720),  # 1366x768, the taskbar below
		Rect2i(0, 48, 1366, 720),  # above
		Rect2i(0, 0, 1280, 752),  # 1280x800
		Rect2i(0, 0, 1280, 672),  # 1280x720
		Rect2i(0, 0, 1024, 720),  # 1024x768
		Rect2i(-1366, 200, 1366, 720),  # a second screen to the left
	]:
		var inner := Rect2i(free.position + (free.size - Vector2i(1280, 720)) / 2, Vector2i(1280, 720))
		var now := _fitted(inner, free)
		assert_true(free.encloses(_outer(now)), "%s: all of it can be seen, title bar too (%s)" % [free, now])
		assert_true(now.size.x >= mini(1280, free.size.x - 2 * EDGE) and now.size.y >= mini(720, free.size.y - TITLE - EDGE), "%s: no smaller than it has to be (%s)" % [free, now])
		assert_eq(_fitted(now, free), now, "%s: asked again, it stays" % free)


func test_a_window_with_room_stays_where_it_is() -> void:
	if not _there():
		return
	var laptop := Rect2i(0, 0, 1920, 1152)
	for inner: Rect2i in [Rect2i(320, 216, 1280, 720), Rect2i(900, 600, 1280, 720), Rect2i(100, 100, 800, 450)]:
		assert_eq(_fitted(inner, laptop), inner, "also where the player pushed it over the edge")


## Snapped to one half of a small screen a window counts as too tall, by its unseen edges. Every change
## of V-Sync, render scale or preset put it back in the middle.
func test_the_window_is_measured_once_after_the_start_and_after_full_screen() -> void:
	assert_true(Settings.has_method("fit_due"), "it is not measured at every change")
	if not Settings.has_method("fit_due"):
		return
	var due := func(mode: int) -> bool: return bool(Settings.call("fit_due", mode))
	assert_false(due.call(DisplayServer.WINDOW_MODE_FULLSCREEN))
	assert_false(due.call(DisplayServer.WINDOW_MODE_MINIMIZED), "not while it is down, but afterwards")
	assert_true(due.call(DisplayServer.WINDOW_MODE_WINDOWED), "back from full screen")
	for i: int in 3:
		assert_false(due.call(DisplayServer.WINDOW_MODE_WINDOWED), "V-Sync, render scale, preset: the window stays")
	assert_false(due.call(DisplayServer.WINDOW_MODE_FULLSCREEN))
	assert_false(due.call(DisplayServer.WINDOW_MODE_MAXIMIZED), "a maximized window fits")
	assert_false(due.call(DisplayServer.WINDOW_MODE_WINDOWED), "what the player makes of it then stays")


func test_a_window_the_player_or_a_tool_made_larger_stays() -> void:
	if not _there():
		return
	var inner := Rect2i(0, 0, 1920, 1080)
	assert_eq(_fitted(inner, Rect2i(0, 0, 1920, 1032)), inner, "--resolution 1920x1080 on a screen of that size")
	inner = Rect2i(43, 0, 1280, 720)
	assert_eq(_fitted(inner, Rect2i()), inner, "a screen that gives no size")
