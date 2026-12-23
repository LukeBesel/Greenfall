class_name Access
## The accessibility options (docs/ACCESS.md) in one table: Settings declares each one, and saves,
## loads and resets them from here. Every default keeps the game as it was before the option.

## Guide strength (Settings.guide_level) and help with puzzles (Settings.puzzle_help).
enum Guide { OFF, NORMAL, STRONG }
enum Puzzles { NORMAL, EASIER, SKIP }

const HUD_SCALES: Array[float] = [1.0, 1.15, 1.3, 1.5]
## The HUD never gets larger than this in total: HUD size x interface scale x text size.
const HUD_TOTAL_MAX: float = 1.5
const SUBTITLE_SPEEDS: Array[float] = [1.0, 1.5, 2.0]

## field -> [settings tab, section in the file, default, lowest, highest]. A bool has no range.
const FIELDS: Dictionary = {
	"hud_scale": ["Accessibility", "ui", 1.0, 1.0, 1.5],
	"subtitle_hold": ["Accessibility", "subtitles", 1.0, 1.0, 2.0],
	"bubble_names": ["Accessibility", "subtitles", false],
	"sound_captions": ["Accessibility", "subtitles", false],
	"shape_cues": ["Accessibility", "ui", false],
	"reduce_flashing": ["Accessibility", "feel", false],
	"guide_level": ["Accessibility", "gameplay", Guide.NORMAL, 0, 2],
	"puzzle_help": ["Accessibility", "gameplay", Puzzles.NORMAL, 0, 2],
	"hold_to_boost": ["Accessibility", "controls", true],
	"full_hop_on_tap": ["Accessibility", "controls", false],
	"swap_sticks": ["Controls", "controls", false],
	"mouse_only": ["Accessibility", "controls", false],
	"invert_x": ["Controls", "controls", false],
	"look_y_scale": ["Controls", "controls", 1.0, 0.5, 1.5],
	"look_deadzone": ["Controls", "controls", 0.2, 0.05, 0.4],
	"camera_follow": ["Controls", "camera", 1.0, 0.0, 1.5],
	"boost_camera": ["Controls", "camera", 1.0, 0.0, 1.0],
	"mono_audio": ["Audio", "audio", false],
	"mute_unfocused": ["Audio", "audio", false],
	"voice_volume": ["Audio", "audio", 0.9, 0.0, 1.0],
	"robot_volume": ["Audio", "audio", 0.9, 0.0, 1.0],
	"songs_volume": ["Audio", "audio", 0.55, 0.0, 1.0],
}
## These sounds had no slider of their own: a player's file from before starts them on the level of
## the slider they used to follow.
const FOLLOWS: Dictionary = {"voice_volume": "sfx_volume", "robot_volume": "sfx_volume", "songs_volume": "music_volume"}


static func fields_of(tab: String) -> Array[String]:
	var out: Array[String] = []
	for key: String in FIELDS:
		if FIELDS[key][0] == tab:
			out.append(key)
	return out


static func save(cfg: ConfigFile, settings: Object) -> void:
	for key: String in FIELDS:
		cfg.set_value(FIELDS[key][1], key, settings.get(key))


static func read(cfg: ConfigFile, settings: Object) -> void:
	for key: String in FIELDS:
		var f: Array = FIELDS[key]
		var def: Variant = settings.get(FOLLOWS[key]) if FOLLOWS.has(key) else f[2]
		var v: Variant = cfg.get_value(f[1], key, def)
		if not (v is bool or v is int or v is float) or (v is float and is_nan(v)):
			v = def
		if f[2] is bool:
			settings.set(key, bool(v))
		elif f[2] is int:
			settings.set(key, clampi(int(v), f[3], f[4]))
		else:
			settings.set(key, clampf(float(v), f[3], f[4]))
