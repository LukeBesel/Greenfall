extends GutTest
## A controller goes on sending while another window is in front (InputGuard.away). In the Command view
## its buttons painted, erased and changed the job there; its sticks moved photo mode's camera and the
## Garden Mode cursor.


class _Photo extends PhotoMode:
	func _pad() -> int:
		return 0  # a headless run lists no controller


class _Field:
	var radius: int = 3
	var hex_size: float = 4.0


class _Garden extends Node:
	var field := _Field.new()


class _Placer extends GardenPlacer:
	func _globe() -> bool:
		return false

	func _cam_yaw() -> float:
		return 0.0

	func _refresh() -> void:
		pass


var _away: bool
var _pad: bool
var _device: int


func before_each() -> void:
	_away = InputGuard.away
	_pad = Settings.last_input_pad
	_device = Settings.last_pad_device


func after_each() -> void:
	_stick(0.0)
	_shoulder(false)
	Input.action_release("move_right")
	InputGuard.away = _away
	Settings.last_input_pad = _pad
	Settings.last_pad_device = _device


func _command() -> SphereCommand:
	var command := SphereCommand.new()
	command.cam = autofree(SphereCam.new())
	command.cam.view = "command"
	add_child_autofree(command)
	var crew := SphereCrew.new()
	crew.visuals = false
	crew.set_process(false)
	add_child_autofree(crew)
	crew.units.append({"role": "water"})  # a second job for Y to go to
	command.crew = crew
	return command


func _button(command: SphereCommand, button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	command._unhandled_input(e)


func _stick(v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_RIGHT_X
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _shoulder(down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_RIGHT_SHOULDER
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func test_the_command_view_takes_no_presses_behind_another_window() -> void:
	var command := _command()
	var role: String = command.role
	InputGuard.away = true
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_X]:
		_button(command, button, true)
		assert_eq(command._pad_paint, 0, "no stroke (button %d)" % button)
		_button(command, button, false)
	for button: JoyButton in [JOY_BUTTON_Y, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		_button(command, button, true)
		_button(command, button, false)
	assert_eq(command.role, role, "the same job")
	assert_eq(command.dispatch_hint, "", "and nothing said about the count")
	InputGuard.away = false
	_button(command, JOY_BUTTON_A, true)
	assert_eq(command._pad_paint, 1, "back in the game: A paints")
	_button(command, JOY_BUTTON_A, false)
	_button(command, JOY_BUTTON_Y, true)
	assert_ne(command.role, role, "and Y changes the job")


func test_a_stroke_ends_when_its_button_comes_up_behind_another_window() -> void:
	var command := _command()
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_X]:
		InputGuard.away = false
		_button(command, button, true)
		assert_ne(command._pad_paint, 0, "a stroke (button %d)" % button)
		InputGuard.away = true
		_button(command, button, false)
		assert_eq(command._pad_paint, 0, "let go (button %d)" % button)


func test_photo_mode_stays_behind_another_window() -> void:
	var photo: _Photo = autofree(_Photo.new())
	var yaw: float = photo._t_yaw
	var fov: float = float(photo.values["fov"])
	_stick(1.0)
	_shoulder(true)
	InputGuard.away = true
	photo._poll_input(0.1)
	assert_eq(photo._t_yaw, yaw, "another window is in front: the stick")
	assert_eq(float(photo.values["fov"]), fov, "and the shoulder button")
	InputGuard.away = false
	photo._poll_input(0.1)
	assert_ne(photo._t_yaw, yaw, "back in the game: it turns")
	assert_ne(float(photo.values["fov"]), fov, "and zooms")


func test_the_garden_cursor_stays_behind_another_window() -> void:
	var placer: _Placer = autofree(_Placer.new())
	placer.world = autofree(_Garden.new())
	placer._cursor = autofree(Node3D.new())
	placer._cursor_pos = Vector3(0.5, 0, 0.5)
	placer.is_open = true
	Input.action_press("move_right")
	InputGuard.away = true
	placer._process(0.05)
	assert_eq(placer._cursor_pos, Vector3(0.5, 0, 0.5), "another window is in front")
	InputGuard.away = false
	placer._process(0.05)
	assert_gt(placer._cursor_pos.x, 0.6, "back in the game: it moves")
