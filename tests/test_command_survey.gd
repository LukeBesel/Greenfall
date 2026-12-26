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


func test_clean_share_and_hexes() -> void:
	assert_eq(CommandOverlay.clean_text(Vector2i.ZERO), "")
	assert_eq(CommandOverlay.clean_text(Vector2i(3, 743)), "0.4% clean  ·  3 of 743 hexes")
	assert_eq(CommandOverlay.clean_text(Vector2i(10, 10)), "100% clean  ·  10 of 10 hexes")


func test_planet_line_counts_toward_the_goal_until_it_is_met() -> void:
	assert_eq(CommandOverlay.planet_lines("Verdance", Vector2i.ZERO, 0.15, false), [] as Array[String])
	assert_eq(CommandOverlay.planet_lines("Verdance", Vector2i(30, 1000), 0.15, false),
		["Verdance · Goal 15% clean", "3% clean  ·  30 of 150 hexes"] as Array[String])
	assert_eq(CommandOverlay.planet_lines("Verdance", Vector2i(200, 1000), 0.15, true),
		["Verdance", "20% clean  ·  200 of 1,000 hexes"] as Array[String])
	assert_eq(CommandOverlay.planet_lines("Anvil", Vector2i(1, 10), 0.0, false),
		["Anvil", "10% clean  ·  1 of 10 hexes"] as Array[String])


## 1,000 reads as one in French, German, Spanish and Portuguese.
func test_large_counts_have_no_comma_outside_english() -> void:
	var was: String = TranslationServer.get_locale()
	TranslationServer.set_locale("fr")
	assert_eq(GlobeView._num(12345), "12\u00a0345")
	assert_eq(CodexScreen._group(-1234567), "-1\u00a0234\u00a0567")
	TranslationServer.set_locale("en")
	assert_eq(GlobeView._num(12345), "12,345")
	assert_eq(CodexScreen._group(-1234567), "-1,234,567")
	TranslationServer.set_locale(was)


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


func test_clear_ribbon_tracks_each_real_edge_including_pentagons() -> void:
	var grid := SphereGrid.for_hex_size(1)
	var surf := SphereSurface.new(grid.radius_m)
	surf.height_fn = func(d: Vector3) -> float: return d.x * 1.2
	var forms := {}
	for cell: int in grid.cell_count():
		var corners := grid.corners(cell)
		if forms.has(corners.size()):
			continue
		forms[corners.size()] = true
		var pos := surf.ground(grid.centers[cell])
		var mesh := CommandOverlay.Finish.ribbon(surf, corners, pos)
		assert_eq(mesh.get_surface_count(), 1)
		var arrays := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var origin := corners.size() * 16 + 2
		assert_eq(points.size(), origin + 1 + corners.size() * 16)
		assert_eq(indices.size(), corners.size() * (16 + 4 * 7) * 3)
		assert_eq(uv[origin], Vector2(0, 2))
		for i: int in corners.size():
			var outer := origin + 1 + 12 * corners.size() + 4 * i
			assert_eq(uv[outer], Vector2(0, 3))
			assert_almost_eq(points[outer] + pos, surf.ground(corners[i]) + corners[i] * 0.14,
				Vector3.ONE * 0.001)
			var at := i * 16
			assert_almost_eq((points[at] + points[at + 1]) / 2.0 + pos,
				surf.ground(corners[i]) + corners[i] * 0.19, Vector3.ONE * 0.001)
	assert_true(forms.has(5) and forms.has(6))


func test_juno_only_keeps_live_visible_clear_events_for_one_pulse() -> void:
	var overlay := CommandOverlay.new()
	var command: SphereCommand = autofree(SphereCommand.new())
	command.grid = SphereGrid.for_hex_size(1)
	command.cam = autofree(SphereCam.new())
	overlay.cmd = command
	add_child_autofree(overlay)
	var fire := func(cell: int) -> void:
		EventBus.hex_cleaned.emit(cell, Vector3.UP, BigNum.from_float(1))
	fire.call(0)
	assert_true(overlay._finishes.is_empty())
	command.cam.view = "command"
	command.coverage = SphereCommand.SignalMask.new(command.grid)
	fire.call(1)
	assert_true(overlay._finishes.is_empty(), "no sources means no signal")
	command.coverage = null
	fire.call(1)
	overlay._process(0.4)
	fire.call(1)
	assert_gt(float(overlay._finishes[1]), 0.0, "a duplicate event cannot rewind the trace")
	for i: int in 20:
		fire.call(i)
	assert_eq(overlay._finishes.size(), CommandOverlay.Finish.LIMIT)
	overlay._process(CommandOverlay.Finish.LIFE)
	assert_true(overlay._finishes.is_empty())
	fire.call(0)
	command.cam.view = "follow"
	overlay._process(0.01)
	assert_true(overlay._finishes.is_empty())


