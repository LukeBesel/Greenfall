extends GutTest
## Key names on Windows: Num 8 was "Up", Ö was "`" and [ was {. The table holds what Windows answers for
## real keys (engine source and MapVirtualKeyEx on a Windows laptop): headless has no keyboard to ask.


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
