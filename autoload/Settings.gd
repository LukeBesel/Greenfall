extends Node
## Player settings and the default input map. All gameplay reads named actions only.

const SETTINGS_PATH: String = "user://settings.cfg"

signal changed
## Emitted when the last input switches between keyboard/mouse and a controller.
signal input_device_changed(pad: bool)

## Gameplay actions the Controls tab can rebind: [action, display name]. All share one input
## context (gameplay), so a key used by two of them is a conflict. UI-only actions (ui_tab_*,
## buy_max) live in their own context and are not checked against these.
# l10n:begin
const REBINDABLE: Array = [
	["move_forward", "Move forward"], ["move_back", "Move back"],
	["move_left", "Move left"], ["move_right", "Move right"],
	["scoop", "Pick up trash"], ["cube", "Make a bale"], ["interact", "Interact"], ["drop", "Drop"],
	["tool_scoop", "Tool: scoop"], ["tool_plant", "Tool: plant"], ["tool_water", "Tool: water"],
	["open_upgrades", "Upgrades"], ["open_command", "Command view"], ["open_globe", "Map"],
	["lens_view", "Lens view"], ["open_codex", "Codex"], ["pause", "Pause"],
	["toggle_goals", "Show more goals"],  # [hud]
	["zoom_in", "Zoom in"], ["zoom_out", "Zoom out"],
	["photo_mode", "Photo mode"],  # [photo]
	["open_radio", "Radio"], ["garden_mode", "Garden Mode"],  # [menus] had keys (N, H) but no row
	["glim_scan", "Juno: scan (hold: upgrades)"],  # [buddy]
	["boost", "Hover boost"],  # [orbD] hold on the walkable globe (SphereInput)
	["jump", "Jump"],  # [v11jump] Lumi's hop (SphereInput)
]
# l10n:end
## [v11jump] Pairs of gameplay actions that share a button on purpose (no conflict shown). A on a
## controller is "use" when there is something to use and the hop otherwise (Patch._use_takes_press).
const SHARED_OK: Array = [["interact", "jump"]]
# l10n:begin
const JOY_NAMES: Dictionary = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "View", JOY_BUTTON_START: "Menu", JOY_BUTTON_LEFT_STICK: "LS",
	JOY_BUTTON_RIGHT_STICK: "RS", JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right",
	JOY_BUTTON_MISC1: "Share",
	JOY_BUTTON_TOUCHPAD: "Touchpad", JOY_BUTTON_PADDLE1: "Paddle 1",  # [orbD]
}
# l10n:end
enum SubtitleSize { SMALL, MEDIUM, LARGE, EXTRA_LARGE }
## [a11y] The band behind subtitle text: none (a heavy outline only), soft (default), solid.
enum SubtitleBacking { NONE, SOFT, SOLID }

## Where settings are written (tests point this at a scratch file).
var settings_path: String = SETTINGS_PATH
var number_format: int = BigNum.Format.SHORT
## Camera shake strength 0..1 (0 = off).
var shake_intensity: float = 1.0
## Legacy on/off view of shake_intensity.
var screen_shake: bool:
	get:
		return shake_intensity > 0.0
	set(v):
		shake_intensity = 1.0 if v else 0.0
## Third-person camera field of view (degrees); lens view adds 10.
var fov: float = 62.0
var mouse_smoothing: bool = false
## Interface scale (root window content_scale_factor), 0.8..1.5.
var ui_scale: float = 1.0
## [a11y] Text size: every text (menus, HUD, cards, subtitles) on top of the interface scale
## (ReadableUI). The combined size is capped (text_factor()) so layouts hold at any interface scale.
var text_scale: float = 1.0
const TEXT_SCALES: Array[float] = [1.0, 1.1, 1.2, 1.3]
## Text size x interface scale never goes past this (the layout audit's largest interface scale).
const TEXT_TOTAL_MAX: float = 1.5
var subtitles_enabled: bool = true
var subtitle_size: int = SubtitleSize.MEDIUM
## [a11y] SubtitleBacking. Soft by default: a dark band that keeps 4.5:1 on a white sky.
var subtitle_backing: int = SubtitleBacking.SOFT
## Legacy on/off view of subtitle_backing (old settings files): on = solid.
var subtitle_background: bool:
	get:
		return subtitle_backing == SubtitleBacking.SOLID
	set(v):
		subtitle_backing = SubtitleBacking.SOLID if v else SubtitleBacking.SOFT
## [a11y] Colour-blind mode (ColorblindPalette.Mode: off, protanopia, deuteranopia, tritanopia):
## remaps the interface's red, green and amber (ui/colorblind_palette.gd).
var colorblind_mode: int = 0
## Legacy on/off view of colorblind_mode (old settings files, `--colorblind`, UITheme helpers): on
## keeps a mode already picked, else deuteranopia (the commonest); off is off.
var colorblind: bool:
	get:
		return colorblind_mode != 0
	set(v):
		if not v:
			colorblind_mode = 0
		elif colorblind_mode == 0:
			colorblind_mode = ColorblindPalette.Mode.DEUTERANOPIA
## True when the most recent input came from a controller (prompt glyphs follow it).
var last_input_pad: bool = false
var reduced_motion: bool = false
## [a11y] Short captions for sounds that matter ("[locator ping, left]"), ui/sound_captions.gd.
var sound_captions: bool = false
var hold_to_scoop: bool = true  # false = toggle
## [menus] Silence the game (the Master bus is muted) while another app has the focus.
var mute_in_background: bool = false
## [menus] Controller rumble (Settings.rumble) on/off and its strength 0..1.
var vibration: bool = true
var vibration_strength: float = 1.0
## [menus] Stick dead zone for moving and looking: the InputMap deadzone of STICK_ACTIONS. It
## starts at the game's own STICK_DEADZONE ([input] 0.2) until the player moves the slider.
const STICK_ACTIONS: Array[String] = ["move_forward", "move_back", "move_left", "move_right",
	"look_left", "look_right", "look_up", "look_down"]
