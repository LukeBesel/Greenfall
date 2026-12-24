extends GutTest
## The language changed in Settings while screens are already built. The title kept CONTINUE,
## PROFILES and QUIT in the old language until the next start, and a game started in one language
## kept its pause menu in it (only text that is still a plain key re-translates by itself).

var _was: String
var _args: Dictionary


func before_each() -> void:
	_was = Settings.language
	_args = DevHooks.args.duplicate()


func after_each() -> void:
	DevHooks.args = _args
	_pick(_was)
	Settings.save_settings()  # closing the pause menu saved the language of the moment: the next run must not start in it


func _pick(code: String) -> void:
	Settings.language = code
	Settings.apply_language()


func _texts(root: Node) -> Array[String]:
	var out: Array[String] = []
	for c: Node in root.find_children("*", "Button", true, false):
		out.append((c as Button).atr((c as Button).text))
	return out


## The title's words, however it writes them: capitals or small letters.
func _upper(words: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for w: String in words:
		out.append(w.to_upper())
	return out


func test_the_title_menu_follows_the_language_picked_in_settings() -> void:
	DevHooks.args["menu"] = "1"
	DevHooks.args["menu-long-save"] = "1"
	_pick("en")
	var title: Node = (load("res://scenes/main_menu.tscn") as PackedScene).instantiate()
	add_child(title)
	var t0: int = Time.get_ticks_msec()
	while (title.get("_ui") == null or bool(title.get("building"))) and Time.get_ticks_msec() - t0 < 120000:
		await get_tree().process_frame
	var had: Array[String] = _upper(_texts(title.get("_menu_box")))
	assert_has(had, "CONTINUE")
	for code: String in ["de", "fr", "ja", "en"]:
		title.call("_open_settings")
		await get_tree().process_frame
		_pick(code)  # what the Language row does
		(title.get("_settings") as SettingsPanel).close_panel()
		await get_tree().process_frame
		await get_tree().process_frame
		var got: Array[String] = _upper(_texts(title.get("_menu_box")))
		for word: String in ["Continue", "Profiles", "Settings", "Quit"]:
			assert_has(got, tr(word), "%s in %s" % [word, code])
		var line: String = str(((title.get("_continue") as Button).get_meta("sub_variants") as Array)[0])
		assert_string_contains(line, tr("Nov"), "the Continue line's date in %s" % code)
		assert_true((title.get("_main") as Control).visible, "the menu is back")
		assert_eq((title.get("_fade") as ColorRect).color.a, 0.0, "without the fade from black")
		var focus: Button = get_viewport().gui_get_focus_owner() as Button
		assert_eq(focus.text.to_upper() if focus else "nothing", tr("Settings").to_upper(), "the focus is on Settings again")
	title.queue_free()
	await get_tree().process_frame


func test_the_pause_menu_follows_the_language_too() -> void:
	_pick("de")
	var menu := PauseMenu.new()
	add_child_autofree(menu)
	menu.open_menu()
	assert_has(_texts(menu), "Fortsetzen")
	for code: String in ["fr", "en", "ja"]:
		_pick(code)
		var got: Array[String] = _texts(menu)
		for word: String in ["Resume", "Settings", "Keepsakes", "Watch the opening again"]:
			assert_has(got, tr(word), "%s in %s" % [word, code])
		assert_eq((menu.get("_title") as Label).text, tr("PAUSED"), code)
	menu.close_menu()


func test_a_hint_line_and_capitals_follow_and_names_stay() -> void:
	_pick("fr")
	var box := VBoxContainer.new()
	add_child_autofree(box)
	var hint := PromptLabel.new(tr("{ui_cancel}  close"), 12)
	box.add_child(hint)
	var caps := Label.new()
	caps.text = tr("Robots").to_upper()
	box.add_child(caps)
	var typed := LineEdit.new()
	typed.text = tr("Robots")
	box.add_child(typed)
	var kept: String = typed.text
	_pick("de")
	assert_eq(hint.template, tr("{ui_cancel}  close"))
	assert_eq(caps.text, tr("Robots").to_upper())
	assert_eq(typed.text, kept, "what the player typed is his own")
