extends GutTest
## [prompts] Button prompts: which device is in use (hysteresis against drift and jitter), pad
## families (Xbox / PlayStation / Switch / Deck / generic), key names (layout, Mac, short names),
## no raw ids or "?" in prompt text, the badge metrics, the HUD prompt (fade, hold, dimmed
## reason), the key strip per device, and the hold progress.

var _saved: Dictionary = {}


func before_each() -> void:
	for k: String in ["glyph_style", "last_input_pad", "last_pad_device", "hold_to_scoop"]:
		_saved[k] = Settings.get(k)
	Settings.glyph_style = PadGlyphs.Style.XBOX
	Settings.last_input_pad = false


func after_each() -> void:
	for k: String in _saved:
		Settings.set(k, _saved[k])


func _key(code: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = pressed
	e.echo = echo
	return e


func _joy(b: JoyButton, pressed: bool = true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = pressed
	return e


func _axis(axis: JoyAxis, v: float, device: int = 0) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	e.device = device
	return e


func _motion(px: float) -> InputEventMouseMotion:
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(px, 0)
	e.screen_relative = Vector2(px, 0)
	return e


# --- Which device -------------------------------------------------------------------------

func test_presses_switch_at_once_releases_and_echoes_do_not() -> void:
	var d := InputDevice.new()
	assert_eq(d.feed(_joy(JOY_BUTTON_A), 0.0, false), InputDevice.PAD, "a pad button: pad")
	assert_eq(d.feed(_key(KEY_E, false), 0.1, true), InputDevice.NO_CHANGE, "a key coming up is not a switch")
	assert_eq(d.feed(_key(KEY_E, true, true), 0.1, true), InputDevice.NO_CHANGE, "nor an echo")
	assert_eq(d.feed(_key(KEY_E), 0.1, true), InputDevice.KEYBOARD, "a key press: keyboard, at once")
	assert_eq(d.feed(_joy(JOY_BUTTON_A, false), 0.2, false), InputDevice.NO_CHANGE, "a pad button coming up is not a switch")
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	assert_eq(d.feed(_joy(JOY_BUTTON_B), 0.3, false), InputDevice.PAD)
	assert_eq(d.feed(mb, 0.31, true), InputDevice.KEYBOARD, "a click right after a pad press still wins")


func test_stick_drift_never_flips_back() -> void:
	var d := InputDevice.new()
	assert_eq(d.feed(_axis(JOY_AXIS_LEFT_X, 0.1), 0.0, false), InputDevice.NO_CHANGE, "at rest")
	assert_eq(d.feed(_axis(JOY_AXIS_LEFT_X, 0.5), 0.1, false), InputDevice.NO_CHANGE, "half a push is not a switch")
	assert_eq(d.feed(_axis(JOY_AXIS_LEFT_X, 0.8), 0.2, false), InputDevice.PAD, "a real push from rest")
	assert_eq(d.feed(_key(KEY_W), 0.3, true), InputDevice.KEYBOARD)
	for i: int in 30:  # the stick stays pushed and wobbles: it has counted, it never counts again
		assert_eq(d.feed(_axis(JOY_AXIS_LEFT_X, 0.62 + 0.15 * sin(i)), 0.4 + i * 0.05, false), InputDevice.NO_CHANGE)
	assert_eq(d.feed(_axis(JOY_AXIS_LEFT_X, 0.05), 2.0, false), InputDevice.NO_CHANGE, "back to rest")
	assert_eq(d.feed(_axis(JOY_AXIS_LEFT_X, -0.9), 2.1, false), InputDevice.PAD, "pushed again: pad")
	var drift := InputDevice.new()
	for i: int in 50:  # a worn stick resting at 0.35-0.55 never counts
		assert_eq(drift.feed(_axis(JOY_AXIS_RIGHT_Y, 0.35 + 0.2 * absf(sin(i * 0.7))), i * 0.02, false), InputDevice.NO_CHANGE)


func test_mouse_jitter_is_not_a_switch_a_real_move_is() -> void:
	var d := InputDevice.new()
	assert_eq(d.feed(_joy(JOY_BUTTON_A), 0.0, false), InputDevice.PAD)
	for i: int in 60:  # a buzzing sensor: 3 px now and then for a second
		assert_eq(d.feed(_motion(3.0), 0.5 + i * 0.1, true), InputDevice.NO_CHANGE)
	var got: int = InputDevice.NO_CHANGE
	for i: int in 6:  # a real move: 15 px a frame
		var r: int = d.feed(_motion(15.0), 7.0 + i * 0.016, true)
		if r != InputDevice.NO_CHANGE:
			got = r
	assert_eq(got, InputDevice.KEYBOARD, "a sweep of the mouse turns the prompts to keyboard and mouse")
	var e := InputDevice.new()
	e.feed(_joy(JOY_BUTTON_A), 10.0, false)
	assert_eq(e.feed(_motion(200.0), 10.1, true), InputDevice.NO_CHANGE, "not in the moment after a pad press")


func test_touch_and_code_sent_actions_do_not_count() -> void:
	var d := InputDevice.new()
	var em := InputEventMouseButton.new()
	em.button_index = MOUSE_BUTTON_LEFT
	em.pressed = true
	em.device = InputEvent.DEVICE_ID_EMULATION
	assert_eq(d.feed(em, 0.0, true), InputDevice.NO_CHANGE, "a mouse click made from a touch")
	var a := InputEventAction.new()
	a.action = "open_globe"
	a.pressed = true
	assert_eq(d.feed(a, 0.0, true), InputDevice.NO_CHANGE, "an action sent by code (PadHold)")
	assert_eq(d.feed(_joy(JOY_BUTTON_X), 0.0, false), InputDevice.PAD)
	assert_eq(d.pad_device, 0)


# --- Pad families ---------------------------------------------------------------------------

func test_switch_and_generic_names_and_badges() -> void:
	var a := _joy(JOY_BUTTON_A)
	var y := _joy(JOY_BUTTON_Y)
	var lt := _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	assert_eq(PadGlyphs.event_name(a, PadGlyphs.Style.SWITCH), "B", "Switch: the bottom button is B")
	assert_eq(PadGlyphs.event_name(y, PadGlyphs.Style.SWITCH), "X", "Switch: the top button is X")
	assert_eq(PadGlyphs.event_name(lt, PadGlyphs.Style.SWITCH), "ZL")
	assert_eq(PadGlyphs.event_name(_joy(JOY_BUTTON_LEFT_SHOULDER), PadGlyphs.Style.SWITCH), "L")
	assert_eq(str(PadGlyphs.badge(_joy(JOY_BUTTON_START), PadGlyphs.Style.SWITCH)["shape"]), "plus")
	assert_eq(str(PadGlyphs.badge(_joy(JOY_BUTTON_BACK), PadGlyphs.Style.SWITCH)["shape"]), "minus")
	var g: Dictionary = PadGlyphs.badge(a, PadGlyphs.Style.GENERIC)
	assert_eq(str(g["shape"]), "face_pos", "generic pad: a positional diamond")
	assert_eq(g["dir"], Vector2.DOWN)
	assert_eq(PadGlyphs.event_name(lt, PadGlyphs.Style.GENERIC), "L2")
	assert_eq(PadGlyphs.STYLE_NAMES.size(), PadGlyphs.Style.size(), "a name per family for the settings")


func test_family_from_vendor_and_name() -> void:
	assert_eq(PadGlyphs.style_for("Pro Controller", 0x057E), PadGlyphs.Style.SWITCH)
	assert_eq(PadGlyphs.style_for("Wireless Gamepad", 0x054C), PadGlyphs.Style.PLAYSTATION)
	assert_eq(PadGlyphs.style_for("Controller", 0x045E), PadGlyphs.Style.XBOX)
	assert_eq(PadGlyphs.style_for_name("Nintendo Switch Pro Controller"), PadGlyphs.Style.SWITCH)
	assert_eq(PadGlyphs.style_for_name("Joy-Con (L/R)"), PadGlyphs.Style.SWITCH)
	assert_eq(PadGlyphs.style_for_name("USB Gamepad"), PadGlyphs.Style.GENERIC)
	assert_eq(PadGlyphs.style_for_name("Steam Virtual Gamepad"), PadGlyphs.Style.XBOX, "Steam's virtual pad is an Xbox pad off the Deck")
	assert_eq(PadGlyphs.style_for_name("XInput Controller"), PadGlyphs.Style.XBOX)
	assert_eq(PadGlyphs.style_for_name(""), PadGlyphs.Style.XBOX)


# --- Key names ------------------------------------------------------------------------------

func test_key_names_are_short_and_mac_aware() -> void:
	assert_eq(KeyNames.name_of(KEY_ESCAPE), "Esc")
	assert_eq(KeyNames.name_of(KEY_PAGEUP), "PgUp")
	assert_eq(KeyNames.name_of(KEY_KP_4), "Num 4")
	assert_eq(KeyNames.name_of(KEY_SEMICOLON), ";")
	assert_eq(KeyNames.name_of(KEY_A), "A")
	assert_eq(KeyNames.name_of(KEY_CAPSLOCK), "Caps Lock")
	assert_eq(KeyNames.name_of(KEY_ENTER, true), "Return")
	assert_eq(KeyNames.name_of(KEY_BACKSPACE, true), "Delete")
	assert_eq(KeyNames.name_of(KEY_ALT, true), "Option")
	assert_eq(KeyNames.name_of(KEY_META, true), "Cmd")
	assert_eq(KeyNames.name_of(KEY_ENTER, false), "Enter")
	assert_eq(KeyNames.arrow_dir(_key(KEY_LEFT)), Vector2.LEFT)
	assert_eq(Settings.event_label(_key(KEY_ESCAPE)), "Esc")
	assert_false("Kp" in Settings.event_label(_key(KEY_KP_1)))


func test_no_raw_ids_or_question_marks() -> void:
	InputMap.add_action("test_unbound_prompt")
	assert_eq(Settings.glyph("test_unbound_prompt"), "—", "an action with no key reads as a dash, never '?'")
	InputMap.erase_action("test_unbound_prompt")
	assert_eq(Settings.display_name("open_radio"), tr("Juno: music player"))
	assert_eq(Settings.display_name("ui_tab_next"), tr("Next tab"))
	assert_eq(Settings.display_name("some_new_thing"), "Some New Thing")
	for a: StringName in InputMap.get_actions():
		var n: String = Settings.display_name(str(a))
		assert_false("_" in n, "no raw id for %s (%s)" % [a, n])
		var g: String = Settings.glyph(str(a))
		assert_false(g == "?" or "InputEvent" in g or g.begins_with("["), "glyph of %s is a name (%s)" % [a, g])


# --- Badges ---------------------------------------------------------------------------------

func test_badge_sized_to_the_text() -> void:
	for p: int in [13, 16, 20]:
		var h: int = PromptGlyph.badge_h(p)
		assert_lte(float(h), UITheme.font().get_height(p) + 1.0, "a %d px badge fits the line of its text" % p)
		assert_gt(float(h), float(p) * PromptGlyph.CAP + 4.0, "and stands clear of the cap height")
		assert_gte(PromptGlyph.inner_px(p), Settings.MIN_FONT_PX)
	var key: Dictionary = PromptGlyph.spec_for("interact", false)
	assert_eq(PromptGlyph.badge_w(key, 16), float(PromptGlyph.badge_h(16)), "a one-letter key is square")


func test_mac_trackpad_prompts_follow_live_keys_without_rebinding() -> void:
	for action: String in ["scoop", "cube"]:
		var primary := Settings.binding(action, false)
		var key := _key(KEY_X if action == "scoop" else KEY_C)
		assert_true(Settings.same_event(Settings.prompt_binding(action, false, true), key))
		assert_true(InputMap.action_has_event(action, key))
		assert_true(Settings.same_event(Settings.prompt_binding(action, false, false), primary))
		assert_true(Settings.same_event(Settings.prompt_binding(action, true, true), Settings.binding(action, true)))
		var spec := PromptGlyph.spec_for(action, false)
		if OS.get_name() == "macOS":
			assert_eq(spec.shape, "key")
			assert_eq(spec.text, KeyNames.label(key))
			assert_eq(Settings.glyph(action), spec.text)
		else:
			assert_eq(spec.shape, "mouse")
			assert_eq(spec.button, "left" if action == "scoop" else "right")
			assert_eq(Settings.glyph(action), Settings.event_label(primary))
		var custom := InputEventMouseButton.new()
		custom.button_index = MOUSE_BUTTON_MIDDLE
		Settings.set_binding(action, custom)
		assert_true(Settings.same_event(Settings.prompt_binding(action, false, true), custom))
		Settings.set_binding(action, primary)
		var events := InputMap.action_get_events(action)
		InputMap.action_erase_event(action, key)
		assert_true(Settings.same_event(Settings.prompt_binding(action, false, true), primary))
		Settings._set_events(action, events)


func test_bale_lesson_and_timing_check_follow_both_live_controls() -> void:
	var original := InputMap.action_get_events("cube")
	var key := _key(KEY_C)
	var letter := KeyNames.label(key)
	var pair := tr("%s or %s") % [tr("Right-click"), letter]
	assert_eq(Settings.bale_prompt(false), pair)
	assert_eq(Settings.bale_prompt(true), tr("Bale"))
	assert_true(Settings.bale_bindings(true).is_empty())
	if not DisplayServer.is_touchscreen_available() and not OS.has_feature("mobile"):
		assert_eq(Tutorial.glyphs("{cube}"), pair)
		assert_eq(Objectives.glyphs("{cube}"), "[%s]" % pair)
		assert_string_contains(Objectives.bale_howto(), pair)
		var badges := Hotbar._press_badges()
		assert_eq(badges.size(), 2)
		assert_eq(badges.front().get("button"), "right")
		assert_eq(badges.back().text, letter)
		assert_gt(Hotbar._press_width(badges), float(badges.front().width) + float(badges.back().width))
	var custom := _key(KEY_V)
	Settings.set_binding("cube", custom)
	assert_eq(Settings.bale_prompt(false), tr("%s or %s") % [KeyNames.label(custom), letter])
	InputMap.action_erase_event("cube", key)
	assert_eq(Settings.bale_prompt(false), KeyNames.label(custom))
	Settings.last_input_pad = true
	Settings.set_binding("cube", _joy(JOY_BUTTON_Y))
	assert_eq(Settings.bale_prompt(true), Settings.glyph("cube"))
	assert_eq(Hotbar._press_badges().size(), 1)
	assert_eq(Tutorial.glyphs("{cube}"), Settings.glyph("cube"))
	Settings._set_events("cube", original)


func test_badge_specs_per_device() -> void:
	assert_eq(str(PromptGlyph.spec_for("zoom_in", false)["button"]), "wheel_up")
	assert_eq(str(PromptGlyph.spec_for("@look", false)["shape"]), "mouse")
	assert_eq(PromptGlyph.move_keys(), "WASD")
	var goals: Dictionary = PromptGlyph.spec_for("toggle_goals", true)
	assert_true(bool(goals.get("hold", false)), "the goals on a pad are a hold of the map button")
	assert_eq(str(goals["shape"]), "view")
	assert_false(PromptGlyph.has_binding("photo_mode", true), "no photo key on a pad")
	assert_true(PromptGlyph.has_binding("photo_mode", false))
	var up := InputEventKey.new()
	up.physical_keycode = KEY_UP
	assert_eq(PadGlyphs.badge(up)["arrow"], Vector2.UP, "arrow keys are drawn as arrows")


func test_button_shortcuts_only_when_bound_here() -> void:
	Settings.last_input_pad = false
	assert_eq(PromptGlyph.shortcut("Photo mode  [%s]", "photo_mode"), "Photo mode  [P]")
	Settings.last_input_pad = true
	assert_eq(PromptGlyph.shortcut("Photo mode  [%s]", "photo_mode"), "Photo mode", "no keyboard key in brackets on a pad")
	assert_eq(PromptGlyph.shortcut("Codex  [%s]", "open_codex"), "Codex  [Share]")


func test_hold_progress_lapses() -> void:
	PadHold.report("test_hold", 0.4)
	assert_almost_eq(PadHold.progress("test_hold"), 0.4, 0.001)
	assert_eq(PadHold.progress("not_held"), 0.0)
	await wait_seconds(0.2)
	assert_eq(PadHold.progress("test_hold"), 0.0, "a hold nobody reports any more is over")


# --- The HUD prompt -------------------------------------------------------------------------

func test_prompt_parse() -> void:
	var p: Dictionary = WorldPrompt.parse("E   pick up bale")
	assert_eq(p["parts"], [["glyph", "interact"], ["text", "pick up bale"]])
	assert_false(bool(p["dim"]))
	Settings.last_input_pad = true
	assert_eq(WorldPrompt.parse("A   pick up bale")["id"], p["id"], "the same prompt on a pad")
	Settings.last_input_pad = false
	var n: Dictionary = WorldPrompt.parse("E   Repair outpost · 400 cubes" + tr("  (need more)"))
	assert_true(bool(n["dim"]), "can't pay: dimmed")
	assert_eq(str(n["reason"]), tr("  (need more)").strip_edges().trim_prefix("(").trim_suffix(")"))
	var r1: Dictionary = WorldPrompt.parse(tr("E   Ruined outpost · clear its hex first (%d%% / %d%%)") % [40, 95])
	var r2: Dictionary = WorldPrompt.parse(tr("E   Ruined outpost · clear its hex first (%d%% / %d%%)") % [41, 95])
	assert_true(bool(r1["dim"]), "a ruined outpost only explains: dimmed")
	assert_eq(r1["id"], r2["id"], "a % ticking is the same prompt")
	assert_eq(WorldPrompt.parse("Scoopie is cleaning")["parts"], [["text", "Scoopie is cleaning"]], "a line with no key")
	assert_eq(WorldPrompt.parse("")["parts"], [])


func test_prompt_fades_and_holds_its_width() -> void:
	var w := WorldPrompt.make(16)
	w.size = Vector2(600, 24)
	add_child_autofree(w)
	await wait_process_frames(1)
	w.set_process(false)
	w.text = "E   Repair outpost · 40 cubes"
	w._process(0.02)
	assert_gt(w._alpha, 0.0, "it fades in")
	assert_lt(w._alpha, 1.0, "not a pop")
	for i: int in 10:
		w._process(0.02)
	assert_eq(w._alpha, 1.0)
	var wide: float = w._hold_w
	w.text = "E   Repair outpost · 4 cubes"
	w._process(0.02)
	assert_eq(w._alpha, 1.0, "a number changing swaps in place")
	assert_eq(w._hold_w, wide, "and the width it holds does not shrink: the key stays put")
	w.text = "E   open locker"
	w._process(0.02)
	assert_lt(w._alpha, 1.0, "another prompt dips out first")
	for i: int in 20:
		w._process(0.02)
	assert_eq(str(w.shown["parts"][1][1]), "open locker")
	assert_eq(w._alpha, 1.0, "and fades back in")
	w.text = ""
	w._process(0.02)
	assert_gt(w._alpha, 0.0, "it fades out, never pops")
	for i: int in 20:
		w._process(0.02)
	assert_true(w.shown.is_empty())


# --- Key strip ------------------------------------------------------------------------------

func test_scoop_checklist_names_the_selected_control_and_binding() -> void:
	var tutorial := Tutorial.new()
	autofree(tutorial)
	tutorial.step = 1
	assert_eq(tutorial.step_id(), "scoop")
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	for pad: bool in [true, false]:
		Settings.last_input_pad = pad
		for hold: bool in [false, true]:
			Settings.hold_to_scoop = hold
			var text := tutorial.current_text()
			card.set_substep(ChecklistCard._strip_bb(text), tutorial.step_progress(), tutorial.picture(), ObjectiveCard.key_of(text))
			assert_eq(card._key_label.text, Settings.glyph("scoop"))
			assert_true(card._key_chip.visible)
			assert_eq(card.substep, "Pick up trash: hold" if hold else "Tap to start or stop scooping")


func test_key_strip_per_device() -> void:
	var k := KeyHints.new(KeyHints.Mode.PAUSE)
	add_child_autofree(k)
	await wait_process_frames(1)
	var glyphs: Array = _glyph_actions(k)
	assert_true("tool_plant" in glyphs, "keyboard: the three tool keys")
	Settings.last_input_pad = true
	Settings.input_device_changed.emit(true)
	glyphs = _glyph_actions(k)
	assert_false("photo_mode" in glyphs, "pad: no key for photo mode (it is in the pause menu)")
	assert_true("@dpad" in glyphs, "pad: one D-pad for the tools")
	Settings.last_input_pad = false
	Settings.input_device_changed.emit(false)
	await wait_process_frames(2)  # the previous device's rows have been queued for deletion


func _glyph_actions(k: KeyHints) -> Array:
	var out: Array = []
	for row: Node in k._flow.get_children():
		if row.is_queued_for_deletion():
			continue
		for g: Node in row.find_children("*", "PromptGlyph", true, false):
			out.append((g as PromptGlyph).action)
	return out


func _strip_label(k: KeyHints, action: String) -> Label:
	for row: Node in k._flow.get_children():
		for glyph: PromptGlyph in row.find_children("*", "PromptGlyph", true, false):
			if glyph.action == action:
				return row.get_child(1) as Label
	return null


func test_hold_goals_is_visible_before_the_button_is_down() -> void:
	var strip := KeyHints.new()
	add_child_autofree(strip)
	strip.set_process(false)
	var pause_strip := KeyHints.new(KeyHints.Mode.PAUSE)
	add_child_autofree(pause_strip)
	assert_eq(_strip_label(strip, PadHold.LONG_ACTION).text, tr("goals"))
	Settings.last_input_pad = true
	Settings.input_device_changed.emit(true)
	for panel: KeyHints in [strip, pause_strip]:
		var nameplate := _strip_label(panel, PadHold.LONG_ACTION)
		assert_true(nameplate.visible)
		assert_string_contains(nameplate.text, tr("goals"))
		assert_string_contains(nameplate.text, tr("Hold").to_lower())
		assert_eq(_strip_label(panel, PadHold.SHORT_ACTION).text, tr("map"))
	for width: float in [853.0, 960.0, 1280.0]:
		strip.cap_w = width * 0.5 - Hotbar.BAND_HALF_W - HudReadable.SAFE - 8.0
		await wait_process_frames(3)
		assert_eq(strip.item_count(), 3)
		assert_lte(strip.get_combined_minimum_size().x, strip.cap_w + 8.0, str(width))
		var nameplate := _strip_label(strip, PadHold.LONG_ACTION)
		assert_eq(nameplate.visible, width >= 1280.0)
		var badge := nameplate.get_parent().get_child(0).get_child(0) as PromptGlyph
		assert_true(badge._spec.get("hold", false), "the hold track stays on the compact icon")
		PadHold.report(PadHold.LONG_ACTION, 0.6)
		badge._process(0.0)
		assert_almost_eq(badge.fill, 0.6, 0.001)
		PadHold.report(PadHold.LONG_ACTION, 0.0)
	var language := TranslationServer.get_locale()
	for code: String in ["de", "es", "fr", "pt_BR", "ja", "zh_CN"]:
		TranslationServer.set_locale(code)
		strip._on_settings()
		await wait_process_frames(2)
		var nameplate := _strip_label(strip, PadHold.LONG_ACTION)
		assert_true(nameplate.visible, code)
		assert_string_contains(nameplate.text, tr("Hold").to_lower(), code)
		assert_lte(strip.get_combined_minimum_size().x, strip.cap_w + 8.0, code)
	TranslationServer.set_locale(language)
	Settings.last_input_pad = false
	Settings.input_device_changed.emit(false)
	assert_eq(_strip_label(strip, PadHold.LONG_ACTION).text, tr("goals"))
	await wait_process_frames(2)


func test_prompt_label_fades_in_when_it_gets_text() -> void:
	var l := PromptLabel.new("", 13)
	add_child_autofree(l)
	await wait_process_frames(1)
	l.set_template("{interact}  close")
	assert_lt(l.modulate.a, 0.5, "a hint that appears fades in")
	await wait_seconds(0.3)
	assert_almost_eq(l.modulate.a, 1.0, 0.01)
	assert_true(l.get_child(0) is PromptGlyph)


func test_focus_loss_releases_movement_even_if_the_key_up_is_lost() -> void:
	var controls := PlayerInput.new()
	for notice: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_APPLICATION_PAUSED]:
		Input.action_press("move_forward")
		assert_gt(controls.get_world_move(0.0).length(), 0.0)
		Settings._notification(notice)
		assert_eq(controls.get_world_move(0.0), Vector3.ZERO)
		Input.action_release("move_forward")
