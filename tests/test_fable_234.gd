extends "res://tests/test_settings.gd"

func test_trigger_equivalence() -> void:
	var threshold := InputFeel.num("scoop_tap_s")
	var hold := Settings.hold_to_scoop
	Settings.hold_to_scoop = false
	for source in ["mouse","trigger","rebind"]:
		if source=="rebind": Settings.set_binding("scoop",_key(KEY_I))
		for offset in [-0.01,0.01]:
			var inp := SphereInput.new()
			inp.enabled=true
			inp.update(0.01)
			for down in [true,true,false]:
				match source:
					"mouse": InputProbe.mouse_btn(MOUSE_BUTTON_LEFT,down)
					"trigger": InputProbe.axis(JOY_AXIS_TRIGGER_RIGHT,1.0 if down else 0.0)
					"rebind": InputProbe.key(KEY_I,down)
				Input.flush_buffered_events()
				inp.update(threshold+offset)
				assert_eq(inp.scoop_held(),down or offset<0,source)
	Settings.hold_to_scoop=hold
