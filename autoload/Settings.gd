extends Node
## Player settings and the default input map. All gameplay reads named actions only.

const SETTINGS_PATH: String = "user://settings.cfg"

## An input event with this device fits every connected controller (0 is only the first one).
const ANY_PAD: int = -1

signal changed
## Emitted when the last input switches between keyboard/mouse and a controller.
signal input_device_changed(pad: bool)
## The controller in use went away (its cable, its battery).
signal pad_lost

## Gameplay actions the Controls tab can rebind: [action, display name]. All share one input
## context (gameplay), so a key used by two of them is a conflict. UI-only actions (ui_tab_*,
## buy_max) live in their own context and are not checked against these.
# l10n:begin
const REBINDABLE: Array = [
	["move_forward", "Move forward"], ["move_back", "Move back"],
	["move_left", "Move left"], ["move_right", "Move right"],
	["scoop", "Pick up trash"], ["cube", "Make a bale"], ["interact", "Interact"], ["drop", "Drop"],
	["tool_scoop", "Tool: scoop"], ["tool_plant", "Tool: plant"], ["tool_water", "Tool: water"],
	["open_juno", "Open Juno"], ["open_goals", "Goals"], ["open_globe", "Map"],
	["lens_view", "Lens view"], ["pause", "Pause"],
	["zoom_in", "Zoom in"], ["zoom_out", "Zoom out"],
	["glim_scan", "Juno: scan"],  # [buddy]
	["boost", "Hover boost"],  # [orbD] hold on the walkable globe (SphereInput)
	["jump", "Jump"],  # [v11jump] Lumi's hop (SphereInput)
]
# l10n:end
## Lucas, 23 Dec: few keys, all simple. These old ones still work but are named nowhere (what they do
## is in Juno's tabs, on E or on the mouse), and give way when the player puts something on their key.
const QUIET: Array[String] = ["drop", "tool_scoop", "tool_plant", "tool_water", "lens_view", "zoom_in", "zoom_out", "glim_scan"]
## [v11jump] Pairs of gameplay actions that share a button on purpose (no conflict shown). A on a
## controller is "use" when there is something to use and the hop otherwise (Patch._use_takes_press).
const SHARED_OK: Array = [["interact", "jump"]]
## The other sets of actions a player can rebind (Controls > More controls), each used in its own
## place: a button may do one thing in play and another in a menu, never two in the same set.
const LOOK: Array[String] = ["look_up", "look_down", "look_left", "look_right"]
const MENU: Array[String] = ["ui_accept", "ui_cancel", "ui_tab_next", "ui_tab_prev", "juno_tab_next", "juno_tab_prev", "buy_max", "pin_goal"]
const COMMAND: Array[String] = ["cmd_paint", "cmd_erase", "cmd_send", "cmd_next_role", "cmd_fewer", "cmd_more", "cmd_pin", "cmd_job"]
const PHOTO: Array[String] = ["photo_take", "photo_panel", "photo_hide", "photo_free", "photo_reset", "photo_closer", "photo_farther",
	"photo_up", "photo_down", "photo_roll_left", "photo_roll_right", "photo_narrow", "photo_wide", "photo_fast"]
## Actions of play and menus that also work inside those two views: nothing in the view may take their button.
const ALSO_IN: Dictionary = {
	"command": ["pause", "ui_cancel", "open_juno", "open_goals", "move_forward", "move_back", "move_left", "move_right", "zoom_in", "zoom_out"],
	"photo": ["pause", "ui_cancel", "move_forward", "move_back", "move_left", "move_right", "look_up", "look_down", "look_left", "look_right"],
}
## A player without one of these is stuck: they change places, they are never left with nothing.
const NEVER_EMPTY: Array[String] = ["move_forward", "move_back", "move_left", "move_right", "scoop", "cube", "interact", "jump", "open_juno",
	"pause", "ui_accept", "ui_cancel", "cmd_paint", "cmd_erase", "photo_take"]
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
## Lumi and Juno's small talk now and then (story/banter.gd).
var companion_chats: bool = true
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
var hold_to_scoop: bool = true  # false = toggle
# The accessibility options: what each one is for, its range and where it is saved are in
# systems/access.gd (Access.FIELDS), its row in ui/access_rows.gd.
var hud_scale: float = 1.0
var subtitle_hold: float = 1.0
var bubble_names: bool = false
var sound_captions: bool = false
var shape_cues: bool = false
var reduce_flashing: bool = false
var guide_level: int = Access.Guide.NORMAL
var puzzle_help: int = Access.Puzzles.NORMAL
var hold_to_boost: bool = true  # false = tap to start and stop
var full_hop_on_tap: bool = false
var swap_sticks: bool = false:
	set(v):
		if v != swap_sticks:
			swap_sticks = v
			_renew_defaults()
var mouse_only: bool = false
var invert_x: bool = false
var look_y_scale: float = 1.0
var look_deadzone: float = STICK_DEADZONE:
	set(v):
		look_deadzone = v
		_apply_deadzones()
var camera_follow: float = 1.0
var boost_camera: float = 1.0
var mono_audio: bool = false
var mute_unfocused: bool = false
var voice_volume: float = 0.9
var robot_volume: float = 0.9
var songs_volume: float = 0.55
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
var best_value_tags: bool = true
## [hud] In-game HUD density: FULL (everything, no auto-fade), MINIMAL (default: non-essential
## elements fade after a few seconds without change), HIDDEN (only prompts and notifications).
enum HudMode { FULL, MINIMAL, HIDDEN }
var show_control_hints := true
var hud_mode: int = HudMode.MINIMAL
enum Quality { LOW, MEDIUM, HIGH, ULTRA }
var quality: int = Quality.HIGH  # [v10ui] High on a first run (owner, 2026-11-15; was Medium)
## Headless runs (tests, tools) with no saved preset stay on the old Medium, so their counts,
## budgets and timings do not move with the player's default.
const HEADLESS_QUALITY: int = Quality.MEDIUM
var fullscreen: bool = false
var vsync: bool = true
## 3D render resolution as a fraction of the window (UI stays sharp).
var render_scale: float = 1.0
# [deck] Auto-detected graphics (systems/quality_detect.gd). quality_auto stays true until the
# player picks a preset; quality_note says what was detected ("Steam Deck", "integrated GPU ...").
var quality_auto: bool = false
var quality_note: String = ""
## The first-play frame-time probe (systems/quality_probe.gd) ran (it only steps down once).
var quality_probe_done: bool = false
## The preset is the player's own answer: picked in Settings, or given to the title's question
## (quality_offer). Saves from before this key cannot tell a choice from the old High default.
var quality_asked: bool = false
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
## "action:pad" / "action:key" -> true, for what the player emptied on purpose (Controls > Clear).
var _cleared: Dictionary = {}
## The engine's own keys for confirm and back, read once before anything changes them.
var _engine_events: Dictionary = {}
## How far each controller axis was pushed before the event being handled, and with it ("device:axis").
var _axis_before: Dictionary = {}
var _axis_now: Dictionary = {}
var _axis_event: InputEventJoypadMotion
var _axis_event_value: float = 0.0

