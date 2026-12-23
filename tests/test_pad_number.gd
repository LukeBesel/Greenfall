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
