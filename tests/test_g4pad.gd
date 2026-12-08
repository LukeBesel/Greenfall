extends GutTest
## [g4pad] What a controller player reads: no keyboard-only words where the pad has its own
## button, and nothing listed that the pad has no button for. The game-wide versions are the pad
## walks (tools/walk_pad.gd, tools/walk_pad_title.gd).

var _was_pad: bool = false


func before_each() -> void:
	_was_pad = Settings.last_input_pad


func after_each() -> void:
	Settings.last_input_pad = _was_pad


func test_key_list_on_a_pad_leaves_out_what_has_no_button() -> void:
	Settings.last_input_pad = true
	assert_false(KeyHints.on_device("photo_mode"), "photo mode has no pad button (it is in the pause menu)")
	assert_true(KeyHints.on_device("interact"))
	for it: Array in KeyHints.items_for(true, true):
		assert_not_null(Settings.binding(str(it[0]), true), "%s is listed on a pad, so it has a pad button" % str(it[0]))
	Settings.last_input_pad = false
	assert_true(KeyHints.on_device("photo_mode"), "on the keyboard every action is listed")


func test_tools_cap_reads_as_one_dpad() -> void:
	Settings.last_input_pad = true
	assert_eq(KeyHints.tools_glyph(), "D-pad up / left / right")
	Settings.last_input_pad = false
	assert_eq(KeyHints.tools_glyph(), "1 2 3")


func test_pause_list_has_no_key_tags_on_a_pad() -> void:
	Settings.last_input_pad = true
	assert_eq(PauseMenu._tagged("Photo mode  [%s]", "photo_mode"), "Photo mode")
	assert_eq(PauseMenu._tagged("Codex  [%s]", "open_codex"), "Codex")
	Settings.last_input_pad = false
	assert_eq(PauseMenu._tagged("Photo mode  [%s]", "photo_mode"), "Photo mode  [P]")


func test_look_speed_row_follows_the_device() -> void:
	var stick: float = Settings.stick_sensitivity
	var mouse: float = Settings.mouse_sensitivity
	Settings.stick_sensitivity = 1.5
	Settings.mouse_sensitivity = 0.0035 * 0.8
	Settings.last_input_pad = true
	assert_almost_eq(SettingsPanel._look_speed(), 1.5, 0.001, "a pad player sets the stick's speed")
	Settings.last_input_pad = false
	assert_almost_eq(SettingsPanel._look_speed(), 0.8, 0.001, "a mouse player sets the mouse's")
	Settings.stick_sensitivity = stick
	Settings.mouse_sensitivity = mouse


func test_settings_first_page_names_no_mouse_on_a_pad() -> void:
	Settings.last_input_pad = true
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	sp.open_panel()
	await get_tree().process_frame
	var page: Node = (sp.get("_pages") as Array)[0]
	for l: Node in page.find_children("*", "Label", true, false):
		assert_false("Mouse" in (l as Label).text or "mouse" in (l as Label).text, "Basics row '%s' names the mouse" % (l as Label).text)
	assert_almost_eq((sp.get("_look_slider") as HSlider).value, snappedf(SettingsPanel._look_speed(), 0.1), 0.001)
