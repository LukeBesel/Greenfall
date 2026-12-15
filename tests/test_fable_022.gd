extends GutTest
## F022: a painted Clean order finishes patch by patch (edge-connected), each
## finish is announced once, and nothing else in the saved orders is touched.

const Probe := preload("res://tools/fable/f021/dispatch_probe.gd")
const Reference := preload("res://tools/fable/f022/zone_reference.gd")
const SEEDS := 60
const OPS := 120

var _g: SphereGrid


func before_all() -> void:
	_g = Probe.new_grid()


func _probe(rng_seed: int = 22) -> Probe:
	var p := Probe.new()
	add_child_autofree(p.build(_g, rng_seed))
	return p


func _clean(p: Probe, cell: int) -> void:
	p.crew.cells.set_state(cell, 1)
	p.crew.cells.set_junk(cell, 0.0)


func _finish(p: Probe, u: Dictionary, cell: int) -> void:
	u["job"] = cell
	u["mode"] = "work"
	_clean(p, cell)
	p.crew._finish_job(u)


func _keys(d: Dictionary) -> Array:
	var k := d.keys()
	k.sort()
	return k


## One seeded run of mixed paint, erase, player cleanup, robot finishes, two
## finishes in one tick, prunes and reloads. "" when every step matched the
## reference, else the first difference with the steps that led to it.
func _replay(rng_seed: int) -> String:
	var p := _probe(rng_seed)
	var crew := p.crew
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var area: PackedInt32Array = _g.cells_around(Probe.HUB, 4)
	for c: int in area:
		if rng.randf() < 0.2:
			_clean(p, c)
	var bots: Array[Dictionary] = [crew.spawn("scoopie", 0, Probe.HUB, Probe.HUB), crew.spawn("scoopie", 0, Probe.HUB, Probe.HUB)]
	# Unrelated orders: a Plant order on ground not yet planted, far from the test area.
	var other: Array = []
	for c: int in _g.cells_around(Probe.HUB, 9):
		if not area.has(c) and other.size() < 5:
			_clean(p, c)
			other.append(c)
			crew.set_zone_cell("plant", c, true)
	other.sort()
	var ref := Reference.new(_g)
	var is_dirty := func(c: int) -> bool: return crew.cells.is_dirty(c)
	var heard: Array[int] = []
	crew.area_finished.connect(func(n: int) -> void: heard.append(n))
	var steps: Array[String] = []
	for i: int in OPS:
		heard.clear()
		var roll := rng.randf()
		var cell: int = area[rng.randi_range(0, area.size() - 1)]
		var dirty_paint: Array = []
		for c: int in ref.painted:
			if crew.cells.is_dirty(c):
				dirty_paint.append(c)
		dirty_paint.sort()
		if roll < 0.38:
			steps.append("paint %d" % cell)
			ref.paint(cell, crew.cells.is_dirty(cell))
			crew.set_zone_cell("clean", cell, true)
		elif roll < 0.50 and not ref.painted.is_empty():
			cell = _keys(ref.painted)[rng.randi_range(0, ref.painted.size() - 1)]
			steps.append("erase %d" % cell)
			ref.erase(cell)
			crew.set_zone_cell("clean", cell, false)
		elif roll < 0.68:
			steps.append("lumi %d" % cell)
			_clean(p, cell)
		elif roll < 0.80 and not dirty_paint.is_empty():
			cell = dirty_paint[rng.randi_range(0, dirty_paint.size() - 1)]
			steps.append("bot %d" % cell)
			_finish(p, bots[0], cell)
		elif roll < 0.88 and dirty_paint.size() >= 2:
			var a: int = dirty_paint[rng.randi_range(0, dirty_paint.size() - 1)]
			var b: int = a
			while b == a:
				b = dirty_paint[rng.randi_range(0, dirty_paint.size() - 1)]
			steps.append("bots %d+%d in one tick" % [a, b])
			# One crew tick, as tick() frames it.
			var mine: bool = crew.has_method("_begin_batch") and crew.call("_begin_batch")
			_finish(p, bots[0], a)
			_finish(p, bots[1], b)
			if mine:
				crew.call("_end_batch")
		elif roll < 0.94:
			steps.append("reload")
			crew.from_dict(crew.to_dict())
			bots = [crew.units[0], crew.units[1]]
			ref.reload(is_dirty)
			if _keys(crew.zones.get("clean", {})) != _keys(ref.painted):
				return "seed %d: reload changed the Clean order after %s" % [rng_seed, steps]
		else:
			steps.append("wait")
		crew.prune_zones()
		var expect := ref.settle(is_dirty)
		var total := 0
		for n: int in expect:
			total += n
		var got := 0
		for n: int in heard:
			got += n
		if _keys(crew.zones.get("clean", {})) != _keys(ref.painted):
			return "seed %d: order %s, reference %s after %s" % [rng_seed, _keys(crew.zones.get("clean", {})), _keys(ref.painted), steps]
		if got != total or heard.size() != mini(1, expect.size()):
			return "seed %d: announced %s, reference patches %s after %s" % [rng_seed, heard, expect, steps]
		if _keys(crew.zones.get("plant", {})) != other:
			return "seed %d: the Plant order changed after %s" % [rng_seed, steps]
	return ""


