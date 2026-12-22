extends GutTest
## Controller-only play: the gaps tools/walk_controller.gd found, kept shut. Real joypad button
## events through the game's input map.


func _press(btn: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = btn
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func test_the_dpad_stays_in_a_profile_question() -> void:
	var picker := ProfilePicker.new()
	add_child_autofree(picker)
	picker.open_picker()
	picker._new(2, true)  # the name box of a new game
	await wait_process_frames(3)
	var box: Control = picker.get("_dialog") as Control
	assert_true(box != null and box.is_ancestor_of(_focus()), "the box opens with the focus")
	for b: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_UP]:
		await _press(b)
		assert_true(_focus() != null and box.is_ancestor_of(_focus()), "D-pad never leaves the box")
	await _press(JOY_BUTTON_B)
	await wait_process_frames(3)
	assert_null(picker.get("_dialog"), "B closes it")
	assert_true(_focus() is Button and picker.is_ancestor_of(_focus()), "the page takes the focus back")


func test_the_dpad_walks_the_locker_builder_footer() -> void:
	var box := VBoxContainer.new()
	box.size = Vector2(1280, 720)
	add_child_autofree(box)
	var lumi := LumiBuilder.new()
	box.add_child(lumi)
	await wait_process_frames(3)
	var first: Button = null
	for n: Node in lumi.find_children("*", "Button", true, false):
		if (n as Button).text.begins_with(tr("Randomize")):
			first = n
	assert_not_null(first)
	first.grab_focus()
	var seen: PackedStringArray = []
	for i: int in 4:
		await _press(JOY_BUTTON_DPAD_RIGHT)
		seen.append((_focus() as Button).text)
	assert_has(Array(seen), tr("Cancel"))
	assert_has(Array(seen), tr("Wear look"))


func test_the_ark_bridge_hint_follows_the_device() -> void:
	var src: String = FileAccess.get_file_as_string("res://ui/ark_bridge.gd")
	assert_false("Enter / A" in src, "no typed key names: glyphs only")