## Only rows on the named page. Capture the initial values before loading
## preferences so data-driven volumes and the declared defaults stay in sync.
const TAB_FIELDS := {
	"Basics": ["master_volume", "music_volume", "jingle_volume", "ambience_volume", "fullscreen", "language"],
	"Audio": ["master_volume", "music_volume", "sfx_volume", "jingle_volume", "ambience_volume", "ui_volume"],
	"Graphics": ["fullscreen", "vsync", "render_scale"],
	"Controls": ["glyph_style", "mouse_sensitivity", "stick_sensitivity", "invert_y", "mouse_smoothing"],
	"Gameplay": ["language", "hud_mode", "show_control_hints", "companion_chats", "fov", "shake_intensity"],
	"Accessibility": ["text_scale", "ui_scale", "subtitles_enabled", "subtitle_size", "subtitle_backing", "colorblind_mode", "reduced_motion", "hold_to_scoop"],
}
var _initial: Dictionary = {}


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
	for own: String in Access.FOLLOWS:
		set(own, get(Access.FOLLOWS[own]))
	for fields: Array in TAB_FIELDS.values():
		for key: String in fields:
			_initial[key] = get(key)
	for key: String in Access.FIELDS:
		_initial[key] = get(key)
	load_settings()
	_renew_renderer_override()
	Input.joy_connection_changed.connect(_on_joy_connection)
	get_tree().root.window_input.connect(_on_window_input)
	for a: String in OS.get_cmdline_user_args():  # [l10n] dev hook: --locale=pseudo|de|es|en
		if a.begins_with("--locale="):
			locale_override = a.substr(9)
		_a11y_arg(a)
	apply_language()
	apply_display()
	fit_window()
	apply_ui_scale()
	add_child(QualityProbe.new())  # [deck] first-play frame-time probe (steps a detected preset down)
	ReadableUI.install(get_tree())  # [deck] font-size floor for every Label/Button; [a11y] Text size, colour-blind
	add_child(UISounds.new())  # buttons, tabs, sliders and switches that say nothing of their own (ui/ui_sounds.gd)
	apply_accessibility()
	changed.connect(apply_accessibility)  # [a11y] every settings change previews at once


## [a11y] Dev hooks for this run only (never saved): --text-size=1.3, --hud-size=1.5, --colorblind=protan|deutan|
## tritan (a bare --colorblind is deuteranopia, set by DevHooks), --reduced-motion,
## --subtitle-size=0..3, --subtitle-backing=0..2, --subtitle-hold=1..2, --bubble-names, --sound-captions.
func _a11y_arg(a: String) -> void:
	var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
	var v: String = kv[1] if kv.size() > 1 else ""
	match kv[0]:
		"text-size":
			text_scale = clampf(float(v), 1.0, TEXT_SCALES[-1])
		"hud-size":
			hud_scale = clampf(float(v), Access.HUD_SCALES[0], Access.HUD_SCALES[-1])
		"colorblind":
			colorblind_mode = maxi(0, ["", "protan", "deutan", "tritan"].find(v.left(6))) if v != "" else ColorblindPalette.Mode.DEUTERANOPIA
		"reduced-motion":
			reduced_motion = true
		"subtitle-size":
			subtitle_size = clampi(int(v), 0, SubtitleSize.EXTRA_LARGE)
		"subtitle-backing":
			subtitle_backing = clampi(int(v), 0, SubtitleBacking.SOLID)
		"subtitle-hold":
			subtitle_hold = clampf(float(v), 1.0, 2.0)
		"bubble-names":
			bubble_names = true
		"sound-captions":
			sound_captions = true
		_:
			return
	no_write = true


## [a11y] The multiplier every text gets on top of the interface scale: Text size, held so that
## text size x interface scale stays within TEXT_TOTAL_MAX (never below 1).
func text_factor() -> float:
	return clampf(text_scale, 1.0, maxf(1.0, TEXT_TOTAL_MAX / maxf(ui_scale, 0.01)))


## How much larger the HUD is drawn (Settings > HUD size), held so that with the interface scale and
## the text size it stays within Access.HUD_TOTAL_MAX.
func hud_factor() -> float:
	return clampf(minf(hud_scale, Access.HUD_TOTAL_MAX / maxf(ui_scale, 0.01)) / text_factor(), 1.0, Access.HUD_TOTAL_MAX)


## No flashes and no flicker: asked for alone, or as part of Reduced motion.
func calm_light() -> bool:
	return reduced_motion or reduce_flashing


## Shapes and patterns beside colours: asked for alone, or as part of a colour-blind mode.
func show_shapes() -> bool:
	return shape_cues or colorblind_mode != 0


## The global shader value `cb_pattern` as last set: 1 hatches trash on the ground and on the map
## (art/shaders/cb_hatch.gdshaderinc). Kept here because reading a global back is slow.
var ground_pattern: float = 0.0


## [a11y] Applies Text size and the colour-blind mode to everything on screen (cheap when unchanged).
func apply_accessibility() -> void:
	if not is_inside_tree():
		return
	ReadableUI.set_scale(text_factor(), get_tree())
	ColorblindPalette.apply(get_tree())
	# Shaders that flicker read this one (`global uniform float calm_light`): 1 = hold still.
	RenderingServer.global_shader_parameter_set(&"calm_light", 1.0 if calm_light() else 0.0)
	ground_pattern = 1.0 if show_shapes() else 0.0
	RenderingServer.global_shader_parameter_set(&"cb_pattern", ground_pattern)


## [prompts] Which device the prompts follow: last real input wins, noise never flips it
## (player/input_device.gd: sticks count once per push from rest, mouse motion needs real travel).
var _device := InputDevice.new()


## A key released in another window may never send a release to the game.
## Clear held actions even if a menu is paused or saving is disabled.
func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		for action: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back"]:
			if InputMap.has_action(action):
				Input.action_release(action)


## Autoloads get _input() last, and a press that a screen takes there never came this far: LB / RB at
## the workbench, a trigger in Juno's tabs or A in a film left the prompts on the keyboard.
func _on_window_input(event: InputEvent) -> void:
	if not event is InputEventMouse:  # the mouse moves are added up in _input(), once each
		_input(event)


func _input(event: InputEvent) -> void:
	_feel_axis(event)
	var now: int = _device.feed(event, Time.get_ticks_msec() * 0.001, last_input_pad)
	if _device.pad_device >= 0 and _device.pad_device != last_pad_device:
		last_pad_device = _device.pad_device  # [deck]
		if last_input_pad and now == InputDevice.NO_CHANGE:
			input_device_changed.emit(true)  # another pad family: glyphs redraw
	if now != InputDevice.NO_CHANGE:
		last_input_pad = now == InputDevice.PAD
		input_device_changed.emit(last_input_pad)


## The slack a held trigger or stick has before it counts as let go (a finger is never quite still).
const AXIS_SLACK: float = 0.1


## Remembers how far an axis was pushed before this event. Asked again about the same event it
## changes nothing, so it does not matter who sees the event first.
func _feel_axis(event: InputEvent) -> void:
	var m := event as InputEventJoypadMotion
	if m == null or (m == _axis_event and m.axis_value == _axis_event_value):
		return
	var key := "%d:%d" % [m.device, m.axis]
	var was: float = _axis_now.get(key, 0.0)
	_axis_before[key] = was
	var v: float = m.axis_value
	if signf(v) == signf(was) and absf(v) < absf(was):
		v = signf(v) * minf(absf(was), absf(v) + AXIS_SLACK)
	_axis_now[key] = v
	_axis_event = m
	_axis_event_value = m.axis_value