var stick_deadzone: float = STICK_DEADZONE
var master_volume: float = 0.9
var sfx_volume: float = 0.9
var music_volume: float = 0.55
## [v6sound] Wind, wildlife and planet beds; and menu clicks. Defaults: data/sound.json "volumes".
var ambience_volume: float = 0.8
var ui_volume: float = 0.8
## [v10snd] Reward sounds: fanfares, chimes, upgrade and level-up stingers (the Jingles bus).
var jingle_volume: float = 0.8
## Raise when a default volume in data/sound.json "volumes" is lowered and saved settings should follow once.
const MIX_VERSION: int = 2
var mouse_sensitivity: float = 0.0035
var invert_y: bool = false
## [menus] Swap left and right for mouse and stick look (read by the cameras).
var invert_x: bool = false
var best_value_tags: bool = true
## [hud] In-game HUD density: FULL (everything, no auto-fade), MINIMAL (default: non-essential
## elements fade after a few seconds without change), HIDDEN (only prompts and notifications).
enum HudMode { FULL, MINIMAL, HIDDEN }
var hud_mode: int = HudMode.MINIMAL
enum Quality { LOW, MEDIUM, HIGH, ULTRA }
var quality: int = Quality.HIGH  # [v10ui] High on a first run (owner, 2026-11-15; was Medium)
## Headless runs (tests, tools) with no saved preset stay on the old Medium, so their counts,
## budgets and timings do not move with the player's default.
const HEADLESS_QUALITY: int = Quality.MEDIUM
## [menus] How the game window shows: WINDOWED, BORDERLESS (a borderless window over the whole
## screen: what the old Fullscreen toggle did) or FULLSCREEN (exclusive). Older settings files only
## have the `fullscreen` key: true loads as BORDERLESS, so nothing changes for them.
enum WindowMode { WINDOWED, BORDERLESS, FULLSCREEN }
var window_mode: int = WindowMode.WINDOWED
## Legacy on/off view of window_mode (also still written to the file for older builds).
var fullscreen: bool:
	get:
		return window_mode != WindowMode.WINDOWED
	set(v):
		if v != (window_mode != WindowMode.WINDOWED):
			window_mode = WindowMode.BORDERLESS if v else WindowMode.WINDOWED
var vsync: bool = true
## [menus] Frame-rate cap (Engine.max_fps); 0 = no cap. The picker offers FRAME_LIMITS.
const FRAME_LIMITS: Array[int] = [30, 60, 120, 144, 0]
var max_fps: int = 0
## [menus] Picture brightness, BRIGHTNESS_MIN..BRIGHTNESS_MAX (1 = as designed): a gentle gamma
## curve on every environment that goes through apply_render_quality, so the exposure the sky
## drives by day and night is left alone and highlights never clip.
const BRIGHTNESS_MIN: float = 0.8
const BRIGHTNESS_MAX: float = 1.2
var brightness: float = 1.0
## 3D render resolution as a fraction of the window (UI stays sharp).
var render_scale: float = 1.0
# [deck] Auto-detected graphics (systems/quality_detect.gd). quality_auto stays true until the
# player picks a preset; quality_note says what was detected ("Steam Deck", "integrated GPU ...").
var quality_auto: bool = false
var quality_note: String = ""
## The first-play frame-time probe (systems/quality_probe.gd) ran (it only steps down once).
var quality_probe_done: bool = false
## Pad button art: 0 automatic (from the controller's name), 1 Xbox, 2 PlayStation, 3 Steam Deck.
var glyph_style: int = 0
## Right-stick camera speed multiplier (0.5..2).
var stick_sensitivity: float = 1.0
## Joypad device id of the last controller input (for the automatic glyph style).
var last_pad_device: int = 0
## [l10n] UI language: "" = system default, else a locale code (see LANGUAGES). Saved.
var language: String = ""
## [l10n] Dev override from `--locale=xx` (never saved).
var locale_override: String = ""
## [l10n] Language picker entries: [locale code, name shown in its own language]. "" follows the OS.
const LANGUAGES: Array = [
	["", "System default"], ["en", "English"],
	["de", "Deutsch"], ["fr", "Français"], ["es", "Español"], ["pt_BR", "Português (Brasil)"],  # [i18n]
	["zh_CN", "简体中文"], ["ja", "日本語"],  # [i18n]
	["pseudo", "Pseudo (test)"],
]
## [l10n] Locales "System default" may pick (complete .po files only; see docs/LOCALIZATION.md).
const SYSTEM_LOCALES: Array[String] = ["en", "de", "fr", "es", "pt_BR", "zh_CN", "ja"]  # [i18n]
## Every UI font is at least this many px (Steam Deck readability at 1280x800).
const MIN_FONT_PX: int = 12

## action -> list of InputEvents (defaults). Remaps are stored on top of these.
var _defaults: Dictionary = {}
## action -> full event list, for actions the player has rebound.
var _overrides: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_default_actions()
	# [v6sound] Where the volume sliders start for a new player is data, not code.
	master_volume = SoundCfg.volume_default("master", master_volume)
	music_volume = SoundCfg.volume_default("music", music_volume)
	ambience_volume = SoundCfg.volume_default("ambience", ambience_volume)
	sfx_volume = SoundCfg.volume_default("sfx", sfx_volume)
	ui_volume = SoundCfg.volume_default("ui", ui_volume)
	jingle_volume = SoundCfg.volume_default("jingles", jingle_volume)
	load_settings()
	apply_stick_deadzone()  # [menus] also with no settings file yet
	set_process(false)  # [menus] runs only while muted in the background
	PadHold.install(get_tree())  # [orbD] hold the pad's map button (View) for the goal tracker
	for a: String in OS.get_cmdline_user_args():  # [l10n] dev hook: --locale=pseudo|de|es|en
		if a.begins_with("--locale="):
			locale_override = a.substr(9)
		_a11y_arg(a)
	apply_language()
	apply_display()
	apply_ui_scale()
	add_child(QualityProbe.new())  # [deck] first-play frame-time probe (steps a detected preset down)
	ReadableUI.install(get_tree())  # [deck] font-size floor for every Label/Button; [a11y] Text size, colour-blind
	apply_accessibility()
	changed.connect(apply_accessibility)  # [a11y] every settings change previews at once


## [a11y] Dev hooks for this run only (never saved): --text-size=1.3, --colorblind=protan|deutan|
## tritan (a bare --colorblind is deuteranopia, set by DevHooks), --reduced-motion,
## --subtitle-size=0..3, --subtitle-backing=0..2.
func _a11y_arg(a: String) -> void:
	var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
	var v: String = kv[1] if kv.size() > 1 else ""
	match kv[0]:
		"text-size":
			text_scale = clampf(float(v), 1.0, TEXT_SCALES[-1])
		"colorblind":
			colorblind_mode = maxi(0, ["", "protan", "deutan", "tritan"].find(v.left(6))) if v != "" else ColorblindPalette.Mode.DEUTERANOPIA
		"reduced-motion":
			reduced_motion = true
		"sound-captions":
			sound_captions = true
		"subtitle-size":
			subtitle_size = clampi(int(v), 0, SubtitleSize.EXTRA_LARGE)
		"subtitle-backing":
			subtitle_backing = clampi(int(v), 0, SubtitleBacking.SOLID)
		_:
			return
	no_write = true


## [a11y] The multiplier every text gets on top of the interface scale: Text size, held so that
## text size x interface scale stays within TEXT_TOTAL_MAX (never below 1).
func text_factor() -> float:
	return clampf(text_scale, 1.0, maxf(1.0, TEXT_TOTAL_MAX / maxf(ui_scale, 0.01)))


## [a11y] Applies Text size and the colour-blind mode to everything on screen (cheap when unchanged).
func apply_accessibility() -> void:
	if not is_inside_tree():
		return
	ReadableUI.set_scale(text_factor(), get_tree())
	ColorblindPalette.apply(get_tree())


## [prompts] Which device the prompts follow: last real input wins, noise never flips it
## (player/input_device.gd: sticks count once per push from rest, mouse motion needs real travel).
var _device := InputDevice.new()


