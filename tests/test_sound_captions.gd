extends GutTest
## [a11y] Sound captions (ui/sound_captions.gd): ChatGPT's accessibility review (PR 83) "non-speech
## captions": an optional note for sounds that matter, with the side a placed sound comes from.

var _was: bool


func before_each() -> void:
	_was = Settings.sound_captions
	SoundCaptions._last.clear()
	SoundCaptions.said.clear()
	(Audio.get("_last_play") as Dictionary).clear()  # the same sound twice inside its gap is dropped before it is heard


func after_each() -> void:
	Settings.sound_captions = _was


func test_off_by_default_and_silent_when_off() -> void:
	var src: String = FileAccess.get_file_as_string("res://autoload/Settings.gd")
	assert_true(src.contains("var sound_captions: bool = false"), "an opt-in setting")
	Settings.sound_captions = false
	Audio.play("detector", 1.0, -80.0)
	assert_eq(SoundCaptions.said.size(), 0)


func test_a_sound_that_matters_gets_one_caption_per_gap() -> void:
	Settings.sound_captions = true
	Audio.play("detector", 1.0, -80.0)
	Audio.play("detector", 1.0, -80.0)
	assert_eq(Array(SoundCaptions.said), ["[locator ping]"], "once per gap")


func test_everyday_sounds_are_not_captioned() -> void:
	Settings.sound_captions = true
	for s: String in ["click", "chime", "coin", "pop", "ding"]:
		Audio.play(s, 1.0, -80.0)
	Audio.play("clunk", 1.0, -80.0)  # a clunk with no place is a menu, not a machine
	assert_eq(SoundCaptions.said.size(), 0, str(SoundCaptions.said))


func test_side_of_a_placed_sound() -> void:
	var cam := Transform3D.IDENTITY  # looking down -Z
	assert_eq(SoundCaptions.side_of(cam, Vector3(-10, 0, -1)), "left")
	assert_eq(SoundCaptions.side_of(cam, Vector3(10, 0, -1)), "right")
	assert_eq(SoundCaptions.side_of(cam, Vector3(0, 0, -10)), "ahead")
	assert_eq(SoundCaptions.side_of(cam, Vector3(0, 0, 10)), "behind")
	assert_eq(SoundCaptions.side_of(cam, Vector3(0.5, 0, 0.5)), "", "on top of the listener: no side")
	assert_eq(SoundCaptions.text_for("machine working", "left"), "[machine working · left]")


func test_settings_saved_and_loaded() -> void:
	var src: String = FileAccess.get_file_as_string("res://autoload/Settings.gd")
	assert_true(src.contains('cfg.set_value("subtitles", "sound_captions", sound_captions)'))
	assert_true(src.contains('sound_captions = _flag(cfg, "subtitles", "sound_captions", sound_captions)'))
