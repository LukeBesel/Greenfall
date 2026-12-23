extends GutTest
## The telescope's view turns with the mouse while the button is held. Closed with Esc while it was held,
## or let go in another window, it turned with every move of a free mouse until the next click: the engine
## lets go for a control that is hidden or whose window loses the focus, but keeps that event from scripts.
## The mouse here goes through a viewport as in the game, so the engine's own part is in the test.

const AT := Vector2(640, 360)

var _profile: Dictionary
var _persist: bool
var _disable_3d: bool
var _screen: SubViewport
var _heard: int = 0


func before_each() -> void:
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_disable_3d = get_tree().root.disable_3d
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	_screen = add_child_autofree(SubViewport.new())
	_screen.size = Vector2i(1280, 720)
	_screen.notification(NOTIFICATION_VP_MOUSE_ENTER)  # headless there is no cursor to enter it


func after_each() -> void:
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	get_tree().root.disable_3d = _disable_3d


## Build the view as open_view() does, without pausing the game.
func _look(view: TelescopeView) -> void:
	view._build()
	view._root.visible = true
	view._tex.gui_input.connect(_on_heard)
	await wait_process_frames(2)


func _on_heard(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		_heard += 1


func _button(down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = AT
	ev.global_position = AT
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	_screen.push_input(ev, true)


## How far the view turns when the mouse moves across it.
func _turned(view: TelescopeView) -> float:
	var before := view._yaw
	_heard = 0
	var ev := InputEventMouseMotion.new()
	ev.position = AT
	ev.global_position = AT
	ev.relative = Vector2(100, 0)
	_screen.push_input(ev, true)
	assert_gt(_heard, 0, "the mouse is over the view")
	return absf(view._yaw - before)


func test_a_new_look_through_the_telescope_starts_with_no_button_held() -> void:
	var view := TelescopeView.new()
	_screen.add_child(view)
	await _look(view)
	assert_eq(_turned(view), 0.0, "a free mouse leaves the view alone")
	_button(true)
	assert_gt(_turned(view), 0.1, "with the button held it turns")
	view.is_open = true
	view.close_view()
	_button(false)  # let go after Esc
	await wait_process_frames(2)
	await _look(view)
	assert_eq(_turned(view), 0.0, "opened again, the mouse is free")
	_button(true)
	assert_gt(_turned(view), 0.1, "and holding the button turns it as before")
	_button(false)
	assert_eq(_turned(view), 0.0, "until it is let go")


func test_a_button_let_go_in_another_window_turns_nothing() -> void:
	var view := TelescopeView.new()
	_screen.add_child(view)
	await _look(view)
	for away: int in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_button(true)
		assert_gt(_turned(view), 0.1, "with the button held it turns")
		_screen.propagate_notification(away)  # as a window tells everything in it
		assert_eq(_turned(view), 0.0, "back in the game the mouse is free (%d)" % away)
