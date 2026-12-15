extends GutTest
## F021: split the crew between local work and existing orders on distant
## painted islands. A new manual order still wins at once.

const Probe := preload("res://tools/fable/f021/dispatch_probe.gd")

var _g: SphereGrid


func before_all() -> void:
	_g = Probe.new_grid()


func _probe() -> Probe:
	var p := Probe.new()
	add_child_autofree(p.build(_g))
	return p


func _far_island(n: int = 2) -> Array:
	var seed_cell: int = _g.cells_around(Probe.HUB, Probe.FAR_RINGS)[-1]
	var out: Array = [seed_cell]
	for nb: int in _g.neighbors(seed_cell):
		if out.size() < n:
			out.append(nb)
	return out


func test_split_crew_keeps_working_both_areas() -> void:
	for weights: Array in [[1.0, 1.0], [0.3, 1.0], [0.2, 0.6, 1.0], [0.2, 0.4, 0.7, 1.0]]:
		var p := _probe()
		var patch: Array = [Probe.HUB]
		patch.append_array(Array(_g.neighbors(Probe.HUB)).slice(0, weights.size() - 1))
		var island := _far_island()
		p.paint(patch + island)
		for i: int in weights.size():
			p.crew.cells.set_junk(patch[i], weights[i])
			p.crew.spawn("scoopie", 0, patch[i], Probe.HUB)
		var area := p.around(patch)
		p.step(800.0, func() -> bool: return p.finished.size() == 2)
		assert_eq(p.finished, [weights.size(), 2] as Array[int])
		for c: int in island:
			assert_false(p.crew.cells.is_dirty(c))
		assert_lt(p.open_in(area), area.size() - patch.size(), "the local sweep also made progress")
		p.step(3500.0, func() -> bool: return p.open_in(area) == 0)
		assert_eq(p.open_in(area), 0, "the crew never abandons the first area")
		assert_eq(p.finished.size(), 2)


func test_lone_cleaner_answers_remaining_paint_after_one_neighbour() -> void:
	var p := _probe()
	var island := _far_island()
	p.paint([Probe.HUB] + island)
	p.crew.spawn("scoopie", 0, Probe.HUB, Probe.HUB)
	p.step(950.0, func() -> bool: return p.finished.size() == 2)
	assert_eq(p.finished, [1, 2] as Array[int])
	assert_gte(p.jobs.size(), 4)
	if p.jobs.size() >= 4:
		assert_true(_g.neighbors(Probe.HUB).has(int(p.jobs[1].cell)))
		assert_true(island.has(int(p.jobs[2].cell)))


func test_a_nearby_painted_order_is_taken_before_unpainted_neighbours() -> void:
	var p := _probe()
	var patch: Array = [Probe.HUB, _g.neighbors(Probe.HUB)[0]]
	var near_order := -1
	for c: int in _g.cells_around(Probe.HUB, 2):
		var touches := false
		for q: int in patch:
			if c == q or _g.neighbors(q).has(c):
				touches = true
		if not touches:
			near_order = c
			break
	assert_gte(near_order, 0)
	p.paint(patch + [near_order] + _far_island())
	p.crew.cells.set_junk(patch[0], 0.3)
	p.crew.spawn("scoopie", 0, patch[0], Probe.HUB)
	p.crew.spawn("scoopie", 0, patch[1], Probe.HUB)
	p.step(900.0, func() -> bool: return not p.finished.is_empty())
	var done_t := p.t
	p.step(900.0, func() -> bool: return not p.crew.cells.is_dirty(near_order))
	var before_near := 0
	for j: Dictionary in p.jobs:
		if float(j["t"]) >= done_t and int(j["cell"]) != near_order:
			before_near += 1
	assert_lte(before_near, 1, "at most the other cleaner takes one neighbour while the near order is worked")


func test_lumi_clearing_the_last_tile_keeps_the_arriving_cleaner_local() -> void:
	var p := _probe()
	var patch: Array = [_g.cells_around(Probe.HUB, 3)[-1]]
	p.paint(patch + _far_island())
	var u := p.crew.spawn("scoopie", 0, Probe.HUB, Probe.HUB)
	p.step(2.0)
	assert_eq(int(u["job"]), patch[0], "on its way to the painted tile")
	p.crew.cells.set_state(patch[0], 1)
	p.crew.cells.set_junk(patch[0], 0.0)
	p.step(3.0)
	assert_eq(p.finished, [1] as Array[int])
	assert_true(p.around(patch).has(int(u["job"])), "it goes on beside the tile Lumi finished, went to %d" % int(u["job"]))


func test_new_paint_before_the_next_tick_calls_the_whole_group() -> void:
	var p := _probe()
	var patch: Array = [Probe.HUB, _g.neighbors(Probe.HUB)[0]]
	p.crew.cells.set_junk(patch[0], 0.3)
	p.paint(patch + _far_island())
	p.crew.spawn("scoopie", 0, patch[0], Probe.HUB)
	p.crew.spawn("scoopie", 0, patch[1], Probe.HUB)
	p.step(900.0, func() -> bool: return not p.finished.is_empty())
	var done_t := p.t
	var fresh: Array = [_g.cells_around(Probe.HUB, 5)[-1]]
	fresh.append(_g.neighbors(fresh[0])[0])
	p.paint(fresh)  # between two ticks
	p.step(1.0)
	for u: Dictionary in p.crew.units:
		assert_true(p.crew.zone_for("clean", Probe.HUB).has(int(u["job"])), "%s answers the new paint" % u["name"])
		var taken := p.jobs_of(str(u["name"]), done_t)
		for c: int in taken:
			assert_true(p.crew.zones["clean"].has(c), "%s took unpainted %d before the new order" % [u["name"], c])


func test_a_direct_order_ends_the_local_sweep() -> void:
	var p := _probe()
	var patch: Array = [Probe.HUB]
	p.paint(patch)
	var u := p.crew.spawn("scoopie", 0, Probe.HUB, Probe.HUB)
	p.step(900.0, func() -> bool: return not p.finished.is_empty())
	var target: int = _g.cells_around(Probe.HUB, 6)[-1]
	p.crew.order(u, target)  # before the next tick
	p.step(1.0)
	assert_eq(int(u["job"]), target, "the order holds")
	p.step(900.0, func() -> bool: return not p.crew.cells.is_dirty(target))
	p.step(2.0)
	assert_false(p.around(patch).has(int(u["job"])), "it does not walk back to the old patch")
	assert_gte(int(u["job"]), 0, "it finds work where it was sent")


func test_count_change_and_reload_preserve_pending_order() -> void:
	var p := _probe()
	var patch: Array = [Probe.HUB, _g.neighbors(Probe.HUB)[0]]
	var island := _far_island()
	p.paint(patch + island)
	for c: int in patch:
		p.crew.spawn("scoopie", 0, c, Probe.HUB)
	p.step(500.0, func() -> bool: return not p.finished.is_empty())
	p.crew.set_zone_count("clean", 1, Probe.HUB)
	p.step(2.0)
	assert_eq(p.crew.zone_crew("clean", Probe.HUB).called, 1)
	p.crew.from_dict(JSON.parse_string(JSON.stringify(p.crew.to_dict())))
	assert_eq(p.crew.zone_count("clean", Probe.HUB), 1)
	assert_eq(p.crew.zone_for("clean", Probe.HUB).size(), 2)
	p.step(950.0, func() -> bool: return p.finished.size() == 2)
	assert_eq(p.finished, [2, 2] as Array[int])
	assert_true(p.crew.zone_for("clean", Probe.HUB).is_empty())