## Whether this event is on one of the Command view's own controls (pressed or let go).
func is_order(event: InputEvent) -> bool:
	return COMMAND.any(func(action: String) -> bool: return InputMap.has_action(action) and event.is_action(action))


## The sticks and triggers being pushed now ("device:axis" -> true): Controls waits for them to be let go.
func pushed_axes() -> Dictionary:
	var out: Dictionary = {}
	for key: String in _axis_now:
		if absf(float(_axis_now[key])) > 0.3:
			out[key] = true
	return out


## True for the one event that presses `action`. A trigger or a stick sends an event for every bit
## of its travel, and event.is_action_pressed is true for all of them past the dead zone: ask this
## for every action a player can rebind. A key held down (echo) never counts.
func just_pressed(event: InputEvent, action: StringName) -> bool:
	var m := event as InputEventJoypadMotion
	_feel_axis(m)
	if event == null or not InputMap.has_action(action) or not event.is_action_pressed(action):
		return false
	if m == null:
		return true
	var before := InputEventJoypadMotion.new()
	before.device = m.device
	before.axis = m.axis
	before.axis_value = float(_axis_before.get("%d:%d" % [m.device, m.axis], 0.0))
	return not before.is_action_pressed(action)


## [prompts] The controller in use went away and no other is connected: back to keyboard prompts.
func _on_joy_connection(device: int, connected: bool) -> void:
	if connected or not last_input_pad or device != last_pad_device:
		return
	if Input.get_connected_joypads().is_empty():
		last_input_pad = false
		input_device_changed.emit(false)
	pad_lost.emit()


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
	e.device = ANY_PAD
	e.button_index = button
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = ANY_PAD
	e.axis = axis
	e.axis_value = value
	return e


## The defaults again (Swap sticks changes them), with the player's own bindings put back on top.
func _renew_defaults() -> void:
	if _defaults.is_empty():
		return
	var own := _overrides.duplicate()
	_overrides.clear()
	_register_default_actions()
	for action: String in own:
		# A moved key keeps its action's whole list, the stick too: that one changes sides as well.
		var evs: Array[InputEvent] = []
		for ev: InputEvent in own[action]:
			evs.append(_other_stick(ev))
		_set_events(action, evs)
	_quiet_keys_yield()
	_keep_a_pause()


## The same push on the other stick; anything else as it is.
func _other_stick(ev: InputEvent) -> InputEvent:
	var m := ev as InputEventJoypadMotion
	if m == null:
		return ev
	match m.axis:
		JOY_AXIS_LEFT_X: return _axis(JOY_AXIS_RIGHT_X, m.axis_value)
		JOY_AXIS_LEFT_Y: return _axis(JOY_AXIS_RIGHT_Y, m.axis_value)
		JOY_AXIS_RIGHT_X: return _axis(JOY_AXIS_LEFT_X, m.axis_value)
		JOY_AXIS_RIGHT_Y: return _axis(JOY_AXIS_LEFT_Y, m.axis_value)
	return ev


func _apply_deadzones() -> void:
	for action: String in _defaults:
		InputMap.action_set_deadzone(action, _deadzone_for(action))


func _register_default_actions() -> void:
	var move_x: JoyAxis = JOY_AXIS_RIGHT_X if swap_sticks else JOY_AXIS_LEFT_X
	var move_y: JoyAxis = JOY_AXIS_RIGHT_Y if swap_sticks else JOY_AXIS_LEFT_Y
	var look_x: JoyAxis = JOY_AXIS_LEFT_X if swap_sticks else JOY_AXIS_RIGHT_X
	var look_y: JoyAxis = JOY_AXIS_LEFT_Y if swap_sticks else JOY_AXIS_RIGHT_Y
	_defaults = {
		"move_forward": [_key(KEY_W), _key(KEY_UP), _axis(move_y, -1.0)],
		"move_back": [_key(KEY_S), _key(KEY_DOWN), _axis(move_y, 1.0)],
		"move_left": [_key(KEY_A), _key(KEY_LEFT), _axis(move_x, -1.0)],
		"move_right": [_key(KEY_D), _key(KEY_RIGHT), _axis(move_x, 1.0)],
		"look_left": [_axis(look_x, -1.0)],
		"look_right": [_axis(look_x, 1.0)],
		"look_up": [_axis(look_y, -1.0)],
		"look_down": [_axis(look_y, 1.0)],
		"scoop": [_mouse(MOUSE_BUTTON_LEFT), _key(KEY_X), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)],  # [v11jump] the second key was Space (now the hop)
		"cube": [_mouse(MOUSE_BUTTON_RIGHT), _key(KEY_C), _joy(JOY_BUTTON_X)],
		"interact": [_key(KEY_E), _joy(JOY_BUTTON_A)],
		"drop": [_key(KEY_Q), _joy(JOY_BUTTON_B)],
		"pause": [_key(KEY_ESCAPE), _joy(JOY_BUTTON_START)],
		"zoom_in": [_mouse(MOUSE_BUTTON_WHEEL_UP), _joy(JOY_BUTTON_RIGHT_SHOULDER)],
		"zoom_out": [_mouse(MOUSE_BUTTON_WHEEL_DOWN), _joy(JOY_BUTTON_LEFT_SHOULDER)],
		"lens_view": [_key(KEY_V), _joy(JOY_BUTTON_RIGHT_STICK)],
		"open_globe": [_key(KEY_TAB), _joy(JOY_BUTTON_Y)],  # Lucas, 22 Dec: the map is on Tab (it was M); the key also shuts the bench screens
		"open_juno": [_key(KEY_J), _joy(JOY_BUTTON_BACK)],  # the one way into the robots, goals, music, Codex and upgrades (ui/juno_hub.gd)
		"open_goals": [_key(KEY_G)],  # Juno's Goals page (a controller has it in Juno's tabs)
		"tool_scoop": [_key(KEY_1), _joy(JOY_BUTTON_DPAD_UP)],
		"tool_plant": [_key(KEY_2), _joy(JOY_BUTTON_DPAD_LEFT)],
		"tool_water": [_key(KEY_3), _joy(JOY_BUTTON_DPAD_RIGHT)],
		"ui_tab_next": [_key(KEY_E), _joy(JOY_BUTTON_RIGHT_SHOULDER)],
		"ui_tab_prev": [_key(KEY_Q), _joy(JOY_BUTTON_LEFT_SHOULDER)],
		"buy_max": [_key(KEY_SHIFT), _joy(JOY_BUTTON_LEFT_STICK)],
		"pin_goal": [_key(KEY_G), _joy(JOY_BUTTON_X)],  # at the workbench: keep this price on screen (ui/bench_amount.gd)
		"juno_tab_next": [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)],  # Juno's tabs (ui/juno_hub.gd); the keyboard has 1 to 9
		"juno_tab_prev": [_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)],
		"glim_scan": [_key(KEY_F), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)],  # [buddy] tap: hex scan
		"boost": [_key(KEY_SHIFT), _joy(JOY_BUTTON_LEFT_STICK)],  # [orbD] hover-boost on the globe (x4), also the sled's boost
		"jump": [_key(KEY_SPACE), _joy(JOY_BUTTON_A)],  # [v11jump] Lumi's hop; A is shared with "interact" (SHARED_OK)
		# The Command view (robots/sphere/sphere_command.gd). On a keyboard the mouse paints, as do scoop's and cube's keys.
		"cmd_paint": [_joy(JOY_BUTTON_A)],
		"cmd_erase": [_joy(JOY_BUTTON_X)],
		"cmd_send": [_key(KEY_V), _joy(JOY_BUTTON_RIGHT_STICK)],
		"cmd_next_role": [_key(KEY_TAB), _joy(JOY_BUTTON_Y)],
		"cmd_fewer": [_key(KEY_MINUS), _key(KEY_KP_SUBTRACT), _joy(JOY_BUTTON_DPAD_LEFT)],
		"cmd_more": [_key(KEY_EQUAL), _key(KEY_KP_ADD), _joy(JOY_BUTTON_DPAD_RIGHT)],
		"cmd_pin": [_key(KEY_R), _joy(JOY_BUTTON_DPAD_UP)],
		"cmd_job": [_key(KEY_N), _joy(JOY_BUTTON_DPAD_DOWN)],
		# Photo mode (ui/photo_mode.gd); it moves and looks with the move and look controls.
		"photo_take": [_key(KEY_C), _joy(JOY_BUTTON_X)],
		"photo_panel": [_key(KEY_TAB), _joy(JOY_BUTTON_Y)],
		"photo_hide": [_key(KEY_H)],
		"photo_free": [_joy(JOY_BUTTON_BACK)],
		"photo_reset": [_joy(JOY_BUTTON_RIGHT_STICK)],
		"photo_closer": [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)],
		"photo_farther": [_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)],
		"photo_up": [_key(KEY_R), _joy(JOY_BUTTON_DPAD_UP)],
		"photo_down": [_key(KEY_F), _joy(JOY_BUTTON_DPAD_DOWN)],
		"photo_roll_left": [_key(KEY_Q), _joy(JOY_BUTTON_DPAD_LEFT)],
		"photo_roll_right": [_key(KEY_E), _joy(JOY_BUTTON_DPAD_RIGHT)],
		"photo_narrow": [_key(KEY_Z), _joy(JOY_BUTTON_LEFT_SHOULDER)],
		"photo_wide": [_key(KEY_X), _joy(JOY_BUTTON_RIGHT_SHOULDER)],
		"photo_fast": [_key(KEY_SHIFT)],
	}
	# [deck] Godot 4.7's built-in ui_accept / ui_cancel have no controller buttons: without these
	# a pad can move focus but not press anything or back out (Steam Deck: A confirms, B backs).
	for pair: Array in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		if not _engine_events.has(pair[0]):
			var own: Array = InputMap.action_get_events(pair[0]).duplicate()
			if not own.any(func(e: InputEvent) -> bool: return same_event(e, _joy(pair[1]))):
				own.append(_joy(pair[1]))
			_engine_events[pair[0]] = own
		_defaults[pair[0]] = _engine_events[pair[0]]
	for action: String in _defaults:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.25)
		InputMap.action_erase_events(action)
		for ev: InputEvent in _defaults[action]:
			InputMap.action_add_event(action, ev)
		InputMap.action_set_deadzone(action, _deadzone_for(action))
	# The menus are walked with the stick that walks Lumi.
	for step: Array in [["ui_left", move_x, -1.0], ["ui_right", move_x, 1.0], ["ui_up", move_y, -1.0], ["ui_down", move_y, 1.0]]:
		for ev: InputEvent in InputMap.action_get_events(step[0]):
			if ev is InputEventJoypadMotion:
				InputMap.action_erase_event(step[0], ev)
		InputMap.action_add_event(step[0], _axis(step[1], step[2]))


