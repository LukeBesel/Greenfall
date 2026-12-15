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


func test_tidy_single_spaces_round_keys() -> void:
	assert_eq(KeyText.tidy("Press  {open_globe}  to see"), "Press {open_globe} to see")
	assert_eq(KeyText.tidy("Hold  [key=scoop]LMB[/key]  then  {cube}."), "Hold {scoop} then {cube}.", "marks become tokens")
	assert_eq(KeyText.tidy("Keep  these  {fuel}  apart"), "Keep  these  {fuel}  apart", "no keys: left alone")


func test_a_toast_draws_its_keys_as_badges() -> void:
	var s := Subtitles.new()
	add_child_autofree(s)
	await get_tree().process_frame
	s.queue_toast("Plant first: press  {tool_plant}  for the seed", "info")
	await get_tree().process_frame
	var l: KeyLabel = s.get("_label")
	var want: String = "Plant first: press [%s] for the seed" % Settings.glyph("tool_plant")
	assert_eq(s.current_text(), want, "the line on screen, as words")
	assert_true(l.is_keyed(), "its key is a badge")
	assert_eq(l.text, want)
	Settings.last_input_pad = true
	Settings.input_device_changed.emit(true)
	assert_eq(l.text, "Plant first: press [%s] for the seed" % Settings.glyph("tool_plant"), "a pad shows its own button at once")
	assert_true(l.is_keyed())


func test_piece_of_a_long_line() -> void:
	var src: String = "Tap {glim_scan}: Glim scans. Hold {glim_scan} for more."
	var g: String = Settings.glyph("glim_scan")
	assert_eq(KeyText.piece_of(src, "Hold [%s] for more." % g), "Hold {glim_scan} for more.")
	assert_eq(KeyText.piece_of(src, "Tap [%s]: Glim scans." % g), "Tap {glim_scan}: Glim scans.")
	assert_eq(KeyText.piece_of(src, "[%s" % g), "", "never half a key")
	assert_eq(KeyText.piece_of(src, "nothing like it"), "")


func test_a_long_toast_keeps_keys_in_every_chunk() -> void:
	var s := Subtitles.new()
	add_child_autofree(s)
	await get_tree().process_frame
	s.queue_toast("Walk over to the old workbench by the landing pad, then press {interact} to fix it. After that, hold {scoop} on the junk to pick it up.", "info")
	await get_tree().process_frame
	var l: KeyLabel = s.get("_label")
	assert_true(l.is_keyed(), "the first chunk's key is a badge (%s)" % s.current_text())
	var q: Array = s.get("_queue")
	assert_false(q.is_empty(), "the line came in two chunks")
	if not q.is_empty():
		assert_true(str(q[0].get("keys", "")).contains("{scoop}"), "the second chunk keeps its key too (%s)" % str(q[0]))


func test_fill_puts_tokens_in_a_format_line() -> void:
	assert_eq(KeyText.fill("Press [%s] to make a bale.", ["cube"]), "Press {cube} to make a bale.")
	assert_eq(KeyText.fill("Tap %s, hold %s.", ["glim_scan", "glim_scan"]), "Tap {glim_scan}, hold {glim_scan}.")
	assert_eq(KeyText.plain(KeyText.fill("Press [%s] to make a bale.", ["cube"])), "Press [%s] to make a bale." % Settings.glyph("cube"),
		"read as words it is the old line")


func test_device_words_never_show_keyboard_words_on_a_pad() -> void:
	var was: bool = Settings.last_input_pad
	Settings.last_input_pad = true
	var t: String = KeyText.device_words("Enter / A  choose      Esc / B  back")
	assert_false(t.contains("Esc") or t.contains("Enter"), "no keyboard words on a pad (%s)" % t)
	assert_true(t.contains(Settings.glyph("ui_cancel")), t)
	assert_false(KeyText.device_words("Échap  Passer").contains("Échap"))
	Settings.last_input_pad = was


func test_from_plain_reads_key_names_back_as_keys() -> void:
	var g: String = Settings.glyph("interact")
	var t: String = "Follow the signal and press [%s] to dig." % g
	assert_eq(KeyText.from_plain(t), "Follow the signal and press {interact} to dig.")
	assert_eq(KeyText.plain(KeyText.from_plain(t)), t, "read as words it is the same line")
	assert_eq(KeyText.from_plain("A [glitch]word[/glitch] and [nothing]"), "A [glitch]word[/glitch] and [nothing]", "other brackets stay")


func test_goal_card_draws_badges_and_keeps_its_words() -> void:
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	await get_tree().process_frame
	var t: String = "Follow the signal and press [%s] to dig." % Settings.glyph("interact")
	card.call("_set_why", t)
	var why: KeyLabel = card.get("_why")
	assert_true(why.is_keyed(), "the reason's key is a badge")
	assert_eq(why.text, t, "tools and tests still read the words")


func test_speech_lines_draw_their_keys() -> void:
	var s := Subtitles.new()
	add_child_autofree(s)
	await get_tree().process_frame
	s.queue_line("Tap [%s] and I'll show you what you missed." % Settings.glyph("glim_scan"), "glim")
	await get_tree().process_frame
	assert_true((s.get("_label") as KeyLabel).is_keyed(), s.current_text())


func test_a_line_on_screen_follows_a_device_switch() -> void:
	var s := Subtitles.new()
	add_child_autofree(s)
	await get_tree().process_frame
	var was: bool = Settings.last_input_pad
	s.queue_toast("Press {interact} to open it.", "info")
	await get_tree().process_frame
	Settings.last_input_pad = not was
	Settings.input_device_changed.emit(not was)
	for i: int in 3:
		await get_tree().process_frame
	var l: KeyLabel = s.get("_label")
	assert_true(l.is_keyed(), "still a badge after the switch (%s)" % l.text)
	assert_true(l.text.contains("[%s]" % Settings.glyph("interact")), "named for the device now (%s)" % l.text)
	Settings.last_input_pad = was
	Settings.input_device_changed.emit(was)
