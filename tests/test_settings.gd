extends GutTest
## Key/controller rebinding: persistence, conflicts and reset; new accessibility settings.

## [v7look] Per process: every worktree's tests share one user:// folder, and two runs at once read
## each other's file (test_rebind_persists_through_save_and_load flaked).
var TEST_PATH: String = "user://test_settings_%d.cfg" % OS.get_process_id()

var _saved_path: String
var _saved: Dictionary = {}


func before_each() -> void:
	_saved_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	for k: String in ["ui_scale", "subtitles_enabled", "subtitle_size", "subtitle_backing", "colorblind_mode", "text_scale", "reduced_motion", "fov", "shake_intensity", "mouse_smoothing"]:
		_saved[k] = Settings.get(k)
	Settings.reset_bindings()


func after_each() -> void:
	Settings.reset_bindings()
	for k: String in _saved:
		Settings.set(k, _saved[k])
	Settings.settings_path = _saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _joy(b: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e


func test_defaults_have_no_conflicts() -> void:
	assert_eq(Settings.conflicts(), {})
	assert_eq(Settings.event_label(Settings.binding("interact", false)), "E")
	assert_eq(Settings.event_label(Settings.binding("interact", true)), "A")


func test_reset_only_changes_the_selected_settings_page(tab: String = use_parameters(SettingsPanel.TABS)) -> void:
	var previous := {}
	for fields: Array in Settings.TAB_FIELDS.values():
		for key: String in fields:
			previous[key] = Settings.get(key)
	for key: String in ["quality", "quality_auto", "quality_note", "quality_probe_done", "last_input_pad"]:
		previous[key] = Settings.get(key)
	Settings.last_input_pad = false
	Settings.master_volume = 0.0
	Settings.sfx_volume = 0.0
	Settings.render_scale = 0.5
	Settings.vsync = false
	Settings.stick_sensitivity = 1.8
	Settings.mouse_sensitivity = 0.002
	Settings.hold_to_scoop = false
	Settings.show_control_hints = false
	Settings.hud_mode = Settings.HudMode.HIDDEN
	Settings.language = "es"
	Settings.reduced_motion = true
	Settings.subtitles_enabled = false
	Settings.set_binding("interact", _key(KEY_I))
	assert_true(Settings.reset_tab(tab))
	assert_eq(Settings.master_volume, SoundCfg.volume_default("master", 0.9) if tab in ["Basics", "Audio"] else 0.0)
	assert_eq(Settings.sfx_volume, SoundCfg.volume_default("sfx", 0.9) if tab == "Audio" else 0.0)
	assert_eq(Settings.vsync, tab == "Graphics")
	if tab != "Graphics":
		assert_eq(Settings.render_scale, 0.5)
	assert_eq(Settings.mouse_sensitivity, 0.0035 if tab in ["Basics", "Controls"] else 0.002)
	assert_eq(Settings.stick_sensitivity, 1.0 if tab == "Controls" else 1.8)
	assert_eq(Settings.hold_to_scoop, tab == "Accessibility")
	assert_eq(Settings.is_rebound("interact"), tab != "Controls")
	assert_eq(Settings.hud_mode, Settings.HudMode.MINIMAL if tab == "Gameplay" else Settings.HudMode.HIDDEN)
	assert_eq(Settings.language, "" if tab in ["Basics", "Gameplay"] else "es")
	assert_eq(Settings.reduced_motion, tab != "Accessibility")
	assert_eq(Settings.subtitles_enabled, tab == "Accessibility")
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEST_PATH), OK)
	assert_eq(cfg.get_value("ui", "show_control_hints"), tab == "Gameplay")
	assert_eq(cfg.has_section_key("bindings", "interact"), tab != "Controls")
	assert_eq(cfg.get_value("controls", "hold_to_scoop"), tab == "Accessibility")
	for key: String in previous:
		Settings.set(key, previous[key])
	Settings.apply_display()
	Settings.apply_language()
	Settings.apply_ui_scale()
	Settings.apply_accessibility()
	Audio.apply_volumes()