## [input] Dead zones (Input.get_vector averages an axis pair's, radially). A stick rests a few
## hundredths off centre, a worn one up to about 0.15: 0.2 keeps the camera and the menus' stick
## still and leaves more of the travel than the old 0.25. A trigger (RT scoops, LT scans) counts
## from 0.3, so a finger resting on it does nothing. Lumi's own walk shapes the raw stick itself
## (SphereInput, data/patch.json "input").
const STICK_DEADZONE: float = 0.2
const TRIGGER_DEADZONE: float = 0.3


func _deadzone_for(action: String) -> float:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			return TRIGGER_DEADZONE
	return look_deadzone if action.begins_with("look_") else STICK_DEADZONE


## [v7look] A dev or test run that overrides settings on the command line (--ui-scale, --locale,
## --quality, --ui-audit, ...) applies them for the run only: it never writes the player's settings
## file (DevHooks sets this). One audit's UI scale leaked into every later run on the machine.
var no_write: bool = false


## The disk refused the last write; SaveManager tries again after its next save.
var unsaved: bool = false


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
	for action: String in _overrides:
		var evs: Array = []
		for ev: InputEvent in _overrides[action]:
			var d: Dictionary = event_to_dict(ev)
			if not d.is_empty():
				evs.append(d)
		cfg.set_value("bindings", action, evs)
	if not _cleared.is_empty():
		cfg.set_value("controls", "cleared", _cleared.keys())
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
	cfg.set_value("ui", "show_control_hints", show_control_hints)
	cfg.set_value("ui", "companion_chats", companion_chats)
	cfg.set_value("ui", "hud_mode", hud_mode)  # [hud]
	cfg.set_value("display", "quality", quality)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "render_scale", render_scale)
	cfg.set_value("display", "quality_auto", quality_auto)  # [deck]
	cfg.set_value("display", "quality_note", quality_note)
	cfg.set_value("display", "quality_probe_done", quality_probe_done)
	cfg.set_value("display", "quality_asked", quality_asked)
	cfg.set_value("controls", "glyph_style", glyph_style)
	cfg.set_value("controls", "stick_sensitivity", stick_sensitivity)
	cfg.set_value("ui", "language", language)  # [l10n]
	Access.save(cfg, self)
	unsaved = not SafeCfg.save_cfg(cfg, settings_path)
	changed.emit()


func load_settings() -> void:
	var cfg := SafeCfg.load_cfg(settings_path)
	if cfg == null:
		cfg = ConfigFile.new()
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
	# Before the bindings: the file has them with the sticks already on their sides.
	swap_sticks = _flag(cfg, "controls", "swap_sticks", false)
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
	var emptied: Variant = cfg.get_value("controls", "cleared", [])
	for mark: Variant in (emptied as Array) if emptied is Array else []:
		var parts := str(mark).split(":")
		if parts.size() == 2 and _defaults.has(parts[0]) and can_be_empty(parts[0]):
			_empty(parts[0], parts[1] == "pad")
	var write_back: bool = _drop_space_from_old_scoop()
	_move_keys_to_juno(cfg)
	_yield_map_keys()
	# Before the unnamed keys give way: the player's own G stays where they put it, shown or not (as
	# their own J and Tab do), and the goals are in Juno's tabs.
	if not _overrides.has("open_goals") and find_conflict("open_goals", _key(KEY_G)) != "":
		_set_events("open_goals", [] as Array[InputEvent])
	_quiet_keys_yield()
	_keep_a_pause()
	_photo_gives_way()
	reduced_motion = _flag(cfg, "feel", "reduced_motion", reduced_motion)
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
	show_control_hints = _flag(cfg, "ui", "show_control_hints", true)
	companion_chats = _flag(cfg, "ui", "companion_chats", true)
	hud_mode = clampi(int(_num(cfg, "ui", "hud_mode", hud_mode)), 0, 2)  # [hud]
	quality = clampi(int(_num(cfg, "display", "quality", quality)), 0, Quality.size() - 1)
	fullscreen = _flag(cfg, "display", "fullscreen", fullscreen)
	vsync = _flag(cfg, "display", "vsync", vsync)
	render_scale = clampf(_num(cfg, "display", "render_scale", render_scale), 0.5, 1.0)
	quality_auto = _flag(cfg, "display", "quality_auto", false)  # [deck]
	quality_note = str(cfg.get_value("display", "quality_note", ""))
	quality_probe_done = _flag(cfg, "display", "quality_probe_done", false)
	quality_asked = _flag(cfg, "display", "quality_asked", false)
	glyph_style = clampi(int(_num(cfg, "controls", "glyph_style", 0)), 0, 3)
	stick_sensitivity = clampf(_num(cfg, "controls", "stick_sensitivity", 1.0), 0.5, 2.0)
	Access.read(cfg, self)
	language = str(cfg.get_value("ui", "language", ""))  # [l10n]
	if not LANGUAGES.any(func(e: Array) -> bool: return e[0] == language):
		language = ""  # a language this build does not have: the system's
	if write_back:  # only now: written halfway through, the file lost every setting not read yet
		save_settings()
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


