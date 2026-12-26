extends GutTest
## The accessibility options for sound (docs/ACCESS.md): voices, robots and CD songs on sliders of
## their own, mono sound, silence in the background. A player who changes nothing hears the old mix.

const KEYS: Array[String] = ["master_volume", "music_volume", "sfx_volume", "ambience_volume", "ui_volume", "jingle_volume",
	"voice_volume", "robot_volume", "songs_volume", "mono_audio", "mute_unfocused"]

var TEST_PATH: String = "user://test_access_audio_%d.cfg" % OS.get_process_id()
var _path: String
var _kept: Dictionary = {}


func before_each() -> void:
	_path = Settings.settings_path
	Settings.settings_path = TEST_PATH
	for key: String in KEYS:
		_kept[key] = Settings.get(key)
		Settings.set(key, Settings._initial[key])
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	Audio._hush = 0.0
	Audio._last_play.clear()
	Audio.apply_volumes()


func after_each() -> void:
	get_tree().paused = false
	Audio.unhush_music("test")
	Audio._hush = 0.0
	Audio.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	for key: String in _kept:
		Settings.set(key, _kept[key])
	Settings.settings_path = _path
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Audio.apply_volumes()


func _db(bus: String) -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))


func _muted(bus: String) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


## The bus the sound just asked for plays on ("" when it was not played).
func _bus_after(sound: String, tag: String = "") -> String:
	Audio._last_play.clear()
	Audio.play(sound, 1.0, -40.0, 0.0, tag)
	var k: int = (Audio._next_player + Audio._players.size() - 1) % Audio._players.size()
	var p: AudioStreamPlayer = Audio._players[k]
	return str(p.bus) if p.playing and p.stream in Audio.streams_of(sound) else ""


func test_each_group_plays_on_its_own_bus() -> void:
	assert_eq(_bus_after("speech"), "Voices")
	assert_eq(_bus_after("robot_hello"), "Robots")
	for sound: String in ["servo", "crunch", "crew_pick", "dig"]:
		assert_eq(_bus_after(sound, "robot"), "Robots", sound)
	assert_eq(_bus_after("servo"), "SFX", "a machine's servo is no robot")
	assert_eq(_bus_after("blip"), "SFX", "a blip nobody speaks")
	assert_eq(_bus_after("blip", "menu"), "UI")
	assert_eq(_bus_after("whoosh", "menu"), "UI")
	assert_eq(_bus_after("chime", "menu"), "Jingles", "a sound's own line wins over its tag")
	for p: AudioStreamPlayer in Tunes.director()._p:
		assert_eq(str(p.bus), "Songs")


func test_the_callers_use_them() -> void:
	for f: String in ["ui/subtitles.gd", "story/banter.gd", "story/cradle_answers.gd"]:
		var code: String = FileAccess.get_file_as_string("res://" + f)
		assert_true(code.contains("Audio.play(\"speech\""), f)
		assert_false(code.contains("Audio.play(\"blip\""), f)
	for f: String in ["ui/globe_view.gd", "ui/system_map.gd", "ui/codex_screen.gd", "ui/telescope_view.gd"]:
		assert_true(FileAccess.get_file_as_string("res://" + f).contains("\"menu\")"), f)


func test_an_old_settings_file_keeps_every_level() -> void:
	var old := ConfigFile.new()
	old.set_value("audio", "sfx", 0.3)
	old.set_value("audio", "music", 0.2)
	old.save(TEST_PATH)
	Settings.load_settings()
	Audio.apply_volumes()
	for bus: String in ["SFX", "Voices", "Robots"]:
		assert_almost_eq(_db(bus), linear_to_db(0.3), 0.01, bus)
	for bus: String in ["Music", "Songs"]:
		assert_almost_eq(_db(bus), linear_to_db(0.2), 0.01, bus)
	assert_false(Settings.mono_audio)
	assert_false(Settings.mute_unfocused)


func test_what_moved_to_another_slider_starts_as_loud_as_before() -> void:
	assert_almost_eq(_db("Voices"), _db("SFX"), 0.01)
	assert_almost_eq(_db("Robots"), _db("SFX"), 0.01)
	assert_almost_eq(_db("Songs"), _db("Music"), 0.01)
	assert_almost_eq(_db("Jukebox"), _db("SFX"), 0.05)
	for sound: String in ["whoosh", "blip"]:
		assert_almost_eq(_db("UI") + SoundCfg.sound_db(sound, "menu"), _db("SFX") + SoundCfg.sound_db(sound), 0.05, sound)


