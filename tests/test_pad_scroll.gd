extends GutTest
## The right stick scrolls a page of text (ui/pad_scroll.gd).


func test_the_right_stick_scrolls_a_page_without_buttons() -> void:
	var sc := ScrollContainer.new()
	sc.size = Vector2(200, 100)
	var page := ColorRect.new()
	page.custom_minimum_size = Vector2(100, 800)
	sc.add_child(page)
	add_child_autofree(sc)
	PadScroll.on(sc)
	await wait_physics_frames(3)
	var stick := sc.get_children().filter(func(n: Node) -> bool: return n is PadScroll)  # (find_children lists internal nodes too)
	assert_eq(sc.get_child_count(), 1, "the page stays the only child the container lays out")
	assert_eq(stick.size(), 0, "and the helper is internal")
	var pad := sc.get_children(true).filter(func(n: Node) -> bool: return n is PadScroll)[0] as PadScroll
	pad.scroll(0.1, 0.1)
	assert_eq(sc.scroll_vertical, 0, "a resting stick does nothing")
	pad.scroll(1.0, 0.1)
	assert_eq(sc.scroll_vertical, 90)
	pad.scroll(-1.0, 0.5)
	assert_eq(sc.scroll_vertical, 0)