## The language files are 1 MB each. The project's own translation list read all of them before the
## first picture, on every start; now only the one in use is read (autoload/FirstPicture.gd has it
## ready). Tests and tools (headless) switch languages freely: they get every file.
func _load_translation(locale: String) -> void:
	var want: Array = [locale]
	if DisplayServer.get_name() == "headless":
		want = LANGUAGES.map(func(e: Array) -> String: return e[0])
	var have := TranslationServer.get_loaded_locales()
	for l: String in want:
		var path := "res://locale/%s.po" % l
		if l != "" and not have.has(l) and ResourceLoader.exists(path):
			TranslationServer.add_translation(load(path) as Translation)


## [l10n] Applies the language to TranslationServer. Controls showing a plain msgid update at once;
## text built in code refreshes when its screen is rebuilt.
func apply_language() -> void:
	var was: String = TranslationServer.get_locale()
	_load_translation(resolved_locale())
	PlanetWords.apply()
	TranslationServer.set_locale(resolved_locale())
	if Engine.get_process_frames() > 0 and is_inside_tree():  # not at the start: nothing is built yet
		(load("res://ui/relabel.gd") as GDScript).call("swap", get_tree().root, was, resolved_locale())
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
## names in KeyNames.ACTION_NAMES, and anything else reads as words ("open_map" -> "Open map").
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
	_cleared.erase(_slot(action, pad))
	_set_events(action, evs)
	_quiet_keys_yield()
	_keep_a_pause()


## A key the player gave to something shown leaves the unnamed action that had it, and comes back
## to it when it is free again (no row in Settings could give it back, only Reset).
func _quiet_keys_yield() -> void:
	for quiet: String in QUIET:
		var had := InputMap.action_get_events(quiet)
		var own: bool = false  # the player's own binding from an older file: left as it is
		for ev: InputEvent in had:
			if not (_defaults[quiet] as Array).any(func(d: InputEvent) -> bool: return same_event(d, ev)):
				own = true
		var from: Array = had if own else _defaults[quiet]
		var evs: Array[InputEvent] = []
		for ev: InputEvent in from:
			if not own and _cleared.has(_slot(quiet, is_pad_event(ev))):
				continue
			if find_conflict(quiet, ev) in ["", quiet] or find_conflict(quiet, ev) in QUIET:
				evs.append(ev)
		var moved: bool = evs.size() != had.size()
		for i: int in mini(evs.size(), had.size()):
			moved = moved or not same_event(evs[i], had[i])
		if moved:
			_set_events(quiet, evs)


static func _slot(action: String, pad: bool) -> String:
	return "%s:%s" % [action, "pad" if pad else "key"]


## The set an action belongs to: only those can clash.
func _set_of(action: String) -> Array[String]:
	for list: Array[String] in [MENU, COMMAND, PHOTO]:
		if action in list:
			return list
	var out: Array[String] = []
	for e: Array in REBINDABLE:
		out.append(str(e[0]))
	out.append_array(LOOK)
	return out


func _shared(a: String, b: String) -> bool:
	return SHARED_OK.has([a, b]) or SHARED_OK.has([b, a])


func can_be_empty(action: String) -> bool:
	return action not in NEVER_EMPTY


func _bound(action: String, ev: InputEvent) -> bool:
	return InputMap.has_action(action) and InputMap.action_get_events(action).any(func(o: InputEvent) -> bool: return same_event(o, ev))


## `action` with `was` taken out and `now` in its place (null: nothing in its place).
func _swap_event(action: String, was: InputEvent, now: InputEvent) -> void:
	var evs: Array[InputEvent] = []
	for ev: InputEvent in InputMap.action_get_events(action):
		if same_event(ev, was):
			if now and not evs.any(func(e: InputEvent) -> bool: return same_event(e, now)):
				evs.append(now)
		elif now == null or not same_event(ev, now):
			evs.append(ev)
	_set_events(action, evs)


## A binding the player chose in Settings. When something else has that key or button, the two change
## places; if it only had it as a spare, it lets go of it. Hidden old keys (QUIET) give way as always.
## The answer: {"ok", "others": the actions that changed too, "got": what they have now or null,
## "why": when it is not possible, the action that is in the way}.
func bind(action: String, ev: InputEvent) -> Dictionary:
	var out := {"ok": true, "others": [] as Array[String], "got": null, "why": ""}
	if ev == null or not InputMap.has_action(action):
		out["ok"] = false
		return out
	var pad: bool = is_pad_event(ev)
	var old := binding(action, pad)
	if same_event(old, ev):
		return out
	for view: String in ALSO_IN:
		if _set_of(action) == (COMMAND if view == "command" else PHOTO):
			for held: String in ALSO_IN[view]:
				if _bound(held, ev):
					out["ok"] = false
					out["why"] = held
					return out
	# Who has it now, and what each gets for it.
	var gets: Dictionary = {}
	for other: String in _set_of(action):
		if other == action or _shared(action, other) or not _bound(other, ev):
			continue
		if other in QUIET and action not in QUIET:
			continue
		if other == "pause" and _is_start(ev) and _others_on_pad("pause", ev):
			gets[other] = null
			continue
		if not same_event(binding(other, pad), ev):
			gets[other] = null
			continue
		var give: InputEvent = old
		# (Start stays with pause when pause moves: it is the way out that never goes away.)
		if give and ((action == "pause" and _is_start(give)) or not _free_for(other, give, action)):
			give = _spare(other, pad, ev)
		if give == null and other in NEVER_EMPTY and InputMap.action_get_events(other).filter(func(o: InputEvent) -> bool: return is_pad_event(o) == pad).size() < 2:
			out["ok"] = false
			out["why"] = other
			return out
		gets[other] = give
	for other: String in gets:
		_swap_event(other, ev, gets[other])
		(out["others"] as Array[String]).append(other)
		if gets[other]:
			out["got"] = gets[other]
	if old == null:  # nothing to replace: the action had no key (or button) yet
		_cleared.erase(_slot(action, pad))
	set_binding(action, ev)
	_views_give_way(action, old, ev)
	for other: String in gets:
		if gets[other]:
			_views_give_way(other, ev, gets[other])
	return out


