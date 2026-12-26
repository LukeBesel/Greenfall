extends GutTest
## The HUD draws a part again when it changes, not in every picture (measured with --script-cost).


func _count(item: CanvasItem) -> Array[int]:
	var n: Array[int] = [0]
	item.draw.connect(func() -> void: n[0] += 1)
	return n


func test_the_hotbar_is_drawn_again_when_it_changes() -> void:
	var bar := Hotbar.new()
	bar.size = Vector2(600, 130)
	add_child_autofree(bar)
	bar._process(0.001)
	await wait_process_frames(3)
	var before: Array = bar._draws()
	bar._hopper += 0.2
	assert_ne(bar._draws(), before, "the chest")
	before = bar._draws()
	bar.ground_status = "HEX  40% CLEAN"
	assert_ne(bar._draws(), before, "the ground under him")
	before = bar._draws()
	bar._shown_level += 1
	assert_ne(bar._draws(), before, "the level")
	bar._process(0.0)  # Commit the changes, then check a quiet tick before the periodic redraw.
	bar._drawn_s = 0.01
	bar._process(0.0)
	assert_eq(bar._drawn_s, 0.01, "the same display stays cached")
	bar.ground_status = "HEX  50% CLEAN"
	bar._process(0.0)
	assert_eq(bar._drawn_s, 0.0, "new ground text triggers a redraw")


func test_a_guide_strip_that_shows_the_same_is_not_drawn_again() -> void:
	var w := Waypoint.new()
	add_child_autofree(w)
	w.set_process(false)
	var layer := CanvasLayer.new()
	add_child_autofree(layer)
	for k: String in ["_nav", "_route", "_home"]:
		if w.get(k) == null:
			var c: Control = Waypoint.Badge.Navigator.new() if k == "_nav" else Control.new()
			layer.add_child(c)
			w.set(k, c)
	w._put_up(w._home, ["100 m"])
	w._show_marks()
	assert_true(w._home.visible)
	assert_false(w._nav.visible)
	await wait_process_frames(2)
	var drawn := _count(w._home)
	for i: int in 5:
		w._up.clear()
		w._put_up(w._home, ["100 m"])
		w._show_marks()
		await wait_process_frames(1)
	assert_eq(drawn[0], 0)
	w._put_up(w._home, ["99 m"])
	await wait_process_frames(2)
	assert_eq(drawn[0], 1)
	w._up.clear()
	w._show_marks()
	assert_false(w._home.visible, "not in use: gone")


func test_a_label_colour_is_set_once() -> void:
	var l := Label.new()
	l.text = "2/5"
	add_child_autofree(l)
	var hud: GDScript = load("res://ui/event_hud.gd")
	hud._ink(l, Color.RED)
	await wait_process_frames(2)
	var drawn := _count(l)
	hud._ink(l, Color.RED)
	await wait_process_frames(2)
	assert_eq(drawn[0], 0)
	hud._ink(l, Color.BLUE)
	await wait_process_frames(2)
	assert_eq(drawn[0], 1)
	assert_eq(l.get_theme_color("font_color"), Color.BLUE)
