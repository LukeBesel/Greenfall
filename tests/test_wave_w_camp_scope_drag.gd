extends GutTest
## Closed with Esc while the mouse button was held to turn the view, the telescope never heard the
## button's release. Opened again, it turned with every move of the mouse until the next click.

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