## Nothing but `leaving` (which is about to let go of it) has this in the set of `action`.
func _free_for(action: String, ev: InputEvent, leaving: String = "") -> bool:
	for other: String in _set_of(action):
		if other != action and other != leaving and not _shared(action, other) and _bound(other, ev) and (other not in QUIET or action in QUIET):
			return false
	for held: String in ALSO_IN["command"] if action in COMMAND else (ALSO_IN["photo"] if action in PHOTO else []):
		if held != leaving and _bound(held, ev):
			return false
	return true


## A key or button nothing needs, for an action that has to have one.
func _spare(action: String, pad: bool, taken: InputEvent) -> InputEvent:
	var tries: Array[InputEvent] = []
	if pad:
		for button: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			tries.append(_joy(button))
	else:
		for key: Key in [KEY_H, KEY_B, KEY_N, KEY_K, KEY_L, KEY_O, KEY_P, KEY_U, KEY_I, KEY_Y]:
			tries.append(_key(key))
	for ev: InputEvent in tries:
		if not same_event(ev, taken) and _free_for(action, ev):
			return ev
	return null


## Takes the key (or button) away from an action that can do without.
func clear_binding(action: String, pad: bool) -> bool:
	if not can_be_empty(action) or not InputMap.has_action(action):
		return false
	_empty(action, pad)
	_quiet_keys_yield()
	_keep_a_pause()
	return true


func _empty(action: String, pad: bool) -> void:
	var evs: Array[InputEvent] = []
	for ev: InputEvent in InputMap.action_get_events(action):
		if is_pad_event(ev) != pad:
			evs.append(ev)
	_cleared[_slot(action, pad)] = true
	_set_events(action, evs)


## Back, pause and the rest also work in the Command view and in photo mode. One of them on a
## button an order had: the order takes the button it left.
func _views_give_way(action: String, old: InputEvent, ev: InputEvent) -> void:
	for view: String in ALSO_IN:
		if action not in ALSO_IN[view]:
			continue
		var list: Array[String] = COMMAND if view == "command" else PHOTO
		for order: String in list:
			if not _bound(order, ev):
				continue
			var fits: bool = old != null and _free_for(order, old)
			_swap_event(order, ev, old if fits else _spare(order, is_pad_event(ev), ev))


## Move and back keys from a file older than photo mode's own actions (E to walk also rolled the
## camera): the photo control takes a free one.
func _photo_gives_way() -> void:
	for order: String in PHOTO:
		for ev: InputEvent in InputMap.action_get_events(order):
			if not (ALSO_IN["photo"] as Array).any(func(held: String) -> bool: return _bound(held, ev)):
				continue
			var give := _spare(order, is_pad_event(ev), ev)
			if give != null or order not in NEVER_EMPTY:
				_swap_event(order, ev, give)


static func _is_start(ev: InputEvent) -> bool:
	return ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_START


func _others_on_pad(action: String, but: InputEvent) -> bool:
	return InputMap.action_get_events(action).any(func(o: InputEvent) -> bool: return is_pad_event(o) and not same_event(o, but))


## Start always pauses, beside whatever the player chose, until they give Start to something else.
## (Only in the input map: it is not a choice of theirs, so it is not in the file.) With neither a
## key nor a button left, pause has its own ones back.
func _keep_a_pause() -> void:
	var start := _joy(JOY_BUTTON_START)
	var taken: bool = _set_of("pause").any(func(other: String) -> bool: return other != "pause" and _bound(other, start))
	if not taken and not _bound("pause", start):
		InputMap.action_add_event("pause", start)
	elif taken and _bound("pause", start) and _others_on_pad("pause", start):
		_swap_event("pause", start, null)
	if binding("pause", false) == null and _free_for("pause", _key(KEY_ESCAPE)):
		InputMap.action_add_event("pause", _key(KEY_ESCAPE))


func _set_events(action: String, evs: Array[InputEvent]) -> void:
	InputMap.action_erase_events(action)
	for ev: InputEvent in evs:
		if is_pad_event(ev):
			ev.device = ANY_PAD  # a button picked in Controls, or read from the file
		InputMap.action_add_event(action, ev)
	InputMap.action_set_deadzone(action, _deadzone_for(action))  # a stick or a trigger may have come or gone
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
## True when it did.
func _drop_space_from_old_scoop() -> bool:
	if not _overrides.has("scoop") or not InputMap.has_action("jump"):
		return false
	var space := InputEventKey.new()
	space.physical_keycode = KEY_SPACE
	if not InputMap.action_has_event("jump", space):
		return false  # the player moved the hop off Space: Space may scoop again
	var evs: Array[InputEvent] = []
	var had: bool = false
	for ev: InputEvent in _overrides["scoop"]:
		if same_event(ev, space):
			had = true
		else:
			evs.append(ev)
	if not had:
		return false
	var x := InputEventKey.new()
	x.physical_keycode = KEY_X
	if find_conflict("scoop", x) == "" and not evs.any(func(e: InputEvent) -> bool: return same_event(e, x)):
		evs.append(x)
	_set_events("scoop", evs)
	print("[settings] Space left the saved scoop binding (it is the hop now)")
	return true


## The map moved from M to Tab, and to Y on a controller. A player who gave either to something else
## keeps it there: the map's key then stays on M.
func _yield_map_keys() -> void:
	if _overrides.has("open_globe"):
		return
	var evs: Array[InputEvent] = []
	for ev: InputEvent in _defaults["open_globe"]:
		if find_conflict("open_globe", ev) == "":
			evs.append(ev)
		elif ev is InputEventKey and find_conflict("open_globe", _key(KEY_M)) == "":
			evs.append(_key(KEY_M))
	_set_events("open_globe", evs)


## Settings saved before Juno had the one button. A key or controller button the player chose for
## the music player becomes Juno's. A default another action already uses is skipped, so one
## key never does two things. The other saved screen keys are dropped, and so are free again.
func _move_keys_to_juno(cfg: ConfigFile) -> void:
	if _overrides.has("open_juno"):
		return
	# The map had View until Juno took it, and a saved map binding holds the whole list, View
	# included: Juno then ended up on the Share button, which many controllers do not have.
	if _overrides.has("open_globe") and (_overrides["open_globe"] as Array).any(func(e: InputEvent) -> bool: return same_event(e, _joy(JOY_BUTTON_BACK))):
		var map_evs: Array[InputEvent] = []
		for ev: InputEvent in _overrides["open_globe"]:
			if not same_event(ev, _joy(JOY_BUTTON_BACK)):
				map_evs.append(ev)
			elif find_conflict("open_globe", _joy(JOY_BUTTON_Y)) == "":
				map_evs.append(_joy(JOY_BUTTON_Y))
		_set_events("open_globe", map_evs)
	var keys: Array[InputEvent] = []
	var pads: Array[InputEvent] = []
	var stored: Variant = cfg.get_value("bindings", "open_radio", [])
	for d: Variant in (stored as Array) if stored is Array else []:
		var ev: InputEvent = event_from_dict(d) if d is Dictionary else null
		if ev and is_pad_event(ev):
			pads.append(ev)
		elif ev and not same_event(ev, _key(KEY_N)):
			keys.append(ev)
	for key: Key in [KEY_J, KEY_N, KEY_K, KEY_I, KEY_O, KEY_L, KEY_Y]:
		keys.append(_key(key))
	for button: JoyButton in [JOY_BUTTON_BACK, JOY_BUTTON_MISC1, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_TOUCHPAD]:
		pads.append(_joy(button))
	var free := func(ev: InputEvent) -> bool: return find_conflict("open_juno", ev) == ""
	var evs: Array[InputEvent] = []
	for list: Array[InputEvent] in [keys, pads]:
		var left := list.filter(free)
		evs.append(left[0] if not left.is_empty() else list[0])
	_set_events("open_juno", evs)


