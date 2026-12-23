extends GutTest
## Keys as the player's own keyboard prints them. The first test holds what Windows answers for real keys
## (engine source and MapVirtualKeyEx on a Windows laptop): headless has no keyboard to ask. The second
## puts a made-up German and French keyboard under photo mode, whose hint named the
## American letters, and under the record player, whose keys [ \ ] are only there with AltGr.

const NAMES := "res://ui/key_names.gd"


func after_each() -> void:
	(load(NAMES) as GDScript).set("pretend", {})


func test_windows_names_the_keypad_and_letters_outside_english() -> void:
	var names: RefCounted = KeyNames.new()
	assert_true(names.has_method("windows_key"), "the engine's answer is checked on Windows")
	if not names.has_method("windows_key"):
		return
	# [physical key, what the engine says it is, the character it types, the name to show]
	for k: Array in [
		[KEY_KP_8, KEY_UP, KEY_KP_8, "Num 8"],
		[KEY_KP_0, KEY_INSERT, KEY_KP_0, "Num 0"],
		[KEY_KP_SUBTRACT, KEY_MINUS, KEY_KP_SUBTRACT, "Num -"],
		[KEY_UP, KEY_UP, KEY_UP, "Up"],
		[KEY_SEMICOLON, KEY_QUOTELEFT, 0xD6, "Ö"],
		[KEY_APOSTROPHE, KEY_QUOTELEFT, 0xD9, "Ù"],
		[KEY_BRACKETLEFT, KEY_BRACELEFT, KEY_BRACKETLEFT, "["],
		[KEY_Z, KEY_Y, KEY_Y, "Y"],
		[KEY_1, KEY_1, KEY_1, "1"],
		[KEY_QUOTELEFT, KEY_ASCIICIRCUM, KEY_QUOTELEFT, "^"],  # German: waits for a letter, types nothing by itself
		[KEY_W, KEY_W, 0x426, "W"],  # Russian: Ц and W are both on the key
	]:
		assert_eq(KeyNames.name_of(names.call("windows_key", k[0], k[1], k[2])), k[3])


func test_photo_mode_names_the_keys_it_reads() -> void:
	assert_string_contains(_hint({}), "WASD")
	var german := _hint({KEY_Z: KEY_Y, KEY_Y: KEY_Z})
	assert_string_contains(german, "Y/X")
	assert_false(german.contains("Z/X"), "the key that zooms says Y there: %s" % german)
	var french := _hint({KEY_W: KEY_Z, KEY_A: KEY_Q, KEY_Q: KEY_A, KEY_Z: KEY_W})
	assert_string_contains(french, "ZQSD")
	assert_string_contains(french, "A/E")
	assert_string_contains(french, "W/X")
	assert_false(french.contains("{"), french)


## Photo mode's hint line with this keyboard: physical key -> the key printed there.
func _hint(keyboard: Dictionary) -> String:
	(load(NAMES) as GDScript).set("pretend", keyboard)
	var pad := Settings.last_input_pad
	Settings.last_input_pad = false
	var panel := PhotoPanel.new()
	add_child_autofree(panel)
	panel._update_hints()
	Settings.last_input_pad = pad
	return panel._hint.text


func test_the_record_keys_can_be_pressed_on_every_keyboard() -> void:
	var german := _remote({KEY_BRACKETLEFT: 0xDC, KEY_BACKSLASH: KEY_NUMBERSIGN, KEY_BRACKETRIGHT: KEY_PLUS})
	assert_eq(german.get("keys"), ["Ü", "#", "+"], "what the tooltips name")
	assert_eq(_step(german, KEY_BRACKETLEFT, KEY_SEMICOLON), -1)
	assert_eq(_step(german, KEY_BACKSLASH, KEY_SLASH), 0)
	assert_eq(_step(german, KEY_BRACKETRIGHT, KEY_EQUAL), 1)
	assert_eq(_step(german, KEY_NONE, KEY_MEDIANEXT), 1)
	# Has the three signs, but in other places: the signs stay.
	var japanese := _remote({KEY_BRACKETLEFT: KEY_AT, KEY_BRACKETRIGHT: KEY_BRACKETLEFT, KEY_BACKSLASH: KEY_BRACKETRIGHT})
	assert_eq(japanese.get("keys"), ["[", "\\", "]"])
	assert_eq(_step(japanese, KEY_BRACKETRIGHT, KEY_BRACKETLEFT), -1)
	assert_eq(_step(japanese, KEY_BACKSLASH, KEY_BRACKETRIGHT), 1)


func _remote(keyboard: Dictionary) -> Control:
	(load(NAMES) as GDScript).set("pretend", keyboard)
	var remote: Control = (load("res://ui/record_controls.gd") as GDScript).new()
	add_child_autofree(remote)
	return remote


func _step(remote: Control, physical: Key, code: Key) -> int:
	var k := InputEventKey.new()
	k.physical_keycode = physical
	k.keycode = code
	k.pressed = true
	return remote.call("key_step", k)
