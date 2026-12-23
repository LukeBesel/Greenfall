extends GutTest
## The Profiles page (ui/profile_picker.gd): its boxes take typing at once, close with one Esc and give
## the focus back, and the page never grows past the screen.

var _page: ProfilePicker
var _was_pad: bool


func before_each() -> void:
	_was_pad = Settings.last_input_pad
	Settings.last_input_pad = false
	for n: int in range(1, SaveManager.PROFILES + 1):
		ProfileSlots.dev_summaries[n] = ProfileSlots.summary_from({"name": "Name %d" % n, "worlds": [{"name": "Verdance", "slot": 0}]},
			{"stats": {"time_played": 600.0}}, n)
	_page = ProfilePicker.new()
	add_child_autofree(_page)
	_page.open_picker()
	await wait_process_frames(3)


func after_each() -> void:
	ProfileSlots.dev_summaries = {}
	Settings.last_input_pad = _was_pad


func _key(code: Key, letter: String = "") -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.unicode = letter.unicode_at(0) if letter != "" and down else 0
		e.pressed = down
		Input.parse_input_event(e)
		await wait_process_frames(2)


func test_a_name_can_be_typed_at_once_and_one_esc_closes() -> void:
	for box: String in ["_ask_name", "_rename"]:
		_page.call(box, 2)
		await wait_process_frames(3)
		var field := _page._dialog.find_children("*", "LineEdit", true, false)[0] as LineEdit
		assert_true(field.has_focus(), box)
		await _key(KEY_M, "m")
		assert_eq(field.text, "m", "%s: typing replaces the old name, no Enter first" % box)
		await _key(KEY_ESCAPE)
		assert_null(_page._dialog, "%s: one Esc closes it" % box)
		assert_true(_page.visible, "and only it")
		await wait_process_frames(2)
		assert_true(_page.is_ancestor_of(get_viewport().gui_get_focus_owner()), "the focus is back on the page")


func test_an_empty_name_cannot_be_saved() -> void:
	_page._rename(2)
	await wait_process_frames(3)
	var field := _page._dialog.find_children("*", "LineEdit", true, false)[0] as LineEdit
	field.text = "  "
	field.text_changed.emit(field.text)
	field.text_submitted.emit(field.text)
	assert_not_null(_page._dialog, "the box waits for a name")
	assert_true((_page._dialog.find_children("*", "Button", true, false)[1] as Button).disabled)


func test_the_page_fits_a_low_screen_and_shows_the_focused_card() -> void:
	_page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_page.size = Vector2(853, 480)
	await wait_process_frames(4)
	assert_lte(_page._page.size.y, 480.0)
	assert_lte(_page._page.size.x, 853.0)
	(_page._grid[2][0] as Button).grab_focus()
	await wait_process_frames(3)
	var card: Control = _page._list.get_child(2)
	assert_true(_page._scroll.get_global_rect().grow(1.0).encloses(card.get_global_rect()), "the third card is all in view")
	(_page._grid[0][0] as Button).grab_focus()
	await wait_process_frames(3)
	card = _page._list.get_child(0)
	assert_true(_page._scroll.get_global_rect().grow(1.0).encloses(card.get_global_rect()), "the first card again, with its name")
