extends GutTest
## [GF-010, 160, 161, 162] Lucas, 11 Dec: "Default graphics preset is High." "No Save button in pause:
## saving is automatic, and Quit saves and returns to the title. Fewer buttons, but Photo mode, Codex
## and Keepsakes stay." "No Credits button. No New Game button when there are profiles."
## "Simplified settings, no 'Basic' header, a fast quality change, High by default."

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


func test_pause_has_no_save_button_and_quit_saves() -> void:
	var pm := PauseMenu.new()
	add_child_autofree(pm)
	var texts := _texts(pm)
	for t: String in texts:
		assert_false(t.begins_with("save"), "no Save button (%s)" % t)
	for want: String in ["resume", "codex", "photo mode", "keepsakes", "settings", "quit"]:
		var found := false
		for t: String in texts:
			found = found or t.begins_with(want)
		assert_true(found, "%s stays in pause: %s" % [want, texts])
	var src: String = (load("res://ui/pause_menu.gd") as GDScript).source_code
	var quit: String = src.get_slice("func _quit_to_title()", 1).get_slice("\nfunc ", 0)
	assert_true(quit.contains("SaveManager.save_game()") and quit.contains("TITLE_SCENE"), "Quit saves, then goes to the title")


func test_settings_open_on_one_simple_page_with_quality_on_it() -> void:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	sp.open_panel()
	assert_false(sp._tabs_row.visible, "no lone BASICS header over the first page")
	var labels: Array[String] = []
	for l: Node in sp._pages[0].find_children("*", "Label", true, false):
		labels.append((l as Label).text)
	assert_true(labels.has("Quality preset"), "quality is on the first page: %s" % [labels])
	assert_lt(labels.size(), 16, "the first page stays short")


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
