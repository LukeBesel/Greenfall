extends GutTest
## A controller goes on sending while another window is in front. Lumi's keys rest then
## (SphereInput.keys_withheld); the camera, the Command view and the map went on turning with the stick.
## They rest only where the window surely is behind another one. On Linux they go on as before.

var _away: bool
var _pad: bool
var _flags: Dictionary


func before_each() -> void:
	_away = InputGuard.away
	_pad = Settings.last_input_pad
	_flags = GameState.flags
	GameState.flags = _flags.duplicate()
	_window(InputGuard.Front.NO)


func after_each() -> void:
	Input.action_release("look_right")
	Input.action_release("move_right")
	InputGuard.front_fn = Callable()
	InputGuard.away = _away
	Settings.last_input_pad = _pad
	GameState.flags = _flags


## What the system says about the game's window (a headless run has none).
func _window(front: int) -> void:
	InputGuard.front_fn = func() -> int: return front


func test_the_stick_turns_the_camera_only_with_the_window_in_front() -> void:
	var target := Node3D.new()
	var cam := SphereCam.new()
	add_child_autofree(target)
	add_child_autofree(cam)
	cam.set_process(false)
	target.position = Vector3.UP * cam.surface.radius
	cam.target = target
	cam.reset_frame(Vector3.FORWARD)
	Input.action_press("look_right")
	InputGuard.away = true
	var yaw: float = cam.look_yaw
	for i: int in 10:
		cam.update_camera(0.05)
	assert_almost_eq(cam.look_yaw, yaw, 0.0001, "another window is in front")
	_window(InputGuard.Front.UNKNOWN)
	for i: int in 10:
		cam.update_camera(0.05)
	assert_gt(absf(cam.look_yaw - yaw), 0.3, "Linux: it turns as before")
	_window(InputGuard.Front.NO)
	InputGuard.away = false
	yaw = cam.look_yaw
	for i: int in 10:
		cam.update_camera(0.05)
	assert_gt(absf(cam.look_yaw - yaw), 0.3, "back in the game: it turns again")


func test_the_command_view_stays_behind_another_window() -> void:
	var cam: SphereCam = autofree(SphereCam.new())  # not in the tree: only the panning is wanted
	cam.surface = SphereSurface.new()
	cam.target = Node3D.new()
	add_child_autofree(cam.target)
	cam.target.position = Vector3.UP * cam.surface.radius
	cam.view = "command"
	var command := SphereCommand.new()
	command.cam = cam
	add_child_autofree(command)
	command._was_command = true  # open already
	Input.action_press("move_right")
	InputGuard.away = true
	command._process(0.1)
	assert_eq(cam.command_focus, Vector3.ZERO, "another window is in front")
	_window(InputGuard.Front.UNKNOWN)
	command._process(0.1)
	assert_ne(cam.command_focus, Vector3.ZERO, "Linux: it moves as before")
	_window(InputGuard.Front.NO)
	InputGuard.away = false
	var focus: Vector3 = cam.command_focus
	command._process(0.1)
	assert_ne(cam.command_focus, focus, "back in the game: it moves")


func test_the_map_stays_behind_another_window() -> void:
	GameState.flags["map_turned"] = true
	var map := GlobeView.new()
	map.planet = PlanetData.new()
	map.areas_fn = func() -> Array: return [{"name": "Old Town", "ok": 37, "n": 120, "kind": "home", "here": true}]
	add_child_autofree(map)
	map.set_process(false)
	map.is_open = true
	Input.action_press("look_right")
	_shoulder(true)
	InputGuard.away = true
	var yaw: float = map._yaw
	var zoom: float = map._zoom_to
	map._process(0.1)
	assert_eq(map._yaw, yaw, "another window is in front: the stick")
	assert_eq(map._zoom_to, zoom, "and the shoulder button")
	_window(InputGuard.Front.UNKNOWN)
	map._process(0.1)
	assert_gt(map._yaw, yaw + 0.1, "Linux: it turns as before")
	assert_lt(map._zoom_to, zoom, "and zooms")
	_window(InputGuard.Front.NO)
	InputGuard.away = false
	yaw = map._yaw
	zoom = map._zoom_to
	map._process(0.1)
	assert_gt(map._yaw, yaw + 0.1, "back in the game: it turns")
	assert_lt(map._zoom_to, zoom, "and zooms")
	_shoulder(false)
	map.is_open = false


## The controller's own button for zooming in.
func _shoulder(down: bool) -> void:
	var e := Settings.binding("zoom_in", true).duplicate() as InputEventJoypadButton
	e.device = Settings.last_pad_device
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
