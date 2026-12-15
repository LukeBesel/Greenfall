extends GutTest
## F021: a whole cleaning group stays next to the patch it finished while other
## painted islands wait far away, and a manual order still wins at once.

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


## Runs until the first patch is announced, then until its surroundings are
## clean. Returns {done_t, area, strays, first: {name: cell}}.
func _run_patch(p: Probe, patch: Array, limit_s: float = 6000.0) -> Dictionary:
	var area := p.around(patch)
	p.step(limit_s, func() -> bool: return not p.finished.is_empty())
	var done_t := p.t
	var dirty_log: Array = []
	var left := limit_s
	while left > 0.0 and p.open_in(area) > 0:
		p.step(Probe.STEP_S)
		left -= Probe.STEP_S
		dirty_log.append([p.t, p.free_in(area)])
	var first := {}
	for u: Dictionary in p.crew.units:
		var after := p.jobs_of(str(u["name"]), done_t)
		first[u["name"]] = after[0] if not after.is_empty() else -1
	return {"done_t": done_t, "area": area, "strays": p.strays(area, done_t, dirty_log), "first": first}


func test_the_early_finisher_stays_with_its_patch() -> void:
	var p := _probe()
	var patch: Array = [Probe.HUB, _g.neighbors(Probe.HUB)[0]]
	p.crew.cells.set_junk(patch[0], 0.3)  # one cleaner finishes well before the other
	var island := _far_island()
	p.paint(patch + island)
	p.crew.spawn("scoopie", 0, patch[0], Probe.HUB)
	p.crew.spawn("scoopie", 0, patch[1], Probe.HUB)
	var r := _run_patch(p, patch)
	assert_eq(p.finished, [2] as Array[int], "one announcement for the patch")
	assert_eq(p.open_in(r.area), 0, "the ground beside the patch is clean")
	for unit: String in r.first:
		assert_true(r.area.has(int(r.first[unit])), "%s keeps working beside the patch, went to %d" % [unit, int(r.first[unit])])
	assert_eq(int(r.strays), 0, "no trips to the far island while ground beside the patch is dirty")
	for c: int in island:
		assert_true(p.crew.zone_for("clean", Probe.HUB).has(c), "the far order is kept")


func test_three_cleaners_and_two_far_islands() -> void:
	var p := _probe()
	var n := _g.neighbors(Probe.HUB)
	var patch: Array = [Probe.HUB, n[0], n[1]]
	p.crew.cells.set_junk(patch[0], 0.2)
	p.crew.cells.set_junk(patch[1], 0.6)
	var island_a := _far_island()
	var island_b: Array = [_g.cells_around(Probe.HUB, Probe.FAR_RINGS)[-20]]
	p.paint(patch + island_a + island_b)
	for c: int in patch:
		p.crew.spawn("scoopie", 0, c, Probe.HUB)
	var r := _run_patch(p, patch)
	assert_eq(p.finished, [3] as Array[int], "the far islands wait until the group is done here")
	for unit: String in r.first:
		assert_true(r.area.has(int(r.first[unit])), "%s keeps working beside the patch, went to %d" % [unit, int(r.first[unit])])
	assert_eq(int(r.strays), 0)


func test_the_far_orders_are_served_once_the_patch_surroundings_are_clean() -> void:
	var p := _probe()
	var patch: Array = [Probe.HUB, _g.neighbors(Probe.HUB)[0]]
	var island := _far_island()
	p.paint(patch + island)
	p.crew.spawn("scoopie", 0, patch[0], Probe.HUB)
	p.crew.spawn("scoopie", 0, patch[1], Probe.HUB)
	var r := _run_patch(p, patch)
	var area: Dictionary = r.area
	area.merge(p.around(island))  # the pair then stays beside the far patch in turn
	var cleaned_before := 0
	p.step(3000.0, func() -> bool: return not p.crew.cells.is_dirty(island[0]))
	assert_false(p.crew.cells.is_dirty(island[0]), "the far painted order is reached, not starved")
	for j: Dictionary in p.jobs:
		if float(j["t"]) >= float(r.done_t) and not area.has(int(j["cell"])) and not island.has(int(j["cell"])):
			cleaned_before += 1
	assert_eq(cleaned_before, 0, "no unpainted ground outside the patch surroundings is taken before the far order")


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
