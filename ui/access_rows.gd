class_name AccessRows
## The Settings rows of the accessibility options (systems/access.gd), one function for each place
## in ui/settings_panel.gd where they stand. The panel's own row builders draw them, so they always
## look like the rows around them.


static func _pick(panel: SettingsPanel, p: VBoxContainer, title: String, names: Array, values: Array, key: String, hint: String = "") -> void:
	var at: int = 0
	for i: int in values.size():
		if is_equal_approx(float(values[i]), float(Settings.get(key))):
			at = i
	panel._cycler(p, title, names, at, func(i: int) -> void: Settings.set(key, values[i]), hint)


static func _flag(panel: SettingsPanel, p: VBoxContainer, title: String, key: String, hint: String = "") -> void:
	panel._toggle(p, title, Settings.get(key), func(v: bool) -> void: Settings.set(key, v), hint)


static func _volume(panel: SettingsPanel, p: VBoxContainer, title: String, key: String, sample: String, hint: String = "") -> void:
	panel._slider(p, title, Settings.get(key), 0.0, 1.0, 0.05, panel._pct, func(v: float) -> void:
		Settings.set(key, v)
		Audio.apply_volumes()
		if sample != "":
			Audio.play(sample, 1.0, -6.0), hint)


static func _times(v: float) -> String:
	return "x%.1f" % v


static func audio(panel: SettingsPanel, p: VBoxContainer) -> void:
	_volume(panel, p, _t("Voices"), "voice_volume", "speech", _t("The beeps as dialogue appears."))
	_volume(panel, p, _t("Robots"), "robot_volume", "robot_hello", _t("Robots starting up and working nearby."))
	_volume(panel, p, _t("CD songs"), "songs_volume", "", _t("Songs on the title screen, in play and in films."))
	panel._section(p, _t("Listening"))
	panel._toggle(p, _t("Mono sound"), Settings.mono_audio, func(v: bool) -> void:
		Settings.mono_audio = v
		Audio.apply_volumes(), _t("Hear both channels in either ear."))
	_flag(panel, p, _t("Mute in the background"), "mute_unfocused", _t("Silent while another window is in front."))


static func camera(panel: SettingsPanel, p: VBoxContainer) -> void:
	panel._toggle(p, _t("Swap sticks"), Settings.swap_sticks, func(v: bool) -> void:
		Settings.swap_sticks = v
		panel._refresh_bindings(), _t("Walk with the right stick, look with the left."))  # the rows above name the sticks
	_flag(panel, p, _t("Reverse left and right"), "invert_x")
	panel._slider(p, _t("Up and down speed"), Settings.look_y_scale, 0.5, 1.5, 0.1, _times, func(v: float) -> void: Settings.look_y_scale = v)
	panel._slider(p, _t("Look stick dead zone"), Settings.look_deadzone, 0.05, 0.4, 0.05, panel._pct, func(v: float) -> void: Settings.look_deadzone = v, _t("Raise this if the view drifts on its own."))
	_pick(panel, p, _t("Camera turns with Lumi"), [_t("Off"), _t("Gently"), _t("Normal")], [0.0, 0.5, 1.0], "camera_follow",
		_t("Turn off to steer the view yourself as you walk."))
	_pick(panel, p, _t("Camera moves back on boost"), [_t("Off"), _t("A little"), _t("Normal")], [0.0, 0.5, 1.0], "boost_camera", _t("Off also stops the view widening on boost."))


static func holding(panel: SettingsPanel, p: VBoxContainer) -> void:
	panel._section(p, _t("Hold or tap"))
	panel._cycler(p, _t("Scoop button"), [_t("Hold"), _t("Toggle")], 0 if Settings.hold_to_scoop else 1, func(i: int) -> void: Settings.hold_to_scoop = i == 0, _t("Toggle means tap to start and tap again to stop."))
	panel._cycler(p, _t("Boost button"), [_t("Hold"), _t("Toggle")], 0 if Settings.hold_to_boost else 1, func(i: int) -> void: Settings.hold_to_boost = i == 0, _t("Toggle means tap to start and tap again to stop."))
	_flag(panel, p, _t("Full jump with a tap"), "full_hop_on_tap", _t("No need to hold the button for the highest jump."))
	_flag(panel, p, _t("Play with the mouse only"), "mouse_only",
		_t("Middle click to walk, right click to use or press a bale.\nScroll up to jump, down for the action bar."))


static func help(panel: SettingsPanel, p: VBoxContainer) -> void:
	panel._section(p, _t("When you are stuck"))
	_pick(panel, p, _t("Guide"), [_t("Off"), _t("Normal"), _t("Strong")], [Access.Guide.OFF, Access.Guide.NORMAL, Access.Guide.STRONG], "guide_level",
		_t("Strong adds more arrows and gives hints sooner."))
	_pick(panel, p, _t("Puzzles"), [_t("Normal"), _t("Easier"), _t("Easier with Juno")], [Access.Puzzles.NORMAL, Access.Puzzles.EASIER, Access.Puzzles.SKIP], "puzzle_help",
		_t("Juno can finish some steps. You keep the rewards."))


static func hud_size(panel: SettingsPanel, p: VBoxContainer) -> void:
	_pick(panel, p, _t("HUD size"), Access.HUD_SCALES.map(func(v: float) -> String: return "%d%%" % roundi(v * 100.0)), Access.HUD_SCALES, "hud_scale",
		_t("Enlarges counters and goals. Menus stay the same."))


static func subtitles(panel: SettingsPanel, p: VBoxContainer) -> void:
	_pick(panel, p, _t("Subtitle duration"), [_t("Normal"), _t("Longer"), _t("Twice as long")], Access.SUBTITLE_SPEEDS, "subtitle_hold")
	_flag(panel, p, _t("Names on speech bubbles"), "bubble_names")
	_flag(panel, p, _t("Sound captions"), "sound_captions", _t("Read key sounds and see where nearby ones come from."))


static func shapes(panel: SettingsPanel, p: VBoxContainer) -> void:
	_flag(panel, p, _t("Shapes as well as colours"), "shape_cues",
		_t("Adds symbols and patterns. Always on in colour-blind modes."))


static func motion(panel: SettingsPanel, p: VBoxContainer) -> void:
	_flag(panel, p, _t("Less flashing"), "reduce_flashing", _t("Steadies flickering lights. Included in Reduced motion."))


## tr() needs an object; a static function has none.
static func _t(text: String) -> String:
	return TranslationServer.translate(text)