func test_random_orders_match_the_reference() -> void:
	var failures: Array[String] = []
	for s: int in SEEDS:
		var why := _replay(1000 + s)
		if why != "":
			failures.append(why)
	assert_eq(failures.size(), 0, "%d of %d seeds differ. First: %s" % [failures.size(), SEEDS, failures[0] if not failures.is_empty() else ""])


func test_two_cleaners_finishing_two_islands_in_one_tick_announce_once() -> void:
	var p := _probe()
	var a: int = Probe.HUB
	var b: int = _g.cells_around(Probe.HUB, 3)[-1]
	p.paint([a, b])
	p.crew.spawn("scoopie", 0, a, Probe.HUB)
	p.crew.spawn("scoopie", 0, b, Probe.HUB)
	p.step(600.0, func() -> bool: return not p.finished.is_empty())
	assert_false(p.crew.cells.is_dirty(a) or p.crew.cells.is_dirty(b), "both tiles finished in the same tick")
	assert_eq(p.finished, [2] as Array[int], "one cue for the tick")
	p.step(3.0)
	assert_eq(p.finished, [2] as Array[int], "and none after")
	assert_false(p.crew.zones.has("clean"))


func test_two_cleaners_finishing_one_patch_in_one_tick_announce_once() -> void:
	var p := _probe()
	var patch: Array = [Probe.HUB, _g.neighbors(Probe.HUB)[0]]
	p.paint(patch)
	p.crew.spawn("scoopie", 0, patch[0], Probe.HUB)
	p.crew.spawn("scoopie", 0, patch[1], Probe.HUB)
	p.step(600.0, func() -> bool: return not p.finished.is_empty())
	p.step(3.0)
	assert_eq(p.finished, [2] as Array[int])


func test_lumi_clearing_the_final_tile_announces_once() -> void:
	var p := _probe()
	var patch: Array = [Probe.HUB, _g.neighbors(Probe.HUB)[0]]
	p.paint(patch)
	_clean(p, patch[0])
	p.crew.tick(1.1)
	assert_true(p.finished.is_empty(), "half a patch is not an area")
	assert_true(p.crew.zones["clean"].has(patch[0]), "the clean half waits for its neighbour")
	_clean(p, patch[1])
	p.crew.tick(1.1)
	p.crew.tick(1.1)
	assert_eq(p.finished, [2] as Array[int])


func test_erasing_the_last_connector_announces_both_halves_once() -> void:
	var p := _probe()
	var a: int = Probe.HUB
	var x: int = _g.neighbors(a)[0]
	var b := -1
	for nb: int in _g.neighbors(x):
		if nb != a and not _g.neighbors(a).has(nb):
			b = nb
			break
	assert_gte(b, 0)
	p.paint([a, x, b])
	_clean(p, a)
	_clean(p, b)
	p.crew.prune_zones()
	assert_true(p.finished.is_empty())
	assert_eq(p.crew.zones["clean"].size(), 3, "both clean ends wait on the dirty connector")
	p.crew.set_zone_cell("clean", x, false)
	p.crew.prune_zones()
	p.crew.prune_zones()
	assert_eq(p.finished, [2] as Array[int], "one cue for the two halves the erase finished")
	assert_false(p.crew.zones.has("clean"))
	assert_true(p.crew.cells.is_dirty(x), "the erased tile is left as it was")


func test_erasing_a_connector_keeps_the_unfinished_half() -> void:
	var p := _probe()
	var a: int = Probe.HUB
	var x: int = _g.neighbors(a)[0]
	var b := -1
	for nb: int in _g.neighbors(x):
		if nb != a and not _g.neighbors(a).has(nb):
			b = nb
			break
	p.paint([a, x, b])
	_clean(p, a)
	p.crew.set_zone_cell("clean", x, false)
	p.crew.prune_zones()
	assert_eq(p.finished, [1] as Array[int], "the finished half is done")
	assert_eq(_keys(p.crew.zones["clean"]), [b], "the dirty half stays ordered")


func test_reload_keeps_every_order_and_announces_nothing_old() -> void:
	var p := _probe()
	var crew := p.crew
	var a: int = Probe.HUB
	var b: int = _g.neighbors(a)[0]
	var far: int = _g.cells_around(a, 6)[-1]
	var seedbed: int = _g.cells_around(a, 7)[-1]
	_clean(p, seedbed)
	p.paint([a, b, far])
	crew.set_zone_cell("plant", seedbed, true)
	crew.set_zone_cell("water", seedbed, true)
	crew.set_zone_count("clean", 2)
	_clean(p, a)  # finished before the save, its neighbour is not
	var before := {"clean": _keys(crew.zones["clean"]), "plant": _keys(crew.zones["plant"]), "water": _keys(crew.zones["water"])}
	var saved := crew.to_dict()
	for round: int in 2:  # a second load of the same save must behave the same
		crew.from_dict(saved)
		crew.prune_zones()
		for role: String in before:
			assert_eq(_keys(crew.zones[role]), before[role], "%s order survives load %d" % [role, round + 1])
		assert_eq(crew.zone_count("clean"), 2)
		assert_true(p.finished.is_empty(), "nothing announced by a load")
	_clean(p, b)
	crew.prune_zones()
	assert_eq(p.finished, [2] as Array[int], "the patch finishes once after the load")
	assert_eq(_keys(crew.zones["clean"]), [far], "the unrelated far order is untouched")
	assert_eq(_keys(crew.zones["plant"]), [seedbed])
	assert_eq(_keys(crew.zones["water"]), [seedbed])