func test_world_finish_expires_and_ignores_distant_clears() -> void:
	var stage := Node3D.new()
	add_child_autofree(stage)
	var cam := Camera3D.new()
	stage.add_child(cam)
	cam.make_current()
	var grid := SphereGrid.for_hex_size(2)
	var surf := SphereSurface.new(grid.radius_m)
	var center := surf.ground(grid.centers[12])
	cam.global_position = center + Vector3.UP * 150.0
	CommandOverlay.Finish.play(stage, grid, surf, 12, center)
	assert_eq(stage.get_child_count(), 1)
	cam.global_position = center + Vector3.UP * 5.0
	CommandOverlay.Finish.play(stage, grid, surf, 12, center)
	assert_eq(stage.get_child_count(), 2)
	await get_tree().create_timer(CommandOverlay.Finish.LIFE + 0.15).timeout
	await get_tree().process_frame
	assert_eq(stage.get_child_count(), 1)


class FakeGlobe extends Node3D:
	var grid := SphereGrid.new()
	var terrain: SphereTerrain
	var cells: SphereCells


func test_shared_hex_tracks_the_active_yard_without_double_counting_the_planet() -> void:
	var globe := FakeGlobe.new()
	add_child_autofree(globe)
	globe.grid.generate(4)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	var sm := SiteManager.new()
	globe.add_child(sm)
	sm.set_process(false)
	sm.setup(globe, "rime", [{"cell": 0}, {"cell": globe.grid.neighbors(0)[0]}])
	var cell: int = globe.grid.neighbors(0)[1]
	assert_true(cell in sm.regions[0] and cell in sm.regions[1])
	assert_eq(sm.region_at(cell), 0)
	assert_eq(sm.region_at(cell, 1), 1)
	assert_eq(sm.region_at(cell, 2), 0)
	assert_eq(CommandOverlay.regional_state(sm, cell, true, 1), CommandOverlay.Survey.GOAL)
	assert_eq(CommandOverlay.regional_state(sm, cell, true, 0), CommandOverlay.Survey.GOAL)
	var area0 := sm.region_counts(0)
	var area1 := sm.region_counts(1)
	var total := sm.live_counts()
	globe.cells.set_junk(cell, 0.0)
	assert_eq(sm.region_counts(0).x, area0.x + 1)
	assert_eq(sm.region_counts(1).x, area1.x + 1)
	assert_eq(sm.live_counts().x, total.x + 1)
	assert_eq(CommandOverlay.regional_state(sm, cell, true, 1), CommandOverlay.Survey.CLEAN)


func test_survey_rims_follow_each_projected_hull_without_joining_neighbours() -> void:
	var lines := PackedVector2Array()
	CommandOverlay._add_rim(lines, PackedVector2Array(), 0.5)
	assert_true(lines.is_empty())
	for n: int in [3, 4, 5, 6]:
		var hull := PackedVector2Array()
		var mid := Vector2(120.0 * n, 100.0)
		for i: int in n:
			hull.append(mid + Vector2.from_angle(TAU * i / n) * Vector2(30, 14))
		var start := lines.size()
		CommandOverlay._add_rim(lines, hull, 0.0)
		assert_eq(lines.size(), start)
		CommandOverlay._add_rim(lines, hull, 0.5)
		assert_eq(lines.size(), start + 2 * n)
		for i: int in n:
			var tip := lines[start + 2 * i + 1]
			assert_true(Geometry2D.is_point_in_polygon(tip, hull))
			assert_lt(tip.distance_to(mid.lerp(hull[i], 0.5)), 0.001)
			assert_eq(tip, lines[start + 2 * ((i + 1) % n)], "each outline closes on itself")
	var tiny := PackedVector2Array([Vector2.ZERO, Vector2(0, 3), Vector2(3, 3), Vector2(3, 0)])
	var count := lines.size()
	CommandOverlay._add_rim(lines, tiny, 0.5)
	assert_eq(lines.size(), count + 2, "one short mark for a distant cell")
	for tip: Vector2 in [lines[-2], lines[-1]]:
		assert_true(Geometry2D.is_point_in_polygon(tip, tiny))
