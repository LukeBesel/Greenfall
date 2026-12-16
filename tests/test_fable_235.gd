extends "res://tests/test_settings.gd"

func test_disconnect_while_remapping() -> void:
	Settings.set_binding("move_forward",_key(KEY_I))
	var pad := _joy(JOY_BUTTON_Y)
	Settings.set_binding("drop",pad)
	for lost in [true,false]:
		Input.action_press("move_forward")
		Input.action_press("drop")
		assert_eq(Settings.find_conflict("interact",pad),"drop")
		if lost: Input.joy_connection_changed.emit(42,false)
		var released := InputGuard.release_orphans(["move_forward","drop"])
		assert_false(Input.is_action_pressed("move_forward"))
		assert_false(Input.is_action_pressed("drop"))
		if lost: Input.joy_connection_changed.emit(42,true)
		assert_eq(Settings.event_label(Settings.binding("move_forward",false)),"I")
		assert_true(Settings.same_event(pad,Settings.binding("drop",true)))
		print("F235 lost=",lost," orphan releases=",released)
