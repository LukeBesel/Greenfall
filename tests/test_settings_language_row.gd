extends GutTest
## The Language row of Settings on keys or a controller. Each step builds the page again in the new
## language, and the focus then stood on "Quality preset": the next step to the right changed the
## graphics instead of the language.

const KEPT: Array[String] = ["language", "quality", "quality_auto", "quality_probe_done", "quality_asked", "no_write"]

var _was: Dictionary = {}
var _sp: SettingsPanel


func before_each() -> void:
	for key: String in KEPT:
		_was[key] = Settings.get(key)
	Settings.no_write = true
	Settings.language = "en"
	Settings.apply_language()
	_sp = SettingsPanel.new()
	add_child_autofree(_sp)
	await wait_process_frames(2)
	_sp.open_panel()
	await wait_process_frames(2)


func after_each() -> void:
	for key: String in KEPT:
		Settings.set(key, _was[key])
	Settings.apply_language()


func _press(btn: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = btn
		e.pressed = down
		Input.parse_input_event(e)
		await wait_process_frames(3)


## The name at the left of the row a control stands in.
func _row_name(c: Control) -> String:
	var row: Node = c
	while row != null and not row is PanelContainer:
		row = row.get_parent()
	return (row.find_children("*", "Label", true, false)[0] as Label).text if row else "no row"


func _language_button() -> Button:
	for c: Node in _sp._pages[_sp._tab].find_children("*", "Button", true, false):
		if c.has_meta("row_ctl") and _row_name(c as Control) == tr("Language"):
			return c as Button
	return null


func test_the_focus_stays_on_the_language_row(tab: int = use_parameters([0, 4])) -> void:
	if tab > 0:
		_sp.select_tab(tab)
		await wait_process_frames(2)
	var codes: Array = SettingsPanel.picker_languages().map(func(l: Array) -> String: return str(l[0]))
	var at := codes.find("en")
	var quality := Settings.quality
	_language_button().grab_focus()
	for step: int in [1, 2]:
		await _press(JOY_BUTTON_DPAD_RIGHT)
		assert_eq(Settings.language, codes[(at + step) % codes.size()], "step %d changes the language" % step)
		assert_eq(Settings.quality, quality, "and leaves the graphics alone")
		var on := get_viewport().gui_get_focus_owner()
		assert_not_null(on)
		if on:
			assert_eq(_row_name(on), tr("Language"), "the focus is on the same row")
	await _press(JOY_BUTTON_DPAD_LEFT)
	assert_eq(Settings.language, codes[(at + 1) % codes.size()], "one step back")
	assert_eq(Settings.quality, quality)
