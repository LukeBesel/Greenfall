extends GutTest
## A controller goes on sending while another window is in front (InputGuard.away). Its buttons still
## worked every screen there: they painted in the Command view, placed decorations, took photos, pressed
## menu buttons. InputGuard now keeps the presses from all of them. What asks Input itself (photo mode's
## sticks, the Garden Mode cursor, Juno's scan) looks at InputGuard.behind(). Both only where the window
## surely is behind another one: a lost message must not lock out a player with only a controller.


## Counts the controller events that reach a screen.
class _Screen extends Node:
	var presses: int = 0
	var releases: int = 0

	func _input(event: InputEvent) -> void:
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			if event.is_pressed():
				presses += 1
			else:
				releases += 1


class _Photo extends PhotoMode:
	var did: Array[String] = []

	func _pad() -> int:
		return 0  # a headless run lists no controller

	func capture() -> String:
		did.append("photo")
		return ""

	func close() -> void:
		did.append("close")


class _Field:
	var radius: int = 3
	var hex_size: float = 4.0


class _Garden extends Node:
	var field := _Field.new()


class _Placer extends GardenPlacer:
	var did: Array[String] = []

	func _globe() -> bool:
		return false

	func _cam_yaw() -> float:
		return 0.0

	func _refresh() -> void:
		pass

	func try_place() -> bool:
		did.append("place")
		return true

	func pick_up() -> bool:
		did.append("pick up")
		return true

	func close() -> void:
		did.append("close")


class _Juno extends GlimDirector:
	var scans: int = 0

	func _blocked() -> bool:
		return false

	func ask_scan() -> void:
		scans += 1


var _away: bool
var _pad: bool
var _device: int


func before_all() -> void:
	InputGuard.install()
	await wait_process_frames(2)


func before_each() -> void:
	_away = InputGuard.away
	_pad = Settings.last_input_pad
	_device = Settings.last_pad_device
	_window(InputGuard.Front.NO)


func after_each() -> void:
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_RIGHT_SHOULDER]:
		_button(button, false)
	for axis: JoyAxis in [JOY_AXIS_RIGHT_X, JOY_AXIS_TRIGGER_RIGHT]:
		_axis(axis, 0.0)
	Input.action_release("move_right")
	Input.action_release("glim_scan")
	InputGuard.front_fn = Callable()
	InputGuard.away = _away
	Settings.last_input_pad = _pad
	Settings.last_pad_device = _device


## What the system says about the game's window (a headless run has none).
func _window(front: int) -> void:
	InputGuard.front_fn = func() -> int: return front


## The controller's own button, on the way every press of the player takes.
func _button(button: JoyButton, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func _axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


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


## A scene loaded after the guard (the second world of a session) gets _input before what stands
## above it in the tree: the guard has to move under it.
func test_a_screen_gets_only_the_releases_behind_another_window() -> void:
	var screen := _Screen.new()
	autofree(screen)
	get_tree().root.add_child(screen)
	await wait_process_frames(2)
	var buttons: Array[JoyButton] = [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_BACK,
		JOY_BUTTON_START, JOY_BUTTON_DPAD_UP]
	InputGuard.away = true
	for button: JoyButton in buttons:
		_button(button, true)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	assert_eq(screen.presses, 0, "another window is in front")
	for button: JoyButton in buttons:
		_button(button, false)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	assert_eq(screen.releases, buttons.size() + 1, "letting go goes through")
	InputGuard.away = false
	_button(JOY_BUTTON_A, true)
	assert_eq(screen.presses, 1, "back in the game")


func test_only_a_windows_or_macos_window_is_believed() -> void:
	for server: String in ["Windows", "macOS"]:
		assert_eq(InputGuard.front(server, false, false), InputGuard.Front.NO, "%s, another window in front" % server)
		assert_eq(InputGuard.front(server, true, false), InputGuard.Front.YES, "%s, the game in front" % server)
		assert_eq(InputGuard.front(server, false, true), InputGuard.Front.UNKNOWN, "%s on a handheld with Linux" % server)
	for server: String in ["X11", "Wayland", "headless"]:
		for focused: bool in [false, true]:
			assert_eq(InputGuard.front(server, focused, false), InputGuard.Front.UNKNOWN, server)


## The message that the window is back was lost, and the player has no key and no mouse at hand.
func test_a_press_goes_through_when_the_window_says_it_is_in_front() -> void:
	var screen := _Screen.new()
	autofree(screen)
	get_tree().root.add_child(screen)
	await wait_process_frames(2)
	_window(InputGuard.Front.YES)
	InputGuard.away = true
	_axis(JOY_AXIS_RIGHT_X, 0.1)
	_button(JOY_BUTTON_A, false)
	assert_true(InputGuard.away, "a resting stick and a release say nothing")
	_button(JOY_BUTTON_A, true)
	assert_eq(screen.presses, 1, "the very first press counts")
	assert_false(InputGuard.away, "and the window is back, for Lumi too")
	InputGuard.away = true
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	assert_eq(screen.presses, 2, "a trigger as well")
	assert_false(InputGuard.away)


## Linux: nothing is kept from the player, whatever message is missing. Only Lumi waits, as before.
func test_on_linux_a_controller_works_as_before() -> void:
	var screen := _Screen.new()
	autofree(screen)
	get_tree().root.add_child(screen)
	await wait_process_frames(2)
	_window(InputGuard.Front.UNKNOWN)
	InputGuard.away = true
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]:
		_button(button, true)
		_button(button, false)
	assert_eq(screen.presses, 3, "every press goes through")
	assert_true(InputGuard.away, "Lumi waits for the message or a key")
	var photo: _Photo = autofree(_Photo.new())
	var yaw: float = photo._t_yaw
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	photo._poll_input(0.1)
	assert_ne(photo._t_yaw, yaw, "photo mode turns")
	var placer: _Placer = _garden_cursor()
	Input.action_press("move_right")
	placer._process(0.05)
	assert_gt(placer._cursor_pos.x, 0.6, "the Garden Mode cursor moves")
	var juno: _Juno = autofree(_Juno.new())
	juno.world = autofree(Node.new())
	Input.action_press("glim_scan")
	juno._input_poll(0.1)
	Input.action_release("glim_scan")
	juno._input_poll(0.1)
	assert_eq(juno.scans, 1, "Juno scans")


