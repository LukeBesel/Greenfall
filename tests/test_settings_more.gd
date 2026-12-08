extends GutTest
## [menus] The settings a shipped game is expected to have: window mode (the old Fullscreen key still
## loads), frame-rate limit, brightness, mute in the background, stick dead zone, vibration and
## invert look X. Each one saves, loads back, and starts where it changes nothing.

## Per process: every worktree's tests share one user:// folder.
var TEST_PATH: String = "user://test_settings_more_%d.cfg" % OS.get_process_id()
const KEYS: Array[String] = ["window_mode", "max_fps", "brightness", "mute_in_background", "stick_deadzone",
	"vibration", "vibration_strength", "invert_x", "vsync", "master_volume"]

var _saved_path: String
var _saved: Dictionary = {}


func before_each() -> void:
	_saved_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	for k: String in KEYS:
		_saved[k] = Settings.get(k)


func after_each() -> void:
	for k: String in _saved:
		Settings.set(k, _saved[k])
	Settings.apply_stick_deadzone()
	Settings.apply_brightness_all()
	Settings.set_background_muted(false)
	Settings.settings_path = _saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


## A fresh object's defaults: what a new player (and a file without the new keys) gets.
func _fresh() -> Node:
	return autofree((load("res://autoload/Settings.gd") as GDScript).new())


func test_defaults_change_nothing() -> void:
	var s: Node = _fresh()
	assert_eq(s.window_mode, Settings.WindowMode.WINDOWED, "windowed, as the old Fullscreen toggle's default")
	assert_false(s.fullscreen)
	assert_eq(s.max_fps, 0, "no frame cap")
	assert_almost_eq(s.brightness, 1.0, 0.0001)
	assert_false(s.mute_in_background)
	assert_almost_eq(s.stick_deadzone, Settings.ACTION_DEADZONE, 0.0001, "the dead zone every action already had")
	assert_true(s.vibration)
	assert_almost_eq(s.vibration_strength, 1.0, 0.0001)
	assert_false(s.invert_x)
	assert_has(Settings.FRAME_LIMITS, 30)
	assert_has(Settings.FRAME_LIMITS, 144)
	assert_has(Settings.FRAME_LIMITS, 0)


func test_new_options_persist() -> void:
	Settings.window_mode = Settings.WindowMode.FULLSCREEN
	Settings.max_fps = 60
	Settings.brightness = 1.15
	Settings.mute_in_background = true
	Settings.stick_deadzone = 0.4
	Settings.vibration = false
	Settings.vibration_strength = 0.3
	Settings.invert_x = true
	Settings.save_settings()
	Settings.window_mode = Settings.WindowMode.WINDOWED
	Settings.max_fps = 0
	Settings.brightness = 1.0
	Settings.mute_in_background = false
	Settings.stick_deadzone = 0.25
	Settings.vibration = true
	Settings.vibration_strength = 1.0
	Settings.invert_x = false
	Settings.load_settings()
	assert_eq(Settings.window_mode, Settings.WindowMode.FULLSCREEN)
	assert_true(Settings.fullscreen)
	assert_eq(Settings.max_fps, 60)
	assert_almost_eq(Settings.brightness, 1.15, 0.0001)
	assert_true(Settings.mute_in_background)
	assert_almost_eq(Settings.stick_deadzone, 0.4, 0.0001)
	assert_false(Settings.vibration)
	assert_almost_eq(Settings.vibration_strength, 0.3, 0.0001)
	assert_true(Settings.invert_x)
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(TEST_PATH), OK)
	assert_true(bool(cfg.get_value("display", "fullscreen", false)), "the old key is still written for older builds")


func test_old_fullscreen_key_loads_as_borderless() -> void:
	for on: bool in [true, false]:
		var cfg := ConfigFile.new()
		cfg.set_value("display", "fullscreen", on)
		cfg.save(TEST_PATH)
		Settings.window_mode = Settings.WindowMode.FULLSCREEN if not on else Settings.WindowMode.WINDOWED
		Settings.load_settings()
		assert_eq(Settings.window_mode, Settings.WindowMode.BORDERLESS if on else Settings.WindowMode.WINDOWED, "fullscreen=%s" % on)
	assert_eq(Settings.window_mode_for(Settings.WindowMode.BORDERLESS), DisplayServer.WINDOW_MODE_FULLSCREEN, "the mode the old toggle set")
	assert_eq(Settings.window_mode_for(Settings.WindowMode.FULLSCREEN), DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	assert_eq(Settings.window_mode_for(Settings.WindowMode.WINDOWED), DisplayServer.WINDOW_MODE_WINDOWED)


func test_out_of_range_values_are_clamped() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "window_mode", 9)
	cfg.set_value("display", "max_fps", 75)
	cfg.set_value("display", "brightness", 3.0)
	cfg.set_value("controls", "stick_deadzone", 0.0)
	cfg.set_value("controls", "vibration_strength", 4.0)
	cfg.save(TEST_PATH)
	Settings.load_settings()
	assert_eq(Settings.window_mode, Settings.WindowMode.FULLSCREEN)
	assert_eq(Settings.max_fps, 0, "a limit the picker does not offer falls back to none")
	assert_almost_eq(Settings.brightness, Settings.BRIGHTNESS_MAX, 0.0001)
	assert_almost_eq(Settings.stick_deadzone, 0.05, 0.0001)
	assert_almost_eq(Settings.vibration_strength, 1.0, 0.0001)


