extends GutTest
## Another pad, a wheel or a virtual device can sit on number 0: the player's own then has 1 or more.
func test_a_controller_works_whatever_its_number() -> void:
	for device: int in [0, 1, 3]:
		for pair: Array in [["interact", JOY_BUTTON_A], ["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B], ["pause", JOY_BUTTON_START], ["ui_down", JOY_BUTTON_DPAD_DOWN]]:
			var e := InputEventJoypadButton.new()
			e.device = device
			e.button_index = pair[1]
			e.pressed = true
			assert_true(e.is_action_pressed(pair[0]), "pad %d: %s" % [device, pair[0]])
		for pair: Array in [["scoop", JOY_AXIS_TRIGGER_RIGHT, 1.0], ["move_forward", JOY_AXIS_LEFT_Y, -1.0], ["look_right", JOY_AXIS_RIGHT_X, 1.0], ["ui_down", JOY_AXIS_LEFT_Y, 1.0]]:
			var m := InputEventJoypadMotion.new()
			m.device = device
			m.axis = pair[1]
			m.axis_value = pair[2]
			assert_true(m.is_action_pressed(pair[0]), "pad %d: %s" % [device, pair[0]])


## A screen that opens lets go of every action nothing holds down. It looked for the button on number 0
## and the listed pads only: a pad in use but not listed yet lost its held trigger and stick.
func test_what_the_pad_in_use_holds_counts_as_held() -> void:
	var was: int = Settings.last_pad_device
	Settings.last_pad_device = 2
	for value: float in [1.0, 0.0]:
		var m := InputEventJoypadMotion.new()
		m.device = 2
		m.axis = JOY_AXIS_TRIGGER_RIGHT
		m.axis_value = value
		Input.parse_input_event(m)
		Input.flush_buffered_events()
		assert_eq(InputGuard.bound_down("scoop"), value > 0.5, "RT on pad 2 at %.0f" % value)
	Settings.last_pad_device = was
