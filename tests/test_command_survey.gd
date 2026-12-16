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
	assert_eq(CommandOverlay.remaining_text(Vector2i(25, 100)), "75 hexes left  ·  75.0%")
	assert_eq(CommandOverlay.remaining_text(Vector2i(9999, 10000)), "1 hex left  ·  <0.1%")
	assert_eq(CommandOverlay.remaining_text(Vector2i(10, 10)), "0 hexes left  ·  0.0%")
