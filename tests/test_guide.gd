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
	assert_true(w._settle(Waypoint.MOVE_HOLD_S * 0.5), "still drawing at the old place")
	w.set_target(Vector3(10, 0, 0))   # ... and flips back
	assert_true(w._settle(Waypoint.MOVE_HOLD_S * 0.5))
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
	assert_true(w._settle(Waypoint.MOVE_HOLD_S * 0.5), "held for a moment")
	assert_false(w._settle(Waypoint.MOVE_HOLD_S), "then it fades")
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
	a._trail_alpha = 0.0
	assert_eq(Array(ClarityLog.guides(get_tree())), ["beam"])
	m._alpha = 1.0
	assert_eq(Array(ClarityLog.guides(get_tree())), ["beam", "marker"], "two at once: the log's FAULT(two)")
	a._trail_alpha = 1.0
	assert_eq(Array(ClarityLog.guides(get_tree())), ["beam + trail", "marker"], "the trail is part of the beam, not a second guide")


func test_the_trail_runs_for_a_new_place_then_rests() -> void:
	var w: Waypoint = _way(true)
	w.set_target(Vector3(10, 0, 0))
	w._settle(0.016)
	assert_almost_eq(w._trail_t, Waypoint.TRAIL_SHOW_S, 0.001, "a new place: arrows")
	var at := Vector3.ZERO
	var t: float = 0.0
	var on: bool = true
	while t < Waypoint.TRAIL_SHOW_S + 1.0:  # Lumi walks off somewhere else
		at += Vector3(0, 0, 0.5)
		on = w._trail_wanted(at, 0.25)
		t += 0.25
	assert_false(on, "the arrows do not follow a player who wanders off")


func test_the_trail_comes_back_when_lumi_stands_still() -> void:
	var w: Waypoint = _way(true)
	w._lumi_last = Vector3(3, 0, 0)
	var on: bool = false
	var t: float = 0.0
	while t < Waypoint.TRAIL_STILL_S + 0.5:
		on = w._trail_wanted(Vector3(3, 0, 0), 0.25)
		t += 0.25
	assert_true(on, "standing still: he may be looking for the way")


func test_no_trail_back_to_a_place_the_player_knows() -> void:
	var w: Waypoint = _way(true)
	w._trail_for(Vector3(10, 0, 0))   # the bin, the first time
	w._trail_t = 0.0
	w._t += 30.0
	w._trail_for(Vector3(-30, 0, 0))  # the hex
	w._trail_t = 0.0
	w._t += 30.0
	w._trail_for(Vector3(10.5, 0, 0)) # the bin again, for the next bale
	assert_eq(w._trail_t, 0.0, "no arrows for the tenth trip to the bin")
	w._t += Waypoint.TRAIL_KNOWN_S + 1.0
	w._trail_for(Vector3(10, 0, 0))
	assert_almost_eq(w._trail_t, Waypoint.TRAIL_SHOW_S, 0.001, "long ago: arrows again")


func test_a_flickering_ask_keeps_the_beam_steady() -> void:
	var w: Waypoint = _way(true)
	w.set_target(Vector3(10, 0, 0))
	w._settle(0.016)
	w._alpha = 1.0
	for i: int in 40:  # a hex beam that comes and goes with the camera, four times a second
		w.set_target(null if i % 2 == 0 else Vector3(10, 0, 0))
		assert_true(w._settle(0.25), "drawn all the while")
	assert_eq(w._shown, Vector3(10, 0, 0))


func test_a_flickering_ask_never_pins_the_beam_on_an_old_place() -> void:
	# seen in a clarity run: the beam stood 19 m from the card's place while the ask flickered
	var w: Waypoint = _way(true)
	w.set_target(Vector3(10, 0, 0))
	w._settle(0.016)
	w._alpha = 1.0
	var draws: bool = true
	for i: int in 6:
		w.set_target(null if i % 2 == 0 else Vector3(-30, 0, 0))
		draws = w._settle(0.25)
	assert_false(draws, "the old place is not asked for any more: it fades")
	w._alpha = 0.0
	w.set_target(Vector3(-30, 0, 0))
	assert_true(w._settle(0.25))
	assert_eq(w._shown, Vector3(-30, 0, 0), "and comes up at the place asked now")


func test_no_trail_is_drawn_onto_the_spot_lumi_stands_on() -> void:
	# "target vector can't be zero" in _update_trail: the trail's start and end at the same point
	assert_false(Waypoint.trail_has_way(0.0))
	assert_false(Waypoint.trail_has_way(0.0005))
	assert_true(Waypoint.trail_has_way(Waypoint.TRAIL_START_M + 1.0))
	var w: Waypoint = _way(true)
	var lumi := Patch.new()
	add_child_autofree(lumi)
	lumi.global_position = Vector3(5, 0, 5)
	w._update_trail(lumi, Vector3(5, 0, 5))
	pass_test("the call returns before any direction is made (the headless renderer keeps no instance colours to read back)")


