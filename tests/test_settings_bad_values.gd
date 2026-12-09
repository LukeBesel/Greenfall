extends GutTest
## A settings file with values no slider can make (edited by hand, damaged, or written by an
## older build) loads as the nearest value the Settings screen can show, and never as something
## that makes the game unplayable (a camera that cannot turn, a volume ten times too loud, a
## quality preset that is not in the list).

var TEST_PATH: String = "user://test_settings_bad_%d.cfg" % OS.get_process_id()
const KEYS: Array[String] = ["quality", "number_format", "mouse_sensitivity", "master_volume", "sfx_volume", "music_volume",
	"ambience_volume", "ui_volume", "jingle_volume", "ui_scale", "fov", "language", "quality_auto", "quality_note", "hud_mode",
	"render_scale", "subtitle_size", "glyph_style", "stick_sensitivity", "shake_intensity", "fullscreen", "vsync"]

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
	Settings.settings_path = _saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _load(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for k: String in values:
		var sk: PackedStringArray = k.split("/")
		cfg.set_value(sk[0], sk[1], values[k])
	cfg.save(TEST_PATH)
	Settings.load_settings()


func test_out_of_range_numbers_are_clamped() -> void:
	_load({"display/quality": 9, "display/number_format": 99, "controls/mouse_sensitivity": 0.0,
		"audio/master": 25.0, "audio/sfx": -3.0, "audio/music": 7.0, "audio/ambience": -1.0, "audio/ui": 2.0, "audio/jingles": 100.0,
		"ui/scale": 40.0, "camera/fov": 500.0, "ui/hud_mode": -4, "display/render_scale": 0.0})
	assert_between(Settings.quality, 0, 3, "the quality preset is one of the four")
	assert_between(Settings.number_format, 0, BigNum.Format.size() - 1, "the number format is one of the list")
	assert_between(Settings.mouse_sensitivity, 0.001, 0.008, "the mouse can still turn the camera")
	for v: String in ["master_volume", "sfx_volume", "music_volume", "ambience_volume", "ui_volume", "jingle_volume"]:
		assert_between(float(Settings.get(v)), 0.0, 1.0, v + " is 0..100%")
	assert_between(Settings.ui_scale, 0.8, 1.5)
	assert_between(Settings.fov, 50.0, 90.0)
	assert_between(Settings.hud_mode, 0, 2)
	assert_between(Settings.render_scale, 0.5, 1.0)


func test_negative_numbers_are_clamped() -> void:
	_load({"display/quality": -2, "display/number_format": -1, "controls/mouse_sensitivity": -0.01})
	assert_between(Settings.quality, 0, 3)
	assert_between(Settings.number_format, 0, BigNum.Format.size() - 1)
	assert_between(Settings.mouse_sensitivity, 0.001, 0.008, "a negative sensitivity would turn the camera the wrong way")
	assert_eq(BigNum.from_float(1234567.0).format(Settings.number_format) != "", true, "a number still prints")


func test_wrong_types_do_not_error() -> void:
	_load({"display/quality": "ultra", "ui/scale": "big", "audio/master": "loud", "ui/language": 7, "display/fullscreen": "yes",
		"controls/mouse_sensitivity": "fast", "bindings/scoop": "left mouse", "bindings/jump": [3, "x", {"t": "key"}, {"t": "nothing"}]})
	assert_between(Settings.quality, 0, 3)
	assert_between(Settings.ui_scale, 0.8, 1.5)
	assert_between(Settings.master_volume, 0.0, 1.0)
	assert_between(Settings.mouse_sensitivity, 0.001, 0.008)
	assert_false(InputMap.action_get_events("scoop").is_empty(), "the scoop keeps its buttons")
	assert_false(InputMap.action_get_events("jump").is_empty(), "the hop keeps its buttons")
	Settings.reset_bindings()


func test_unknown_language_falls_back() -> void:
	_load({"ui/language": "klingon"})
	var codes: Array = Settings.LANGUAGES.map(func(e: Array) -> String: return e[0])
	assert_has(codes, Settings.language, "a language that is not in the list is not kept")
	Settings.apply_language()
	assert_has(codes + ["en"], Settings.resolved_locale() if Settings.locale_override == "" else "en")


func test_old_file_with_missing_keys_keeps_defaults() -> void:
	var vol: float = Settings.master_volume
	var sens: float = Settings.mouse_sensitivity
	_load({"feel/screen_shake": false})
	assert_eq(Settings.master_volume, vol)
	assert_eq(Settings.mouse_sensitivity, sens)
	assert_eq(Settings.shake_intensity, 0.0, "the old on/off shake setting still turns the shake off")
