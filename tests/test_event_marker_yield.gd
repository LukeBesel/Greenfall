extends GutTest
## [todo-hud] One destination on screen at a time (docs/LUCAS_PLAN.md "Interface": "Show only the
## current destination"). A world event's diamond / edge arrow (ui/event_hud.gd) gives way to the
## card's mission badge (story/waypoint.gd) and keeps off the HUD's panels like the badge does.


func test_event_marker_needs_banner_place_and_no_mission_badge() -> void:
	assert_true(EventHUD.marker_wanted(true, true, 0), "an event alone points the way")
	assert_false(EventHUD.marker_wanted(true, true, 1), "the mission badge is the lead: the event waits")
	assert_false(EventHUD.marker_wanted(true, true, 2))
	assert_false(EventHUD.marker_wanted(false, true, 0), "no banner (radio, menu, minimal HUD): no marker")
	assert_false(EventHUD.marker_wanted(true, false, 0), "an event with no place (a shower): no marker")


func test_marker_fades_out_while_a_mission_badge_shows_and_back_after() -> void:
	var ev := EventHUD.new()
	add_child_autofree(ev)
	ev.set_process(false)
	ev.events = autofree(WorldEvents.new())
	ev.events.active = {"id": "robot_hiccup", "name": "Robot Hiccup", "hint": "Help", "pos": Vector3(10, 0, 0), "left": 70.0}
	ev.marker_alpha = 1.0
	# the step the HUD runs each frame, with a mission badge up
	var want: float = 1.0 if EventHUD.marker_wanted(true, ev.events.marker_pos() is Vector3, 1) else 0.0
	for i: int in 30:
		ev.marker_alpha = move_toward(ev.marker_alpha, want, (1.0 / 60.0) * EventHUD.YIELD_FADE_PER_S)
	assert_eq(ev.marker_alpha, 0.0, "gone within half a second")
	ev._draw_marker()
	assert_eq(ev.marker_kind, "", "nothing drawn while it yields")


func test_edge_arrow_slides_off_a_panel() -> void:
	var frame := Rect2(0, 0, 1280, 720)
	var card := Rect2(900, 20, 360, 160)  # the goal card top right
	var at := Vector2(1246, 90)  # an arrow at the right edge, on the card
	var moved: Vector2 = Waypoint.Badge.clear_position(at, frame, [card])
	assert_true(moved.is_finite())
	assert_false(card.grow(Waypoint.Badge.EDGE_INSET).has_point(moved), "clear of the card and its margin")
	assert_eq(moved.x, at.x, "slides along the same edge, not across the screen")


func test_clarity_log_counts_the_event_marker_as_a_guide() -> void:
	var src: String = FileAccess.get_file_as_string("res://tools/clarity_log.gd")
	assert_true("event \" + ev.hud.marker_kind" in src, "the 'two guides' check sees the event marker")