func test_the_beam_has_left_an_old_place_inside_the_audits_settle_time() -> void:
	# tools/beam_audit.gd judges 0.9 s after a change; the card refreshes every 0.25 s
	assert_lt(Objectives.REFRESH_S + Waypoint.MOVE_HOLD_S + 1.0 / Waypoint.FADE_OUT_PER_S, 0.8)


func test_the_nudge_brings_the_resting_trail_back() -> void:
	var w: Waypoint = _way(true)
	w._trail_t = 0.0
	w.pulse()
	assert_almost_eq(w._trail_t, Waypoint.TRAIL_SHOW_S, 0.001)


func test_the_edge_arrow_reads_at_a_glance() -> void:
	# 960x540 is 0.75 of the design size: 28 px or more on that screen
	assert_gte((EdgeArrow.SIZE + EdgeArrow.BACK) * 0.75, 28.0, "long enough")
	assert_gte(EdgeArrow.HALF_W * 2.0 * 0.75, 24.0, "wide enough")
	assert_gte(Waypoint.EDGE_INSET, EdgeArrow.SIZE + EdgeArrow.RIM, "whole on screen at the edge")
	var o: PackedVector2Array = EdgeArrow.outline()
	assert_eq(o.size(), 4)
	assert_gt(EdgeArrow.outline(EdgeArrow.RIM)[0].x, o[0].x, "the dark rim stands outside the shape")


func test_the_edge_arrow_swells_once_and_then_stays_still() -> void:
	assert_eq(EdgeArrow.swell(0.0), 0.0)
	assert_almost_eq(EdgeArrow.swell(EdgeArrow.PULSE_S * 0.5), 1.0, 0.001)
	assert_eq(EdgeArrow.swell(EdgeArrow.PULSE_S), 0.0)
	assert_eq(EdgeArrow.swell(30.0), 0.0, "no pulsing on")
	assert_eq(EdgeArrow.swell(EdgeArrow.PULSE_S * 0.5, true), 0.0, "reduced motion: none")


func test_only_a_far_bases_step_line_stays_on_the_card() -> void:
	assert_false(ObjectiveCard.why_stays(null, {"key": "hubs_woken"}))
	var ob := Objectives.new()
	assert_false(ObjectiveCard.why_stays(ob, {"key": "cubes_cashed", "desc": "a reason"}), "a reason folds away as before")
	assert_false(ObjectiveCard.why_stays(ob, {"key": "hubs_woken"}), "not at a far base: nothing to keep")
	ob.free()


func test_a_checklist_lines_key_becomes_a_chip_under_the_title() -> void:
	assert_eq(ObjectiveCard.key_of("Fix the workbench  [color=#ffb347]E[/color]"), "E")
	assert_eq(ObjectiveCard.key_of("Empty your chest into the trash bin"), "")
	assert_eq(ObjectiveCard.split_key("Fix the workbench E", "E"), ["Fix the workbench", "E"] as Array[String])
	assert_eq(ObjectiveCard.split_key("Pick up trash: hold LMB", "LMB"), ["Pick up trash: hold", "LMB"] as Array[String])
	assert_eq(ObjectiveCard.split_key("Buy an upgradE", "E"), ["Buy an upgradE", ""] as Array[String], "the tail of a word is not a key")
	assert_eq(ObjectiveCard.split_key("Fix the workbench", ""), ["Fix the workbench", ""] as Array[String])
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	card.set_substep("Fix the workbench A", [-1.0, ""], "gear", "A")  # a controller's glyph
	assert_eq(card.substep, "Fix the workbench", "the title is short: one line")
	assert_true(card._key_chip.visible)
	assert_eq(card._key_label.text, "A")
	card.set_substep("Empty your chest into the trash bin", [-1.0, ""], "bin", "")
	assert_false(card._key_chip.visible, "no key: no chip")
	card.set_substep("")
	assert_false(card._key_chip.visible)


# --- The message bar's pace (ui/subtitles.gd): one new thing at a time ---------------------------

func _bar() -> Subtitles:
	var s := Subtitles.new()
	add_child_autofree(s)
	return s


