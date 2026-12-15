extends GutTest
## [v6screens] Screens driven by a controller alone: real joypad button events through the game's
## input map. The focus is always on a shown control of the open screen, and B closes it. The
## game-wide version (every screen, in the running game) is `--ui-audit --ui-audit-screens=pad`.


func _press(btn: JoyButton, quick_tap: bool = false) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	e.pressed = true
	Input.parse_input_event(e)
	if quick_tap:
		Input.flush_buffered_events()
	else:
		await get_tree().process_frame
		await get_tree().process_frame
	var r := InputEventJoypadButton.new()
	r.button_index = btn
	r.pressed = false
	Input.parse_input_event(r)
	if quick_tap:
		Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame


func _focus_in(root: Node) -> bool:
	var f: Control = get_viewport().gui_get_focus_owner()
	return f != null and f.is_visible_in_tree() and root.is_ancestor_of(f)


func after_each() -> void:
	get_tree().paused = false


func test_pause_menu_on_a_pad() -> void:
	var host := Node.new()
	add_child_autofree(host)
	var pm := PauseMenu.new()
	host.add_child(pm)
	await get_tree().process_frame
	pm.open_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_focus_in(pm), "focus on the menu when it opens")
	var seen: Dictionary = {}
	for i: int in 8:
		await _press(JOY_BUTTON_DPAD_DOWN)
		assert_true(_focus_in(pm), "focus stays on a shown button (down x%d)" % (i + 1))
		seen[get_viewport().gui_get_focus_owner()] = true
	assert_gt(seen.size(), 2, "the d-pad moves through the buttons")
	await _press(JOY_BUTTON_B)
	await get_tree().create_timer(0.3, true, false, true).timeout
	assert_false(pm.is_open, "B closes the pause menu")


func test_pause_during_a_covered_landing() -> void:
	var host := Node.new()
	host.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child_autofree(host)
	var pm := PauseMenu.new()
	var picker := RocketPicker.new()
	var map := SystemMap.new()
	var lines := Subtitles.new()
	var hop := HubHop.new()
	for screen: Node in [pm, picker, map, lines, hop]:
		host.add_child(screen)
	hop.flying = true
	hop._show_skip_hint(true)
	hop._skip_in = 0.0
	hop._veil_now(1.0)
	var cover := hop._veil.get_parent() as CanvasLayer
	assert_gt(cover.layer, lines.layer, "the cover clears the ordinary gameplay HUD")
	assert_between(hop._skip_hint.layer, cover.layer + 1, mini(picker.layer, map.layer) - 1,
		"skip is above the cover and below route controls")
	Subtitles.force_low(true)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_gt(lines.layer, cover.layer, "the pilot's radio stays legible during the film")
	var was_no_write := Settings.no_write
	Settings.no_write = true
	pm.open_menu()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_focus_in(pm) and pm.layer > cover.layer, "the frozen cover cannot hide Resume")
	assert_false(lines.visible or hop._skip_hint.visible, "pause hides both the radio and skip prompt")
	pm._settings_btn.grab_focus()
	await _press(JOY_BUTTON_A)
	assert_true(_focus_in(pm._settings) and pm._settings.get_canvas_layer_node().layer > cover.layer)
	await _press(JOY_BUTTON_B)
	assert_true(pm.is_open and _focus_in(pm))
	pm._first.grab_focus()
	await _press(JOY_BUTTON_A, true)  # press and release in one long frame
	if pm.is_open:
		pm.close_menu()
		fail_test("A did not resume the flight")
	Settings.no_write = was_no_write
	Subtitles.force_low(false)
	assert_false(hop._skipped, "Resume cannot double as a skip")
	assert_true(lines.visible)
	await _press(JOY_BUTTON_A)
	assert_true(hop._skipped, "the next press can skip the approach")
	var frame := Engine.get_process_frames()
	await hop._fade(1.0)
	assert_eq(Engine.get_process_frames(), frame, "a covered pad needs no second fade before release")


func test_settings_on_a_pad() -> void:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	sp.open_panel()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(_focus_in(sp), "Basics: focus on its first row (the tab row is hidden)")
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	assert_true(_focus_in(sp), "a bumper on Basics alone does not move the focus to a hidden tab")
	for i: int in 6:
		await _press(JOY_BUTTON_DPAD_DOWN)
		assert_true(_focus_in(sp), "down x%d" % (i + 1))
	await _press(JOY_BUTTON_B)
	assert_false(sp.is_open, "B closes Settings")