func _input(event: InputEvent) -> void:
	var now: int = _device.feed(event, Time.get_ticks_msec() * 0.001, last_input_pad)
	if _device.pad_device >= 0 and _device.pad_device != last_pad_device:
		last_pad_device = _device.pad_device  # [deck]
		if last_input_pad and now == InputDevice.NO_CHANGE:
			input_device_changed.emit(true)  # another pad family: glyphs redraw
	if now != InputDevice.NO_CHANGE:
		last_input_pad = now == InputDevice.PAD
		input_device_changed.emit(last_input_pad)

func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e


func _joy(button: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	return e


func _register_default_actions() -> void:
	_defaults = {
		"move_forward": [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)],
		"move_back": [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)],
		"move_left": [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)],
		"move_right": [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)],
		"look_left": [_axis(JOY_AXIS_RIGHT_X, -1.0)],
		"look_right": [_axis(JOY_AXIS_RIGHT_X, 1.0)],
		"look_up": [_axis(JOY_AXIS_RIGHT_Y, -1.0)],
		"look_down": [_axis(JOY_AXIS_RIGHT_Y, 1.0)],
		"scoop": [_mouse(MOUSE_BUTTON_LEFT), _key(KEY_X), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)],  # [v11jump] the second key was Space (now the hop)
		"cube": [_mouse(MOUSE_BUTTON_RIGHT), _key(KEY_C), _joy(JOY_BUTTON_X)],
		"interact": [_key(KEY_E), _joy(JOY_BUTTON_A)],
		"drop": [_key(KEY_Q), _joy(JOY_BUTTON_B)],
		"open_upgrades": [_key(KEY_TAB), _key(KEY_U), _joy(JOY_BUTTON_Y)],
		"pause": [_key(KEY_ESCAPE), _joy(JOY_BUTTON_START)],
		"zoom_in": [_mouse(MOUSE_BUTTON_WHEEL_UP), _joy(JOY_BUTTON_RIGHT_SHOULDER)],
		"zoom_out": [_mouse(MOUSE_BUTTON_WHEEL_DOWN), _joy(JOY_BUTTON_LEFT_SHOULDER)],
		"lens_view": [_key(KEY_V), _joy(JOY_BUTTON_RIGHT_STICK)],
		"open_globe": [_key(KEY_M), _joy(JOY_BUTTON_BACK)],
		"open_command": [_key(KEY_B), _joy(JOY_BUTTON_DPAD_DOWN)],
		"tool_scoop": [_key(KEY_1), _joy(JOY_BUTTON_DPAD_UP)],
		"tool_plant": [_key(KEY_2), _joy(JOY_BUTTON_DPAD_LEFT)],
		"tool_water": [_key(KEY_3), _joy(JOY_BUTTON_DPAD_RIGHT)],
		"ui_tab_next": [_key(KEY_E), _joy(JOY_BUTTON_RIGHT_SHOULDER)],
		"ui_tab_prev": [_key(KEY_Q), _joy(JOY_BUTTON_LEFT_SHOULDER)],
		"buy_max": [_key(KEY_SHIFT), _joy(JOY_BUTTON_LEFT_STICK)],
		"open_codex": [_key(KEY_K), _joy(JOY_BUTTON_MISC1)],
		"toggle_goals": [_key(KEY_G), _joy(JOY_BUTTON_TOUCHPAD), _joy(JOY_BUTTON_PADDLE1)],  # [hud] expand the goal tracker; [orbD] pad: hold View (ui/pad_hold.gd), or touchpad / paddle 1
		"photo_mode": [_key(KEY_P)],  # [photo] pad: via the pause menu
		"open_radio": [_key(KEY_N)],  # [v10snd] the radio, from the first CD on (ui/tunes_picker.gd); pad: via the pause menu
		"garden_mode": [_key(KEY_H)],  # [late] Garden Mode (ui/garden_placer.gd); pad: via the pause menu
		"glim_scan": [_key(KEY_F), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)],  # [buddy] tap: hex scan, hold: Glim panel
		"boost": [_key(KEY_SHIFT), _joy(JOY_BUTTON_LEFT_STICK)],  # [orbD] hover-boost on the globe (x4), also the sled's boost
		"jump": [_key(KEY_SPACE), _joy(JOY_BUTTON_A)],  # [v11jump] Lumi's hop; A is shared with "interact" (SHARED_OK)
	}
	for action: String in _defaults:
		if not InputMap.has_action(action):
			InputMap.add_action(action, STICK_DEADZONE)
		InputMap.action_erase_events(action)
		for ev: InputEvent in _defaults[action]:
			InputMap.action_add_event(action, ev)
		InputMap.action_set_deadzone(action, _deadzone_for(action))
	# [deck] Godot 4.7's built-in ui_accept / ui_cancel have no controller buttons: without these
	# a pad can move focus but not press anything or back out (Steam Deck: A confirms, B backs).
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var has_btn: bool = false
		for ev: InputEvent in InputMap.action_get_events(pair[0]):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == pair[1]:
				has_btn = true
		if not has_btn:
			InputMap.action_add_event(pair[0], _joy(pair[1]))


## [input] Dead zones (Input.get_vector averages an axis pair's, radially). A stick rests a few
## hundredths off centre, a worn one up to about 0.15: 0.2 keeps the camera and the menus' stick
## still and leaves more of the travel than the old 0.25. A trigger (RT scoops, LT scans) counts
## from 0.3, so a finger resting on it does nothing. Lumi's own walk shapes the raw stick itself
## (SphereInput, data/patch.json "input").
const STICK_DEADZONE: float = 0.2
const TRIGGER_DEADZONE: float = 0.3


func _deadzone_for(action: String) -> float:
	if action in STICK_ACTIONS:
		return stick_deadzone  # [menus] the player's Stick dead zone (STICK_DEADZONE until moved)
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			return TRIGGER_DEADZONE
	return STICK_DEADZONE


## [v7look] A dev or test run that overrides settings on the command line (--ui-scale, --locale,
## --quality, --ui-audit, ...) applies them for the run only: it never writes the player's settings
## file (DevHooks sets this). One audit's UI scale leaked into every later run on the machine.
var no_write: bool = false