func test_settings_footer_confirms_cancels_and_refreshes_controls() -> void:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	sp.open_panel()
	await get_tree().process_frame
	assert_true(sp._reset.is_visible_in_tree(), "available before More settings")
	sp._reset.pressed.emit()
	assert_true(sp._confirm_reset)
	sp.select_tab(3)
	assert_false(sp._confirm_reset, "a confirmation cannot carry over from Basics")
	var old_invert := Settings.invert_y
	Settings.invert_y = true
	sp.apply_binding("interact", _key(KEY_I))
	sp._reset.pressed.emit()
	sp._back.pressed.emit()
	assert_true(sp.is_open)
	assert_true(Settings.is_rebound("interact"))
	assert_true(Settings.invert_y)
	sp._reset.pressed.emit()
	sp._reset.pressed.emit()
	assert_false(sp._confirm_reset)
	assert_false(Settings.is_rebound("interact"))
	assert_false(Settings.invert_y)
	assert_true(sp._reset.has_focus())
	assert_eq(sp._tab, 3)
	assert_eq((sp._bind_buttons["interact"][0] as Button).text, "E")
	Settings.invert_y = old_invert
	sp.close_panel()
	await get_tree().process_frame  # Reset queues the old settings rows for deletion.


func test_rebind_replaces_primary_only() -> void:
	Settings.set_binding("move_forward", _key(KEY_I))
	assert_eq(Settings.event_label(Settings.binding("move_forward", false)), "I")
	# The arrow-key alternative and the stick stay.
	var labels: Array = InputMap.action_get_events("move_forward").map(func(e: InputEvent) -> String: return Settings.event_label(e))
	assert_true(labels.has("Up"))
	assert_true(labels.has("LS up"))
	assert_false(labels.has("W"))
	assert_true(Settings.is_rebound("move_forward"))


func test_rebind_persists_through_save_and_load() -> void:
	Settings.set_binding("interact", _key(KEY_F))
	Settings.set_binding("cube", _joy(JOY_BUTTON_Y))
	Settings.save_settings()
	Settings.reset_bindings()
	assert_eq(Settings.event_label(Settings.binding("interact", false)), "E")
	Settings.load_settings()
	assert_eq(Settings.event_label(Settings.binding("interact", false)), "F")
	assert_eq(Settings.event_label(Settings.binding("cube", true)), "Y")
	assert_true(InputMap.action_has_event("interact", _key(KEY_F)))


func test_conflict_detected_in_same_context_only() -> void:
	assert_eq(Settings.find_conflict("interact", _key(KEY_Q)), "drop")
	# ui_tab_next also uses E but lives in the UI context: no conflict.
	assert_eq(Settings.find_conflict("interact", _key(KEY_E)), "")
	Settings.set_binding("interact", _key(KEY_C))
	assert_true(Settings.conflicts().has("interact"))
	assert_true(Settings.conflicts().has("cube"))


func test_reset_to_defaults() -> void:
	Settings.set_binding("scoop", _key(KEY_J))
	Settings.save_settings()
	Settings.reset_bindings()
	Settings.save_settings()
	assert_false(Settings.is_rebound("scoop"))
	assert_eq(Settings.event_label(Settings.binding("scoop", false)), "LMB")
	Settings.load_settings()
	assert_eq(Settings.event_label(Settings.binding("scoop", false)), "LMB")


func test_rebinding_back_to_default_clears_override() -> void:
	Settings.set_binding("cube", _key(KEY_Z))
	assert_true(Settings.is_rebound("cube"))
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_RIGHT
	Settings.set_binding("cube", mb)
	assert_false(Settings.is_rebound("cube"))


func test_event_dict_round_trip() -> void:
	var m := InputEventJoypadMotion.new()
	m.axis = JOY_AXIS_TRIGGER_RIGHT
	m.axis_value = 1.0
	for ev: InputEvent in [_key(KEY_K), _joy(JOY_BUTTON_X), m]:
		assert_true(Settings.same_event(ev, Settings.event_from_dict(Settings.event_to_dict(ev))))