func is_rebound(action: String) -> bool:
	return _overrides.has(action)


## Another action of the same set (for "": a play action) that already uses an equivalent event, or "".
func find_conflict(action: String, ev: InputEvent) -> String:
	for other: String in _set_of(action):
		if other == action or not InputMap.has_action(other) or _shared(action, other):
			continue
		for o: InputEvent in InputMap.action_get_events(other):
			if same_event(o, ev):
				return other
	return ""


## Every pair of rebindable actions sharing a binding: action -> [other actions].
func conflicts() -> Dictionary:
	var out: Dictionary = {}
	for a: String in _set_of("") + MENU + COMMAND + PHOTO:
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
	_cleared.clear()
	_register_default_actions()


## Use the untranslated tab name. Basics shares individual rows with other
## tabs, including the current device's look speed, never their entire pages.
func reset_tab(tab: String) -> bool:
	if not TAB_FIELDS.has(tab):
		return false
	for key: String in TAB_FIELDS[tab] + Access.fields_of(tab):
		set(key, _initial[key])
	if tab == "Basics":
		var look := "stick_sensitivity" if last_input_pad else "mouse_sensitivity"
		set(look, _initial[look])
	if tab == "Controls":
		reset_bindings()
	if tab in ["Basics", "Audio"]:
		Audio.apply_volumes()
	if tab in ["Basics", "Gameplay"]:
		apply_language()
	if tab in ["Basics", "Graphics"]:
		if tab == "Graphics" and not no_write and settings_path == SETTINGS_PATH:
			set_renderer_override("")  # The project renderer takes effect on restart.
		if DisplayServer.get_name() == "headless":
			quality = HEADLESS_QUALITY
			quality_auto = false
			quality_note = ""
			quality_probe_done = false
		else:
			_detected_quality(QualityDetect.pick(QualityDetect.probe_info()), tab == "Graphics")
		apply_display()
		apply_quality_to_tree(get_tree().current_scene)
	if tab == "Accessibility":
		if DisplayServer.get_name() != "headless":
			var detected := QualityDetect.pick(QualityDetect.probe_info())
			if float(detected.ui_scale) > 0.0:
				ui_scale = float(detected.ui_scale)
		apply_ui_scale()
		apply_accessibility()
	save_settings()
	return true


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
			j.device = ANY_PAD
			j.button_index = int(d.get("button", 0)) as JoyButton
			return j
		"axis":
			var a := InputEventJoypadMotion.new()
			a.device = ANY_PAD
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


## The input a prompt names: the first one bound, so left and right click for the trash and the bale on
## every computer (Lucas, 23 Dec). X and C stay as spares for a trackpad. With the mouse alone "use" is
## a right click (SphereInput.mouse_event), unless the player gave that button to something else.
func prompt_binding(action: String, pad: bool) -> InputEvent:
	if mouse_only and not pad and action == "interact" and find_conflict("cube", _mouse(MOUSE_BUTTON_RIGHT)) == "":
		return _mouse(MOUSE_BUTTON_RIGHT)
	if mouse_only and not pad and action == "jump" and SphereInput.mouse_free(MOUSE_BUTTON_WHEEL_UP):
		return _mouse(MOUSE_BUTTON_WHEEL_UP)
	var ev := binding(action, pad)
	return ev if ev != null else binding(action, not pad)


