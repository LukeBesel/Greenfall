extends GutTest
## A damaged save is kept as slot_0.save.broken and the player is told so. If the game that started
## then ended before its first save, the profile looked empty: PLAY and "New profile" took a name and
## erased the kept file without a word.

const WARNING: String = "Everything in this profile will be erased. The other profiles stay as they are."

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet.get("name", "Verdance"), Settings.last_input_pad]
	SaveManager.set_process(false)  # no autosave while a test waits for frames
	SaveManager.dev_dir = "wave_kept_test"
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.profile = CradleMode.default_profile()
	ProfileSlots.dev_summaries = {}
	Settings.last_input_pad = false
	assert_true(ProfilePicker.start_new_game("Mika"))  # only its profile file is written so far


func after_each() -> void:
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	Economy.planet["name"] = _keep[7]
	Settings.last_input_pad = _keep[8]
	GameState.from_dict(_before)
	SaveManager.set_process(true)


## Puts a file beside the empty slot of profile 1 and returns its bytes.
func _put(ext: String) -> PackedByteArray:
	var bytes := ("a game somebody may still want back " + ext).to_utf8_buffer()
	var f := FileAccess.open(SaveManager.slot_path() + ext, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	return bytes


func _bytes(ext: String) -> PackedByteArray:
	var path := SaveManager.slot_path() + ext
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


func _picker() -> ProfilePicker:
	var picker := ProfilePicker.new()
	add_child_autofree(picker)
	picker.open_picker()
	watch_signals(picker)
	return picker


func _name_box(picker: ProfilePicker) -> LineEdit:
	return picker._dialog.find_child("PilotName", true, false) as LineEdit if picker._dialog else null


## The button with this text in the open question, or null.
func _answer(picker: ProfilePicker, text: String) -> Button:
	if picker._dialog:
		for b: Node in picker._dialog.find_children("*", "Button", true, false):
			if (b as Button).text == text:
				return b as Button
	return null


func _warned(picker: ProfilePicker) -> bool:
	return picker._dialog != null and picker._dialog.find_children("*", "Label", true, false).any(
		func(l: Label) -> bool: return l.text == tr(WARNING))


func test_a_kept_file_is_only_erased_after_a_yes() -> void:
	var kept := _put(SaveManager.BROKEN_EXT)
	assert_false(ProfileSlots.played(1), "the title shows PLAY")
	var picker := _picker()
	picker._new(1, true)
	assert_true(_warned(picker), "the player is asked first")
	assert_null(_name_box(picker), "before the name")
	assert_true(_bytes(SaveManager.BROKEN_EXT) == kept)
	var yes := _answer(picker, tr("Erase and start"))
	assert_not_null(yes)
	if yes == null:
		return
	yes.pressed.emit()
	assert_true(_bytes(SaveManager.BROKEN_EXT) == kept, "still there while the name is typed")
	assert_signal_not_emitted(picker, "go")
	var entry := _name_box(picker)
	assert_not_null(entry, "then the name, as before")
	if entry == null:
		return
	entry.text_submitted.emit(entry.text)
	assert_signal_emit_count(picker, "go", 1, "the new game starts")
	assert_false(FileAccess.file_exists(SaveManager.slot_path() + SaveManager.BROKEN_EXT), "now it is erased")


func test_cancel_keeps_the_file_and_goes_back_to_the_same_button() -> void:
	var kept := _put(SaveManager.BROKEN_EXT)
	var picker := _picker()
	await wait_process_frames(2)
	var add := (picker._grid[0] as Array)[0] as Button
	assert_eq(add.text, tr("New profile"))
	add.pressed.emit()
	assert_true(_warned(picker), "New profile asks too")
	var no := _answer(picker, tr("Cancel"))
	assert_not_null(no)
	if no == null:
		return
	no.pressed.emit()
	await wait_process_frames(3)
	assert_null(picker._dialog)
	assert_eq(get_viewport().gui_get_focus_owner(), add, "not Rename beside it")
	assert_true(_bytes(SaveManager.BROKEN_EXT) == kept)
	assert_signal_not_emitted(picker, "go")


func test_every_kind_of_kept_file_is_asked_about() -> void:
	var picker := _picker()
	for ext: String in [".broken.2", ".v8", ".other", ".other.2"]:
		var kept := _put(ext)
		picker._new(1, true)
		assert_true(_warned(picker), ext)
		assert_true(_bytes(ext) == kept, ext)
		picker._close_dialog()
		DirAccess.remove_absolute(SaveManager.slot_path() + ext)


func test_an_empty_profile_starts_without_a_question() -> void:
	var picker := _picker()
	picker._new(1, true)
	assert_not_null(_name_box(picker), "a name and nothing else")
	assert_false(_warned(picker))
	_put(SaveManager.BROKEN_EXT)
	assert_false(DirAccess.dir_exists_absolute(SaveManager.profile_dir(2)))
	picker._new(2, true)
	assert_not_null(_name_box(picker), "never used, and the kept file is another profile's")
	assert_false(_warned(picker))


## PLAY opens the page and the question at once: the focus must be in the question, on the safe answer.
func test_on_a_controller_the_question_has_the_focus() -> void:
	Settings.last_input_pad = true
	var kept := _put(SaveManager.BROKEN_EXT)
	var picker := _picker()
	picker._new(1, true)
	await wait_process_frames(3)
	assert_true(_warned(picker))
	var no := _answer(picker, tr("Cancel"))
	assert_not_null(no)
	assert_eq(get_viewport().gui_get_focus_owner(), no, "A at once erases nothing")
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_B
		e.pressed = down
		Input.parse_input_event(e)
		await wait_process_frames(2)
	assert_null(picker._dialog, "B closes it")
	assert_true(_bytes(SaveManager.BROKEN_EXT) == kept)
	assert_signal_not_emitted(picker, "go")
