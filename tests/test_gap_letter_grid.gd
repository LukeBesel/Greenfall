extends GutTest
## Letters picked with a controller (ui/letter_grid.gd): the only way to a name without a keyboard. Every
## button can be reached, the text arrives, and nothing stays over the screen.

var _box: LineEdit
var _locale: String
var _pad: bool
var _said: Array[String] = []


func before_each() -> void:
	_locale = TranslationServer.get_locale()
	_pad = Settings.last_input_pad
	_said = []
	_box = LineEdit.new()
	_box.max_length = 6
	add_child_autofree(_box)
	_box.grab_focus()


func after_each() -> void:
	TranslationServer.set_locale(_locale)
	Settings.last_input_pad = _pad
	var g := _grid()
	if g != null:
		g.free()


func _grid() -> LetterGrid:
	for n: Node in get_tree().root.get_children():
		if n is LetterGrid and not n.is_queued_for_deletion():
			return n
	return null


func _open() -> LetterGrid:
	var g := LetterGrid.open_for(_box, func(text: String) -> void: _said.append(text))
	await wait_process_frames(2)
	return g


func _button(g: LetterGrid, text: String) -> Button:
	for b: Node in g.find_children("*", "Button", true, false):
		if (b as Button).text == text:
			return b
	return null


func _press(g: LetterGrid, text: String) -> void:
	var b := _button(g, text)
	assert_not_null(b, "a button for \"%s\"" % text)
	if b != null:
		b.pressed.emit()


func _pad_button(index: JoyButton, down: bool = true) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = index
	e.pressed = down
	return e


func test_a_on_the_box_opens_it_and_done_hands_the_name_over_once() -> void:
	var got: Array[String] = []
	_box.text_changed.connect(func(t: String) -> void: got.append(t))
	LetterGrid.attach(_box, func(text: String) -> void: _said.append(text))
	_box.gui_input.emit(_pad_button(JOY_BUTTON_A))
	await wait_process_frames(2)
	var g := _grid()
	assert_not_null(g)
	if g == null:
		return
	assert_true(get_tree().root.gui_get_focus_owner() in g._letters, "the pad starts on a letter")
	_press(g, "M")
	_press(g, "i")
	_press(g, "a")
	_press(g, tr("Done"))
	assert_eq(_box.text, "Mia", "a capital first, then small letters")
	assert_eq(got, ["Mia"] as Array[String], "the screen hears of it")
	assert_eq(_said, ["Mia"] as Array[String], "as if Enter had been pressed, once")
	await wait_process_frames(2)
	assert_null(_grid())
	assert_eq(get_tree().root.gui_get_focus_owner(), _box, "the pad is back on the box")


func test_every_button_can_be_reached_with_the_dpad_in_every_language() -> void:
	for lang: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(lang)
		var g := await _open()
		var all: Array[Node] = g.find_children("*", "Button", true, false)
		var seen: Array[Control] = [get_tree().root.gui_get_focus_owner()]
		var i: int = 0
		while i < seen.size():
			for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				var next: Control = seen[i].find_valid_focus_neighbor(side)
				if next != null and next not in seen:
					seen.append(next)
			i += 1
		var missed: Array = all.filter(func(b: Node) -> bool: return b not in seen).map(func(b: Node) -> String: return (b as Button).text)
		assert_eq(missed, [], lang)
		for letter: String in {"de": "äöüß", "fr": "éèçœ".left(3), "es": "ñá", "pt_BR": "ãç"}.get(lang, ""):
			assert_true(g._letters.any(func(b: Button) -> bool: return str(b.get_meta("letter")) == letter), "%s has %s" % [lang, letter])
		g.close()
		await wait_process_frames(2)


func test_a_full_box_takes_no_more_and_b_changes_nothing() -> void:
	_box.text = "Lumi"
	var g := await _open()
	for k: int in 5:
		g.type("x")
	g.erase()
	g.confirm()
	assert_eq(_box.text, "Lumix", "six letters fit, the last one is taken back")
	await wait_process_frames(1)
	g = await _open()
	g.erase()
	g.erase()
	get_viewport().push_input(_pad_button(JOY_BUTTON_B))
	assert_null(_grid(), "B closes it")
	assert_eq(_box.text, "Lumix")
	assert_eq(_said, ["Lumix"] as Array[String], "and says nothing")


func test_a_box_for_one_letter_replaces_it() -> void:
	_box.max_length = 1
	_box.text = "L"
	var g := await _open()
	_press(g, "J")
	_press(g, "K")
	g.confirm()
	assert_eq(_box.text, "K")


func test_a_keyboard_types_into_it_and_not_into_the_screen_behind() -> void:
	var g := await _open()
	for c: String in ["B", "o", " ", "2"]:
		var e := InputEventKey.new()
		e.pressed = true
		e.unicode = c.unicode_at(0)
		e.physical_keycode = KEY_SPACE if c == " " else (OS.find_keycode_from_string(c.to_upper()))
		e.keycode = e.physical_keycode
		get_viewport().push_input(e)
	assert_eq(_box.text, "", "the box waits for Done")
	assert_eq(g._value, "Bo 2")
	var back := InputEventKey.new()
	back.pressed = true
	back.physical_keycode = KEY_BACKSPACE
	get_viewport().push_input(back)
	assert_eq(g._value, "Bo ")
	g.close()


func test_it_goes_when_its_screen_goes() -> void:
	var g := await _open()
	_box.get_parent().remove_child(_box)
	await wait_process_frames(2)
	assert_false(is_instance_valid(g), "nothing is left that takes every key")
	assert_null(_grid())
	add_child(_box)
