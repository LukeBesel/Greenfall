extends "res://tools/opus/o239/o041/order_fuzz.gd"
## O239: O041's order fuzz with two additions and no change to its ledger.
##  - build_with(): the same set-up as build(), for any SphereCrew script
##    (base, the O041 fix, or a planted mutant from mutants.gd).
##  - run_until(): stop as soon as a witness predicate holds. Used only where a
##    test asserts that a defect shows (a base run); runs that must prove the
##    absence of faults still use run() to the end.

const Measure := preload("res://tools/opus/o239/o041/measure_one.gd")


func build_with(p_grid: SphereGrid, run_seed: int, team: Array, haulers: int, limit: int, script: Script) -> SphereCrew:
	seed(run_seed)
	rng.seed = run_seed
	grid = p_grid
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	for c: int in grid.cell_count():
		cells.junk[c] = rng.randf_range(0.3, 1.0)
	cells.refresh_all()
	crew = (script.new() if script != null else SphereCrew.new()) as SphereCrew
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.area_finished.connect(func(n: int) -> void: cues.append(n))
	for i: int in team.size():
		var at: int = grid.cells_around(HUB, 1)[i % 7]
		crew.spawn(str(team[i][0]), int(team[i][1]), at, HUB, "", "clean")
	for i: int in haulers:
		crew.spawn("haulbug", 0, HUB, HUB)
	if limit > 0:
		crew.set_zone_count("clean", limit, HUB)
	return crew


## Same seeds and timeline as Measure.one (O041), any crew script, not yet run.
static func make(g: SphereGrid, s: int, mix_name: String, parent: Node, script: Script = null, n_ops: int = 12, span: float = 900.0) -> Object:
	var r := RandomNumberGenerator.new()
	r.seed = s * 104729 + mix_name.hash()
	var team := random_team(r)
	var f = load("res://tools/opus/o239/fast_fuzz.gd").new()
	var crew: SphereCrew = f.build_with(g, s * 31 + mix_name.length(), team["team"], int(team["haulers"]), int(team["limit"]), script)
	parent.add_child(crew)
	f.plan(n_ops, span, Measure.MIXES[mix_name])
	return f


## Ticks until `stop(self)` holds (true) or the run ends as run() would (false).
func run_until(limit_s: float, stop: Callable) -> bool:
	while t < limit_s and not finished():
		tick()
		if stop.call(self):
			return true
	return false


func ledger_faults() -> Array[String]:
	var out: Array[String] = []
	for line: String in faults:
		if line.contains(" L1") or line.contains(" L2") or line.contains(" L3") or line.contains(" L4"):
			out.append(line)
	return out


func worked() -> int:
	var n := 0
	for c: Dictionary in completions:
		if bool(c["worked"]):
			n += 1
	return n


## O041's tick() with two exact short cuts (O239). The checks and their order
## are unchanged; equivalence_probe.gd compares every summary and fault line
## against the original tick() on all of O041's recorded seeds.
##  1. With no tile removed this tick, no patch can complete: the expected cue
##     list is empty and no completion is recorded, so the components of the
##     paint before the tick are not needed.
##  2. With no painted tile clean, no patch is all clean: L3 has nothing live,
##     so the components of the paint after the tick are not needed.
var fast_tick := true


func tick() -> void:
	if not fast_tick:
		super()
		return
	while _op_i < ops.size() and float(ops[_op_i]["t"]) <= t:
		_apply(ops[_op_i])
		_op_i += 1
	var before: Dictionary = (crew.zones.get("clean", {}) as Dictionary).duplicate()
	for c: int in before:
		if not painted.has(c):
			_fault("crew paint has %d the ledger never painted" % c)
	for c: int in painted:
		if not before.has(c):
			_fault("ledger paint %d missing from crew zone before tick" % c)
			painted.erase(c)
	cues.clear()
	crew.tick(STEP_S)
	t += STEP_S
	var after: Dictionary = crew.zones.get("clean", {})
	var removed := {}
	for c: int in before:
		if not after.has(c):
			removed[c] = true
	var expect: Array[int] = []
	if not removed.is_empty():
		for comp: Array in _components(before):
			var gone := 0
			for c: int in comp:
				if removed.has(c):
					gone += 1
			if gone == 0:
				continue
			if gone != comp.size():
				_fault("L4 partial removal: %d of %d tiles of patch at %d" % [gone, comp.size(), comp[0]])
			var worked := false
			for c: int in comp:
				if crew.cells.is_dirty(c):
					_fault("L4 dirty tile %d removed from paint" % c)
				painted.erase(c)
				if pending.has(c):
					worked = true
					pending.erase(c)
					credited[c] = int(credited.get(c, 0)) + 1
					if int(credited[c]) > 1:
						_fault("L2 tile %d credited twice" % c)
			if worked:
				expect.append(comp.size())
			completions.append({"t": t, "size": comp.size(), "worked": worked, "cells": comp})
			if worked:
				_local_watch(comp)
	var got: Array[int] = cues.duplicate()
	got.sort()
	expect.sort()
	if got != expect:
		_fault("L1/L2 cues %s expected %s" % [str(got), str(expect)])
	cue_total += cues.size()
	_check_claims()
	var live := {}
	var any_clean := false
	for c: int in after:
		if not crew.cells.is_dirty(c):
			any_clean = true
			break
	if any_clean:
		for comp: Array in _components(after):
			var all_clean := true
			for c: int in comp:
				if crew.cells.is_dirty(c):
					all_clean = false
					break
			if all_clean:
				var key: int = comp[0]
				live[key] = true
				if not _clean_since.has(key):
					_clean_since[key] = t
				elif t - float(_clean_since[key]) > LAG_S:
					_fault("L3 clean patch at %d (%d tiles) still painted %.1f s" % [key, comp.size(), t - float(_clean_since[key])])
					_clean_since[key] = t
	for k: int in _clean_since.keys():
		if not live.has(k):
			_clean_since.erase(k)
	_measure()
