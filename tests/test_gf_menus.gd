extends GutTest
## [GF-010, 161] Lucas, 11 Dec: "Default graphics preset is High." "No Credits button. No New Game
## button when there are profiles." (GF-160/162, pause and settings: tests/test_interface_items.gd.)

const MM := preload("res://ui/main_menu.gd")


func _texts(root: Node) -> Array[String]:
	var out: Array[String] = []
	for b: Node in root.find_children("*", "Button", true, false):
		out.append((b as Button).text.to_lower())
	return out


func test_title_buttons_have_no_credits_and_no_new_game() -> void:
	var mm: Node3D = MM.new()
	mm.call("_build_ui")
	add_child_autofree(mm)
	var texts := _texts(mm)
	assert_gt(texts.size(), 1, "the title built its buttons: %s" % [texts])
	assert_true(texts.has("settings") and texts.has("quit"), str(texts))
	assert_false(texts.has("credits"), "no Credits button")
	assert_false(texts.has("new game"), "no New Game button")


func test_quality_change_applies_on_its_own_quickly() -> void:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	var q0: int = Settings.quality
	var auto0: bool = Settings.quality_auto
	var probe0: bool = Settings.quality_probe_done
	sp._queue_quality(Settings.Quality.MEDIUM if q0 != Settings.Quality.MEDIUM else Settings.Quality.LOW)
	assert_ne(Settings.quality, q0, "the label and the setting change at once")
	assert_lte(SettingsPanel.QUALITY_SETTLE_S, 0.5, "the preset applies under half a second after the last click")
	sp._apply_quality_now()
	Settings.quality = q0
	Settings.quality_auto = auto0
	Settings.quality_probe_done = probe0


func test_high_is_the_first_run_preset() -> void:
	assert_eq(Settings.Quality.HIGH, QualityDetect.HIGH)
	var src: String = (load("res://autoload/Settings.gd") as GDScript).source_code
	assert_true(src.contains("var quality: int = Quality.HIGH"))
	var info := {"adapter": "Apple M1", "vendor": "", "type": RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "os": "macOS", "arch": "arm64",
		"screen": Vector2i(1440, 900), "dpi": 96, "steam_deck_env": false, "method": "forward_plus", "ram_gb": 8.0}
	assert_eq(QualityDetect.first_run_quality(QualityDetect.pick(info)), QualityDetect.HIGH, "a base MacBook Air starts on High")
