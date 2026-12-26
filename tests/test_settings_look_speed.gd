extends GutTest
## "Look speed" on the first page of Settings, and the two speeds on the Controls page. The row went
## from x0.3 to x2.3 on a controller whose stick only takes x0.5 to x2.0, it kept the mouse's number
## when a controller was picked up, and the Controls page kept the number from before.

const KEPT: Array[String] = ["mouse_sensitivity", "stick_sensitivity", "last_input_pad", "no_write", "settings_path", "unsaved"]
const MOUSE: float = 0.0035  # x1.0

var _was: Dictionary = {}
var _sp: SettingsPanel


func before_each() -> void:
	for key: String in KEPT:
		_was[key] = Settings.get(key)
	Settings.no_write = true
	Settings.mouse_sensitivity = MOUSE
	Settings.stick_sensitivity = 1.5


func after_each() -> void:
	for key: String in KEPT:
		Settings.set(key, _was[key])


func _open(pad: bool) -> void:
	Settings.last_input_pad = pad
	_sp = SettingsPanel.new()
	add_child_autofree(_sp)
	await wait_process_frames(2)
	_sp.open_panel()
	await wait_process_frames(2)


func _number(s: HSlider) -> String:
	return (s.get_parent().get_child(1) as Label).text


func _slider(tab: int, title: String) -> HSlider:
	for s: Node in _sp._pages[tab].find_children("*", "HSlider", true, false):
		var row: Node = s
		while not row is PanelContainer:
			row = row.get_parent()
		if (row.find_children("*", "Label", true, false)[0] as Label).text == title:
			return s as HSlider
	return null


func test_the_number_is_the_speed_the_stick_gets() -> void:
	await _open(true)
	var look := _slider(0, tr("Look speed"))
	assert_eq(_number(look), "x1.5")
	for to: float in [9.0, 0.0]:
		look.value = to  # as far as it goes
		assert_eq(_number(look), "x%.1f" % Settings.stick_sensitivity)
		assert_almost_eq(look.value, Settings.stick_sensitivity, 0.001)
	assert_almost_eq(Settings.mouse_sensitivity, MOUSE, 0.00001, "the mouse keeps its own")


func test_the_row_follows_the_device_while_settings_is_open() -> void:
	await _open(false)
	var look := _slider(0, tr("Look speed"))
	assert_eq(_number(look), "x1.0", "the mouse")
	Settings.last_input_pad = true
	Settings.input_device_changed.emit(true)
	assert_eq(_number(look), "x1.5", "the stick")
	assert_almost_eq(Settings.stick_sensitivity, 1.5, 0.001, "showing it changes nothing")
	look.value += 0.1
	assert_almost_eq(Settings.stick_sensitivity, 1.6, 0.001, "one step from its own speed")
	Settings.last_input_pad = false
	Settings.input_device_changed.emit(false)
	assert_eq(_number(look), "x1.0")
	assert_almost_eq(Settings.mouse_sensitivity, MOUSE, 0.00001)


func test_the_controls_page_shows_what_was_set_on_the_first(pad: bool = use_parameters([false, true])) -> void:
	await _open(pad)
	_slider(0, tr("Look speed")).value = 0.7
	_sp.select_tab(SettingsPanel.TABS.find("Controls"))
	await wait_process_frames(2)
	var own := _slider(3, tr("Stick look speed") if pad else tr("Mouse sensitivity"))
	assert_eq(_number(own), "x0.7")
	var had: float = Settings.stick_sensitivity if pad else Settings.mouse_sensitivity
	own.value += own.step
	assert_almost_eq(Settings.stick_sensitivity if pad else Settings.mouse_sensitivity, had + own.step, own.step * 0.6, "one step on from there")


func test_the_fastest_mouse_setting_survives_a_restart() -> void:
	await _open(false)
	var path := "user://test_mouse_speed_%d.cfg" % OS.get_process_id()
	SafeCfg.remove(path)
	Settings.settings_path = path
	var look := _slider(0, tr("Look speed"))
	look.value = look.max_value
	var speed := Settings.mouse_sensitivity
	assert_almost_eq(speed, MOUSE * 2.3, 0.000000001)
	assert_true(FileAccess.file_exists(path))
	Settings.mouse_sensitivity = MOUSE
	Settings.load_settings()
	assert_almost_eq(Settings.mouse_sensitivity, speed, 0.000000001, "compare raw speed before rounding the label")
	SafeCfg.remove(path)
