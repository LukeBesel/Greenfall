extends GutTest
## O214 · Switch devices during a held interaction on a moving platform and check cancellation.
## Base 6762a034 has no moving platform (Tidewell's raft is anchored; SphereMotor has no platform
## velocity). The closest real "moving" carrier is the hover-sled (player/vehicle.gd), which rides on
## Lumi's own motor. Held interactions on this SHA: the scoop (Hold and Toggle), the sled's boost, the
## pad's map button long press (ui/pad_hold.gd), and the sled's own interact press.
## Real Input singleton (Input.parse_input_event), real Settings._input device switching
## (InputDevice), real SphereInput.update, real PadHold, real HoverSled.mount/_unhandled_input.

const DT := 1.0 / 60.0

var _hold_mode: bool
var _pad_was: bool


func before_each() -> void:
	_hold_mode = Settings.hold_to_scoop
	_pad_was = Settings.last_input_pad
	Settings.last_input_pad = false


func after_each() -> void:
	for e: InputEvent in [_key(KEY_X, false), _key(KEY_SHIFT, false), _key(KEY_E, false),
			_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0), _axis(JOY_AXIS_LEFT_X, 0.0), _button(JOY_BUTTON_LEFT_STICK, false),
			_button(JOY_BUTTON_BACK, false), _button(JOY_BUTTON_A, false)]:
		Input.parse_input_event(e)
	Input.flush_buffered_events()
	Settings.hold_to_scoop = _hold_mode
	Settings.last_input_pad = _pad_was


func _key(code: Key, down: bool, echo := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	e.echo = echo
	return e


func _axis(axis: JoyAxis, v: float, device := 0) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = device
	e.axis = axis
	e.axis_value = v
	return e


func _button(b: JoyButton, down: bool, device := 0) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = device
	e.button_index = b
	e.pressed = down
	return e


## The real path a device event takes: the engine's action state, then Settings' device switch.
func _send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()
	Settings._input(e)


func _tick(si: SphereInput, n: int) -> void:
	for i: int in n:
		si.update(DT)


func _source() -> SphereInput:
	var si := SphereInput.new()
	si.body = null
	_tick(si, 2)
	return si


# --- Scoop, Hold mode ------------------------------------------------------------------------

func test_hold_scoop_key_then_switch_to_pad_then_release_key() -> void:
	Settings.hold_to_scoop = true
	var si := _source()
	var switched: Array = []
	var cb := func(p: bool) -> void: switched.append(p)
	Settings.input_device_changed.connect(cb)
	_send(_key(KEY_X, true))
	_tick(si, 3)
	assert_true(si.scoop_held(), "key holds the scoop")
	_send(_axis(JOY_AXIS_LEFT_X, 0.0))
	_send(_axis(JOY_AXIS_LEFT_X, 0.9))  # steer the sled with the stick: device switches to pad
	assert_true(Settings.last_input_pad, "device switched to the pad")
	_tick(si, 3)
	assert_true(si.scoop_held(), "the key is still physically down: the scoop stays on")
	_send(_key(KEY_X, false))
	_tick(si, 1)
	assert_false(si.scoop_held(), "releasing the old device's key ends the hold at once")
	Settings.input_device_changed.disconnect(cb)
	assert_eq(switched, [true])


func test_hold_scoop_trigger_then_switch_to_keyboard_then_release_trigger() -> void:
	Settings.hold_to_scoop = true
	var si := _source()
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	assert_true(Settings.last_input_pad)
	_tick(si, 3)
	assert_true(si.scoop_held())
	_send(_key(KEY_SHIFT, true))  # boost on the keyboard: device switches back
	assert_false(Settings.last_input_pad)
	_tick(si, 2)
	assert_true(si.scoop_held(), "trigger still down")
	assert_true(si.boost_held(), "boost from the other device")
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_tick(si, 1)
	assert_false(si.scoop_held(), "trigger released: scoop off")
	assert_true(si.boost_held(), "the keyboard boost is unaffected")
	_send(_key(KEY_SHIFT, false))
	assert_false(si.boost_held())


## A pad unplugged mid-hold sends no release event; Godot 4.7.2 removes that device's action state
## (core/input/input.cpp Input::joy_connection_changed, lines 686-695). For a poller like SphereInput
## that is the same as the trigger reading 0: modelled with a 0 reading, not a real unplug.
func test_hold_scoop_trigger_cleared_like_an_unplug() -> void:
	Settings.hold_to_scoop = true
	var si := _source()
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	_tick(si, 3)
	assert_true(si.scoop_held())
	Input.parse_input_event(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))  # engine state only, Settings never sees it
	Input.flush_buffered_events()
	_tick(si, 1)
	assert_false(si.scoop_held(), "cleared state ends the hold")


# --- Scoop, Toggle mode ------------------------------------------------------------------------

func test_toggle_scoop_long_hold_across_a_switch_works_as_a_hold() -> void:
	Settings.hold_to_scoop = false
	var si := _source()
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	_tick(si, 30)  # 0.5 s, past scoop_tap_s 0.3
	_send(_key(KEY_SHIFT, true))
	assert_false(Settings.last_input_pad)
	_tick(si, 2)
	assert_true(si.scoop_held())
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_tick(si, 1)
	assert_false(si.scoop_held(), "a long press is a hold: letting go ends it, on any device")