func test_a_menu_button_is_not_pressed_behind_another_window() -> void:
	var b := Button.new()
	add_child_autofree(b)
	b.grab_focus()
	var hits: Array[int] = []
	b.pressed.connect(func() -> void: hits.append(1))
	InputGuard.away = true
	_button(JOY_BUTTON_A, true)
	_button(JOY_BUTTON_A, false)
	assert_eq(hits.size(), 0, "another window is in front")
	InputGuard.away = false
	_button(JOY_BUTTON_A, true)
	_button(JOY_BUTTON_A, false)
	assert_eq(hits.size(), 1, "back in the game: A presses it")


func test_the_command_view_takes_no_presses_behind_another_window() -> void:
	var command := _command()
	var role: String = command.role
	InputGuard.away = true
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_X]:
		_button(button, true)
		assert_eq(command._pad_paint, 0, "no stroke (button %d)" % button)
		_button(button, false)
	for button: JoyButton in [JOY_BUTTON_Y, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		_button(button, true)
		_button(button, false)
	assert_eq(command.role, role, "the same job")
	assert_eq(command.dispatch_hint, "", "and nothing said about the count")
	InputGuard.away = false
	_button(JOY_BUTTON_A, true)
	assert_eq(command._pad_paint, 1, "back in the game: A paints")
	_button(JOY_BUTTON_A, false)
	_button(JOY_BUTTON_Y, true)
	assert_ne(command.role, role, "and Y changes the job")


func test_a_stroke_ends_when_its_button_comes_up_behind_another_window() -> void:
	var command := _command()
	for button: JoyButton in [JOY_BUTTON_A, JOY_BUTTON_X]:
		InputGuard.away = false
		_button(button, true)
		assert_ne(command._pad_paint, 0, "a stroke (button %d)" % button)
		InputGuard.away = true
		_button(button, false)
		assert_eq(command._pad_paint, 0, "let go (button %d)" % button)


func test_photo_mode_takes_no_photo_behind_another_window() -> void:
	var photo := _Photo.new()
	photo._panel = autofree(PhotoPanel.new())
	add_child_autofree(photo)
	photo.set_process(false)
	photo.is_open = true
	for away: bool in [true, false]:
		InputGuard.away = away
		for button: JoyButton in [JOY_BUTTON_X, JOY_BUTTON_B]:
			_button(button, true)
			_button(button, false)
		if away:
			assert_eq(photo.did, [] as Array[String], "another window is in front")
	assert_eq(photo.did, ["photo", "close"] as Array[String], "back in the game")


func test_garden_mode_places_nothing_behind_another_window() -> void:
	var placer := _Placer.new()
	add_child_autofree(placer)
	placer.set_process(false)
	placer.is_open = true
	for away: bool in [true, false]:
		InputGuard.away = away
		_button(JOY_BUTTON_A, true)
		_button(JOY_BUTTON_A, false)
		_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		_button(JOY_BUTTON_B, true)
		_button(JOY_BUTTON_B, false)
		if away:
			assert_eq(placer.did, [] as Array[String], "another window is in front")
	assert_eq(placer.did, ["place", "pick up", "close"] as Array[String], "back in the game")


func test_photo_mode_stays_behind_another_window() -> void:
	var photo: _Photo = autofree(_Photo.new())
	var yaw: float = photo._t_yaw
	var fov: float = float(photo.values["fov"])
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	InputGuard.away = true
	photo._poll_input(0.1)
	assert_eq(photo._t_yaw, yaw, "another window is in front: the stick")
	assert_eq(float(photo.values["fov"]), fov, "and the shoulder button")
	InputGuard.away = false
	photo._poll_input(0.1)
	assert_ne(photo._t_yaw, yaw, "back in the game: it turns")
	assert_ne(float(photo.values["fov"]), fov, "and zooms")


func _garden_cursor() -> _Placer:
	var placer: _Placer = autofree(_Placer.new())
	placer.world = autofree(_Garden.new())
	placer._cursor = autofree(Node3D.new())
	placer._mouse_row = autofree(PanelContainer.new())
	placer._mouse_row.visible = false
	placer._cursor_pos = Vector3(0.5, 0, 0.5)
	placer.is_open = true
	return placer


func test_the_garden_cursor_stays_behind_another_window() -> void:
	var placer: _Placer = _garden_cursor()
	Input.action_press("move_right")
	InputGuard.away = true
	placer._process(0.05)
	assert_eq(placer._cursor_pos, Vector3(0.5, 0, 0.5), "another window is in front")
	InputGuard.away = false
	placer._process(0.05)
	assert_gt(placer._cursor_pos.x, 0.6, "back in the game: it moves")


func test_juno_scans_nothing_behind_another_window() -> void:
	var juno: _Juno = autofree(_Juno.new())
	juno.world = autofree(Node.new())
	for away: bool in [true, false]:
		InputGuard.away = away
		Input.action_press("glim_scan")
		juno._input_poll(0.1)
		Input.action_release("glim_scan")
		juno._input_poll(0.1)
		if away:
			assert_eq(juno.scans, 0, "another window is in front")
	assert_eq(juno.scans, 1, "back in the game")