func test_cd_songs_follow_their_slider_and_still_give_way() -> void:
	Settings.music_volume = 0.0
	Settings.songs_volume = 0.5
	Audio.apply_volumes()
	assert_true(_muted("Music"))
	assert_false(_muted("Songs"))
	assert_almost_eq(_db("Songs"), linear_to_db(0.5), 0.01)
	Settings.music_volume = 0.5
	Audio.hush_music("test")
	Audio.step_hush(Audio.HUSH_FADE_S * 2.0)
	assert_true(_muted("Songs"), "the jukebox quiets the songs")
	assert_true(_muted("Music"))
	assert_false(_muted("Jukebox"), "but never itself")


## The first page has one slider for music. At 0% the song on the title played on: songs have a level of their own.
func test_music_on_the_first_page_moves_the_songs_too() -> void:
	var panel := SettingsPanel.new()
	add_child_autofree(panel)
	panel.open_panel()
	var music: HSlider = panel._pages[0].find_children("*", "HSlider", true, false)[1]
	assert_almost_eq(music.value, Settings.music_volume, 0.03, "the second row is Music")
	music.value = 0.0
	assert_true(_muted("Music"))
	assert_true(_muted("Songs"), "the song on the title is music")
	music.value = 0.5
	assert_almost_eq(_db("Songs"), linear_to_db(0.5), 0.01)
	music.value = 0.0
	Settings.reset_tab("Basics")
	assert_false(_muted("Music"))
	assert_false(_muted("Songs"), "Reset brings both back")


func test_a_scratched_cd_asks_the_songs_slider() -> void:
	var on: bool = Audio.music_enabled
	Audio.music_enabled = true
	Settings.music_volume = 0.0
	assert_false(Tunes.scratch_muted())
	Settings.songs_volume = 0.0
	assert_true(Tunes.scratch_muted(), "its one play is not spent in silence")
	Audio.music_enabled = on


func _mono_at() -> int:
	for i: int in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) is AudioEffectStereoEnhance:
			return i
	return -1


func test_mono_sound() -> void:
	var at: int = _mono_at()
	assert_gte(at, 0)
	if at < 0:
		return
	assert_eq((AudioServer.get_bus_effect(0, at) as AudioEffectStereoEnhance).pan_pullout, 0.0)
	assert_true(AudioServer.get_bus_effect(0, at + 1) is AudioEffectHardLimiter, "the limiter comes after it")
	assert_false(AudioServer.is_bus_effect_enabled(0, at), "off to start with")
	Settings.mono_audio = true
	Audio.apply_volumes()
	assert_true(AudioServer.is_bus_effect_enabled(0, at))
	Settings.mono_audio = false
	Audio.apply_volumes()
	assert_false(AudioServer.is_bus_effect_enabled(0, at))


func test_silent_in_the_background_only_when_asked() -> void:
	Audio.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_false(_muted("Master"), "off to start with")
	Audio.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	Settings.mute_unfocused = true
	Audio.notification(NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	assert_false(_muted("Master"), "a pop-up of the game's own takes the window's focus")
	Audio.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(_muted("Master"))
	Audio.apply_volumes()
	assert_true(_muted("Master"), "a duck or a hush does not bring it back")
	Audio.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_false(_muted("Master"))
	assert_almost_eq(_db("Master"), linear_to_db(Settings.master_volume), 0.01)


func test_the_sound_comes_back_after_a_pause_in_the_background() -> void:
	Settings.mute_unfocused = true
	Audio.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	get_tree().paused = true
	await get_tree().process_frame
	Audio.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	assert_false(_muted("Master"), "back while still paused")
	get_tree().paused = false
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(_muted("Master"))
	assert_false(Audio.is_world_paused())


func test_reset_on_the_audio_page() -> void:
	for key: String in ["voice_volume", "robot_volume", "songs_volume"]:
		Settings.set(key, 0.0)
	Settings.mono_audio = true
	Settings.mute_unfocused = true
	Audio.apply_volumes()
	assert_true(_muted("Voices"))
	assert_true(Settings.reset_tab("Audio"))
	for bus: String in ["Voices", "Robots"]:
		assert_almost_eq(_db(bus), linear_to_db(SoundCfg.volume_default("sfx", 0.0)), 0.01, bus)
	assert_almost_eq(_db("Songs"), linear_to_db(SoundCfg.volume_default("music", 0.0)), 0.01)
	assert_false(AudioServer.is_bus_effect_enabled(0, _mono_at()))
	assert_false(Settings.mute_unfocused)
