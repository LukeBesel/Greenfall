extends GutTest
## The screens' sounds in general (ui/ui_sounds.gd): one node hook gives buttons, tabs, switches, sliders and
## popups their sound, never on top of a control's own.

const NAMES: Array[String] = ["ui_press", "ui_focus", "ui_tab", "ui_open", "ui_close", "ui_slider", "ui_toggle_on", "ui_toggle_off",
	"ui_page", "ui_new", "ui_refused", "ui_buy", "ui_equip", "ui_map_open", "ui_map_close", "ui_place"]

var _made: UISounds
var _box: VBoxContainer
var _ear: Ear
var _log_was: Node


## Stands in for audio/sound_log.gd. Asking the players instead missed ui_focus, 82 ms long, whenever one
## frame took longer than that on a busy computer.
class Ear extends Node:
	var got: Array[String] = []

	func played(sound: String, _bus: String, _db: float, _len: float, _variant: String = "", _pitch: float = 1.0) -> void:
		got.append(sound)

	func dropped(_sound: String) -> void:
		pass


func before_each() -> void:
	_hush()
	_ear = Ear.new()
	_log_was = Audio.sound_log
	Audio.sound_log = _ear
	if UISounds.node == null:  # the game may have started it already
		_made = UISounds.new()
		add_child(_made)
	UISounds.node._slider_ms = -1000
	_box = VBoxContainer.new()
	add_child(_box)


func after_each() -> void:
	get_tree().paused = false
	Input.action_release("ui_down")
	_box.free()
	Audio.sound_log = _log_was
	_ear.free()
	if _made:
		_made.free()
		_made = null
	_hush()


func _hush() -> void:
	for p: AudioStreamPlayer in Audio._players:
		p.stop()


## The names of the sounds Audio started since the last look, of those above and `also`.
func _heard(also: Array[String] = []) -> Array[String]:
	await wait_process_frames(1)
	var out: Array[String] = []
	for s: String in _ear.got:
		if s in NAMES + also:
			out.append(s)
	_ear.got.clear()
	_hush()
	return out


func _button() -> Button:
	var b := Button.new()
	b.text = "x"
	_box.add_child(b)
	return b


func test_every_sound_is_there_on_the_interface_bus() -> void:
	for s: String in NAMES:
		assert_true(AreaSounds.has(s), s)
		for stream: AudioStream in AreaSounds.streams(s):
			assert_lt(stream.get_length(), 1.0, "%s is short" % s)
		assert_eq(SoundCfg.bus_of(s), "UI", "%s follows the Interface slider" % s)
		# Audio's game clock stands in a pause: with a gap a sound would play once and never again there.
		assert_eq(SoundCfg.min_gap(s), 0.0, "%s has no gap in game seconds" % s)


func test_a_button_is_heard_once() -> void:
	var b := _button()
	b.pressed.emit()
	assert_eq(await _heard(), ["ui_press"] as Array[String])
	_box.remove_child(b)  # it moves: still one sound
	_box.add_child(b)
	b.pressed.emit()
	assert_eq(await _heard(), ["ui_press"] as Array[String])


func test_a_buttons_own_sound_stays_alone() -> void:
	var before := Button.new()
	before.pressed.connect(func() -> void: Audio.play("ui_buy"))
	_box.add_child(before)
	before.pressed.emit()
	assert_eq(await _heard(), ["ui_buy"] as Array[String], "a handler connected before")
	var after := _button()
	after.pressed.connect(func() -> void: Audio.play("whoosh"))
	after.pressed.emit()
	assert_eq(await _heard(["whoosh"]), ["whoosh"] as Array[String], "a handler connected after")


func test_a_button_that_closes_its_screen_is_heard() -> void:
	var b := _button()
	b.pressed.connect(func() -> void: b.queue_free())
	b.pressed.emit()
	assert_eq(await _heard(), ["ui_press"] as Array[String])


