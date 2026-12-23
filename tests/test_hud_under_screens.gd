extends GutTest
## A full screen has the picture to itself: the HUD, the compass and the message bar go under it and
## come back when the last one closes, in whatever order the screens open and close.

class Screen extends CanvasLayer:
	var is_open: bool = false

	func open() -> void:
		is_open = true
		EventBus.ui_modal_changed.emit(true)

	func close() -> void:
		is_open = false
		EventBus.ui_modal_changed.emit(false)


var hud: HUD
var way: Waypoint
var mark: CanvasLayer


func before_each() -> void:
	hud = HUD.new()
	add_child_autofree(hud)
	way = Waypoint.new()
	add_child_autofree(way)
	for c: Node in way.get_children():
		if c is CanvasLayer:
			mark = c


func after_each() -> void:
	get_tree().paused = false


func _screen() -> Screen:
	var s := Screen.new()
	s.layer = 31
	add_child_autofree(s)
	return s


func _up() -> bool:
	assert_eq(mark.visible, not hud.covered(), "the compass goes and comes with the HUD")
	return not hud.covered()


func test_one_screen_hides_everything_and_gives_it_back_at_once() -> void:
	var s := _screen()
	assert_true(_up())
	s.open()
	assert_false(_up())
	s.close()
	assert_true(_up(), "in the same frame")


func test_a_screen_over_a_screen_keeps_the_hud_away() -> void:
	var below := _screen()
	var over := _screen()
	below.open()
	over.open()
	over.close()
	assert_false(_up(), "the first one is still open")
	below.close()
	assert_true(_up())


func test_a_screen_that_opens_before_the_last_one_closes() -> void:
	var first := _screen()
	var next := _screen()
	first.open()
	next.open()
	first.close()
	assert_false(_up())
	next.close()
	assert_true(_up())


func test_a_screen_that_goes_without_a_word_gives_the_hud_back() -> void:
	var below := _screen()
	var over := _screen()
	below.open()
	over.open()
	over.close()
	below.is_open = false
	await wait_process_frames(2)
	assert_true(_up())
	below.open()
	over.open()
	over.close()
	below.free()
	await wait_process_frames(2)
	assert_true(_up())


func test_the_real_pause_menu_and_keepsakes() -> void:
	var pause := PauseMenu.new()
	add_child_autofree(pause)
	await wait_process_frames(1)
	pause.open_menu()
	assert_false(_up())
	assert_false(hud.visible, "and its layer is off, so nothing shows through the glass")
	pause.call("_open_settings")
	assert_false(_up())
	(pause.get("_settings") as SettingsPanel).close_panel()
	assert_false(_up(), "back on the pause menu")
	pause.close_menu()
	assert_true(_up())
	assert_true(hud.visible)


func test_the_message_bar_keeps_off_the_robots_card() -> void:
	var view := Vector2(853, 480)
	var pill := Vector2(300, 96)
	var cards: Array[Dictionary] = [{"rect": Rect2(22, 170, 220, 215)}, {"rect": Rect2(190, 80, 470, 62)}]
	var at := Subtitles.clear_of_cards(view, Subtitles.radio_origin(view, pill), pill, cards)
	var box := Rect2(at, pill)
	assert_true(Rect2(Vector2.ZERO, view).encloses(box))
	for c: Dictionary in cards:
		assert_false(box.intersects(c["rect"]))
	var free := Subtitles.radio_origin(view, pill)
	assert_eq(Subtitles.clear_of_cards(view, free, pill, [] as Array[Dictionary]), free, "nothing in the way: it stays")


func test_the_numbers_fit_a_small_screen_or_scroll() -> void:
	var s := EndingStats.open(self)
	await wait_process_frames(2)
	for view: Vector2 in [Vector2(1280, 720), Vector2(853, 480), Vector2(853, 330)]:
		s._root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		s._root.size = view
		await wait_process_frames(3)
		var frame := Rect2(Vector2.ZERO, view)
		assert_true(frame.encloses(s._button.get_global_rect()), "Continue is on the screen at %s" % view)
		assert_true(frame.encloses(s._scroll.get_global_rect()), "the numbers are inside at %s" % view)
	assert_ne(s._scroll.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_DISABLED, "too low for all of it")
	var down := InputEventJoypadButton.new()
	down.button_index = JOY_BUTTON_DPAD_DOWN
	down.pressed = true
	s._input(down)
	assert_gt(s._scroll.scroll_vertical, 0, "the d-pad moves the page")
	assert_true(s._button.has_focus())
	s.free()


func test_a_long_name_and_reason_take_more_lines() -> void:
	var ld := ListDetail.new()
	ld.modules = true
	ld.bench = true
	ld.categories = [["a", "A"]]
	var why := "Noch 12 Hexfelder rund um den Landehof säubern und danach die Werkbank ausbauen"
	ld.provider = func() -> Array: return [
		{"id": "x", "cat": "a", "name": "Robot collecteur de ferraille longue distance", "state": "locked", "requires": why},
		{"id": "y", "cat": "a", "name": "Bot", "state": "ready", "price": {"cubes": 5}}]
	add_child_autofree(ld)
	ld.size = Vector2(620, 420)
	await wait_process_frames(5)
	var row: Button = ld._rows["x"]
	var name_: Label = (row.get_meta("parts") as Array)[1]
	var sub: Label = row.get_meta("sub")
	assert_true(sub.visible)
	assert_eq(sub.text, why)
	assert_eq(sub.get_visible_line_count(), sub.get_line_count(), "the whole reason")
	assert_eq(name_.get_visible_line_count(), name_.get_line_count(), "the whole name")
	assert_true(row.get_global_rect().encloses(sub.get_global_rect()), "inside its row")
	assert_almost_eq((ld._rows["y"] as Button).size.y, ListDetail.ROW_H, 0.5, "a short row stays as it was")


func test_a_list_with_tall_rows_opens_on_its_chosen_row() -> void:
	var ld := ListDetail.new()
	ld.modules = true
	ld.bench = true
	ld.categories = [["a", "A"]]
	var why := "Noch 12 Hexfelder rund um den Landehof säubern und danach die Werkbank ausbauen"
	ld.provider = func() -> Array: return range(9).map(func(i: int) -> Dictionary:
		return {"id": "r%d" % i, "cat": "a", "name": "Bot", "state": "locked", "requires": why})
	add_child_autofree(ld)
	ld.size = Vector2(620, 420)
	ld.first_button().grab_focus()
	await wait_seconds(0.8)
	var sc := ld._list.get_parent() as ScrollContainer
	gut.p("scroll %d of %d, chosen %s" % [sc.scroll_vertical, int(ld._list.size.y), ld._sel])
	assert_true(sc.get_global_rect().grow(1.0).encloses((ld._rows[ld._sel] as Button).get_global_rect()), "the chosen row is in view")
