extends GutTest
## The record player's buttons name the keys [ \ ]. On German, French and Spanish keyboards these signs
## need AltGr, which counts as Ctrl+Alt and is left alone: nothing happened. There the three keys in the
## same places do it now, and the tooltips name those.


## The buttons on another keyboard: physical key -> the sign printed there.
class Remote extends "res://ui/record_controls.gd":
	var keyboard: Dictionary = {}

	func _key_name(code: Key) -> String:
		return str(keyboard[code])


func test_the_keys_can_be_pressed_without_altgr() -> void:
	var german := _remote("Ü", "#", "+")
	assert_eq(german.keys, ["Ü", "#", "+"], "what the tooltips name")
	assert_eq(_step(german, KEY_BRACKETLEFT, KEY_SEMICOLON), -1)
	assert_eq(_step(german, KEY_BACKSLASH, KEY_SLASH), 0)
	assert_eq(_step(german, KEY_BRACKETRIGHT, KEY_EQUAL), 1)
	assert_eq(_step(german, KEY_NONE, KEY_MEDIANEXT), 1)


func test_a_keyboard_with_the_signs_keeps_them_wherever_they_are() -> void:
	var japanese := _remote("@", "]", "[")
	assert_eq(japanese.keys, ["[", "\\", "]"])
	assert_eq(_step(japanese, KEY_BRACKETRIGHT, KEY_BRACKETLEFT), -1)
	assert_eq(_step(japanese, KEY_BACKSLASH, KEY_BRACKETRIGHT), 1)


## What is printed on the keys where an American keyboard has [ \ ].
func _remote(back: String, pause: String, next: String) -> Remote:
	var remote := Remote.new()
	remote.keyboard = {KEY_BRACKETLEFT: back, KEY_BACKSLASH: pause, KEY_BRACKETRIGHT: next}
	add_child_autofree(remote)
	return remote


func _step(remote: Remote, physical: Key, code: Key) -> int:
	var k := InputEventKey.new()
	k.physical_keycode = physical
	k.keycode = code
	k.pressed = true
	return remote.key_step(k)