func test_accessibility_settings_persist() -> void:
	Settings.ui_scale = 1.25
	Settings.subtitle_size = Settings.SubtitleSize.LARGE
	Settings.subtitle_background = true
	Settings.subtitles_enabled = false
	Settings.colorblind = true
	Settings.fov = 75.0
	Settings.shake_intensity = 0.4
	Settings.mouse_smoothing = true
	Settings.save_settings()
	Settings.ui_scale = 1.0
	Settings.subtitle_size = 0
	Settings.subtitle_background = false
	Settings.subtitles_enabled = true
	Settings.colorblind = false
	Settings.fov = 62.0
	Settings.shake_intensity = 1.0
	Settings.mouse_smoothing = false
	Settings.load_settings()
	assert_almost_eq(Settings.ui_scale, 1.25, 0.001)
	assert_eq(Settings.subtitle_size, Settings.SubtitleSize.LARGE)
	assert_true(Settings.subtitle_background)
	assert_false(Settings.subtitles_enabled)
	assert_true(Settings.colorblind)
	assert_almost_eq(Settings.fov, 75.0, 0.001)
	assert_almost_eq(Settings.shake_intensity, 0.4, 0.001)
	assert_true(Settings.mouse_smoothing)
	assert_true(Settings.screen_shake)


## [a11y] Text size, subtitle backing and colour-blind mode persist; old files with the on/off
## subtitle background still load (on = solid); bad values are clamped.
func test_a11y_settings_persist_and_clamp() -> void:
	Settings.text_scale = 1.2
	Settings.subtitle_backing = Settings.SubtitleBacking.NONE
	Settings.subtitle_size = Settings.SubtitleSize.EXTRA_LARGE
	Settings.colorblind_mode = ColorblindPalette.Mode.PROTANOPIA
	Settings.save_settings()
	Settings.text_scale = 1.0
	Settings.subtitle_backing = Settings.SubtitleBacking.SOFT
	Settings.subtitle_size = 0
	Settings.colorblind_mode = 0
	Settings.load_settings()
	assert_almost_eq(Settings.text_scale, 1.2, 0.001)
	assert_eq(Settings.subtitle_backing, Settings.SubtitleBacking.NONE)
	assert_eq(Settings.subtitle_size, Settings.SubtitleSize.EXTRA_LARGE)
	assert_eq(Settings.colorblind_mode, ColorblindPalette.Mode.PROTANOPIA)
	var cfg := ConfigFile.new()
	cfg.set_value("subtitles", "background", true)
	cfg.set_value("subtitles", "size", 99)
	cfg.set_value("ui", "text_scale", 9.0)
	cfg.set_value("ui", "colorblind_mode", -3)
	cfg.save(TEST_PATH)
	Settings.load_settings()
	assert_eq(Settings.subtitle_backing, Settings.SubtitleBacking.SOLID, "the old solid backdrop")
	assert_eq(Settings.subtitle_size, Settings.SubtitleSize.EXTRA_LARGE, "clamped")
	assert_almost_eq(Settings.text_scale, Settings.TEXT_SCALES[-1], 0.001, "clamped")
	assert_eq(Settings.colorblind_mode, 0, "clamped")


## [a11y] Text size on top of the interface scale never passes TEXT_TOTAL_MAX (the audited 1.5).
func test_text_factor_is_held_against_the_interface_scale() -> void:
	Settings.text_scale = Settings.TEXT_SCALES[-1]
	for sc: float in SettingsPanel.UI_SCALES:
		Settings.ui_scale = sc
		var f: float = Settings.text_factor()
		assert_gte(f, 1.0)
		assert_lte(f * sc, maxf(Settings.TEXT_TOTAL_MAX, sc) + 0.001, "interface %.2f" % sc)
	Settings.ui_scale = 1.0
	assert_almost_eq(Settings.text_factor(), Settings.TEXT_SCALES[-1], 0.001)
	Settings.text_scale = 1.0
	assert_almost_eq(Settings.text_factor(), 1.0, 0.001)


## [a11y] ReadableUI: the floor, then Text size, from the size the screen asked for, and again
## when the screen sets a new size.
func test_text_size_scales_labels_from_their_own_size() -> void:
	assert_eq(ReadableUI.size_for(10, 12, 1.0), 12, "floor")
	assert_eq(ReadableUI.size_for(20, 12, 1.3), 26)
	assert_eq(ReadableUI.size_for(2, 12, 1.3), 2, "hidden helper text left alone")
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 20)
	add_child_autofree(l)
	var f0: float = ReadableUI.scale
	ReadableUI.set_scale(1.3, get_tree())
	assert_eq(l.get_theme_font_size("font_size"), 26)
	l.add_theme_font_size_override("font_size", 16)  # the screen changes its mind
	assert_eq(l.get_theme_font_size("font_size"), 21)
	ReadableUI.set_scale(1.0, get_tree())
	assert_eq(l.get_theme_font_size("font_size"), 16, "back to the screen's own size")
	ReadableUI.set_scale(f0, get_tree())


