extends GutTest
## The telescope's view turns with the mouse only while the button is held, also when the button's release
## never reaches it: closed with the button down, or let go in another window. The events are handed to
## the view directly here. In the game the engine sends a release of its own in both cases, so this
## guards the view's own flag and does not show a fault a player has met.

var _profile: Dictionary
var _persist: bool
var _disable_3d: bool


func before_each() -> void:
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	_disable_3d = get_tree().root.disable_3d
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()


func after_each() -> void:
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	get_tree().root.disable_3d = _disable_3d


func _button(view: TelescopeView, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	view._on_view_input(ev)


## How far the view turns when the mouse moves across it.
func _turned(view: TelescopeView) -> float:
	var before := view._yaw
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(100, 0)
	view._on_view_input(ev)
	return absf(view._yaw - before)


func test_a_new_look_through_the_telescope_starts_with_no_button_held() -> void:
	var view: TelescopeView = add_child_autofree(TelescopeView.new())
	view._build()
	assert_eq(_turned(view), 0.0, "a free mouse leaves the view alone")
	_button(view, true)
	assert_gt(_turned(view), 0.1, "with the button held it turns")
	view.is_open = true
	view.close_view()
	await wait_process_frames(2)
	view._build()
	assert_eq(_turned(view), 0.0, "opened again, the mouse is free")
	_button(view, true)
	assert_gt(_turned(view), 0.1, "and holding the button turns it as before")


func test_a_button_let_go_in_another_window_turns_nothing() -> void:
	var view: TelescopeView = add_child_autofree(TelescopeView.new())
	view._build()
	for away: int in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		_button(view, true)
		assert_gt(_turned(view), 0.1, "with the button held it turns")
		view.notification(away)
		assert_eq(_turned(view), 0.0, "back in the game the mouse is free")
