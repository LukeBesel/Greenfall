extends GutTest
## A real stick sends a stream of motion events for one push (0.1, 0.3, 0.6, 0.9, 1.0, 0.98, ...).
## An event's own is_action_pressed() says yes to each of them past the dead zone. Every list, picker
## and map must take one push as one step.

const PUSH: Array[float] = [0.08, 0.22, 0.41, 0.63, 0.82, 0.94, 1.0, 0.98, 1.0, 0.97]
const BACK: Array[float] = [0.7, 0.35, 0.12, 0.03, 0.0]


func after_each() -> void:
	_send(JOY_AXIS_LEFT_X, 0.0)
	_send(JOY_AXIS_LEFT_Y, 0.0)
	get_tree().paused = false


func _send(axis: JoyAxis, v: float) -> void:
	var m := InputEventJoypadMotion.new()
	m.axis = axis
	m.axis_value = v
	Input.parse_input_event(m)
	Input.flush_buffered_events()


## One push and let go, one event a frame, well under the first repeat (0.35 s).
func _push(axis: JoyAxis, dir: float) -> void:
	for v: float in PUSH:
		_send(axis, v * dir)
		await get_tree().process_frame
	for v: float in BACK:
		_send(axis, v * dir)
		await get_tree().process_frame


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func test_a_settings_picker_steps_once() -> void:
	var sp := SettingsPanel.new()
	add_child_autofree(sp)
	await get_tree().process_frame
	var box := VBoxContainer.new()
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child_autofree(layer)
	layer.add_child(box)
	var got: Array[int] = []
	var was := Settings.no_write
	Settings.no_write = true
	sp._cycler(box, "Test", ["a", "b", "c", "d", "e"], 0, func(i: int) -> void: got.append(i))
	var b: Button = box.find_children("*", "Button", true, false)[0]
	b.grab_focus()
	await _push(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(got, [1] as Array[int], "right once: the next value")
	await _push(JOY_AXIS_LEFT_X, -1.0)
	assert_eq(got, [1, 0] as Array[int], "left once: back")
	Settings.no_write = was


func test_a_photo_picker_steps_once() -> void:
	var pm := PhotoMode.new()
	add_child_autofree(pm)
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child_autofree(layer)
	var pp := PhotoPanel.new()
	pp.owner_mode = pm
	layer.add_child(pp)
	await get_tree().process_frame
	var s: VBoxContainer = pp.section("Test")
	pm.values["test"] = 0
	pp.cycler(s, "Test", "test", ["a", "b", "c", "d", "e"])
	await get_tree().process_frame
	(pp._rows["test"]["ctl"] as Button).grab_focus()
	await _push(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(int(pm.values["test"]), 1, "right once: the next value")


func test_a_bench_list_turns_one_category() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child_autofree(layer)
	var box := VBoxContainer.new()
	layer.add_child(box)
	var ld := StepList.new()
	box.add_child(ld)
	await get_tree().process_frame
	ld._rebuild_rows([{"id": "a", "name": "A"}])
	var row: Button = ld._rows["a"] if ld._rows is Dictionary else ld._list.get_child(0)
	row.grab_focus()
	await _push(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(ld.turned, [1] as Array[int], "right once: the next category")


class StepList extends ListDetail:
	var turned: Array[int] = []
	func next_category(step: int) -> bool:
		turned.append(step)
		return true


func test_the_planet_map_goes_to_the_next_planet() -> void:
	var sm := StepMap.new()
	add_child_autofree(sm)
	sm.is_open = true
	sm._locked = false
	sm._handing_over = false
	await _push(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(sm.steps, [1] as Array[int], "right once: the next planet")
	sm.is_open = false


class StepMap extends SystemMap:
	var steps: Array[int] = []
	func _ready() -> void:
		pass
	func _process(_d: float) -> void:
		pass
	func _cycle(step: int) -> void:
		steps.append(step)


## Held, with the trembling of a thumb on it: the list goes on at the repeat's own pace.
func test_a_trembling_hold_does_not_race_down_a_list() -> void:
	UITheme.get_theme()
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child_autofree(layer)
	var box := VBoxContainer.new()
	layer.add_child(box)
	var bs: Array[Button] = []
	for i: int in 60:
		var b := Button.new()
		b.text = str(i)
		box.add_child(b)
		bs.append(b)
	await get_tree().process_frame
	bs[0].grab_focus()
	var t0 := Time.get_ticks_msec()
	var n: int = 0
	while Time.get_ticks_msec() - t0 < 1000:
		_send(JOY_AXIS_LEFT_Y, 1.0 if n % 2 == 0 else 0.93)
		n += 1
		await get_tree().process_frame
	var at: int = bs.find(_focus())
	gut.p("%d events, row %d after 1 s" % [n, at])
	assert_between(at, 3, 10, "one step, then one every %.2f s" % MenuNav.REPEAT)
