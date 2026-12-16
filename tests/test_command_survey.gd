extends GutTest


func test_survey_follows_the_shared_cleanup_threshold_even_without_a_goal() -> void:
	var cells := SphereCells.new(1)
	cells.set_junk(0, 0.051)
	assert_eq(CommandOverlay.survey_state(cells, 0, false), CommandOverlay.Survey.DIRTY)
	assert_eq(CommandOverlay.survey_state(cells, 0, true), CommandOverlay.Survey.GOAL)
	cells.set_junk(0, 0.05)
	for selected: bool in [false, true]:
		assert_eq(CommandOverlay.survey_state(cells, 0, selected), CommandOverlay.Survey.CLEAN)
	for stage: int in [PlanetData.State.CLEAN, PlanetData.State.PLANTED, PlanetData.State.GROWING, PlanetData.State.RESTORED]:
		cells.set_state(0, stage)
		assert_eq(CommandOverlay.survey_state(cells, 0, false), CommandOverlay.Survey.CLEAN)


func test_water_and_base_pads_never_show_as_completed_land() -> void:
	var cells := SphereCells.new(2)
	cells.set_state(0, PlanetData.State.WATER)
	cells.flags[1] = SphereCells.F_HUB | SphereCells.F_VISITED
	for selected: bool in [false, true]:
		for c: int in 2:
			assert_eq(CommandOverlay.survey_state(cells, c, selected), CommandOverlay.Survey.HIDDEN)


func test_remaining_share_does_not_round_away_the_last_block() -> void:
	assert_eq(CommandOverlay.remaining_text(Vector2i.ZERO), "")
	assert_eq(CommandOverlay.remaining_text(Vector2i(18, 123956)), "123 938 hexes left  ·  >99.9%")
	assert_eq(CommandOverlay.remaining_text(Vector2i(25, 100)), "75 hexes left  ·  75.0%")
	assert_eq(CommandOverlay.remaining_text(Vector2i(9999, 10000)), "1 hex left  ·  <0.1%")
	assert_eq(CommandOverlay.remaining_text(Vector2i(10, 10)), "0 hexes left  ·  0.0%")


func test_world_counts_include_wilderness_and_track_land_changes_and_reload() -> void:
	var cells := SphereCells.new(6)
	assert_eq(cells.world_counts, Vector2i(0, 6))
	cells.set_state(1, PlanetData.State.WATER)
	cells.set_flag(2, SphereCells.F_HUB)
	cells.set_junk(3, 0.05)
	cells.set_state(4, PlanetData.State.RESTORED)
	assert_eq(cells.world_counts, Vector2i(2, 4))
	cells.set_flag(3, SphereCells.F_HUB)
	cells.set_state(1, 0)
	assert_eq(cells.world_counts, Vector2i(1, 4))
	var loaded := SphereCells.new(6)
	assert_true(loaded.apply_dict(cells.to_dict()))
	assert_eq(loaded.world_counts, cells.world_counts)
	loaded.set_flag(3, SphereCells.F_HUB, false)
	assert_eq(loaded.world_counts, Vector2i(2, 5))
	loaded.set_junk(3, 0.6)
	assert_eq(loaded.world_counts, Vector2i(1, 5))


func test_percentage_goal_only_marks_dirty_blocks_that_advance_the_card() -> void:
	var sm := SiteManager.new()
	add_child_autofree(sm)
	sm.set_process(false)
	sm.cells = SphereCells.new(6)
	sm.built = PackedByteArray([1, 0])
	sm._region_of = {0: 0, 1: 1, 2: 0, 3: 0, 4: 1}
	sm.cells.set_state(2, PlanetData.State.WATER)
	sm.cells.set_flag(3, SphereCells.F_HUB)
	sm.cells.set_junk(4, 0.05)
	assert_eq(CommandOverlay.regional_state(sm, 0, true), CommandOverlay.Survey.GOAL)
	assert_eq(CommandOverlay.regional_state(sm, 1, true), CommandOverlay.Survey.GOAL)
	assert_eq(CommandOverlay.regional_state(sm, 1, false), CommandOverlay.Survey.DIRTY)
	assert_eq(CommandOverlay.regional_state(sm, 2, true), CommandOverlay.Survey.HIDDEN)
	assert_eq(CommandOverlay.regional_state(sm, 3, true), CommandOverlay.Survey.HIDDEN)
	assert_eq(CommandOverlay.regional_state(sm, 4, true), CommandOverlay.Survey.CLEAN)
	assert_eq(CommandOverlay.regional_state(sm, 5, true), CommandOverlay.Survey.DIRTY)
	# The next yard can be asleep and still own the active repair job.
	assert_eq(CommandOverlay.regional_state(sm, 1, false, 1), CommandOverlay.Survey.GOAL)
	assert_eq(CommandOverlay.regional_state(sm, 0, true, 1), CommandOverlay.Survey.DIRTY)
	assert_eq(CommandOverlay.regional_state(sm, 5, true, 1), CommandOverlay.Survey.DIRTY)
	assert_eq(CommandOverlay.regional_state(sm, 4, true, 1), CommandOverlay.Survey.CLEAN)
	sm.cells.set_junk(0, 0.05)
	assert_eq(CommandOverlay.regional_state(sm, 0, true), CommandOverlay.Survey.CLEAN)


func test_named_destination_fits_the_edge_or_falls_back_to_distance() -> void:
	var view := Vector2(1280, 720)
	for pin: Vector2 in [Vector2(48, 48), Vector2(1232, 350), Vector2(920, 672)]:
		var above := pin.y > 600
		var box := CommandOverlay.destination_box(pin, above, 182, view, [])
		assert_true(box.has_area())
		assert_true(Rect2(Vector2.ZERO, view).encloses(box))
		assert_false(box.has_point(pin))
		assert_true(box.end.y < pin.y if above else box.position.y > pin.y)
		var other := CommandOverlay.destination_box(pin, above, 182, view, [box])
		assert_false(other.intersects(box))
		assert_false(CommandOverlay.destination_box(pin, above, 182, view, [box, other]).has_area())
	var edge := CommandOverlay.destination_box(Vector2(1072, 672), false, 182, view, [Rect2(1109, 650, 165, 62)])
	assert_true(edge.has_area() and edge.end.y < 650, "Garden Row stays named beside the waypoint control")
	assert_false(CommandOverlay.destination_box(Vector2(50, 50), false, 420, view, []).has_area())


func test_survey_title_distinguishes_travel_from_world_cleanup() -> void:
	for target: int in [10, 13, 15, 50, 100]:
		var job := {"type": "planet_pct", "target": target / 100.0, "text": "Clean Verdance", "short": "Clean"}
		for full in [false, true]:
			assert_eq(ObjectiveCard.title_of(job, full), "Clean %d%% of base areas" % target)
		assert_eq(Objectives.texts(job)[0], "Clean %d%% of base areas" % target)
		job["_survey_stop"] = "Bus Depot"
		job["short"] = "NEXT STOP  ·  Bus Depot"
		job["text"] = "Next stop, Bus Depot. Pick it at the rocket."
		assert_eq(ObjectiveCard.title_of(job), job.short)
		assert_eq(ObjectiveCard.title_of(job, true), job.text)
