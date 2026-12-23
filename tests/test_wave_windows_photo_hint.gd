extends GutTest
## Photo mode reads its keys by their place on the keyboard, but its hint line named the American letters:
## on a German keyboard "Z" did nothing (the key says Y there), on a French one WASD, Q and Z were all wrong.


## The panel on another keyboard: physical key -> the key printed there.
class Panel extends PhotoPanel:
	var keyboard: Dictionary = {}

	func _key_name(code: Key) -> String:
		return OS.get_keycode_string(keyboard.get(code, code))


func test_the_hint_names_the_keys_as_they_are_printed() -> void:
	assert_string_contains(_hint({}), "WASD")
	var german := _hint({KEY_Z: KEY_Y, KEY_Y: KEY_Z})
	assert_string_contains(german, "Y/X")
	assert_false(german.contains("Z/X"), "the key that zooms says Y there: %s" % german)
	var french := _hint({KEY_W: KEY_Z, KEY_A: KEY_Q, KEY_Q: KEY_A, KEY_Z: KEY_W})
	assert_string_contains(french, "ZQSD")
	assert_string_contains(french, "A/E")
	assert_string_contains(french, "W/X")
	assert_false(french.contains("{"), french)


func _hint(keyboard: Dictionary) -> String:
	var pad := Settings.last_input_pad
	Settings.last_input_pad = false
	var panel := Panel.new()
	panel.keyboard = keyboard
	add_child_autofree(panel)
	panel._update_hints()
	Settings.last_input_pad = pad
	return panel._hint.text
