extends GutTest
## An install made before built-in PC graphics started on Low (systems/quality_detect.gd offer): the
## title asks once whether to go down, and never when the player chose the preset.

const KEYS: Array[String] = ["quality", "quality_auto", "quality_note", "quality_probe_done", "quality_asked", "render_scale", "settings_path"]
var _keep: Dictionary


func before_each() -> void:
	_keep = {}
	for k: String in KEYS:
		_keep[k] = Settings.get(k)
	Settings.settings_path = "user://test_quality_offer.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_quality_offer.cfg"))
	for k: String in KEYS:
		Settings.set(k, _keep[k])


func _pick(adapter: String, type: int) -> Dictionary:
	return QualityDetect.pick({"adapter": adapter, "vendor": "", "type": type, "os": "Windows", "arch": "x86_64",
		"screen": Vector2i(1920, 1080), "dpi": 96, "method": "forward_plus", "ram_gb": 16.0})


func _built_in() -> Dictionary:
	return _pick("Intel(R) Graphics", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU)


## The settings file every install wrote while High was the start preset.
func _old_file(quality: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("display", "quality", quality)
	cfg.set_value("display", "quality_auto", false)
	cfg.set_value("display", "quality_note", "")
	cfg.set_value("display", "quality_probe_done", true)
	cfg.save(Settings.settings_path)
	Settings.load_settings()


func test_an_old_install_on_built_in_graphics_is_asked_once() -> void:
	_old_file(QualityDetect.HIGH)
	assert_eq(Settings.quality, QualityDetect.HIGH, "nothing changes by itself")
	assert_eq(QualityDetect.offer(_built_in(), Settings.quality, Settings.quality_asked), QualityDetect.LOW)
	Settings.answer_quality_offer(_built_in(), false)
	Settings.load_settings()
	assert_eq(Settings.quality, QualityDetect.HIGH, "keep")
	assert_eq(QualityDetect.offer(_built_in(), Settings.quality, Settings.quality_asked), -1, "not asked again")


func test_yes_goes_to_low() -> void:
	_old_file(QualityDetect.HIGH)
	Settings.answer_quality_offer(_built_in(), true)
	Settings.quality = QualityDetect.HIGH
	Settings.load_settings()
	assert_eq(Settings.quality, QualityDetect.LOW)
	assert_eq(QualityDetect.offer(_built_in(), Settings.quality, Settings.quality_asked), -1)


func test_no_question_for_a_choice_a_strong_card_or_low() -> void:
	_old_file(QualityDetect.HIGH)
	Settings.set_quality_manual(QualityDetect.HIGH)
	Settings.save_settings()
	Settings.load_settings()
	assert_eq(QualityDetect.offer(_built_in(), Settings.quality, Settings.quality_asked), -1, "picked in Settings")
	assert_eq(QualityDetect.offer(_pick("NVIDIA GeForce RTX 3060", RenderingDevice.DEVICE_TYPE_DISCRETE_GPU), 2, false), -1)
	assert_eq(QualityDetect.offer(_built_in(), QualityDetect.LOW, false), -1)


func test_the_question_answers_once_and_gives_the_focus_back() -> void:
	var b := Button.new()
	add_child_autofree(b)
	b.grab_focus()
	var box := ChoiceBox.ask("Graphics", "Text", ["Keep High", "Use Low"], false)
	watch_signals(box)
	assert_true(box.buttons[0].has_focus(), "the safe answer first")
	b.grab_focus()
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(box.buttons[0].has_focus(), "the screen behind cannot take the keys")
	box.buttons[1].pressed.emit()
	box.answer(0)
	assert_signal_emit_count(box, "chosen", 1)
	assert_signal_emitted_with_parameters(box, "chosen", [1])
	assert_true(b.has_focus())
	await get_tree().process_frame
	assert_false(is_instance_valid(box))


## Pause on Start, or on a key of the player's own, did nothing while a question stood on the screen.
func test_the_pause_key_answers_with_the_safe_one() -> void:
	var box := ChoiceBox.ask("Trees", "Text", ["Not now", "Fetch"], true)
	watch_signals(box)
	assert_true(get_tree().paused)
	var ev := InputEventJoypadButton.new()
	ev.button_index = JOY_BUTTON_START
	ev.pressed = true
	assert_true(ev.is_action("pause"))
	box._input(ev)
	assert_signal_emitted_with_parameters(box, "chosen", [0])
	assert_false(get_tree().paused, "and the game goes on")
	await get_tree().process_frame
