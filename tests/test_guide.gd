extends GutTest
## [guide] One guide at a time (docs/ART_DIRECTION.md section 4): one beam, one ring, one trail.
## The faults these hold off were seen in rendered frames and clarity-log runs (docs/qa/GUIDANCE.md).


func _way(lead: bool) -> Waypoint:
	var w := Waypoint.new()
	add_child_autofree(w)
	w._lead_cache = 1 if lead else 0
	return w


func test_a_second_beam_waits_for_the_cards_beam() -> void:
	var other: Waypoint = _way(false)  # a far base's landmark beam comes into the tree first
	var card: Waypoint = _way(true)
	other.set_target(Vector3(10, 0, 0))
	assert_false(other.yields(), "alone, it draws")
	card.set_target(Vector3(-40, 0, 0))
	assert_true(other.yields(), "the card's beam has a place: the other waits")
	assert_false(card.yields(), "the card's beam never waits for another")
	card.set_target(null)
	assert_false(other.yields(), "the card points nowhere: the other may draw")


func test_two_other_beams_never_draw_together() -> void:
	var a: Waypoint = _way(false)
	var b: Waypoint = _way(false)
	a.set_target(Vector3(10, 0, 0))
	b.set_target(Vector3(20, 0, 0))
	assert_false(a.yields())
	assert_true(b.yields(), "the later one waits")


func test_a_freed_beam_leaves_the_list() -> void:
	var a := Waypoint.new()
	add_child(a)
	a.set_target(Vector3(10, 0, 0))
	var b: Waypoint = _way(false)
	b.set_target(Vector3(20, 0, 0))
	assert_true(b.yields())
	remove_child(a)
	a.free()
	assert_false(b.yields(), "nothing left to wait for")


func test_the_beam_shows_a_first_place_at_once() -> void:
	var w: Waypoint = _way(true)
	w.set_target(Vector3(10, 0, 0))
	assert_true(w._settle(0.016), "nothing was drawn: no wait")
	assert_eq(w._shown, Vector3(10, 0, 0))


func test_a_short_flip_does_not_move_the_beam() -> void:
	var w: Waypoint = _way(true)
	w.set_target(Vector3(10, 0, 0))
	w._settle(0.016)
	w._alpha = 1.0
	w.set_target(Vector3(-30, 0, 0))  # a bale pressed: the step's place flips for a moment
	assert_true(w._settle(0.2), "still drawing at the old place")
	w.set_target(Vector3(10, 0, 0))   # ... and flips back
	assert_true(w._settle(0.2))
	assert_eq(w._shown, Vector3(10, 0, 0), "the beam never left")


func test_a_new_place_is_reached_by_a_fade_not_a_slide() -> void:
	var w: Waypoint = _way(true)
	w.set_target(Vector3(10, 0, 0))
	w._settle(0.016)
	w._alpha = 1.0
	w.set_target(Vector3(-30, 0, 0))
	var t: float = 0.0
	while t < Waypoint.MOVE_HOLD_S + 0.1:
		w._settle(0.1)
		t += 0.1
	assert_false(w._settle(0.1), "the new place held: the old beam fades out")
	assert_eq(w._shown, Vector3(10, 0, 0), "it does not move while it is still drawn")
	w._alpha = 0.0
	assert_true(w._settle(0.1), "faded out: it comes up at the new place")
	assert_eq(w._shown, Vector3(-30, 0, 0))
	assert_eq(w._pos, Vector3.ZERO, "placed afresh (no glide from the old spot)")


func test_small_moves_of_the_same_place_follow_at_once() -> void:
	var w: Waypoint = _way(true)
	w.set_target(Vector3(10, 0, 0))
	w._settle(0.016)
	w._alpha = 1.0
	w.set_target(Vector3(10.8, 0, 0))  # the open-ground spot by the place, re-checked
	assert_true(w._settle(0.016))
	assert_eq(w._shown, Vector3(10.8, 0, 0))


func test_the_beam_fades_when_the_step_has_no_place_any_more() -> void:
	var w: Waypoint = _way(true)
	w.set_target(Vector3(10, 0, 0))
	w._settle(0.016)
	w._alpha = 1.0
	w.set_target(null)
	assert_true(w._settle(0.3), "held for a moment")
	assert_true(w._settle(0.4))
	assert_false(w._settle(0.4), "then it fades")
	w._alpha = 0.0
	assert_false(w._settle(0.1))
	assert_null(w._shown)


func test_the_amber_marker_stays_off_a_place_the_beam_marks() -> void:
	var ob := Objectives.new()
	ob.waypoint = Waypoint.new()
	assert_true(Tutorial.marker_yields({"pos": Vector3.ZERO, "kind": "bench"}, ob))
	assert_true(Tutorial.marker_yields({"pos": Vector3.ZERO, "kind": "pad"}, ob))
	assert_false(Tutorial.marker_yields({"pos": Vector3.ZERO, "kind": "bale"}, ob))
	assert_false(Tutorial.marker_yields({"pos": Vector3.ZERO, "kind": "bench"}, null), "no card's beam: the marker is the guide")
	ob.waypoint.free()
	ob.free()


func test_the_clarity_log_counts_every_guide_drawn() -> void:
	var a: Waypoint = _way(true)
	var m := TutorialMarker.new()
	add_child_autofree(m)
	assert_eq(ClarityLog.guides(get_tree()).size(), 0)
	a.visible = true
	a._alpha = 1.0
	assert_eq(Array(ClarityLog.guides(get_tree())), ["beam"])
	m._alpha = 1.0
	assert_eq(Array(ClarityLog.guides(get_tree())), ["beam", "marker"], "two at once: the log's FAULT(two)")
