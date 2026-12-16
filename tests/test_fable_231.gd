extends GutTest

func test_chords_across_overlays() -> void:
	var guard: InputGuard = autofree(InputGuard.new())
	var paused := get_tree().paused
	for overlay in [true,false]:
		get_tree().paused = overlay
		for reason in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT,Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT,Node.NOTIFICATION_APPLICATION_PAUSED]:
			for reconnect in [true,false]:
				Input.action_press("move_forward")
				Input.action_press("look_right")
				if reconnect: Input.joy_connection_changed.emit(42,false)
				guard.notification(reason)
				if reconnect: Input.joy_connection_changed.emit(42,true)
				guard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
				assert_false(Input.is_action_pressed("move_forward"))
				assert_false(Input.is_action_pressed("look_right"))
				assert_true(guard.settling())
	get_tree().paused = paused
