extends GutTest
## The click that brings the window back to the front (planet/sphere/input_guard.gd): as a tap it
## does nothing, held it scoops after a moment. A row of the settings steps back only for a click
## on its ‹ (ui/settings_panel.gd).

const InputProbe := preload("res://tools/input_probe.gd")
const DT: float = 0.05

var _inp: SphereInput
var _hold: bool


func before_each() -> void:
	_hold = Settings.hold_to_scoop
	Settings.hold_to_scoop = true
	_inp = SphereInput.new()
	_inp.enabled = true
	await _tick()


func after_each() -> void:
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, false)
	InputGuard.release_all()
	InputGuard.away = false
	Settings.hold_to_scoop = _hold


func _tick(n: int = 1) -> void:
	for i: int in n:
		await get_tree().physics_frame
		_inp.enabled = not InputGuard.away
		_inp.update(DT)


func _leave_and_return() -> void:
	InputGuard.instance().notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _tick(2)
	assert_false(_inp.enabled)
	InputGuard.instance().notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)


func test_the_returning_click_scoops_only_when_held() -> void:
	await _leave_and_return()
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	await _tick(2)
	assert_false(_inp.scoop_held(), "the click itself does nothing")
	await _tick(8)
	assert_true(_inp.scoop_held(), "held on, it scoops")
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, false)
	await _tick(2)
	assert_false(_inp.scoop_held())
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 200:
		await _tick()
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	await _tick(2)
	assert_true(_inp.scoop_held(), "the next click scoops at once")


func test_the_returning_tap_does_not_flip_toggle_scoop() -> void:
	Settings.hold_to_scoop = false
	await _leave_and_return()
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	await _tick(2)
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, false)
	await _tick(2)
	assert_false(_inp.scoop_held(), "a tap")
	await _leave_and_return()
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, false)
	await _tick(2)
	assert_false(_inp.scoop_held(), "a tap between two ticks")
	await _leave_and_return()
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	await _tick(10)
	assert_true(_inp.scoop_held(), "a hold scoops")
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, false)
	await _tick(2)
	assert_false(_inp.scoop_held(), "and ends when let go")


## Some systems tell the game about the click before they tell it that the window is back.
func test_a_click_that_comes_before_the_window_message() -> void:
	InputGuard.instance().notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await _tick(2)
	InputProbe.mouse_btn(MOUSE_BUTTON_LEFT, true)
	await _tick(2)
	assert_false(_inp.scoop_held())
	await _tick(8)
	assert_true(_inp.scoop_held())


func test_a_press_dragged_off_a_row_does_not_turn_the_next_key_around() -> void:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	var box := VBoxContainer.new()
	box.position = Vector2(100, 100)
	add_child_autofree(box)
	var got: Array[int] = []
	sp._cycler(box, "Row", ["a", "b", "c", "d"], 1, func(i: int) -> void: got.append(i))
	await wait_frames(3)
	var b: Button = box.find_children("*", "Button", true, false)[0]
	var left: Vector2 = b.get_global_rect().position + Vector2(12, 18)
	_mouse(left, true)
	_mouse(left + Vector2(0, 300), false)
	assert_eq(got, [] as Array[int], "let go off the row: nothing")
	b.grab_focus()
	for down: bool in [true, false]:
		var k := InputEventKey.new()
		k.keycode = KEY_ENTER
		k.physical_keycode = KEY_ENTER
		k.pressed = down
		get_viewport().push_input(k)
	assert_eq(got, [2] as Array[int], "Enter goes to the next value")
	_mouse(left, true)
	_mouse(left, false)
	assert_eq(got, [2, 1] as Array[int], "a click on the ‹ still goes back")


func _mouse(at: Vector2, down: bool) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if not down else 0
	get_viewport().push_input(m, true)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = at
	e.global_position = at
	e.pressed = down
	get_viewport().push_input(e, true)
