extends GutTest
## X022: idle far robots at a finished base move to the nearest base that still has work.
## These cases need the X022 diff (docs/opus/X022.md); on a checkout without it they are skipped.

var _g: SphereGrid
var _t: SphereTerrain


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func _far_hub() -> int:
	var best: int = 0
	var bd: float = 0.0
	for c: int in range(0, _g.cell_count(), 37):
		var d: float = _g.distance_m(100, c)
		if d > bd:
			bd = d
			best = c
	return best


## Hub 100 clean, the far hub dirty. Both are bases (depot points). Lumi stands far away so every
## robot is a far record.
func _crew() -> SphereCrew:
	var cells := SphereCells.new(_g.cell_count())
	var far := _far_hub()
	for c: int in _g.cell_count():
		if _g.distance_m(c, far) > 200.0:
			cells.junk[c] = 0.0
			cells.state[c] = 1
	cells.refresh_all()
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.hubs = PackedInt32Array([100, far])
	crew.depot_points[100] = _g.centers[100]
	crew.depot_points[far] = _g.centers[far]
	return crew


func _has_rule(crew: SphereCrew) -> bool:
	return "relocate" in crew


func _run(crew: SphereCrew, seconds: float) -> void:
	for i: int in int(seconds / 0.5):
		crew.tick(0.5)


func test_an_idle_cleaner_moves_to_the_base_with_work_and_a_skimmer_stays() -> void:
	var crew := _crew()
	if not _has_rule(crew):
		pending("needs the X022 diff")
		return
	var far := _far_hub()
	crew.spawn("scoopie", 0, 100, 100)
	crew.spawn("skimmer", 0, 100, 100)
	_run(crew, 30.0)
	assert_eq(int(crew.units[0]["hub"]), 100, "not before it has been idle for RELOC_IDLE_S")
	_run(crew, 30.0)
	assert_eq(int(crew.units[0]["hub"]), far, "the idle cleaner joined the base with work")
	assert_eq(int(crew.units[1]["hub"]), 100, "a Skimmer keeps the water nearest its spawn base")
	assert_eq(crew.relocations, 1)


func test_the_rule_off_keeps_every_robot_home_and_a_move_survives_a_reload() -> void:
	var crew := _crew()
	if not _has_rule(crew):
		pending("needs the X022 diff")
		return
	var far := _far_hub()
	crew.relocate = false
	crew.spawn("scoopie", 0, 100, 100)
	crew.spawn("scoopie", 0, 100, 100)
	_run(crew, 60.0)
	assert_eq(crew.hub_robots(100).size(), 2, "off: no move")
	crew.relocate = true
	_run(crew, 60.0)
	assert_eq(crew.hub_robots(far).size(), 2)
	var d: Variant = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(d)
	assert_eq(crew.units.size(), 2, "lost 0, added 0")
	assert_eq(crew.hub_robots(far).size(), 2, "the new base is saved")
	assert_ne(str(crew.units[0]["name"]), str(crew.units[1]["name"]))


func test_at_most_four_move_per_pass() -> void:
	var crew := _crew()
	if not _has_rule(crew):
		pending("needs the X022 diff")
		return
	for i: int in 10:
		crew.spawn("scoopie", 0, 100, 100)
	_run(crew, 50.0)
	assert_lte(crew.relocations, 4, "one pass after RELOC_IDLE_S moves at most RELOC_PER_PASS")
	assert_gt(crew.relocations, 0)
