extends GutTest
## [keys] Keys inside running text (ui/key_text.gd, ui/key_label.gd): "{action}" tokens and
## [key=action]NAME[/key] marks become real badges inline; the words stay readable as text.

var _saved: Dictionary = {}


func before_each() -> void:
	for k: String in ["glyph_style", "last_input_pad"]:
		_saved[k] = Settings.get(k)
	Settings.glyph_style = PadGlyphs.Style.XBOX
	Settings.last_input_pad = false


func after_each() -> void:
	for k: String in _saved:
		Settings.set(k, _saved[k])


func test_parts_read_tokens_and_marks_only_for_real_actions() -> void:
	var p: Array = KeyText.parts("Hold {scoop} for {fuel} then [key=interact]E[/key].")
	assert_eq(p, [["text", "Hold "], ["key", "scoop"], ["text", " for {fuel} then "], ["key", "interact"], ["text", "."]])
	assert_eq(KeyText.parts("no {such_action} [key=nope]X[/key]"), [["text", "no {such_action} [key=nope]X[/key]"]])
	assert_eq(KeyText.parts("{@move} and {#0}"), [["key", "@move"], ["text", " and "], ["key", "#0"]])


func test_plain_and_marks_follow_the_device() -> void:
	var t: String = "Hold {scoop} to pick up trash"
	assert_eq(KeyText.plain(t), "Hold [%s] to pick up trash" % Settings.glyph("scoop"))
	assert_eq(KeyText.plain(t, false), "Hold %s to pick up trash" % Settings.glyph("scoop"))
	var m: String = KeyText.marks(t)
	assert_eq(m, "Hold [key=scoop]%s[/key] to pick up trash" % Settings.glyph("scoop"))
	Settings.last_input_pad = true
	assert_eq(KeyText.plain(m), "Hold [RT] to pick up trash", "an old mark names the key of the device in use")
	assert_true(KeyText.has_keys(m))
	assert_false(KeyText.has_keys("Bring it to the bin. {fuel}"))


func test_squash_keeps_marks_and_drops_other_tags() -> void:
	assert_eq(KeyText.squash("  Hold  [color=#fff][key=scoop]LMB[/key][/color]  to scoop "), "Hold [key=scoop]LMB[/key] to scoop")


func test_label_draws_badges_and_reads_as_words() -> void:
	var l := KeyLabel.make("Press {cube} for a bale", 17)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(200, 0)
	add_child_autofree(l)
	assert_eq(l.text, "Press [%s] for a bale" % Settings.glyph("cube"), "the Label's text is the words")
	assert_true(l.is_keyed())
	assert_eq(l.visible_characters, 0, "its own letters hidden: the line is drawn with badges")
	await get_tree().process_frame
	assert_gt(l.keyed_height(), 0.0)
	Settings.last_input_pad = true
	Settings.input_device_changed.emit(true)
	assert_eq(l.text, "Press [%s] for a bale" % Settings.glyph("cube"), "a device switch renames the key at once")
	l.text = "Bring it to the bin."
	assert_false(l.is_keyed(), "plain words set directly: a plain Label")
	assert_eq(l.visible_characters, -1)
	assert_eq(l.text, "Bring it to the bin.")
	l.set_keyed("Hold {scoop}")
	assert_true(l.is_keyed())
	l.set_keyed("No keys here")
	assert_false(l.is_keyed())
	assert_eq(l.visible_characters, -1, "a line without keys is drawn by the Label itself")


func test_no_keyboard_name_on_a_pad() -> void:
	Settings.last_input_pad = true
	for a: String in ["interact", "scoop", "cube", "ui_cancel", "ui_accept"]:
		var t: String = KeyText.plain("{%s}" % a)
		for kb: String in ["Esc", "Enter", "Space", "LMB", "RMB"]:
			assert_false(t.contains(kb), "%s on a pad reads %s" % [a, t])