func save_settings() -> void:
	if no_write and settings_path == SETTINGS_PATH:
		changed.emit()
		return
	var cfg := ConfigFile.new()
	cfg.set_value("display", "number_format", number_format)
	cfg.set_value("feel", "screen_shake", screen_shake)
	cfg.set_value("feel", "shake_intensity", shake_intensity)
	cfg.set_value("camera", "fov", fov)
	cfg.set_value("camera", "mouse_smoothing", mouse_smoothing)
	cfg.set_value("ui", "scale", ui_scale)
	cfg.set_value("ui", "colorblind", colorblind)  # older builds read this one
	cfg.set_value("ui", "colorblind_mode", colorblind_mode)  # [a11y]
	cfg.set_value("ui", "text_scale", text_scale)  # [a11y]
	cfg.set_value("subtitles", "enabled", subtitles_enabled)
	cfg.set_value("subtitles", "size", subtitle_size)
	cfg.set_value("subtitles", "background", subtitle_background)  # older builds read this one
	cfg.set_value("subtitles", "backing", subtitle_backing)  # [a11y]
	cfg.set_value("subtitles", "sound_captions", sound_captions)  # [a11y]
	for action: String in _overrides:
		var evs: Array = []
		for ev: InputEvent in _overrides[action]:
			var d: Dictionary = event_to_dict(ev)
			if not d.is_empty():
				evs.append(d)
		cfg.set_value("bindings", action, evs)
	cfg.set_value("feel", "reduced_motion", reduced_motion)
	cfg.set_value("controls", "hold_to_scoop", hold_to_scoop)
	cfg.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("controls", "invert_y", invert_y)
	cfg.set_value("audio", "master", master_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "ambience", ambience_volume)
	cfg.set_value("audio", "ui", ui_volume)
	cfg.set_value("audio", "jingles", jingle_volume)
	cfg.set_value("audio", "mix", MIX_VERSION)
	cfg.set_value("ui", "best_value_tags", best_value_tags)
	cfg.set_value("ui", "hud_mode", hud_mode)  # [hud]
	cfg.set_value("display", "quality", quality)
	cfg.set_value("display", "fullscreen", fullscreen)  # older builds read this one
	cfg.set_value("display", "window_mode", window_mode)  # [menus]
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "max_fps", max_fps)
	cfg.set_value("display", "brightness", brightness)
	cfg.set_value("audio", "mute_in_background", mute_in_background)
	cfg.set_value("controls", "invert_x", invert_x)
	cfg.set_value("controls", "stick_deadzone", stick_deadzone)
	cfg.set_value("controls", "vibration", vibration)
	cfg.set_value("controls", "vibration_strength", vibration_strength)
	cfg.set_value("display", "render_scale", render_scale)
	cfg.set_value("display", "quality_auto", quality_auto)  # [deck]
	cfg.set_value("display", "quality_note", quality_note)
	cfg.set_value("display", "quality_probe_done", quality_probe_done)
	cfg.set_value("controls", "glyph_style", glyph_style)
	cfg.set_value("controls", "stick_sensitivity", stick_sensitivity)
	cfg.set_value("ui", "language", language)  # [l10n]
	cfg.save(settings_path)
	changed.emit()


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		auto_detect_display(cfg)  # [deck] first launch
		return
	number_format = clampi(int(_num(cfg, "display", "number_format", number_format)), 0, BigNum.Format.size() - 1)
	screen_shake = _flag(cfg, "feel", "screen_shake", screen_shake)
	shake_intensity = clampf(_num(cfg, "feel", "shake_intensity", shake_intensity), 0.0, 1.0)
	fov = clampf(_num(cfg, "camera", "fov", fov), 50.0, 90.0)
	mouse_smoothing = _flag(cfg, "camera", "mouse_smoothing", mouse_smoothing)
	ui_scale = clampf(_num(cfg, "ui", "scale", ui_scale), 0.8, 1.5)
	# [a11y] The mode when saved, else the old on/off option (on = deuteranopia).
	if cfg.has_section_key("ui", "colorblind_mode"):
		colorblind_mode = clampi(int(_num(cfg, "ui", "colorblind_mode", 0)), 0, ColorblindPalette.Mode.TRITANOPIA)
	else:
		colorblind_mode = 0
		colorblind = _flag(cfg, "ui", "colorblind", false)
	text_scale = clampf(_num(cfg, "ui", "text_scale", 1.0), 1.0, TEXT_SCALES[-1])
	subtitles_enabled = _flag(cfg, "subtitles", "enabled", subtitles_enabled)
	subtitle_size = clampi(int(_num(cfg, "subtitles", "size", subtitle_size)), 0, SubtitleSize.EXTRA_LARGE)
	if cfg.has_section_key("subtitles", "backing"):
		subtitle_backing = clampi(int(_num(cfg, "subtitles", "backing", SubtitleBacking.SOFT)), 0, SubtitleBacking.SOLID)
	else:
		subtitle_background = _flag(cfg, "subtitles", "background", false)
	if cfg.has_section("bindings"):
		for action: String in cfg.get_section_keys("bindings"):
			if not _defaults.has(action):
				continue
			var evs: Array[InputEvent] = []
			var stored: Variant = cfg.get_value("bindings", action, [])
			for d: Variant in (stored as Array) if stored is Array else []:
				if d is Dictionary:
					var ev: InputEvent = event_from_dict(d)
					if ev:
						evs.append(ev)
			if not evs.is_empty():
				_set_events(action, evs)
	_drop_space_from_old_scoop()
	reduced_motion = _flag(cfg, "feel", "reduced_motion", reduced_motion)
	sound_captions = _flag(cfg, "subtitles", "sound_captions", sound_captions)
	hold_to_scoop = _flag(cfg, "controls", "hold_to_scoop", hold_to_scoop)
	mouse_sensitivity = clampf(_num(cfg, "controls", "mouse_sensitivity", mouse_sensitivity), 0.001, 0.008)  # the slider's range: 0 or less and the camera cannot be turned
	invert_y = _flag(cfg, "controls", "invert_y", invert_y)
	master_volume = clampf(_num(cfg, "audio", "master", master_volume), 0.0, 1.0)
	sfx_volume = clampf(_num(cfg, "audio", "sfx", sfx_volume), 0.0, 1.0)
	music_volume = clampf(_num(cfg, "audio", "music", music_volume), 0.0, 1.0)
	ambience_volume = clampf(_num(cfg, "audio", "ambience", ambience_volume), 0.0, 1.0)
	ui_volume = clampf(_num(cfg, "audio", "ui", ui_volume), 0.0, 1.0)
	jingle_volume = clampf(_num(cfg, "audio", "jingles", jingle_volume), 0.0, 1.0)
	# [v10snd] Owner: "too much ambient noise like wind and birds". The lower Ambience start level
	# also reaches a player whose settings were saved with the old one (once; the slider is theirs after).
	if int(_num(cfg, "audio", "mix", 1)) < MIX_VERSION:
		ambience_volume = minf(ambience_volume, SoundCfg.volume_default("ambience", ambience_volume))
	best_value_tags = _flag(cfg, "ui", "best_value_tags", best_value_tags)
	hud_mode = clampi(int(_num(cfg, "ui", "hud_mode", hud_mode)), 0, 2)  # [hud]
	quality = clampi(int(_num(cfg, "display", "quality", quality)), 0, Quality.size() - 1)
	# [menus] The window mode; from a file older than it, the Fullscreen toggle (on = borderless).
	if cfg.has_section_key("display", "window_mode"):
		window_mode = clampi(int(_num(cfg, "display", "window_mode", window_mode)), 0, 2)
	else:
		window_mode = WindowMode.WINDOWED
		fullscreen = _flag(cfg, "display", "fullscreen", false)
	vsync = _flag(cfg, "display", "vsync", vsync)
	max_fps = int(_num(cfg, "display", "max_fps", 0))
	if not FRAME_LIMITS.has(max_fps):
		max_fps = 0
	brightness = clampf(_num(cfg, "display", "brightness", 1.0), BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	mute_in_background = _flag(cfg, "audio", "mute_in_background", false)
	invert_x = _flag(cfg, "controls", "invert_x", false)
	stick_deadzone = clampf(_num(cfg, "controls", "stick_deadzone", STICK_DEADZONE), 0.05, 0.5)
	vibration = _flag(cfg, "controls", "vibration", true)
	vibration_strength = clampf(_num(cfg, "controls", "vibration_strength", 1.0), 0.0, 1.0)
	apply_stick_deadzone()
	render_scale = clampf(_num(cfg, "display", "render_scale", render_scale), 0.5, 1.0)
	quality_auto = _flag(cfg, "display", "quality_auto", false)  # [deck]
	quality_note = str(cfg.get_value("display", "quality_note", ""))
	quality_probe_done = _flag(cfg, "display", "quality_probe_done", false)
	glyph_style = clampi(int(_num(cfg, "controls", "glyph_style", 0)), 0, 3)
	stick_sensitivity = clampf(_num(cfg, "controls", "stick_sensitivity", 1.0), 0.5, 2.0)
	language = str(cfg.get_value("ui", "language", ""))  # [l10n]
	if not LANGUAGES.any(func(e: Array) -> bool: return e[0] == language):
		language = ""  # a language this build does not have: the system's
	auto_detect_display(cfg)


## A number from the settings file, or `def` when the file holds something else there (a file
## edited by hand): float("fast") is 0 and bool("yes") stops the whole load with an error.
static func _num(cfg: ConfigFile, section: String, key: String, def: float) -> float:
	var v: Variant = cfg.get_value(section, key, def)
	return float(v) if (v is float or v is int or v is bool) and not is_nan(float(v)) else def


static func _flag(cfg: ConfigFile, section: String, key: String, def: bool) -> bool:
	var v: Variant = cfg.get_value(section, key, def)
	return bool(v) if v is bool or v is int or v is float else def


## [l10n] The locale actually used: the dev override, the chosen language, or the OS language when
## it is one of SYSTEM_LOCALES (else English).
func resolved_locale() -> String:
	if locale_override != "":
		return locale_override
	if language != "":
		return language
	return system_locale_for(OS.get_locale())  # [i18n]


## [i18n] Maps an OS locale ("de_AT", "pt_PT", "zh_Hans_CN", "ja_JP") to one of SYSTEM_LOCALES, else
## "en". Exact match first, then the language; Traditional Chinese (TW/HK/MO/Hant) stays English.
static func system_locale_for(os_locale: String) -> String:
	if os_locale in SYSTEM_LOCALES:
		return os_locale
	var lang: String = os_locale.split("_")[0].split("-")[0].to_lower()
	if lang in SYSTEM_LOCALES:
		return lang
	if lang == "zh":
		for t: String in ["TW", "HK", "MO", "Hant"]:
			if t in os_locale:
				return "en"
	for l: String in SYSTEM_LOCALES:
		if l.begins_with(lang + "_"):
			return l
	return "en"


## [l10n] Applies the language to TranslationServer. Controls showing a plain msgid update at once;
## text built in code refreshes when its screen is rebuilt.
func apply_language() -> void:
	TranslationServer.set_locale(resolved_locale())
	CJKFallback.apply(resolved_locale())  # [i18n] CJK glyph fallback on the UI fonts


## Interface scale for every 2D layer (the root window's content scale factor).
func apply_ui_scale() -> void:
	ui_scale = clampf(ui_scale, 0.8, 1.5)
	if is_inside_tree():
		get_tree().root.content_scale_factor = ui_scale
		ReadableUI.set_scale(text_factor(), get_tree())  # [a11y] Text size is held against the interface scale


# --- Bindings -------------------------------------------------------------------------

static func is_pad_event(ev: InputEvent) -> bool:
	return ev is InputEventJoypadButton or ev is InputEventJoypadMotion


## [prompts] Player-facing name of an action. Never the raw id: actions outside REBINDABLE have
## names in KeyNames.ACTION_NAMES, and anything else reads as words ("open_radio" -> "Open radio").
func display_name(action: String) -> String:
	for e: Array in REBINDABLE:
		if e[0] == action:
			return tr(e[1])
	if KeyNames.ACTION_NAMES.has(action):
		return tr(str(KeyNames.ACTION_NAMES[action]))
	var words: String = action.trim_prefix("ui_").replace("_", " ").strip_edges()
	return words.capitalize() if words != "" else "—"


## Primary keyboard/mouse (pad = false) or controller (pad = true) binding, or null.
func binding(action: String, pad: bool) -> InputEvent:
	if not InputMap.has_action(action):
		return null
	for ev: InputEvent in InputMap.action_get_events(action):
		if is_pad_event(ev) == pad:
			return ev
	return null


## Replaces the primary binding of the event's kind (keyboard/mouse or pad); other
## alternatives (e.g. the arrow keys next to WASD) stay.
func set_binding(action: String, ev: InputEvent) -> void:
	if not InputMap.has_action(action) or ev == null:
		return
	var pad: bool = is_pad_event(ev)
	var evs: Array[InputEvent] = []
	var replaced: bool = false
	for old: InputEvent in InputMap.action_get_events(action):
		if not replaced and is_pad_event(old) == pad:
			evs.append(ev)
			replaced = true
		elif not same_event(old, ev):
			evs.append(old)
	if not replaced:
		evs.append(ev)
	_set_events(action, evs)


func _set_events(action: String, evs: Array[InputEvent]) -> void:
	InputMap.action_erase_events(action)
	for ev: InputEvent in evs:
		InputMap.action_add_event(action, ev)
	var same: bool = evs.size() == (_defaults[action] as Array).size()
	if same:
		for i: int in evs.size():
			if not same_event(evs[i], _defaults[action][i]):
				same = false
				break
	if same:
		_overrides.erase(action)
	else:
		_overrides[action] = evs


## [v11jump] Space was scoop's second key until the hop took it. The settings file keeps the whole
## list of a rebound action, so a player who rebound the scoop before that still had Space in it,
## and Space then scooped and hopped at once. Once on load: Space leaves a saved scoop binding (X,
## the new second key, takes its place when free) and the file is written back.
func _drop_space_from_old_scoop() -> void:
	if not _overrides.has("scoop") or not InputMap.has_action("jump"):
		return
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	if not InputMap.action_has_event("jump", space):
		return  # the player moved the hop off Space: Space may scoop again
	var evs: Array[InputEvent] = []
	var had: bool = false
	for ev: InputEvent in _overrides["scoop"]:
		if same_event(ev, space):
			had = true
		else:
			evs.append(ev)
	if not had:
		return
	var x := InputEventKey.new()
	x.physical_keycode = KEY_X
	if find_conflict("scoop", x) == "" and not evs.any(func(e: InputEvent) -> bool: return same_event(e, x)):
		evs.append(x)
	_set_events("scoop", evs)
	print("[settings] Space left the saved scoop binding (it is the hop now)")
	save_settings()


func is_rebound(action: String) -> bool:
	return _overrides.has(action)


## [g4] Play actions with a key of their own that is not in the rebind list (the radio's N, Garden
## Mode's H): a key given to another action must not silently double with them (found by qa/bugs:
## "Jump" rebound to N also opened the radio, with no conflict shown).
const FIXED_KEYS: Array[String] = ["open_radio", "garden_mode"]

## Another play action (rebindable, or one of FIXED_KEYS) that already uses an equivalent event, or "".
func find_conflict(action: String, ev: InputEvent) -> String:
	var others: Array[String] = []
	for e: Array in REBINDABLE:
		others.append(str(e[0]))
	others.append_array(FIXED_KEYS)
	for other: String in others:
		if other == action or not InputMap.has_action(other):
			continue
		if SHARED_OK.has([action, other]) or SHARED_OK.has([other, action]):
			continue
		for o: InputEvent in InputMap.action_get_events(other):
			if same_event(o, ev):
				return other
	return ""


## Every pair of rebindable actions sharing a binding: action -> [other actions].
func conflicts() -> Dictionary:
	var out: Dictionary = {}
	for e: Array in REBINDABLE:
		var a: String = e[0]
		if not InputMap.has_action(a):
			continue
		for ev: InputEvent in InputMap.action_get_events(a):
			var other: String = find_conflict(a, ev)
			if other != "":
				var l: Array = out.get(a, [])
				if not l.has(other):
					l.append(other)
				out[a] = l
	return out


## Back to the shipped bindings (other settings untouched).
func reset_bindings() -> void:
	_overrides.clear()
	_register_default_actions()


static func same_event(a: InputEvent, b: InputEvent) -> bool:
	if a == null or b == null:
		return false
	if a is InputEventKey and b is InputEventKey:
		return _key_code(a as InputEventKey) == _key_code(b as InputEventKey)
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return (a as InputEventMouseButton).button_index == (b as InputEventMouseButton).button_index
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return (a as InputEventJoypadButton).button_index == (b as InputEventJoypadButton).button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		var ma: InputEventJoypadMotion = a
		var mb: InputEventJoypadMotion = b
		return ma.axis == mb.axis and signf(ma.axis_value) == signf(mb.axis_value)
	return false


static func _key_code(k: InputEventKey) -> Key:
	return k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode


static func event_to_dict(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		return {"t": "key", "code": int(_key_code(ev as InputEventKey))}
	if ev is InputEventMouseButton:
		return {"t": "mouse", "button": int((ev as InputEventMouseButton).button_index)}
	if ev is InputEventJoypadButton:
		return {"t": "joy", "button": int((ev as InputEventJoypadButton).button_index)}
	if ev is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = ev
		return {"t": "axis", "axis": int(m.axis), "value": 1.0 if m.axis_value >= 0.0 else -1.0}
	return {}


static func event_from_dict(d: Dictionary) -> InputEvent:
	match str(d.get("t", "")):
		"key":
			var k := InputEventKey.new()
			k.physical_keycode = int(d.get("code", 0)) as Key
			return k
		"mouse":
			var m := InputEventMouseButton.new()
			m.button_index = int(d.get("button", 1)) as MouseButton
			return m
		"joy":
			var j := InputEventJoypadButton.new()
			j.button_index = int(d.get("button", 0)) as JoyButton
			return j
		"axis":
			var a := InputEventJoypadMotion.new()
			a.axis = int(d.get("axis", 0)) as JoyAxis
			a.axis_value = float(d.get("value", 1.0))
			return a
	return null


## Short human name for a binding ("E", "LMB", "A", "D-pad up", "RT").
static func event_label(ev: InputEvent) -> String:
	if ev is InputEventKey:
		return KeyNames.label(ev as InputEventKey)  # [prompts] the layout's own key, short and Mac-aware
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return TranslationServer.translate("LMB")
			MOUSE_BUTTON_RIGHT: return TranslationServer.translate("RMB")
			MOUSE_BUTTON_MIDDLE: return TranslationServer.translate("MMB")
			MOUSE_BUTTON_WHEEL_UP: return TranslationServer.translate("Wheel up")
			MOUSE_BUTTON_WHEEL_DOWN: return TranslationServer.translate("Wheel down")
		return TranslationServer.translate("Mouse %d") % int((ev as InputEventMouseButton).button_index)
	if ev is InputEventJoypadButton:
		return TranslationServer.translate(str(JOY_NAMES.get((ev as InputEventJoypadButton).button_index, TranslationServer.translate("Button %d") % int((ev as InputEventJoypadButton).button_index))))
	if ev is InputEventJoypadMotion:
		var m: InputEventJoypadMotion = ev
		var up: bool = m.axis_value < 0.0
		match m.axis:
			JOY_AXIS_LEFT_X: return TranslationServer.translate("LS left") if up else TranslationServer.translate("LS right")
			JOY_AXIS_LEFT_Y: return TranslationServer.translate("LS up") if up else TranslationServer.translate("LS down")
			JOY_AXIS_RIGHT_X: return TranslationServer.translate("RS left") if up else TranslationServer.translate("RS right")
			JOY_AXIS_RIGHT_Y: return TranslationServer.translate("RS up") if up else TranslationServer.translate("RS down")
			JOY_AXIS_TRIGGER_LEFT: return "LT"
			JOY_AXIS_TRIGGER_RIGHT: return "RT"
	return ""


## Glyph text for an action on the device last used (e.g. "E" or "A"), for HUD prompts.
## [prompts] An action with no binding at all reads "—" (never "?" or an id); one bound only on
## the other device shows that binding. Drawn prompts use PromptGlyph (ui/prompt_glyph.gd).
func glyph(action: String) -> String:
	if action == PadHold.LONG_ACTION and last_input_pad:  # [orbD] on a pad the goals are "hold View"
		var mb: InputEvent = binding(PadHold.SHORT_ACTION, true)
		if mb and is_pad_event(mb):
			return tr("hold %s") % PadGlyphs.event_name(mb)
	var ev: InputEvent = binding(action, last_input_pad)
	if ev == null:
		ev = binding(action, not last_input_pad)
	if ev and is_pad_event(ev):
		return PadGlyphs.event_name(ev)  # [deck] Xbox / PlayStation / Deck / Switch names
	var t: String = event_label(ev) if ev else ""
	return t if t != "" else "—"


## [deck] Keeps a Label's or Button's text in step with the device in use: `make` returns the
## text (typically built with glyph()). Called now and on every device or binding change.
func bind_text(ctl: Control, make: Callable) -> void:
	var ref: WeakRef = weakref(ctl)  # no strong capture: screens may be freed any time
	var cbs: Array[Callable] = []
	var apply: Callable = func() -> void:
		var c: Object = ref.get_ref()
		if c == null:
			if input_device_changed.is_connected(cbs[1]):
				input_device_changed.disconnect(cbs[1])
			if changed.is_connected(cbs[0]):
				changed.disconnect(cbs[0])
			cbs.clear()  # [health] break the lambda <-> array cycle so both are freed
			return
		c.set("text", make.call())
	var on_dev: Callable = func(_pad: bool) -> void: apply.call()
	cbs.append(apply)
	cbs.append(on_dev)
	apply.call()
	input_device_changed.connect(on_dev)
	changed.connect(apply)
	_text_binds = _text_binds.filter(func(a: Array) -> bool: return not a.is_empty())  # [health]
	_text_binds.append(cbs)


## [health] Bindings still alive at quit: their callables and arrays reference each other, so they
## are cleared here or they (and every script their lambdas came from) leak at exit.
var _text_binds: Array[Array] = []


func _exit_tree() -> void:
	for cbs: Array in _text_binds:
		for cb: Callable in cbs:
			if input_device_changed.is_connected(cb):
				input_device_changed.disconnect(cb)
			if changed.is_connected(cb):
				changed.disconnect(cb)
		cbs.clear()
	_text_binds.clear()


## Window mode, vsync, frame-rate cap and 3D render scale. No-op for the window parts when headless.
func apply_display() -> void:
	if is_inside_tree():
		get_tree().root.scaling_3d_scale = render_scale
		# [deck] FSR 1 upscaling when rendering below native (Forward+ / Mobile only).
		var fsr_ok: bool = RenderingServer.get_current_rendering_method() != "gl_compatibility"
		get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if (render_scale < 0.99 and fsr_ok) else Viewport.SCALING_3D_MODE_BILINEAR
	if DisplayServer.get_name() == "headless":
		return
	# [menus] Windowed leaves a maximized or minimized window as it is; a full-screen mode is set
	# only when the window is not in it already (no flicker on every apply).
	var want: DisplayServer.WindowMode = window_mode_for(window_mode)
	var cur: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var is_full: bool = cur == DisplayServer.WINDOW_MODE_FULLSCREEN or cur == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if (window_mode == WindowMode.WINDOWED and is_full) or (window_mode != WindowMode.WINDOWED and cur != want):
		DisplayServer.window_set_mode(want)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	apply_frame_limit()


## [menus] The DisplayServer mode for a WindowMode: Borderless is Godot's FULLSCREEN (a borderless
## window covering the screen, as the old toggle used), Fullscreen its exclusive mode.
static func window_mode_for(m: int) -> DisplayServer.WindowMode:
	match m:
		WindowMode.BORDERLESS:
			return DisplayServer.WINDOW_MODE_FULLSCREEN
		WindowMode.FULLSCREEN:
			return DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	return DisplayServer.WINDOW_MODE_WINDOWED


## [menus] True after a cap of ours went on: with no cap chosen, Engine.max_fps is left alone (a
## `--max-fps` on the command line keeps working) unless it is ours to take off again.
var _fps_capped: bool = false


## [menus] The frame-rate cap (Engine.max_fps). Headless runs (tests, tools) are never capped.
func apply_frame_limit() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if max_fps > 0 or _fps_capped:
		Engine.max_fps = maxi(max_fps, 0)
		_fps_capped = max_fps > 0


## Re-applies the quality preset to every WorldEnvironment and shadowed sun under `root`
## (used when the preset changes mid-scene, e.g. from the pause menu).
func apply_quality_to_tree(root: Node) -> void:
	if root == null:
		return
	for n: Node in root.find_children("*", "WorldEnvironment", true, false):
		var we: WorldEnvironment = n as WorldEnvironment
		if we.environment:
			apply_render_quality(we.environment, root.get_viewport())
	for n: Node in root.find_children("*", "DirectionalLight3D", true, false):
		var sun: DirectionalLight3D = n as DirectionalLight3D
		if sun.shadow_enabled:
			apply_sun_quality(sun)
	# [deck] Far depth-of-field only on High/Ultra (the camera rig adds it at High+).
	for n: Node in root.find_children("*", "Camera3D", true, false):
		var attrs: CameraAttributesPractical = (n as Camera3D).attributes as CameraAttributesPractical
		if attrs and attrs.dof_blur_amount > 0.0:
			attrs.dof_blur_far_enabled = quality >= Quality.HIGH


## Applies the quality preset to an Environment and viewport. Low drops GI, volumetrics and
## screen-space effects while keeping the same art direction (also the Mobile-renderer tier).
func apply_render_quality(env: Environment, vp: Viewport) -> void:
	var q: int = quality
	var renderer := RenderingServer.get_current_rendering_method()
	if renderer != "forward_plus":
		q = Quality.LOW
	env.sdfgi_enabled = q >= Quality.HIGH
	env.ssil_enabled = q >= Quality.HIGH
	env.ssr_enabled = q >= Quality.ULTRA
	env.ssao_enabled = q >= Quality.MEDIUM
	env.volumetric_fog_enabled = q >= Quality.MEDIUM
	env.fog_density = 0.0025 if env.volumetric_fog_enabled else 0.005
	# Without GI the scene loses bounce light: lift ambient so Low still looks bright.
	env.ambient_light_energy = 1.25 if env.sdfgi_enabled else 1.7
	env.glow_enabled = q >= Quality.MEDIUM
	if vp:
		vp.use_taa = q >= Quality.HIGH
		# Compatibility lacks FXAA and TAA. Keep hardware coverage AA on its
		# 3D pass instead. The UI still renders at native canvas resolution.
		var compat := renderer == "gl_compatibility"
		vp.msaa_3d = Viewport.MSAA_2X if compat else Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q <= Quality.MEDIUM and not compat else Viewport.SCREEN_SPACE_AA_DISABLED
		vp.mesh_lod_threshold = [2.0, 1.5, 1.0, 0.5][q]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][q], true)
	# [deck] Shadow filtering: fewer PCF taps on Low (still soft-edged).
	var sq: RenderingServer.ShadowQuality = RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if q == Quality.LOW else RenderingServer.SHADOW_QUALITY_SOFT_LOW
	# OpenGL shares Low's 2048 atlas. Filter the long shadows on the
	# pavement without adding another cascade or a larger shadow map.
	var sun_quality := RenderingServer.SHADOW_QUALITY_SOFT_LOW if renderer == "gl_compatibility" else sq
	RenderingServer.directional_soft_shadow_filter_set_quality(sun_quality)
	RenderingServer.positional_soft_shadow_filter_set_quality(sq)
	apply_brightness(env)  # [menus]


