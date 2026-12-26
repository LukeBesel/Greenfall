extends GutTest
## The three turntables that a drag turns: Lumi's style page, Juno's looks, the robots and the ship in the
## Locker. With the button let go in another window, or after the page had gone, they turned with every
## move of a free mouse until the next click. The mouse here goes through a viewport as in the game.

const JunoStudio := preload("res://ui/glim_studio.gd")
const LockerStudio := preload("res://ui/locker_studio.gd")
const AT := Vector2(100, 90)

var _screen: SubViewport
var _heard: int = 0


func before_each() -> void:
	_screen = add_child_autofree(SubViewport.new())
	_screen.size = Vector2i(640, 480)
	_screen.notification(NOTIFICATION_VP_MOUSE_ENTER)  # headless there is no cursor to enter it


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


## How far the model turns when the mouse moves across it.
func _turned(angle: Callable) -> float:
	var before: float = angle.call()
	_heard = 0
	var ev := InputEventMouseMotion.new()
	ev.position = AT
	ev.global_position = AT
	ev.relative = Vector2(100, 0)
	_screen.push_input(ev, true)
	assert_gt(_heard, 0, "the mouse is over the model")
	return absf(float(angle.call()) - before)


func _check(view: Control, angle: Callable) -> void:
	_screen.add_child(view)
	view.mouse_filter = Control.MOUSE_FILTER_STOP  # the Locker's own stage() sets this
	view.gui_input.connect(_on_heard)
	await wait_process_frames(2)
	assert_eq(_turned(angle), 0.0, "a free mouse leaves it alone")
	for away: int in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_button(true)
		assert_gt(_turned(angle), 0.1, "with the button held it turns")
		_screen.propagate_notification(away)  # as a window tells everything in it
		assert_eq(_turned(angle), 0.0, "back in the game the mouse is free (%d)" % away)
	_button(true)
	assert_gt(_turned(angle), 0.1, "with the button held it turns")
	view.hide()
	_button(false)  # let go while the page is away
	view.show()
	await wait_process_frames(2)
	assert_eq(_turned(angle), 0.0, "shown again, the mouse is free")


func test_lumis_turntable() -> void:
	var view := LumiPreview.new()
	await _check(view, func() -> float: return view._yaw)


func test_junos_turntable() -> void:
	var view := JunoStudio.new()
	await _check(view, func() -> float: return view._angle)


func test_the_lockers_turntable() -> void:
	var view := LockerStudio.new()
	await _check(view, func() -> float: return view._pivot.rotation.y)
