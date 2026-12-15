extends GutTest
## [F051] Juno's signal mask (systems/fable/f051/): a small first reach, earned levels that only
## add ground, zoom that never changes what is seen, and no way to learn about a hidden crew,
## target or resource hint through any question. docs/fable/F051.md.

const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")
const SignalQuery := preload("res://systems/fable/f051/signal_query.gd")
const CrewSignal := preload("res://systems/fable/f051/crew_signal.gd")
const LeakProbe := preload("res://tools/fable/f051/leak_probe.gd")
const LeakyGates := preload("res://tools/fable/f051/leaky_gates.gd")

var _g5: SphereGrid
var _g6: SphereGrid
var _t5: SphereTerrain


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_g6 = SphereGrid.new()
	_g6.generate(6)
	_g6.radius_m = SphereGrid.radius_for(6, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func _rng(seed_n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_n
	return r


func _as_set(a: PackedInt32Array) -> Dictionary:
	var d: Dictionary = {}
	for c: int in a:
		d[c] = true
	return d


# --- The mask itself ---------------------------------------------------------------------------

func test_mask_matches_the_brute_force_reference() -> void:
	var cases: int = 0
	for g: SphereGrid in [_g5, _g6]:
		var r := _rng(5101)
		# Pentagons (cells 0..11 are the icosahedron's corners), the poles, and random places.
		var spots: Array[Vector3] = [g.centers[0], g.centers[7], g.centers[11], Vector3.UP, Vector3.DOWN]
		for i: int in 6:
			spots.append(LeakProbe._random_dir(r))
		for s: Vector3 in spots:
			for reach: float in [0.0, 4.0, 10.0, 60.0, 110.0, 333.3, 520.0]:
				var m := SignalMask.new(g)
				m.add_source(s, reach)
				assert_eq(m.cells(), m.cells_brute(), "one source, reach %.1f m" % reach)
				cases += 1
		for k: int in 8:
			var m2 := SignalMask.new(g)
			for j: int in r.randi_range(2, 5):
				m2.add_source(LeakProbe._random_dir(r), r.randf_range(0.0, 600.0))
			assert_eq(m2.cells(), m2.cells_brute(), "several sources")
			cases += 1
	gut.p("[F051] mask == brute force in %d cases" % cases)


func test_first_reach_is_small_and_levels_only_add_ground() -> void:
	var at: Vector3 = _g6.centers[4000]
	var prev: Dictionary = {}
	var totals: Array[int] = []
	for level: int in SignalMask.PROPOSED_LADDER_M.size():
		var m := SignalMask.new(_g6)
		m.add_level_source(at, level)
		var now: Dictionary = _as_set(m.cells())
		for c: int in prev:
			assert_true(now.has(c), "level %d keeps cell %d of the level below" % [level, c])
		assert_gt(now.size(), prev.size(), "level %d reaches further" % level)
		totals.append(now.size())
		prev = now
	assert_gt(totals[0], 7, "the first reach is more than Lumi's own ring")
	assert_lt(float(totals[0]) / float(_g6.cell_count()), 0.005, "the first reach is a small part of the planet")
	gut.p("[F051] cells in signal per level on %d cells: %s" % [_g6.cell_count(), str(totals)])


func test_a_bad_ladder_cannot_shrink_and_odd_levels_clamp() -> void:
	var raw: Array[float] = [50.0, 40.0, -5.0, NAN, 90.0, INF, 70.0]
	var fixed: Array[float] = SignalMask.clean_ladder(raw)
	assert_eq(fixed, [50.0, 50.0, 50.0, 50.0, 90.0, 90.0, 90.0] as Array[float])
	var m := SignalMask.new(_g5, raw)
	assert_eq(m.reach_m(-3), 50.0)
	assert_eq(m.reach_m(99), 90.0)
	assert_eq(SignalMask.new(_g5, [] as Array[float]).reach_m(0), 0.0)


func test_no_reach_still_sees_the_hex_stood_in_and_whole_planet_sees_all() -> void:
	var m := SignalMask.new(_g5)
	m.add_source(_g5.centers[321] * 3.0, 0.0)
	assert_eq(m.cells(), PackedInt32Array([321]))
	m.add_source(Vector3.ZERO, 500.0)
	m.add_source(Vector3.UP, NAN)
	assert_eq(m.source_count(), 1, "a source with no place or no number is not a source")
	var all := SignalMask.new(_g5)
	all.add_source(Vector3.RIGHT, 1.0e12)
	assert_eq(all.cell_total(), _g5.cell_count())
	assert_false(all.sees_cell(-1))
	assert_false(all.sees_cell(_g5.cell_count()))
	assert_false(all.sees_dir(Vector3.ZERO))
	assert_eq(SignalMask.new(_g5).cell_total(), 0, "no source, no signal")


func test_everything_in_one_hex_shares_one_answer() -> void:
	var r := _rng(5102)
	var m := SignalMask.new(_g5)
	m.add_source(_g5.centers[900], 75.0)
	var checked: int = 0
	var edge: PackedInt32Array = LeakProbe.edge_cells(m)
	var rim: PackedInt32Array = PackedInt32Array()
	for c: int in m.cells():
		for j: int in _g5.neighbors(c):
			if j >= 0 and not m.sees_cell(j):
				rim.append(c)
				break
	assert_gt(edge.size(), 10)
	for group: PackedInt32Array in [edge, rim]:
		for c: int in group:
			for k: int in 12:
				var d: Vector3 = (_g5.centers[c] + LeakProbe._random_dir(r) * (6.0 / _g5.radius_m) * r.randf()).normalized()
				assert_eq(m.sees_dir(d), m.sees_cell(_g5.cell_at_exact(d)))
				checked += 1
	gut.p("[F051] %d places at the signal's edge agree with their hex" % checked)


# --- Zoom is not visibility ---------------------------------------------------------------------

func test_zoom_frames_the_mask_and_never_adds_to_it() -> void:
	var r := _rng(5103)
	var m := SignalMask.new(_g6)
	m.add_level_source(_g6.centers[2500], 1)
	m.add_source(_g6.centers[2500].rotated(Vector3.UP, 0.06), 80.0)
	var before: PackedInt32Array = m.cells().duplicate()
	var rev: int = m.revision
	var inside: Dictionary = _as_set(before)
	var frames: int = 0
	for i: int in 40:
		var focus: Vector3 = _g6.centers[2500].rotated(Vector3.UP, r.randf_range(-0.2, 0.2)) if i % 2 == 0 else LeakProbe._random_dir(r)
		for view_m: float in [0.0, 12.0, 70.0, 300.0, 2000.0, 1.0e9]:
			var f: PackedInt32Array = m.frame(focus, view_m)
			var want := PackedInt32Array()
			var lim: float = cos(minf(view_m, m.whole_planet_m()) / _g6.radius_m)
			for c: int in before:
				if _g6.centers[c].dot(focus.normalized()) >= lim:
					want.append(c)
			assert_eq(f, want, "frame = mask cut to the view")
			for c: int in f:
				assert_true(inside.has(c))
			frames += 1
	assert_eq(m.frame(Vector3.UP, 1.0e9), before, "the widest view shows the mask and nothing more")
	assert_eq(m.cells(), before, "no view changed the mask")
	assert_eq(m.revision, rev, "no view marked the mask as changed")
	assert_eq(m.frame(Vector3.ZERO, 50.0).size(), 0)
	assert_eq(m.frame(Vector3.UP, -1.0).size(), 0)
	gut.p("[F051] %d views framed; mask unchanged at %d cells" % [frames, before.size()])


# --- Nothing hidden leaks -----------------------------------------------------------------------

func _masks(g: SphereGrid, r: RandomNumberGenerator) -> SignalMask:
	var m := SignalMask.new(g)
	var home: Vector3 = LeakProbe._random_dir(r)
	m.add_level_source(home, r.randi_range(0, m.max_level()))
	for j: int in r.randi_range(0, 2):
		m.add_level_source((home + LeakProbe._random_dir(r) * 0.08).normalized(), r.randi_range(0, 2))
	return m


func test_two_worlds_that_differ_only_out_of_signal_answer_alike() -> void:
	var runs: int = 0
	var chars: int = 0
	var hidden_changed: int = 0
	for seed_n: int in 60:
		var r := _rng(7000 + seed_n)
		var m: SignalMask = _masks(_g5, r)
		var world: Dictionary = LeakProbe.random_world(m, r)
		var probes: Array[Vector3] = LeakProbe.probe_dirs(m, r)
		var a: String = LeakProbe.answers(m, world, probes)
		for round_n: int in 3:
			var other: Dictionary = LeakProbe.scramble_hidden(m, world, r)
			if var_to_str(other) != var_to_str(world):
				hidden_changed += 1
			var b: String = LeakProbe.answers(m, other, probes)
			if a != b:
				fail_test("seed %d round %d: an answer changed with a hidden change" % [7000 + seed_n, round_n])
				return
			runs += 1
		chars += a.length()
	assert_eq(hidden_changed, runs, "every second world really differed")
	assert_gt(chars, 100000, "the answers were not empty")
	gut.p("[F051] %d world pairs, %d characters of answers, 0 differences" % [runs, chars])


func test_the_leak_check_catches_every_leaky_gate() -> void:
	var gates: Dictionary = {"totals": LeakyGates.Totals, "cluster first": LeakyGates.ClusterFirst,
		"nearest first": LeakyGates.NearestFirst, "zoom shows": LeakyGates.ZoomShows}
	var caught: Dictionary = {}
	var open_caught: int = 0
	for name: String in gates:
		caught[name] = 0
	var pairs: int = 20
	for seed_n: int in pairs:
		var r := _rng(8000 + seed_n)
		var m: SignalMask = _masks(_g5, r)
		var world: Dictionary = LeakProbe.random_world(m, r)
		var probes: Array[Vector3] = LeakProbe.probe_dirs(m, r)
		var other: Dictionary = LeakProbe.scramble_hidden(m, world, r)
		for name: String in gates:
			var q: SignalQuery = (gates[name] as GDScript).new(m)
			if LeakProbe.answers_with(q, world, probes) != LeakProbe.answers_with(q, other, probes):
				caught[name] = int(caught[name]) + 1
		if LeakProbe.naive_answers(_g5, world, probes) != LeakProbe.naive_answers(_g5, other, probes):
			open_caught += 1
	for name: String in gates:
		assert_gt(int(caught[name]), pairs / 2, "the check flags the '%s' leak" % name)
	assert_eq(open_caught, pairs, "reading the world directly always leaks")
	gut.p("[F051] leaks flagged in %d pairs: %s, no gate %d" % [pairs, str(caught), open_caught])


func test_answers_do_not_depend_on_list_order_or_carry_positions() -> void:
	var r := _rng(5104)
	var m := SignalMask.new(_g5)
	m.add_source(_g5.centers[1500], 150.0)
	var world: Dictionary = LeakProbe.random_world(m, r, 30)
	var q := SignalQuery.new(m)
	var items: Array = world["crews"]
	var flipped: Array = items.duplicate()
	flipped.reverse()
	var at: Vector3 = _g5.centers[1500]
	assert_eq(var_to_str(q.nearest(items, at)), var_to_str(q.nearest(flipped, at)))
	assert_eq(var_to_str(q.clusters(items, 40.0)), var_to_str(q.clusters(flipped, 40.0)))
	assert_eq(q.count(items), q.count(flipped))
	# Two seen things at exactly the same distance: the smaller id wins either way round.
	var twins: Array = [{"id": "b", "dir": _g5.centers[1500]}, {"id": "a", "dir": _g5.centers[1500]}]
	assert_eq(q.nearest(twins, at)["item"]["id"], "a")
	twins.reverse()
	assert_eq(q.nearest(twins, at)["item"]["id"], "a")
	var got: Array[Dictionary] = q.seen(items)
	assert_gt(got.size(), 0)
	got[0]["id"] = "changed"
	assert_ne(str(q.seen(items)[0]["id"]), "changed", "answers are copies")
	assert_eq(q.count([{"id": 1}, {"id": 2, "dir": "north"}, 7, null]), 0, "a thing with no place is never shown")
	assert_eq(q.nearest(items, Vector3.ZERO), {})
	var far := SignalMask.new(_g5)
	far.add_source(-_g5.centers[1500], 0.0)
	assert_eq(SignalQuery.new(far).nearest([{"id": "x", "dir": _g5.centers[1500]}], at), {}, "nothing seen: no distance at all")


# --- A real crew --------------------------------------------------------------------------------

func _crew_world() -> Dictionary:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g5.centers[100])
	crew.focus = lumi
	return {"crew": crew, "cells": cells, "surface": surface, "lumi": lumi}


func _crew_lists(crew: SphereCrew) -> Dictionary:
	return {"crews": CrewSignal.units(crew), "targets": CrewSignal.targets(crew), "bales": CrewSignal.bales(crew)}


func test_a_real_crew_out_of_signal_cannot_be_learned_about() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var r := _rng(5105)
	var mask: SignalMask = CrewSignal.lumi_mask(crew, 0)
	assert_eq(mask.source_count(), 1)
	var near: PackedInt32Array = _g5.cells_around(100, 3)
	var edge: PackedInt32Array = LeakProbe.edge_cells(mask)
	# Seen: three workers by Lumi (real bots), paint and a bale inside the first reach.
	for i: int in 3:
		crew.spawn(["scoopie", "haulbug", "scoopie"][i], 0, near[1 + i * 4])
	for c: int in [near[2], near[9], near[20]]:
		crew.set_zone_cell("clean", c, true)
	crew.bales.append({"id": 901, "cell": near[5], "dir": _g5.centers[near[5]], "value": 12.0, "units": 1.0, "claimed": ""})
	# Hidden: workers one hex past the edge and across the planet (records), paint and a bale there.
	var hidden_units: Array[Dictionary] = []
	for i: int in 4:
		hidden_units.append(crew.spawn("scoopie", 0, edge[i * 3] if i < 2 else _g5.cell_at(-_g5.centers[100].rotated(Vector3.UP, 0.1 * i))))
	crew.set_zone_cell("clean", edge[1], true)
	crew.bales.append({"id": 902, "cell": edge[4], "dir": _g5.centers[edge[4]], "value": 30.0, "units": 1.0, "claimed": ""})
	var world: Dictionary = _crew_lists(crew)
	var q := SignalQuery.new(mask)
	assert_eq(q.count(world["crews"]), 3, "the three by Lumi")
	assert_eq(q.count(world["targets"]), 3)
	assert_eq(q.count(world["bales"]), 1)
	assert_eq(world["crews"].size(), 7)
	var near_n: int = 0
	for u: Dictionary in crew.robots():
		near_n += 1 if crew.is_near(u) else 0
	assert_gt(near_n, 0, "real bots are part of the test")
	assert_lt(near_n, crew.robots().size(), "and so are far records")
	var probes: Array[Vector3] = LeakProbe.probe_dirs(mask, r)
	var before: String = LeakProbe.answers(mask, world, probes)
	var leaky_before: String = LeakProbe.naive_answers(_g5, world, probes)
	# Change the real crew out of signal: move, hire, give a job state, paint, unpaint, drop a bale.
	for step: int in 25:
		var u: Dictionary = hidden_units[step % hidden_units.size()]
		var d: Vector3 = LeakProbe.hidden_dir(mask, r, edge)
		if u["bot"] != null:
			(u["bot"] as SphereBot).dir = d
		(u["rec"] as Dictionary)["dir"] = d
		u["mode"] = ["idle", "go", "work", "haul"][step % 4]
		if step % 5 == 0:
			hidden_units.append(crew.spawn("haulbug", 0, _g5.cell_at(LeakProbe.hidden_dir(mask, r, edge))))
		var pc: int = _g5.cell_at(LeakProbe.hidden_dir(mask, r, edge))
		crew.set_zone_cell(["clean", "plant", "water"][step % 3], pc, step % 4 != 3)
		if step % 6 == 0:
			var bd: Vector3 = LeakProbe.hidden_dir(mask, r, edge)
			crew.bales.append({"id": 1000 + step, "cell": _g5.cell_at(bd), "dir": bd, "value": 5.0 * step, "units": 1.0, "claimed": ""})
		assert_eq(LeakProbe.answers(mask, _crew_lists(crew), probes), before, "step %d: a hidden change showed" % step)
	assert_ne(LeakProbe.naive_answers(_g5, _crew_lists(crew), probes), leaky_before, "the same changes do show without the gate")
	assert_gt(_crew_lists(crew)["crews"].size(), 7)
	# A change in signal must show: the gate hides, it does not freeze.
	crew.set_zone_cell("clean", near[30], true)
	assert_ne(LeakProbe.answers(mask, _crew_lists(crew), probes), before)


func test_levels_reveal_a_real_crew_step_by_step_and_zoom_reveals_nobody() -> void:
	var w: Dictionary = _crew_world()
	var crew: SphereCrew = w["crew"]
	var home: Vector3 = _g5.centers[100]
	var tangent: Vector3 = SphereMath.any_perpendicular(home)
	# One worker just inside each level's reach, further each time.
	var ladder: Array[float] = SignalMask.PROPOSED_LADDER_M
	for level: int in ladder.size():
		var metres: float = ladder[level] - 15.0
		var d: Vector3 = home.rotated(tangent, metres / _g5.radius_m)
		crew.spawn("scoopie", 0, _g5.cell_at(d), -1, "", "", d)
	var items: Array[Dictionary] = CrewSignal.units(crew)
	var last: int = 0
	for level: int in ladder.size():
		var q := SignalQuery.new(CrewSignal.lumi_mask(crew, level))
		var n: int = q.count(items)
		assert_gte(n, last, "level %d never loses a worker" % level)
		assert_gte(n, level + 1, "level %d reaches its worker" % level)
		for view_m: float in [5.0, 100.0, 5000.0, 1.0e9]:
			assert_lte(q.in_view(items, home, view_m).size(), n, "no zoom shows more than the signal holds")
			assert_eq(q.in_view(items, home, view_m).size() + q.offscreen(items, home, view_m).size(), n,
				"in view or pointed at, each seen worker once")
		assert_eq(q.in_view(items, home, 1.0e9).size(), n)
		last = n
	assert_eq(last, ladder.size())
	assert_eq(SignalQuery.new(CrewSignal.lumi_mask(crew, 0)).count(items), 1, "the first reach shows only the nearest of them")