## Steps the bar; returns [[text, bar clock when it came up], ...].
func _run_bar(s: Subtitles, seconds: float) -> Array:
	var seen: Array = []
	var t: float = 0.0
	while t < seconds:
		s._process(0.05)
		t += 0.05
		var cur: String = s.current_text()
		if cur != "" and (seen.is_empty() or seen[-1][0] != cur):
			seen.append([cur, s._clock])
	return seen


func test_no_more_than_three_messages_start_in_half_a_minute() -> void:
	GameState.stats["robots_built"] = 1
	var s := _bar()
	for i: int in 6:
		s.queue_toast("Story beat number %s." % ["one", "two", "three", "four", "five", "six"][i], "story")
	var seen: Array = _run_bar(s, 80.0)
	assert_eq(seen.size(), 6, "story is never dropped: it waits")
	for i: int in range(3, seen.size()):
		assert_gte(float(seen[i][1]) - float(seen[i - 3][1]), 30.0, "message %d starts 30 s or more after the third before it" % i)
	assert_eq(s.starts_total, 6)
	GameState.stats.erase("robots_built")


func test_one_new_hint_in_twenty_seconds() -> void:
	GameState.stats["robots_built"] = 1
	var s := _bar()
	s.queue_toast("Press M for the map.", "hint")
	s.queue_toast("Tap F for Glim.", "hint")
	var seen: Array = _run_bar(s, 40.0)
	assert_eq(seen.size(), 2)
	assert_gte(float(seen[1][1]) - float(seen[0][1]), Subtitles.HINT_GAP_S - 0.1, "two keys are never taught together")
	GameState.stats.erase("robots_built")


func test_no_side_hints_before_the_first_robot() -> void:
	GameState.stats.erase("robots_built")
	assert_true(Subtitles.cut("A robot part is buried nearby. Walk toward it. When it beeps, dig.", "hint"))
	assert_false(Subtitles.cut("Bot Bay built.", "info"), "what happened still shows")
	assert_false(Subtitles.cut("Hex clean! Green can grow here now.", "story"))
	GameState.stats["robots_built"] = 1
	assert_false(Subtitles.cut("A robot part is buried nearby. Walk toward it. When it beeps, dig.", "hint"), "after the first robot hints come, paced")
	GameState.stats.erase("robots_built")


func test_a_spoken_lines_later_parts_and_the_film_are_not_paced() -> void:
	assert_false(Subtitles.is_start({"speaker": "wren", "first": false}))
	assert_true(Subtitles.is_start({"speaker": "toast:story", "key": "Got # cubes"}), "a merge key's own # is not a later part")
	assert_false(Subtitles.is_start({"speaker": "toast:story", "key": "Got # cubes#1"}))
	assert_false(Subtitles.is_paced({"speaker": "intro"}))
	var full: Array[float] = [0.0, 1.0, 2.0]
	assert_eq(Subtitles.pace_wait({"speaker": "intro", "first": true}, full, -100.0, 3.0), 0.0, "the film keeps its own time")
	assert_gt(Subtitles.pace_wait({"speaker": "wren", "first": true}, full, -100.0, 3.0), 25.0)
	assert_eq(Subtitles.pace_wait({"speaker": "wren", "first": false}, full, -100.0, 3.0), 0.0)


func test_one_card_one_direction() -> void:
	var fly := {"id": "hub_fly_2", "key": "hubs_seen"}
	assert_eq(ObjectiveCard.one_direction(fly, "Head home: follow the beam to the tall smoke.", "house"), "", "no second place under a travel card")
	assert_eq(ObjectiveCard.one_direction(fly, "Your chest is full. Press [RMB] to make a bale.", "chest"), "Your chest is full. Press [RMB] to make a bale.")
	assert_eq(ObjectiveCard.one_direction({"id": "hex10", "key": "hexes_cleaned"}, "Head home: follow the beam to the tall smoke.", "house"), "Head home: follow the beam to the tall smoke.")


func test_the_card_says_where_parts_come_from_when_only_parts_are_short() -> void:
	var cubes0: BigNum = GameState.get_currency("cubes")
	var parts0: BigNum = GameState.get_currency("parts")
	GameState.currencies["cubes"] = BigNum.from_float(500.0)
	GameState.currencies["parts"] = BigNum.from_float(95.0)
	assert_true(ObjectiveCard.parts_short({"cubes": 300.0, "parts": 150.0}))
	assert_false(ObjectiveCard.parts_short({"cubes": 900.0, "parts": 150.0}), "cubes short too: the chips say it, earn first")
	assert_false(ObjectiveCard.parts_short({"cubes": 300.0, "parts": 90.0}))
	assert_false(ObjectiveCard.parts_short({}))
	GameState.currencies["cubes"] = cubes0
	GameState.currencies["parts"] = parts0