func test_colorblind_palette_differs() -> void:
	Settings.colorblind = false
	var junk: Color = UITheme.progress_color("junk")
	var rare: Color = UITheme.rarity_color(2)
	Settings.colorblind = true
	assert_ne(UITheme.progress_color("junk"), junk)
	assert_ne(UITheme.rarity_color(2), rare)
	assert_ne(UITheme.progress_color("junk"), UITheme.progress_color("clean"))


func test_glyph_follows_device() -> void:
	var was: bool = Settings.last_input_pad
	Settings.last_input_pad = false
	assert_eq(Settings.glyph("interact"), "E")
	Settings.last_input_pad = true
	assert_eq(Settings.glyph("interact"), "A")
	Settings.last_input_pad = was


## [v7look] A dev run that overrides settings (--ui-scale, --ui-audit, ...) must not write the
## player's settings file; the test path still saves.
func test_dev_runs_do_not_write_the_players_settings() -> void:
	var p: String = ProjectSettings.globalize_path(Settings.SETTINGS_PATH)
	var before: String = FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else "<none>"
	Settings.settings_path = Settings.SETTINGS_PATH
	Settings.no_write = true
	var scale0: float = Settings.ui_scale
	Settings.ui_scale = 1.37
	Settings.save_settings()
	Settings.ui_scale = scale0
	Settings.no_write = false
	Settings.settings_path = TEST_PATH
	var after: String = FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else "<none>"
	assert_eq(after, before, "the player's settings file is untouched")
	Settings.no_write = true  # the test file is still written
	Settings.save_settings()
	Settings.no_write = false
	assert_true(FileAccess.file_exists(TEST_PATH))
	for f: String in ["ui-scale", "locale", "quality", "ui-audit"]:
		assert_has(DevHooks.NO_SETTINGS_WRITE, f)


## [v11jump] A settings file from before the hop: the player had rebound the scoop's mouse slot to
## J, and the file kept the whole list, Space (then scoop's second key) included. Loading it must
## not leave Space on both the scoop and the hop.
func _old_file(bindings: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for a: String in bindings:
		cfg.set_value("bindings", a, bindings[a])
	cfg.save(TEST_PATH)


func test_old_scoop_binding_loses_space() -> void:
	_old_file({"scoop": [{"t": "key", "code": KEY_J}, {"t": "key", "code": KEY_SPACE}, {"t": "axis", "axis": JOY_AXIS_TRIGGER_RIGHT, "value": 1.0}]})
	Settings.load_settings()
	assert_false(InputMap.action_has_event("scoop", _key(KEY_SPACE)), "Space no longer scoops")
	assert_true(InputMap.action_has_event("jump", _key(KEY_SPACE)), "Space hops")
	assert_true(InputMap.action_has_event("scoop", _key(KEY_J)), "the player's own key stays")
	assert_true(InputMap.action_has_event("scoop", _key(KEY_X)), "X, the new second key, takes Space's place")
	var trig := InputEventJoypadMotion.new()
	trig.axis = JOY_AXIS_TRIGGER_RIGHT
	trig.axis_value = 1.0
	assert_true(InputMap.action_has_event("scoop", trig), "the trigger stays")
	assert_eq(Settings.find_conflict("jump", _key(KEY_SPACE)), "", "no clash shown in Controls")
	var cfg := ConfigFile.new()
	cfg.load(TEST_PATH)
	assert_false(JSON.stringify(cfg.get_value("bindings", "scoop", [])).contains('"code":%d' % KEY_SPACE), "the file is written back without it")
	Settings.load_settings()
	assert_false(InputMap.action_has_event("scoop", _key(KEY_SPACE)), "and it stays gone on the next load")


func test_old_scoop_keeps_space_when_the_hop_moved() -> void:
	_old_file({"scoop": [{"t": "mouse", "button": MOUSE_BUTTON_LEFT}, {"t": "key", "code": KEY_SPACE}, {"t": "axis", "axis": JOY_AXIS_TRIGGER_RIGHT, "value": 1.0}],
		"jump": [{"t": "key", "code": KEY_K}, {"t": "joy", "button": JOY_BUTTON_A}]})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("scoop", _key(KEY_SPACE)), "the player moved the hop to K: Space may scoop")
	assert_false(InputMap.action_has_event("jump", _key(KEY_SPACE)))