## Sun shadow settings per quality tier.
func apply_sun_quality(sun: DirectionalLight3D) -> void:
	var q: int = quality
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if q == Quality.LOW else (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == Quality.MEDIUM else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
	sun.directional_shadow_max_distance = [35.0, 55.0, 80.0, 120.0][q]


# --- [deck] Auto-detected quality --------------------------------------------------------

## Picks quality (and render / UI scale) from the hardware when the saved settings don't have
## them yet. Never overrides a saved choice. No-op headless (tests and tools keep the defaults).
func auto_detect_display(cfg: ConfigFile) -> void:
	var has_q: bool = cfg.has_section_key("display", "quality")
	if DisplayServer.get_name() == "headless" or settings_path != SETTINGS_PATH:
		if not has_q and DisplayServer.get_name() == "headless":
			quality = HEADLESS_QUALITY
		return
	# [v10ui] A preset the game picked by itself before High became the default (quality_auto
	# still set: the player never chose one) moves to the new default once. A preset the player
	# picked in Settings is never touched.
	if has_q and quality_auto and not bool(QualityDetect.pick(QualityDetect.probe_info()).get("weak", false)):
		has_q = false
	var has_ui: bool = cfg.has_section_key("ui", "scale")
	if has_q and has_ui:
		return
	var d: Dictionary = QualityDetect.pick(QualityDetect.probe_info())
	if not has_q:
		# [v10ui] A new install starts on High (owner: "Default quality preset to high."). Only
		# hardware that cannot run it (software GPU, Compatibility / Mobile renderer, Steam Deck)
		# gets the detected Low and the frame-rate probe; High is not stepped down behind the
		# player's back.
		quality = QualityDetect.first_run_quality(d)
		var weak: bool = bool(d.get("weak", false))
		if not cfg.has_section_key("display", "render_scale"):
			render_scale = float(d["render_scale"]) if weak else 1.0
		quality_auto = weak
		quality_note = str(d["note"]) if weak else ""
		quality_probe_done = not weak
		print("[quality] detected %s (%s), render scale %d%%" % [QualityDetect.preset_name(quality), quality_note, roundi(render_scale * 100.0)])
	if not has_ui and float(d["ui_scale"]) > 0.0:
		ui_scale = float(d["ui_scale"])
		print("[quality] handheld screen: interface scale %d%%" % roundi(ui_scale * 100.0))
	save_settings.call_deferred()


## [deck] Renderer override (project setting application/config/project_settings_override
## points here). "" = the project's Forward+ (Metal on macOS, Vulkan / D3D12 elsewhere, OpenGL if
## neither works); "mobile" = Godot's Mobile renderer for weak GPUs. Applies after a restart.
const RENDERER_OVERRIDE: String = "user://renderer_override.cfg"


func renderer_override() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(RENDERER_OVERRIDE) != OK:
		return ""
	return str(cfg.get_value("rendering", "renderer/rendering_method", ""))


func set_renderer_override(method: String) -> void:
	if method == "" or method == "forward_plus":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RENDERER_OVERRIDE))
		return
	var cfg := ConfigFile.new()
	cfg.set_value("rendering", "renderer/rendering_method", method)
	cfg.save(RENDERER_OVERRIDE)