func test_toggle_scoop_tap_then_switch_flips_exactly_once_per_press() -> void:
	Settings.hold_to_scoop = false
	var si := _source()
	var st := {"flips": 0, "was": si.scoop_held()}  # lambdas capture locals by value
	var watch := func() -> void:
		var now: bool = si.scoop_held()
		if now != bool(st.was):
			st.flips += 1
		st.was = now
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	for i: int in 6:
		_tick(si, 1)
		watch.call()
	_send(_key(KEY_X, true))  # keyboard scoop pressed while the trigger is still down
	for i: int in 6:
		_tick(si, 1)
		watch.call()
	_send(_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	for i: int in 6:
		_tick(si, 1)
		watch.call()
	assert_eq(int(st.flips), 1, "one combined press (pad then key, overlapping) is one toggle on")
	assert_true(si.scoop_held())
	_send(_key(KEY_X, false))
	_tick(si, 2)
	watch.call()
	assert_eq(int(st.flips), 1, "the key held 0.2 s (< tap) and released: still on")
	_send(_key(KEY_X, true))
	_tick(si, 2)
	_send(_key(KEY_X, false))
	_tick(si, 2)
	watch.call()
	assert_eq(int(st.flips), 2, "a fresh keyboard tap turns it off")
	assert_false(si.scoop_held())


# --- The pad's map button: hold View 0.5 s for the goal tracker -----------------------------

func _pad_hold() -> PadHold:
	var ph := PadHold.new()
	add_child_autofree(ph)
	ph.set_process(false)  # driven by hand: one call per frame
	return ph


func _frames(ph: PadHold, seconds: float) -> void:
	for i: int in int(round(seconds / DT)):
		ph._process(DT)


func test_pad_hold_keyboard_switch_mid_hold_keeps_the_physical_hold() -> void:
	var ph := _pad_hold()
	var sent: Array = []
	ph.sent.connect(func(a: String) -> void: sent.append(a))
	Settings.last_input_pad = true
	ph._input(_button(JOY_BUTTON_BACK, true))
	_frames(ph, 0.2)
	_send(_key(KEY_SHIFT, true))  # boost on the keyboard while View is held
	assert_false(Settings.last_input_pad)
	_frames(ph, 0.4)
	assert_eq(sent, ["toggle_goals"], "View is still down: the long press is legitimate")
	ph._input(_button(JOY_BUTTON_BACK, false))
	assert_eq(sent, ["toggle_goals"], "no short action after a long one")


## Unplugging the pad in use mid-hold: Godot delivers no release event, only the signal. The hold
## should be cancelled (the button is gone). Base 6762a034: it is not. The two REPRODUCES asserts
## state the base behaviour; with the proposed docs/opus/O214.md diff exactly those two flip.
func test_pad_hold_unplug_mid_hold_cancels() -> void:
	var ph := _pad_hold()
	var sent: Array = []
	ph.sent.connect(func(a: String) -> void: sent.append(a))
	Settings.last_input_pad = true
	Settings.last_pad_device = 0
	ph._input(_button(JOY_BUTTON_BACK, true))
	_frames(ph, 0.2)
	assert_gt(PadHold.progress("toggle_goals"), 0.0, "fill showing")
	ph._on_joy_connection(0, false)  # what Input.joy_connection_changed delivers
	_frames(ph, 0.5)
	assert_eq(sent, ["toggle_goals"], "REPRODUCES: a gone controller still toggles the goals (want [])")
	_frames(ph, 0.2)
	assert_eq(PadHold.progress("toggle_goals"), 1.0, "REPRODUCES: the amber fill stays full until View is pressed again (want 0)")
	ph._input(_button(JOY_BUTTON_BACK, true))
	ph._input(_button(JOY_BUTTON_BACK, false))
	assert_eq(sent.back(), "open_globe", "after reconnecting, a fresh View tap is a normal tap (the map)")
	assert_eq(sent.count("toggle_goals"), sent.size() - 1, "and never a second goal toggle")


## A second pad unplugged while the first one holds View: the hold is the first pad's and continues.
func test_pad_hold_other_pad_unplugged_keeps_the_hold() -> void:
	var ph := _pad_hold()
	var sent: Array = []
	ph.sent.connect(func(a: String) -> void: sent.append(a))
	Settings.last_input_pad = true
	Settings.last_pad_device = 0
	ph._input(_button(JOY_BUTTON_BACK, true, 0))
	_frames(ph, 0.2)
	ph._on_joy_connection(1, false)
	_frames(ph, 0.4)
	assert_eq(sent, ["toggle_goals"])


# --- The sled's own interact while riding -------------------------------------------------------

func test_sled_interact_is_one_edge_per_press_across_devices() -> void:
	var lumi := Patch.new()
	add_child_autofree(lumi)
	lumi.sphere_motor = SphereMotor.new()
	var sled := HoverSled.new()
	sled.lumi = lumi
	add_child_autofree(sled)
	sled.mount()
	assert_true(sled.mounted)
	var e := InputEventAction.new()
	e.action = "interact"
	# Held E repeats as echo events while riding: none of them throws Lumi off.
	for i: int in 10:
		sled._unhandled_input(_key(KEY_E, true, true))
	assert_true(sled.mounted, "key echo is not a press")
	# Switching to the pad: the stick and the trigger are not interact.
	sled._unhandled_input(_axis(JOY_AXIS_LEFT_X, 0.9))
	sled._unhandled_input(_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	assert_true(sled.mounted)
	# The keyboard's key-up while the pad is in use.
	sled._unhandled_input(_key(KEY_E, false))
	assert_true(sled.mounted, "a release never dismounts")
	sled._unhandled_input(_button(JOY_BUTTON_A, true))
	assert_false(sled.mounted, "one fresh press on the new device: one dismount")
	sled._unhandled_input(_button(JOY_BUTTON_A, false))
	assert_false(sled.mounted)
