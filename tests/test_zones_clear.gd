extends GutTest
## [zones-clear] A painted zone drops each cell once its role's work there is done, and clears when
## empty, so Plant/Water robots (zone_strict) do not sit "zone done" with work around their hub.

var _g: SphereGrid


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)


func _crew(state: int) -> SphereCrew:
	var cells := SphereCells.new(_g.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(state)
	cells.refresh_all()
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, SphereSurface.new(_g.radius_m))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.hubs = PackedInt32Array([100])
	return crew


func test_a_finished_plant_zone_clears_and_the_robot_plants_around_its_hub() -> void:
	var crew := _crew(1)  # all clean ground: plantable
	var ring: PackedInt32Array = _g.cells_around(100, 2)
	var a: int = ring[3]
	var b: int = ring[9]
	crew.set_zone_cell("plant", a, true)
	crew.set_zone_cell("plant", b, true)
	assert_eq(crew.prune_zones(), 0, "unplanted paint stays")
	crew.cells.state[a] = 2
	assert_eq(crew.prune_zones(), 1)
	assert_false((crew.zones["plant"] as Dictionary).has(a), "the planted cell drops out")
	assert_true((crew.zones["plant"] as Dictionary).has(b), "the rest of the zone stays")
	crew.cells.state[b] = 2
	crew.prune_zones()
	assert_false(crew.zones.has("plant"), "an empty zone clears")
	assert_true(crew.zone_for("plant", 100).is_empty())
	var c: int = crew.claim_dirty(100, 100, -1, "plant", "p")
	assert_gte(c, 0, "with the zone gone the robot finds plantable ground around its hub")


func test_water_paint_on_ground_not_yet_planted_is_kept() -> void:
	var crew := _crew(1)
	var cell: int = _g.cells_around(100, 2)[5]
	crew.set_zone_cell("water", cell, true)
	crew.prune_zones()
	assert_true((crew.zones["water"] as Dictionary).has(cell), "not planted yet: still waiting for water")
	crew.cells.state[cell] = 2
	crew.prune_zones()
	assert_true((crew.zones["water"] as Dictionary).has(cell), "planted, not watered yet")
	crew.cells.state[cell] = 3
	crew.prune_zones()
	assert_false(crew.zones.has("water"), "watered: the zone is done and clears")


func test_clean_paint_drops_once_clean_and_tick_prunes() -> void:
	var crew := _crew(0)
	crew.cells.junk.fill(1.0)
	var cell: int = _g.cells_around(100, 2)[7]
	crew.set_zone_cell("clean", cell, true)
	crew.tick(1.1)
	assert_true(crew.zones.has("clean"), "dirty paint stays")
	crew.cells.junk[cell] = 0.0
	crew.cells.state[cell] = 1
	crew.tick(1.1)
	assert_false(crew.zones.has("clean"), "tick drops the cleaned cell and clears the empty zone")


func test_separate_patches_broadcast_once_then_workers_continue_locally() -> void:
	var crew := _crew(0)
	crew.cells.junk.fill(1.0)
	var adjacent := _g.neighbors(100)[0]
	var far := _g.cells_around(100, 6)[-1]
	var worker := crew.spawn("scoopie", 0, 100, 100)
	var announcements: Array[int] = []
	crew.area_finished.connect(func(n: int) -> void: announcements.append(n))
	for cell: int in [100, adjacent, far]:
		crew.set_zone_cell("clean", cell, true)
	crew.cells.set_state(100, 1)
	crew.cells.set_junk(100, 0.0)
	assert_eq(crew.prune_zones(), 0)
	assert_true(announcements.is_empty())
	crew.cells.set_state(adjacent, 1)
	crew.cells.set_junk(adjacent, 0.0)
	assert_eq(crew.prune_zones(), 2)
	assert_eq(crew.prune_zones(), 0)
	assert_eq(announcements, [2] as Array[int])
	assert_true(crew.zone_for("clean", 100).has(far))
	assert_true(worker.has("sweep_near"))
	crew._assign_zones()
	assert_true(crew._find_job(worker))
	assert_true(int(worker.job) in _g.neighbors(100))
	crew.set_zone_cell("clean", _g.neighbors(far)[0], true)
	assert_false(worker.has("sweep_near"))


func test_reload_only_announces_newly_finished_work() -> void:
	var crew := _crew(0)
	crew.cells.junk.fill(1.0)
	var announcements: Array[int] = []
	crew.area_finished.connect(func(n: int) -> void: announcements.append(n))
	crew.set_zone_cell("clean", 100, true)
	var saved := crew.to_dict()
	crew.from_dict(saved)
	crew.cells.set_state(100, 1)
	crew.cells.set_junk(100, 0.0)
	crew.prune_zones()
	crew.from_dict(saved)
	crew.prune_zones()
	crew.set_zone_cell("clean", 100, true)
	crew.prune_zones()
	assert_eq(announcements, [1])


func test_continue_before_poll_preserves_manual_completion_once() -> void:
	var crew := _crew(0)
	crew.cells.junk.fill(1.0)
	var announcements: Array[int] = []
	crew.area_finished.connect(func(n: int) -> void: announcements.append(n))
	crew.set_zone_cell("clean", 100, true)
	crew.cells.set_state(100, 1)
	crew.cells.set_junk(100, 0.0)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(saved)
	crew.from_dict(crew.to_dict())
	crew.prune_zones()
	crew.from_dict(crew.to_dict())
	crew.prune_zones()
	assert_eq(announcements, [1])
	saved.erase("finished_area")
	crew.from_dict(saved)
	crew.prune_zones()
	assert_eq(announcements, [1], "legacy clean marks stay quiet")