func test_compact_checkbox_tracks_keyboard_and_click_state() -> void:
	var panel := SettingsPanel.new()
	autofree(panel)
	var rows := VBoxContainer.new()
	add_child_autofree(rows)
	var changes := []
	panel._toggle(rows,"Example",false,func(value: bool) -> void: changes.append(value))
	var button := rows.find_children("*","Button",true,false)[0] as Button
	assert_lt(button.custom_minimum_size.x,150.0)
	assert_false(button.get_meta("selected"))
	button.button_pressed = true
	assert_true(button.get_meta("selected"))
	var left := InputEventAction.new()
	left.action = "ui_left"
	left.pressed = true
	button.gui_input.emit(left)
	assert_false(button.get_meta("selected"))
	assert_eq(changes,[true,false])


func test_clicking_the_left_arrow_of_a_choice_goes_back() -> void:
	var panel: SettingsPanel = autofree(SettingsPanel.new())
	var rows: VBoxContainer = add_child_autofree(VBoxContainer.new())
	var got: Array[int] = []
	panel._cycler(rows, "Preset", ["Low", "Medium", "High"], 1, func(i: int) -> void: got.append(i))
	var b: Button = rows.find_children("*", "Button", true, false)[0]
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	for x: float in [0.1, 0.9, 0.5]:
		click.position = Vector2(x * b.size.x, 18)
		b.gui_input.emit(click)
		b.pressed.emit()
	assert_eq(got, [0, 1, 2] as Array[int], "left arrow back, right arrow and the name forward")


## Everything that runs through Juno is on J (Lucas, 23 Dec); changing a robot's job in Command is on N.
func test_juno_opens_on_j_and_the_job_change_on_n() -> void:
	assert_true(InputMap.action_has_event("open_juno", _key(KEY_J)))
	assert_true(InputMap.action_has_event("open_juno", Settings._joy(JOY_BUTTON_BACK)))
	for gone: String in ["open_radio", "open_command", "open_codex", "toggle_goals", "photo_mode", "garden_mode"]:
		assert_false(InputMap.has_action(gone), gone)
		assert_false(Settings.REBINDABLE.any(func(e: Array) -> bool: return e[0] == gone), gone)
	assert_eq(Settings.event_label(SphereCommand.job_binding(false)), "N")
	assert_true(Settings.REBINDABLE.any(func(e: Array) -> bool: return e[0] == "open_juno"), "the settings page shows it")


func test_a_key_the_player_chose_never_doubles_with_juno() -> void:
	# J was already given to something else: Juno's stays on N.
	_old_file({"jump": [{"t": "key", "code": KEY_J}]})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("jump", _key(KEY_J)), "the player's own key stays")
	assert_true(InputMap.action_has_event("open_juno", _key(KEY_N)))
	assert_true(Settings.conflicts().is_empty(), str(Settings.conflicts()))
	assert_null(_job_clash())
	# J and N both taken: the next free key.
	Settings.reset_bindings()
	_old_file({"jump": [{"t": "key", "code": KEY_J}], "boost": [{"t": "key", "code": KEY_N}]})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("open_juno", _key(KEY_K)))
	assert_true(Settings.conflicts().is_empty(), str(Settings.conflicts()))
	# Juno's own key, chosen by the player: kept, and the job change takes another.
	Settings.reset_bindings()
	_old_file({"open_juno": [{"t": "key", "code": KEY_N}]})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("open_juno", _key(KEY_N)))
	assert_false(InputMap.action_has_event("open_juno", _key(KEY_J)))
	assert_eq(Settings.event_label(SphereCommand.job_binding(false)), "J")
	assert_null(_job_clash())