func test_an_old_sound_does_not_silence_a_button() -> void:
	Audio.play("fanfare")
	await wait_seconds(0.2)
	_button().pressed.emit()
	assert_has(await _heard(), "ui_press")


func test_silent_on_it_or_above_it() -> void:
	var b := _button()
	b.set_meta("silent", true)
	b.pressed.emit()
	assert_eq(await _heard(), [] as Array[String])
	b.remove_meta("silent")
	_box.set_meta("silent", true)
	b.pressed.emit()
	assert_eq(await _heard(), [] as Array[String])


func test_focus_by_keys_only() -> void:
	var b := _button()
	var c := _button()
	b.grab_focus()
	assert_eq(await _heard(), [] as Array[String], "a screen that sets the focus is silent")
	Input.action_press("ui_down")
	c.grab_focus()
	assert_eq(await _heard(), ["ui_focus"] as Array[String])
	Input.action_release("ui_down")
	c.mouse_entered.emit()
	assert_eq(await _heard(), [] as Array[String], "the mouse over it is silent")


func test_switches_and_tab_rows() -> void:
	var sw := CheckButton.new()
	_box.add_child(sw)
	sw.button_pressed = true
	assert_eq(await _heard(), [] as Array[String], "a screen setting its switch is silent")
	sw.grab_focus()
	sw.button_pressed = false
	assert_eq(await _heard(), ["ui_toggle_off"] as Array[String])
	sw.button_pressed = true
	assert_eq(await _heard(), ["ui_toggle_on"] as Array[String])
	var group := ButtonGroup.new()
	var row: Array[Button] = [_button(), _button()]
	for b: Button in row:
		b.toggle_mode = true
		b.button_group = group
	row[0].button_pressed = true
	assert_eq(await _heard(), [] as Array[String])
	row[1].grab_focus()
	row[1].button_pressed = true
	assert_eq(await _heard(), ["ui_tab"] as Array[String], "one goes on, one goes off: one sound")


func test_tab_containers() -> void:
	var tabs := TabContainer.new()
	for i: int in 3:
		var page := Control.new()
		page.name = "Page%d" % i
		tabs.add_child(page)
	_box.add_child(tabs)
	assert_eq(await _heard(), [] as Array[String], "silent while it is built")
	tabs.current_tab = 2
	assert_eq(await _heard(), ["ui_tab"] as Array[String])


func test_a_slider_is_not_a_rattle() -> void:
	var s := HSlider.new()
	_box.add_child(s)
	s.value = 10.0
	assert_eq(await _heard(), [] as Array[String], "a screen setting its slider is silent")
	s.drag_started.emit()
	var plays: int = 0
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 1000:
		s.value = 20.0 + float(Time.get_ticks_msec() - t0) * 0.05
		plays += (await _heard()).size()
	assert_between(plays, 2, 12)
	s.drag_ended.emit(true)
	UISounds.node._slider_ms = -1000
	s.value = 5.0
	assert_eq(await _heard(), [] as Array[String], "let go")


func test_popups() -> void:
	var o := OptionButton.new()
	o.add_item("a")
	o.add_item("b")
	_box.add_child(o)
	o.show_popup()
	assert_eq(await _heard(), ["ui_open"] as Array[String])
	o.get_popup().hide()
	assert_eq(await _heard(), ["ui_close"] as Array[String])


func test_it_works_again_and_again_in_a_pause() -> void:
	var b := _button()
	get_tree().paused = true
	await wait_process_frames(2)
	for i: int in 3:
		b.pressed.emit()
		assert_eq(await _heard(), ["ui_press"] as Array[String], "press %d in the pause" % i)


func test_other_nodes_are_left_alone() -> void:
	var l := Label.new()
	_box.add_child(l)
	var n := Node3D.new()
	_box.add_child(n)
	assert_false(l.has_meta(UISounds.HOOKED) or n.has_meta(UISounds.HOOKED))
