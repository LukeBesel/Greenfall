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


## PLAY on the title asks for a name. On a controller A on the empty name box did nothing.
func test_a_new_game_starts_with_a_alone() -> void:
	var was: bool = Settings.last_input_pad
	for pad: bool in [true, false]:
		Settings.last_input_pad = pad
		var picker := ProfilePicker.new()
		add_child_autofree(picker)
		picker.open_picker()
		picker._new(2, true)
		await wait_process_frames(3)
		if pad:
			assert_true(_focus() is Button and (_focus() as Button).text == tr("Play"), "a controller starts on Play")
		else:
			assert_true(_focus() is LineEdit, "a keyboard starts in the name box")
	Settings.last_input_pad = was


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


## A drag of the photo with the mouse lets the focus go; the D-pad then found nothing to move from.
func test_photo_mode_takes_the_dpad_again_after_the_mouse() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child_autofree(layer)
	var pm := PhotoMode.new()
	add_child_autofree(pm)
	var pp := PhotoPanel.new()
	pp.owner_mode = pm
	layer.add_child(pp)
	await get_tree().process_frame
	pp.toggle(pp.section("Test"), "Thirds", "thirds")
	pm._panel = pp
	pm.is_open = true
	await get_tree().process_frame
	assert_null(get_viewport().gui_get_focus_owner())
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_DPAD_DOWN
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await get_tree().process_frame
	var f := get_viewport().gui_get_focus_owner()
	assert_true(f != null and pp.is_ancestor_of(f), "the D-pad is back on the panel (%s)" % str(f))
	pm.is_open = false
	pm._panel = null


## A screen that takes a press in _input() (the workbench's tabs, Juno's, a film) kept it from the
## watch on the device: the prompts went on naming keys.
func test_a_press_a_screen_takes_still_switches_the_prompts() -> void:
	var was := Settings.last_input_pad
	add_child_autofree(Taker.new())
	Settings.last_input_pad = false
	for ev: InputEvent in [InputEventJoypadButton.new(), InputEventKey.new()]:
		if ev is InputEventKey:
			(ev as InputEventKey).physical_keycode = KEY_F13
		ev.pressed = true
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await get_tree().process_frame
		assert_eq(Settings.last_input_pad, ev is InputEventJoypadButton, ev.as_text())
		ev = ev.duplicate()
		ev.pressed = false
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
	Settings.last_input_pad = was
	Settings.input_device_changed.emit(was)


class Taker extends Node:
	func _input(_e: InputEvent) -> void:
		get_viewport().set_input_as_handled()


## The music player's hints named Esc and the keys [ and ] to a player who holds a controller.
func test_the_music_players_tips_follow_the_device() -> void:
	var was := Settings.last_input_pad
	var tp := TunesPicker.new()
	add_child_autofree(tp)
	await get_tree().process_frame
	tp._remote.sync(autofree(FakeDeck.new()), true)
	for pad: bool in [false, true]:
		Settings.last_input_pad = pad
		Settings.input_device_changed.emit(pad)
		assert_eq("Esc" in tp._hint.tooltip_text, not pad, tp._hint.tooltip_text)
		assert_eq("]" in tp._remote.buttons[2].tooltip_text, not pad, tp._remote.buttons[2].tooltip_text)
	Settings.last_input_pad = was
	Settings.input_device_changed.emit(was)


class FakeDeck extends Node:
	var listening_paused: bool = false
	func scratch_busy() -> bool:
		return false
	func current() -> String:
		return ""