func test_dead_zone_reaches_the_stick_actions() -> void:
	Settings.stick_deadzone = 0.4
	Settings.apply_stick_deadzone()
	for a: String in Settings.STICK_ACTIONS:
		assert_almost_eq(InputMap.action_get_deadzone(a), 0.4, 0.0001, a)
	assert_almost_eq(InputMap.action_get_deadzone("scoop"), Settings.ACTION_DEADZONE, 0.0001, "the triggers keep theirs")
	Settings.stick_deadzone = Settings.ACTION_DEADZONE
	Settings.apply_stick_deadzone()
	assert_almost_eq(InputMap.action_get_deadzone("move_forward"), Settings.ACTION_DEADZONE, 0.0001)


func test_brightness_curve_on_an_environment() -> void:
	var env := Environment.new()
	env.adjustment_enabled = false
	Settings.brightness = 1.0
	Settings.apply_render_quality(env, null)
	assert_null(env.adjustment_color_correction, "at 100% the environment is as its scene made it")
	assert_false(env.adjustment_enabled)
	Settings.brightness = 1.2
	Settings.apply_brightness_all()
	assert_not_null(env.adjustment_color_correction, "a live change reaches environments seen before")
	assert_true(env.adjustment_enabled)
	var img: Image = (env.adjustment_color_correction as Texture2D).get_image()
	assert_almost_eq(img.get_pixel(0, 0).r, 0.0, 0.01, "black stays black")
	assert_almost_eq(img.get_pixel(255, 0).r, 1.0, 0.01, "white stays white")
	assert_gt(img.get_pixel(128, 0).r, 0.55, "mid-tones lift")
	Settings.brightness = 1.0
	Settings.apply_brightness_all()
	assert_null(env.adjustment_color_correction, "back to 100%: the curve goes")
	assert_false(env.adjustment_enabled, "and adjustments are off again, as before")
	var lut := GradientTexture1D.new()
	env.adjustment_color_correction = lut
	Settings.brightness = 0.9
	Settings.apply_brightness(env)
	assert_eq(env.adjustment_color_correction, lut, "a scene's own colour LUT is never replaced")


func test_mute_in_the_background() -> void:
	Settings.master_volume = 0.8
	AudioServer.set_bus_mute(0, false)
	Settings.mute_in_background = false
	Settings.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false(AudioServer.is_bus_mute(0), "off: nothing happens")
	Settings.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	Settings.mute_in_background = true
	Settings.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(AudioServer.is_bus_mute(0), "on: the Master bus is muted")
	Audio.apply_volumes()  # the mixer re-levels the bus (a duck, a hush)
	Settings._process(0.016)
	assert_true(AudioServer.is_bus_mute(0), "and stays muted")
	assert_almost_eq(Settings.master_volume, 0.8, 0.0001, "the slider is untouched")
	Settings.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_false(AudioServer.is_bus_mute(0), "back in focus: sound again")
	Audio.apply_volumes()


func test_rumble_follows_the_vibration_settings() -> void:
	var dev: int = 7
	Settings.vibration = true
	Settings.vibration_strength = 0.5
	Settings.rumble(0.4, 0.8, 0.5, dev)
	var v: Vector2 = Input.get_joy_vibration_strength(dev)
	assert_almost_eq(v.x, 0.2, 0.001, "weak motor scaled by the strength")
	assert_almost_eq(v.y, 0.4, 0.001, "strong motor scaled by the strength")
	Settings.stop_rumble(dev)
	assert_eq(Input.get_joy_vibration_strength(dev), Vector2.ZERO)
	Settings.vibration = false
	Settings.rumble(0.4, 0.8, 0.5, dev)
	assert_eq(Input.get_joy_vibration_strength(dev), Vector2.ZERO, "off: no rumble")


func test_every_gameplay_action_with_a_key_is_listed() -> void:
	var names: Array = Settings.REBINDABLE.map(func(e: Array) -> String: return e[0])
	var ui_only: Array[String] = ["ui_tab_next", "ui_tab_prev", "buy_max"]
	for a: String in Settings._defaults:
		if a in Settings.STICK_ACTIONS or a in ui_only:
			continue
		assert_has(names, a, "%s shows in Controls" % a)
	for e: Array in Settings.REBINDABLE:
		assert_ne(Settings.display_name(e[0]), e[0], "%s has a readable name" % e[0])
	assert_eq(Settings.conflicts(), {}, "no clash among the defaults")


func test_panel_pages_show_the_new_rows() -> void:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	var want: Dictionary = {1: ["Mute in the background"], 2: ["Display mode", "Frame-rate limit", "Brightness", "V-Sync"],
		3: ["Stick dead zone", "Vibration", "Vibration strength", "Invert look X", "Reset to defaults"]}
	for tab: int in want:
		sp.select_tab(tab)
		await get_tree().process_frame
		var texts: Array = []
		for n: Node in sp._pages[tab].find_children("*", "", true, false):
			if n is Label or n is Button:
				texts.append(n.get("text"))
		for t: String in want[tab]:
			assert_has(texts, t, "tab %d shows %s" % [tab, t])
	var basics: Array = []
	for n: Node in sp._pages[0].find_children("*", "Label", true, false):
		basics.append((n as Label).text)
	assert_has(basics, "Display mode", "Basics: the window mode replaces the Fullscreen toggle")
	assert_does_not_have(basics, "Fullscreen")
