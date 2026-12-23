extends GutTest
## Two controllers connected and the second one in the player's hands: the right stick and the
## triggers of photo mode, the Locker, the builder and the telescope read the first one only.

var _pad_dev: int
var _calm: bool


func before_each() -> void:
	_pad_dev = Settings.last_pad_device
	_calm = Settings.reduced_motion
	Settings.reduced_motion = true  # nothing turns by itself


func after_each() -> void:
	for axis: JoyAxis in [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_RIGHT]:
		_axis(axis, 0.0)
	Settings.last_pad_device = _pad_dev
	Settings.last_input_pad = false
	Settings.reduced_motion = _calm


func _axis(axis: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 1
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func test_photo_mode_turns_and_zooms_with_the_second_controller() -> void:
	var pm: PhotoMode = autofree(PhotoMode.new())
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	assert_eq(Settings.last_pad_device, 1, "the second controller is the one in use")
	var yaw: float = pm._t_yaw
	pm._poll_input(0.1)
	assert_lt(pm._t_yaw, yaw - 0.05, "the right stick turns round Lumi")
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	var far: float = pm.values["distance"]
	pm._poll_input(0.1)
	assert_lt(float(pm.values["distance"]), far - 0.1, "the trigger comes closer")


func test_the_locker_stand_turns_with_the_second_controller() -> void:
	var stand: Control = (load("res://ui/locker_studio.gd") as GDScript).new()
	add_child_autofree(stand)
	stand.set("spin", 0.0)
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	var pivot: Node3D = stand.get("_pivot")
	var was: float = pivot.rotation.y
	stand.call("_process", 0.1)
	assert_gt(pivot.rotation.y, was + 0.05)


func test_the_telescope_turns_with_the_second_controller() -> void:
	var view := TelescopeView.new()
	add_child_autofree(view)
	view._cam = Camera3D.new()
	view._reticle = Control.new()
	view.add_child(view._cam)
	view.add_child(view._reticle)
	view.set_process(false)
	view.is_open = true
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	var was: float = view._yaw
	view._process(0.1)
	view.is_open = false
	assert_lt(view._yaw, was - 0.05)