## The player picked a preset in Settings: stop auto-adjusting it.
func set_quality_manual(q: int) -> void:
	quality = clampi(q, 0, 3)
	quality_auto = false
	quality_probe_done = true


## Particle count multiplier for the current preset (Low halves bursts and rain).
func particle_scale() -> float:
	return [0.5, 0.75, 1.0, 1.0][clampi(quality, 0, 3)]


func fmt(n: BigNum) -> String:
	return n.format(number_format)


# --- [menus] Brightness, stick dead zone, controller rumble, mute in the background ---------

## Environments that went through apply_render_quality (weak: a freed scene drops out), so a
## brightness change reaches them at once without walking the whole tree.
var _bright_envs: Array[WeakRef] = []
var _bright_lut: ImageTexture
var _bright_lut_for: float = -1.0


## Brightness on one Environment: a 1D colour-correction curve, out = in^(1 / brightness), applied
## after tone mapping (black stays black, white stays white; 1.2 lifts the mid-tones about 12%).
## At 1.0 the environment is left exactly as its scene made it. A colour LUT the scene set itself
## is never replaced.
func apply_brightness(env: Environment) -> void:
	if env == null:
		return
	if not _bright_envs.any(func(w: WeakRef) -> bool: return w.get_ref() == env):
		_bright_envs.append(weakref(env))
	var ours: bool = env.has_meta("gf_brightness_adj")
	if absf(brightness - 1.0) < 0.001:
		if ours:
			env.adjustment_color_correction = null
			env.adjustment_enabled = bool(env.get_meta("gf_brightness_adj"))
			env.remove_meta("gf_brightness_adj")
		return
	if not ours:
		if env.adjustment_color_correction != null:
			return
		env.set_meta("gf_brightness_adj", env.adjustment_enabled)
	env.adjustment_enabled = true
	env.adjustment_color_correction = brightness_lut()


