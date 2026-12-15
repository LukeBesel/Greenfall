extends RefCounted
## F080. Save and reload a working crew at every change of a crew record, twice in a row (two
## save generations), and account for everything it holds.
##
## The crew is the game's own SphereCrew on a bare globe (the F014 fixture: Scoopies and a Haul
## Bug round one scale, junk in a band of hexes). A save is what the game writes: SphereCrew
## .to_dict() passed through JSON, plus the cells' junk and state. A load is a new grid, new
## cells and a new SphereCrew fed with from_dict(). The caller owns GameState (sales are paid
## into the wallet by SphereCrew.cash) and must restore it.
##
## The ledger counts in cubes. Junk still on the ground and in hoppers is valued at what the
## crew would press it into (CrewRate.units_value, linear), so across any stretch of work
##     ground + hoppers + bales + cargo + cashed  stays the same,
## and across a save and load every term must come back exactly.

const HOME := 100
const HEX_M := 17.35
const STEP_S := 0.5


static func config(overrides: Dictionary = {}) -> Dictionary:
	var c := {"scoopies": 2, "drivers": 1, "ring": 2, "band": 2, "steps": 480, "seed": 1}
	c.merge(overrides, true)
	return c


## A world: {crew, grid, cells, rings}. `saved` (from save()) restores one, else a fresh one.
static func build(host: Node, c: Dictionary, saved: Dictionary = {}) -> Dictionary:
	var grid := SphereGrid.for_hex_size(5, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(cell: int) -> Vector3: return grid.centers[cell]
	var crew := SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	var first := int(c["ring"])
	var last := first + int(c["band"]) - 1
	crew.rings = maxi(crew.rings, last + 1)
	var w := {"crew": crew, "grid": grid, "cells": cells, "area": grid.cells_around(HOME, crew.rings + 3)}
	if not saved.is_empty():
		cells.junk = (saved["junk"] as PackedFloat32Array).duplicate()
		cells.state = (saved["state"] as PackedByteArray).duplicate()
		crew.from_dict(saved["crew"])
		return w
	var home := grid.centers[HOME]
	for cell: int in w["area"]:
		var rings := int(round(home.angle_to(grid.centers[cell]) * grid.radius_m / HEX_M))
		if rings >= first and rings <= last:
			continue
		cells.set_junk(cell, 0.0)
		cells.set_state(cell, 1)
	var work: int = grid.cells_around(HOME, first)[-1]
	for i: int in int(c["scoopies"]):
		crew.spawn("scoopie", 0, work, HOME)
	for i: int in int(c["drivers"]):
		crew.spawn("haulbug", 0, HOME, HOME)
	return w


## A save generation: the crew as the game writes it (through JSON, as the save file does), the
## cells, and the two things the crew writes outside itself: the cube wallet and the count of
## bales robots pressed. `step` is where the run stood.
static func save(w: Dictionary, at_step: int = 0) -> Dictionary:
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	return {"crew": JSON.parse_string(JSON.stringify(crew.to_dict())), "junk": cells.junk.duplicate(), "state": cells.state.duplicate(),
		"cubes": GameState.get_currency("cubes").to_float(), "robot_bales": float(GameState.stats.get("robot_bales", 0.0)), "step": at_step}


## Loads a generation into a new world. The random stream restarts from the step, so the same
## generation always continues the same way.
static func restore(host: Node, c: Dictionary, saved: Dictionary) -> Dictionary:
	GameState.currencies["cubes"] = BigNum.from_float(float(saved["cubes"]))
	GameState.stats["robot_bales"] = float(saved["robot_bales"])
	var w := build(host, c, saved)
	seed(100003 + int(saved["step"]))
	return w


static func drop(w: Dictionary) -> void:
	(w["crew"] as SphereCrew).free()


## Cubes a unit of junk becomes when a Mk I Scoopie presses it.
static func cubes_per_unit() -> float:
	return CrewRate.units_value([{"type": "scoopie", "tier": 0}], 1.0)


## Everything the crew holds, in cubes at bale value.
##   ground     junk still lying in the work area (every cell, also the last scraps of a cell
##              that already counts as clean)
##   taken      all the junk the robots ever scooped (their saved logs)
##   hoppers, bales, cargo   where scooped junk waits; sold = what the scale paid, at bale value
## Two sums must hold: ground + taken stays what the ground held at the start, and
## taken = hoppers + bales + cargo + sold. `gap` is the second one's error.
static func ledger(w: Dictionary) -> Dictionary:
	var crew: SphereCrew = w["crew"]
	var cells: SphereCells = w["cells"]
	var k := cubes_per_unit()
	var out := {"ground": 0.0, "taken": 0.0, "hoppers": 0.0, "bales": 0.0, "cargo": 0.0, "cashed": crew.cashed,
		"sold": crew.cashed / Hub.trade_mult(), "wallet": GameState.get_currency("cubes").to_float(),
		"stat_bales": float(GameState.stats.get("robot_bales", 0.0)),
		"bale_count": crew.bales.size(), "cargo_count": 0, "workers": [], "dirty": 0, "pressed": 0.0, "hauled": 0.0}
	for cell: int in w["area"]:
		out["dirty"] += 1 if cells.is_dirty(cell) else 0
		out["ground"] += crew.junk_left(cell) * crew.units_per(cell) * k
	for u: Dictionary in crew.units:
		out["hoppers"] += float(u["hopper"]) * k
		out["taken"] += float(u["log"]["junk"]) * k
		out["pressed"] += float(u["log"]["bales"])
		out["hauled"] += float(u["log"]["hauled"])
		for v: Variant in u["carry"]:
			out["cargo"] += float(v)
			out["cargo_count"] += 1
		out["workers"].append("%s/%s/%d/%d" % [u["name"], u["type"], int(u["tier"]), int(u["hub"])])
	for b: Dictionary in crew.bales:
		out["bales"] += float(b["value"])
	out["held"] = out["hoppers"] + out["bales"] + out["cargo"] + out["sold"]
	out["gap"] = out["held"] - out["taken"]
	out["total"] = out["ground"] + out["taken"]
	return out


## What changes when a record changes: each robot's mode and cargo count, the bales waiting.
static func signature(w: Dictionary) -> Array:
	var crew: SphereCrew = w["crew"]
	var s: Array = []
	for u: Dictionary in crew.units:
		s.append("%s:%d" % [u["mode"], (u["carry"] as Array).size()])
	s.append("bales:%d" % crew.bales.size())
	return s


static func step(w: Dictionary, n: int = 1) -> void:
	var crew: SphereCrew = w["crew"]
	for i: int in n:
		crew.run_far(STEP_S, STEP_S)


## The uninterrupted run: the ledger at the end and every step at which a record changed
## ({step, who, from, to}; `who` is the robot's index or "bales").
static func baseline(host: Node, overrides: Dictionary = {}) -> Dictionary:
	var c := config(overrides)
	seed(int(c["seed"]) * 7919 + 17)
	var w := build(host, c)
	var start := ledger(w)
	var transitions: Array = []
	var prev := signature(w)
	var worst := 0.0
	for i: int in int(c["steps"]):
		step(w)
		var now := signature(w)
		for j: int in now.size():
			if now[j] != prev[j]:
				transitions.append({"step": i + 1, "who": j, "from": prev[j], "to": now[j]})
		prev = now
		worst = maxf(worst, absf(float(ledger(w)["total"]) - float(start["total"])))
	var out := {"start": start, "end": ledger(w), "transitions": transitions, "worst_drift": worst}
	drop(w)
	return out


## Run to `at` steps, save and load, run `gap` more steps, save and load again, run to the end.
## With `rollback` the second load takes the FIRST generation again (a player going back to the
## older save): the run then continues from `at`, and must end exactly as a run that loaded that
## generation once. Returns the ledgers on both sides of each load and at the end.
static func interrupted(host: Node, at: int, gap: int, overrides: Dictionary = {}, rollback: bool = false) -> Dictionary:
	var c := config(overrides)
	seed(int(c["seed"]) * 7919 + 17)
	var w := build(host, c)
	var start := ledger(w)
	var out := {"start": start, "loads": []}
	var steps := int(c["steps"])
	var done := 0
	var first: Dictionary = {}
	for stop: int in [mini(at, steps), mini(at + gap, steps)]:
		step(w, stop - done)
		done = stop
		var before := ledger(w)
		var saved := save(w, stop)
		if first.is_empty():
			first = saved
		elif rollback:
			saved = first
			before = out["loads"][0]["before"]
			done = int(first["step"])
		drop(w)
		w = restore(host, c, saved)
		out["loads"].append({"step": done, "before": before, "after": ledger(w)})
	step(w, steps - done)
	out["end"] = ledger(w)
	drop(w)
	return out


## What a save and load changed, as a list of plain sentences (empty = nothing).
static func load_faults(before: Dictionary, after: Dictionary) -> Array[String]:
	var faults: Array[String] = []
	if before["workers"] != after["workers"]:
		faults.append("workers %s became %s" % [before["workers"], after["workers"]])
	for key: String in ["bale_count", "cargo_count", "dirty"]:
		if int(before[key]) != int(after[key]):
			faults.append("%s %d became %d" % [key, before[key], after[key]])
	for key: String in ["hoppers", "bales", "cargo", "cashed", "taken", "pressed", "hauled", "wallet", "stat_bales"]:
		if absf(float(before[key]) - float(after[key])) > 1e-9:
			faults.append("%s %.9f became %.9f" % [key, before[key], after[key]])
	# Junk on the ground is stored as 32-bit floats: allow that rounding, nothing more.
	if absf(float(before["ground"]) - float(after["ground"])) > 1e-4:
		faults.append("ground %.6f became %.6f" % [before["ground"], after["ground"]])
	if absf(float(after["gap"])) > 1e-6:
		faults.append("scooped junk and what is held differ by %.9f" % after["gap"])
	return faults


## Every step at which a record changes, the step before each, and both again `gap` steps
## later for each gap: interrupted() at each, checked against the uninterrupted run.
## Returns {runs, loads, faults[], rows[] ({at, gap, kind, d_taken, d_sold, d_ground})}.
static func sweep(host: Node, gaps: Array, overrides: Dictionary = {}) -> Dictionary:
	var base := baseline(host, overrides)
	var steps := int(config(overrides)["steps"])
	var kinds: Dictionary = {}  # step -> the changes that happen on it
	for t: Dictionary in base["transitions"]:
		var label := "bale list" if t["who"] == (base["start"]["workers"] as Array).size() else "%s > %s" % [t["from"], t["to"]]
		for s: int in [int(t["step"]) - 1, int(t["step"])]:
			if s < 1 or s >= steps:
				continue
			if not kinds.has(s):
				kinds[s] = []
			var mark := label if s == int(t["step"]) else "before " + label
			if not (mark in kinds[s]):
				kinds[s].append(mark)
	var out := {"base": base, "runs": 0, "loads": 0, "faults": [], "rows": [], "ground_rounding": 0.0}
	var points: Array = kinds.keys()
	points.sort()
	for at: int in points:
		for gap: int in gaps:
			var r := interrupted(host, at, int(gap), overrides)
			out["runs"] += 1
			for l: Dictionary in r["loads"]:
				out["loads"] += 1
				out["ground_rounding"] = maxf(out["ground_rounding"], absf(float(l["before"]["ground"]) - float(l["after"]["ground"])))
				for f: String in load_faults(l["before"], l["after"]):
					out["faults"].append("load at step %d (run %d+%d): %s" % [l["step"], at, gap, f])
			var e: Dictionary = r["end"]
			if absf(float(e["gap"])) > 1e-6:
				out["faults"].append("run %d+%d ends with scooped junk and holdings %.9f apart" % [at, gap, e["gap"]])
			if float(e["total"]) > float(r["start"]["total"]) + 1e-3:
				out["faults"].append("run %d+%d ends with more than it started with" % [at, gap])
			if absf((float(e["wallet"]) - float(r["start"]["wallet"])) - float(e["cashed"])) > 1e-6:
				out["faults"].append("run %d+%d: the wallet moved by other than the crew's sales" % [at, gap])
			if absf((float(e["stat_bales"]) - float(r["start"]["stat_bales"])) - float(e["pressed"])) > 1e-6:
				out["faults"].append("run %d+%d: the pressed-bales count and the robots' logs disagree" % [at, gap])
			if e["workers"] != r["start"]["workers"]:
				out["faults"].append("run %d+%d: crew changed to %s" % [at, gap, e["workers"]])
			out["rows"].append({"at": at, "gap": gap, "kinds": kinds[at],
				"d_taken": float(e["taken"]) - float(base["end"]["taken"]),
				"d_sold": float(e["sold"]) - float(base["end"]["sold"]),
				"d_pressed": float(e["pressed"]) - float(base["end"]["pressed"]),
				"d_hauled": float(e["hauled"]) - float(base["end"]["hauled"]),
				"lost": float(r["start"]["total"]) - float(e["total"])})
	out["points"] = points
	return out


## The numbers of a ledger that two identical runs must share, for exact comparison.
static func fingerprint(l: Dictionary) -> Array:
	return [l["ground"], l["taken"], l["hoppers"], l["bales"], l["cargo"], l["cashed"], l["bale_count"], l["cargo_count"],
		l["dirty"], l["pressed"], l["hauled"], l["workers"]]
