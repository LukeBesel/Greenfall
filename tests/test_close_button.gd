extends GutTest
## The one Close button (ui/close_button.gd): its key follows the device, and Juno's bar replaces it.


func after_each() -> void:
	JunoHub.inset = 0.0
	Settings.last_input_pad = false
	Settings.input_device_changed.emit(false)


func test_key_follows_the_device_and_keeps_clear_of_the_word() -> void:
	var b := CloseButton.new()
	add_child_autofree(b)
	for pad: bool in [false, true]:
		Settings.last_input_pad = pad
		Settings.input_device_changed.emit(pad)
		await get_tree().process_frame
		await get_tree().process_frame
		b.size = b.get_combined_minimum_size()
		assert_eq(b.glyph._spec, PromptGlyph.spec_for("ui_cancel", pad))
		var word: float = b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, CloseButton.PX).x
		assert_gte(b.glyph.position.x, CloseButton.PAD + word, "the key stands after the word")
		assert_lte(b.glyph.position.x + b.glyph.size.x, b.size.x, "and inside the button")
		assert_eq(b.size.y, CloseButton.HEIGHT)


func test_codex_leaves_closing_to_junos_bar() -> void:
	var book := CodexScreen.new()
	add_child_autofree(book)
	JunoHub.inset = 60.0
	book.open_screen("codex")
	await wait_physics_frames(4)
	assert_false(book._close_btn.visible)
	var at: Control = get_viewport().gui_get_focus_owner()
	assert_true(at != null and book.is_ancestor_of(at), "a tile has the focus")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	book._unhandled_input(esc)
	assert_false(book.is_open, "Esc and B still close it")
	JunoHub.inset = 0.0
	book.open_screen("codex")
	assert_true(book._close_btn.visible, "on its own it has its button")
	book.close_screen()