## A file from before the one button: the key and the button the player chose for the music player
## become Juno's; the other old screen keys are free again.
func test_old_screen_keys_become_junos_one_button() -> void:
	_old_file({"open_radio": [{"t": "key", "code": KEY_L}, {"t": "joy", "button": JOY_BUTTON_MISC1}], "open_codex": [{"t": "key", "code": KEY_O}]})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("open_juno", _key(KEY_L)))
	assert_true(InputMap.action_has_event("open_juno", Settings._joy(JOY_BUTTON_MISC1)))
	assert_eq(InputMap.action_get_events("open_juno").size(), 2, "one key and one button")
	assert_eq(Settings.find_conflict("jump", _key(KEY_O)), "", "the old Codex key is free")
	assert_true(Settings.conflicts().is_empty(), str(Settings.conflicts()))
	Settings.save_settings()
	Settings.reset_bindings()
	Settings.load_settings()
	assert_true(InputMap.action_has_event("open_juno", _key(KEY_L)), "kept after the next save")
	# A key already in use elsewhere is passed over.
	Settings.reset_bindings()
	_old_file({"open_radio": [{"t": "key", "code": KEY_O}], "jump": [{"t": "key", "code": KEY_O}]})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("open_juno", _key(KEY_J)))
	assert_true(Settings.conflicts().is_empty(), str(Settings.conflicts()))


## Few keys are shown (Lucas, 23 Dec). An old one still works until the player puts something on it.
func test_unnamed_keys_give_way() -> void:
	assert_true(InputMap.action_has_event("lens_view", _key(KEY_V)))
	Settings.set_binding("jump", _key(KEY_V))
	assert_false(InputMap.action_has_event("lens_view", _key(KEY_V)))
	assert_true(InputMap.action_has_event("lens_view", Settings._joy(JOY_BUTTON_RIGHT_STICK)), "only the key that was taken")
	assert_true(Settings.conflicts().is_empty(), str(Settings.conflicts()))
	Settings.reset_bindings()
	assert_true(InputMap.action_has_event("lens_view", _key(KEY_V)))
	# A file from before: the player's own G and F stay.
	_old_file({"jump": [{"t": "key", "code": KEY_G}], "boost": [{"t": "key", "code": KEY_F}]})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("jump", _key(KEY_G)))
	assert_false(InputMap.action_has_event("open_goals", _key(KEY_G)))
	assert_false(InputMap.action_has_event("glim_scan", _key(KEY_F)))
	assert_true(Settings.conflicts().is_empty(), str(Settings.conflicts()))


## The map moved from M to Tab and Y (Lucas, 23 Dec).
func test_a_key_the_player_chose_never_doubles_with_the_map() -> void:
	assert_true(InputMap.action_has_event("open_globe", _key(KEY_TAB)))
	assert_false(InputMap.action_has_event("open_globe", _key(KEY_M)))
	_old_file({"jump": [{"t": "key", "code": KEY_TAB}]})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("jump", _key(KEY_TAB)), "the player's own key stays")
	assert_true(InputMap.action_has_event("open_globe", _key(KEY_M)), "the map stays on M")
	assert_false(InputMap.action_has_event("open_globe", _key(KEY_TAB)))
	assert_true(Settings.conflicts().is_empty(), str(Settings.conflicts()))
	# The map's own key, chosen by the player: kept.
	Settings.reset_bindings()
	_old_file({"open_globe": [{"t": "key", "code": KEY_M}]})
	Settings.load_settings()
	assert_true(InputMap.action_has_event("open_globe", _key(KEY_M)))
	assert_false(InputMap.action_has_event("open_globe", _key(KEY_TAB)))


## The Command view's job key when it also does something else, or null.
func _job_clash() -> InputEvent:
	var ev := SphereCommand.job_binding(false)
	return ev if ev and Settings.find_conflict("", ev) != "" else null


## 1280x720 with the frame Windows 11 draws at 100 %, and the room its taskbar leaves.
func test_a_window_too_tall_for_a_small_laptop_is_maximized() -> void:
	assert_true(Settings.window_too_big(Vector2i(1296, 759), Vector2i(1366, 720)), "a 1366x768 screen")
	assert_false(Settings.window_too_big(Vector2i(1296, 759), Vector2i(1920, 1032)), "a 1920x1080 screen keeps the window")
	assert_false(Settings.window_too_big(Vector2i(1296, 759), Vector2i.ZERO), "an unknown screen changes nothing")
	var code := FileAccess.get_file_as_string("res://autoload/Settings.gd").replace("\r", "")
	assert_true(code.contains("\tapply_display()\n\tfit_window()\n"), "asked at the start")
	assert_true(code.contains("window_set_mode(want)\n\t\tfit_window()"), "and back from the full screen")
