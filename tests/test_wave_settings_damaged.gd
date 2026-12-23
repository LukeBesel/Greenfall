extends GutTest
## One unreadable line in settings.cfg (the computer went off while it was written) threw away every
## setting in the file, the player's own keys too, and built-in graphics started on High again.

var TEST_PATH: String = "user://test_settings_cut_%d.cfg" % OS.get_process_id()
const KEYS: Array[String] = ["quality", "render_scale", "ui_scale", "text_scale", "colorblind_mode", "subtitle_size", "subtitle_backing",
	"subtitles_enabled", "mouse_sensitivity", "invert_y", "master_volume", "sfx_volume", "music_volume", "ambience_volume",
	"ui_volume", "jingle_volume", "fov", "language", "quality_auto", "quality_note", "quality_probe_done", "quality_asked",
	"glyph_style", "stick_sensitivity", "hud_mode", "companion_chats", "show_control_hints"]

var _saved_path: String
var _saved: Dictionary = {}


func before_each() -> void:
	_saved_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	for k: String in KEYS:
		_saved[k] = Settings.get(k)


func after_each() -> void:
	Settings.reset_bindings()  # a load gives an old file its moved keys
	for k: String in _saved:
		Settings.set(k, _saved[k])
	Settings.settings_path = _saved_path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func test_what_stands_above_the_damage_is_kept() -> void:
	var f := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string("[display]\n\nquality=0\nrender_scale=0.75\n\n[ui]\n\nscale=1.2\ntext_scale=1.15\n\n[controls]\n\nmouse_sensitivity=0.006\ninvert_y=tru\n\n[audio]\n\nmaster=0.3\n")
	f.close()
	Settings.quality = 2
	Settings.render_scale = 1.0
	Settings.ui_scale = 1.0
	Settings.text_scale = 1.0
	Settings.mouse_sensitivity = 0.003
	Settings.load_settings()
	assert_engine_error("parse error")
	assert_eq(Settings.quality, 0, "Low stays Low")
	assert_almost_eq(Settings.render_scale, 0.75, 0.001)
	assert_almost_eq(Settings.ui_scale, 1.2, 0.001)
	assert_almost_eq(Settings.text_scale, 1.15, 0.001)
	assert_almost_eq(Settings.mouse_sensitivity, 0.006, 0.0001)


func test_no_file_is_still_a_first_start() -> void:
	Settings.mouse_sensitivity = 0.004
	Settings.load_settings()
	assert_almost_eq(Settings.mouse_sensitivity, 0.004, 0.0001, "nothing to read, nothing changed")