## A rebind replaces the first desktop control and may leave a second one.
## Use the same live pair in the bale lesson and beside the timing check.
func bale_bindings(touch: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")) -> Array[InputEvent]:
	var out: Array[InputEvent] = []
	if (touch and not last_input_pad) or not InputMap.has_action("cube"):
		return out
	for ev: InputEvent in InputMap.action_get_events("cube"):
		if is_pad_event(ev) == last_input_pad:
			out.append(ev)
			if last_input_pad or out.size() == 2:
				break
	return out


func bale_prompt(touch: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")) -> String:
	var labels: Array[String] = []
	for ev: InputEvent in bale_bindings(touch):
		var label := tr("Right-click") if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT else PadGlyphs.event_name(ev)
		if label != "" and label not in labels:
			labels.append(label)
	if labels.is_empty():
		return tr("Bale") if touch and not last_input_pad else "—"
	return tr("%s or %s") % labels if labels.size() == 2 else labels[0]


## Glyph text for an action on the device last used (e.g. "E" or "A"), for HUD prompts.
## [prompts] An action with no binding at all reads "—" (never "?" or an id); one bound only on
## the other device shows that binding. Drawn prompts use PromptGlyph (ui/prompt_glyph.gd).
func glyph(action: String) -> String:
	var ev := prompt_binding(action, last_input_pad)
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
	_prune_text_binds()
	_text_binds.append(cbs)
	_text_refs.append(ref)


## [health] Bindings still alive at quit: their callables and arrays reference each other, so they
## are cleared here or they (and every script their lambdas came from) leak at exit.
var _text_binds: Array[Array] = []
## [O053] The control of each entry in _text_binds. A binding used to be let go only when its
## lambda next ran (a settings or device change) and found its control gone: a player who never
## switched devices kept every binding of every scene, 10 more per planet load (two listeners each).
var _text_refs: Array[WeakRef] = []


func _prune_text_binds() -> void:
	for i: int in range(_text_binds.size() - 1, -1, -1):
		var cbs: Array = _text_binds[i]
		var gone: bool = cbs.is_empty() or i >= _text_refs.size() or _text_refs[i].get_ref() == null
		if not gone:
			continue
		for cb: Variant in cbs:
			if input_device_changed.is_connected(cb):
				input_device_changed.disconnect(cb)
			if changed.is_connected(cb):
				changed.disconnect(cb)
		cbs.clear()
		_text_binds.remove_at(i)
		if i < _text_refs.size():
			_text_refs.remove_at(i)


func _exit_tree() -> void:
	for cbs: Array in _text_binds:
		for cb: Callable in cbs:
			if input_device_changed.is_connected(cb):
				input_device_changed.disconnect(cb)
			if changed.is_connected(cb):
				changed.disconnect(cb)
		cbs.clear()
	_text_binds.clear()
	_text_refs.clear()


## Window mode, vsync and 3D render scale. No-op for the window parts when headless.
func apply_display() -> void:
	if is_inside_tree():
		get_tree().root.scaling_3d_scale = render_scale
		# [deck] FSR 1 upscaling when rendering below native (Forward+ only).
		var fsr_ok: bool = RenderingServer.get_current_rendering_method() == "forward_plus"
		get_tree().root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if (render_scale < 0.99 and fsr_ok) else Viewport.SCALING_3D_MODE_BILINEAR
	if DisplayServer.get_name() == "headless":
		return
	var want: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	var cur: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var is_full: bool = cur == DisplayServer.WINDOW_MODE_FULLSCREEN or cur == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if is_full != fullscreen:
		DisplayServer.window_set_mode(want)
		fit_window()  # back in a window: its title bar would be out of reach again
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


## On a small laptop screen (1366x768) the window and its title bar are taller than the room above the taskbar:
## the title bar with the X lay above the screen, out of reach. Such a window is maximized. Only the size the
## game starts with: a size asked for on the command line or pulled by the player stays.
func fit_window() -> void:
	if DisplayServer.get_name() != "Windows" or DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var usual := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")), int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	if DisplayServer.window_get_size() == usual and window_too_big(DisplayServer.window_get_size_with_decorations(), DisplayServer.screen_get_usable_rect().size):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)


## An unknown room (0) says nothing.
static func window_too_big(window: Vector2i, room: Vector2i) -> bool:
	return room.x > 0 and room.y > 0 and (window.x > room.x or window.y > room.y)


## Re-applies the quality preset to every WorldEnvironment and shadowed sun under `root`
## (used when the preset changes mid-scene, e.g. from the pause menu).
func apply_quality_to_tree(root: Node) -> void:
	if root == null:
		return
	for n: Node in root.find_children("*", "WorldEnvironment", true, false):
		var we: WorldEnvironment = n as WorldEnvironment
		# "own_look": the film's stage sets its own light. The preset's fog turned black space grey.
		if we.environment and not we.environment.has_meta("own_look"):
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
	env.sdfgi_enabled = false  # it makes a first launch build a second, larger set of every shader (docs/PERFORMANCE.md)
	env.ssil_enabled = q >= Quality.HIGH
	env.ssr_enabled = q >= Quality.ULTRA
	env.ssao_enabled = q >= Quality.MEDIUM
	env.volumetric_fog_enabled = q >= Quality.MEDIUM
	env.fog_density = 0.0025 if env.volumetric_fog_enabled else 0.005
	# Without GI the scene loses bounce light: lift ambient so Low still looks bright.
	env.ambient_light_energy = 1.7
	env.glow_enabled = q >= Quality.MEDIUM
	if vp:
		vp.use_taa = false  # needs motion vectors: a second, larger set of every shader (QualityUpscale)
		# Compatibility lacks FXAA and TAA. Keep hardware coverage AA on its
		# 3D pass instead. The UI still renders at native canvas resolution.
		var compat := renderer == "gl_compatibility"
		vp.msaa_3d = Viewport.MSAA_2X if compat else Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if compat else (Viewport.SCREEN_SPACE_AA_FXAA if q <= Quality.MEDIUM else Viewport.SCREEN_SPACE_AA_SMAA)
		vp.mesh_lod_threshold = [2.0, 1.5, 1.0, 0.5][q]
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096, 8192][q], true)
	# [deck] Shadow filtering: fewer PCF taps on Low (still soft-edged).
	var sq: RenderingServer.ShadowQuality = RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW if q == Quality.LOW else RenderingServer.SHADOW_QUALITY_SOFT_LOW
	# OpenGL shares Low's 2048 atlas. Filter the long shadows on the
	# pavement without adding another cascade or a larger shadow map.
	var sun_quality := RenderingServer.SHADOW_QUALITY_SOFT_LOW if renderer == "gl_compatibility" else sq
	RenderingServer.directional_soft_shadow_filter_set_quality(sun_quality)
	RenderingServer.positional_soft_shadow_filter_set_quality(sq)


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
		# hardware that cannot run it (built-in PC graphics, Intel Macs, software GPU, Compatibility /
		# Mobile, Steam Deck) gets the detected Low and the frame-rate probe; High is not stepped down behind the
		# player's back.
		_detected_quality(d, not cfg.has_section_key("display", "render_scale"))
		print("[quality] detected %s (%s), render scale %d%%" % [QualityDetect.preset_name(quality), quality_note, roundi(render_scale * 100.0)])
	if not has_ui and float(d["ui_scale"]) > 0.0:
		ui_scale = float(d["ui_scale"])
		print("[quality] handheld screen: interface scale %d%%" % roundi(ui_scale * 100.0))
	save_settings.call_deferred()


func _detected_quality(d: Dictionary, reset_scale: bool) -> void:
	quality = QualityDetect.first_run_quality(d)
	var weak := bool(d.get("weak", false))
	if reset_scale:
		render_scale = float(d["render_scale"]) if weak else 1.0
	quality_auto = weak
	quality_note = str(d["note"]) if weak else ""
	quality_probe_done = not weak


## [deck] Renderer override (project setting application/config/project_settings_override
## points here). "" = the project's Forward+ (Metal on macOS, Vulkan / D3D12 elsewhere, OpenGL if
## neither works); "mobile" = Godot's Mobile renderer for weak GPUs. Applies after a restart.
const RENDERER_OVERRIDE: String = "user://renderer_override.cfg"
## Godot 4.7's Mobile renderer can stand still for good on a first launch (godotengine/godot #123060,
## fixed in 4.8): the main thread holds a lock and waits for a free worker, while each worker builds a
## pipeline and waits for that lock. With one worker per processor core, four cores froze in 2 to 4 of
## 5 first launches. More workers than pipelines in the queue leave one free. Delete with Godot 4.8.
const LIGHT_WORKERS: int = 24
const _WORKERS_KEY: String = "worker_pool/max_threads"


func renderer_override() -> String:
	var cfg := SafeCfg.load_cfg(RENDERER_OVERRIDE)
	if cfg == null:
		return ""
	return str(cfg.get_value("rendering", "renderer/rendering_method", ""))


func set_renderer_override(method: String) -> void:
	if method == "" or method == "forward_plus":
		SafeCfg.remove(RENDERER_OVERRIDE)
		return
	var cfg := ConfigFile.new()
	cfg.set_value("rendering", "renderer/rendering_method", method)
	cfg.set_value("threading", _WORKERS_KEY, maxi(LIGHT_WORKERS, OS.get_processor_count() * 2))
	SafeCfg.save_cfg(cfg, RENDERER_OVERRIDE)


## A player who chose Light before LIGHT_WORKERS existed gets it from the next launch on.
func _renew_renderer_override() -> void:
	# Or one whose file was cut off: the engine itself reads only the file under its own name.
	var cfg := ConfigFile.new()
	if renderer_override() != "" and (cfg.load(RENDERER_OVERRIDE) != OK or not cfg.has_section_key("threading", _WORKERS_KEY)):
		set_renderer_override(renderer_override())


## The player picked a preset in Settings: stop auto-adjusting it.
func set_quality_manual(q: int) -> void:
	quality = clampi(q, 0, 3)
	quality_auto = false
	quality_probe_done = true
	quality_asked = true


## The lower preset to offer this install once, -1 for none: High was the start preset on every
## computer until built-in PC graphics moved to Low, and it runs there at 8 to 13 FPS.
func quality_offer() -> int:
	if DisplayServer.get_name() == "headless" or no_write or settings_path != SETTINGS_PATH:
		return -1
	return QualityDetect.offer(QualityDetect.pick(QualityDetect.probe_info()), quality, quality_asked)


## The player's answer to that offer. A render scale of their own stays.
func answer_quality_offer(picked: Dictionary, lower: bool) -> void:
	if lower:
		_detected_quality(picked, is_equal_approx(render_scale, 1.0))
	quality_asked = true
	save_settings()


## Particle count multiplier for the current preset (Low halves bursts and rain).
func particle_scale() -> float:
	return [0.5, 0.75, 1.0, 1.0][clampi(quality, 0, 3)]


func fmt(n: BigNum) -> String:
	return n.format(number_format)