## Re-applies brightness to every environment seen so far (the slider calls this live).
func apply_brightness_all() -> void:
	brightness = clampf(brightness, BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	_bright_envs = _bright_envs.filter(func(w: WeakRef) -> bool: return w.get_ref() != null)
	for w: WeakRef in _bright_envs.duplicate():
		apply_brightness(w.get_ref() as Environment)


## The brightness curve as a 256 x 1 texture (one shared texture per brightness value).
func brightness_lut() -> ImageTexture:
	if _bright_lut and absf(_bright_lut_for - brightness) < 0.0001:
		return _bright_lut
	var img := Image.create_empty(256, 1, false, Image.FORMAT_RGB8)
	var g: float = 1.0 / clampf(brightness, BRIGHTNESS_MIN, BRIGHTNESS_MAX)
	for i: int in 256:
		var v: float = pow(i / 255.0, g)
		img.set_pixel(i, 0, Color(v, v, v))
	_bright_lut = ImageTexture.create_from_image(img)
	_bright_lut_for = brightness
	return _bright_lut


## The stick dead zone on the move and look actions (Input.get_vector reads it).
func apply_stick_deadzone() -> void:
	stick_deadzone = clampf(stick_deadzone, 0.05, 0.5)
	for a: String in STICK_ACTIONS:
		if InputMap.has_action(a):
			InputMap.action_set_deadzone(a, stick_deadzone)


## Controller rumble for gameplay (weak and strong motors 0..1, seconds), scaled by the Vibration
## settings; nothing when vibration is off. `device` -1 = the controller used last.
func rumble(weak: float, strong: float, secs: float, device: int = -1) -> void:
	if not vibration or vibration_strength <= 0.0 or secs <= 0.0:
		return
	var k: float = clampf(vibration_strength, 0.0, 1.0)
	Input.start_joy_vibration(last_pad_device if device < 0 else device, clampf(weak * k, 0.0, 1.0), clampf(strong * k, 0.0, 1.0), secs)


func stop_rumble(device: int = -1) -> void:
	Input.stop_joy_vibration(last_pad_device if device < 0 else device)


## True while the game is silenced because another app has the focus.
var background_muted: bool = false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT:
			set_background_muted(mute_in_background)
		NOTIFICATION_APPLICATION_FOCUS_IN:
			set_background_muted(false)


## Mutes the Master bus (the slider's volume is not touched). While muted, _process keeps it muted
## in case the mixer re-levels the bus (Audio.apply_volumes sets its mute from the slider); on the
## way back the Master bus is muted again only if its slider is at 0, as Audio does.
func set_background_muted(on: bool) -> void:
	if on == background_muted:
		return
	background_muted = on
	set_process(on)
	AudioServer.set_bus_mute(0, on or master_volume <= 0.0001)


func _process(_delta: float) -> void:
	if background_muted and not AudioServer.is_bus_mute(0):
		AudioServer.set_bus_mute(0, true)
