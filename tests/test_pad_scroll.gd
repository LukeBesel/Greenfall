extends GutTest
## The look stick scrolls a page of text (ui/pad_scroll.gd).

const KEPT: Array[String] = ["last_input_pad", "swap_sticks", "no_write"]

var _was: Dictionary = {}


func before_each() -> void:
	for key: String in KEPT:
		_was[key] = Settings.get(key)
	Settings.no_write = true


func after_each() -> void:
	for axis: JoyAxis in [JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_Y]:
		_push(axis, 0.0)
	for key: String in KEPT:
		Settings.set(key, _was[key])


func _page(to: Node, height: float) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size = Vector2(200, 100)
	var page := ColorRect.new()
	page.custom_minimum_size = Vector2(100, height)
	sc.add_child(page)
	to.add_child(sc)
	PadScroll.on(sc)
	return sc


func _push(axis: JoyAxis, value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## Holds the stick for about half a second: how long it was, by the game's own clock.
func _hold() -> float:
	var t: float = 0.0
	while t < 0.5:
		await get_tree().process_frame
		t += get_process_delta_time()
	return t


func test_the_right_stick_scrolls_a_page_without_buttons() -> void:
	var sc := _page(self, 800)
	autofree(sc)
	await wait_physics_frames(3)
	assert_eq(sc.get_child_count(), 1, "the page stays the only child the container lays out")
	var pad := sc.get_children(true).filter(func(n: Node) -> bool: return n is PadScroll)[0] as PadScroll
	pad.scroll(0.1, 0.1)
	assert_eq(sc.scroll_vertical, 0, "a resting stick does nothing")
	pad.scroll(1.0, 0.1)
	assert_eq(sc.scroll_vertical, 90)
	pad.scroll(-1.0, 0.5)
	assert_eq(sc.scroll_vertical, 0)


## "Swap sticks": the right stick walks the rows then, and the text beside them ran off with every step.
func test_the_stick_that_walks_the_rows_leaves_the_page_alone(swapped: bool = use_parameters([false, true])) -> void:
	Settings.last_input_pad = true
	Settings.swap_sticks = swapped
	var sc := _page(self, 3000)
	autofree(sc)
	await wait_physics_frames(3)
	var walks: JoyAxis = JOY_AXIS_RIGHT_Y if swapped else JOY_AXIS_LEFT_Y
	var looks: JoyAxis = JOY_AXIS_LEFT_Y if swapped else JOY_AXIS_RIGHT_Y
	_push(walks, 1.0)
	await _hold()
	assert_eq(sc.scroll_vertical, 0, "the stick that walks")
	_push(walks, 0.0)
	_push(looks, 1.0)
	await _hold()
	assert_gt(sc.scroll_vertical, 200, "the stick that looks")


## With the focus on a row beside it, UIFeel scrolled the same page a second time.
func test_a_page_beside_a_list_scrolls_at_one_speed() -> void:
	UITheme.get_theme()  # brings UIFeel
	Settings.last_input_pad = true
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child_autofree(layer)
	var screen := Control.new()
	layer.add_child(screen)
	var row := Button.new()
	row.text = "row"
	screen.add_child(row)
	var sc := _page(screen, 3000)
	sc.position.x = 200
	await wait_physics_frames(3)
	row.grab_focus()
	assert_not_null(UIFeel.get_feel())
	assert_eq(UIFeel.scroll_near(row), sc, "the page beside the row")
	_push(JOY_AXIS_RIGHT_Y, 1.0)
	var t: float = await _hold()
	assert_between(float(sc.scroll_vertical), PadScroll.SPEED * t * 0.5, PadScroll.SPEED * t * 1.5)
