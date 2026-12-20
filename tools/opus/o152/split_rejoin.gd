extends GutTest
## O152: touching painted zones split (a middle tile erased) and rejoined (repainted) with save
## round trips (crew.to_dict -> JSON -> from_dict) at every stage, on the real SphereCrew, checked
## tick by tick by the O041 ledger (tools/opus/o152/order_fuzz.gd): one completion cue per finished
## connected patch, no tile credited twice, no lost completion, no orphan claim.
## Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o152/split_rejoin.gd -gexit
## Env: O152_SEEDS (300 random runs), O152_CREW (base|o041), O152_HOT=1 also a save round trip
## in the tick after any painted tile turns clean.

const Fuzz := preload("res://tools/opus/o152/order_fuzz.gd")


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


## A chain of n cells, each touching the next and no other (so erasing an inner one splits it).
static func chain(g: SphereGrid, start: int, n: int) -> Array[int]:
	var out: Array[int] = [start]
	while out.size() < n:
		var best := -1
		var best_d := -1.0
		for nb: int in g.neighbors(out[-1]):
			if out.has(nb):
				continue
			var ok := true
			for c: int in out.slice(0, out.size() - 1):
				if g.neighbors(c).has(nb):
					ok = false
			if not ok:
				continue
			var d := g.distance_m(nb, out[0])
			if d > best_d:
				best_d = d
				best = nb
		if best < 0:
			break
		out.append(best)
	return out


func _crew(g: SphereGrid, s: int, f: Fuzz, crew_kind: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = s * 3301 + 152
	var n := r.randi_range(1, 3)
	var team: Array = []
	for i: int in n:
		team.append([["scoopie", "multibot"][r.randi_range(0, 1)], r.randi_range(0, 3)])
	var crew := f.build(g, s * 17 + 152, team, r.randi_range(0, 1), [0, 0, 1, 2][r.randi_range(0, 3)], false, crew_kind)
	add_child(crew)


## The scripted stages. "R" = save round trip. Cells are chain indices.
const SCRIPTS := {
	"split-R-rejoin": [["P", [0, 1, 2, 3, 4]], ["E", [2]], ["R"], ["P", [2]]],
	"R-split-rejoin": [["P", [0, 1, 2, 3, 4]], ["R"], ["E", [2]], ["P", [2]]],
	"split-rejoin-R": [["P", [0, 1, 2, 3, 4]], ["E", [2]], ["P", [2]], ["R"]],
	"R-every-step": [["P", [0, 1, 2, 3, 4]], ["R"], ["E", [2]], ["R"], ["P", [2]], ["R"]],
	"half-clean-split-R-rejoin": [["P", [0, 1, 2, 3, 4]], ["L", [0, 1]], ["E", [2]], ["R"], ["P", [2]]],
	"split-half-done-R-rejoin": [["P", [0, 1, 2, 3, 4]], ["E", [2]], ["L", [3, 4]], ["R"], ["P", [2]]],
	"two-splits-R-rejoin": [["P", [0, 1, 2, 3, 4, 5, 6]], ["E", [2, 4]], ["R"], ["P", [4]], ["R"], ["P", [2]]],
	"rejoin-over-clean-R": [["P", [0, 1, 3, 4]], ["L", [2]], ["R"], ["P", [2]]],
}


func _schedule(f: Fuzz, cells: Array[int], script: Array, gap: float, r: RandomNumberGenerator) -> void:
	var t := 0.0
	for step: Array in script:
		var pick: Array[int] = []
		if step.size() > 1:
			for i: int in step[1]:
				if i < cells.size():
					pick.append(cells[i])
		match str(step[0]):
			"P":
				f.ops.append({"t": t, "kind": "cells", "cells": pick, "size": 0, "r": r.randi()})
			"E":
				f.ops.append({"t": t, "kind": "erase_cells", "cells": pick, "size": 0, "r": r.randi()})
			"R":
				f.ops.append({"t": t, "kind": "reload", "size": 0, "r": r.randi()})
			"L":
				for c: int in pick:
					f.ops.append({"t": t, "kind": "lumi_cell", "cell": c, "size": 0, "r": r.randi()})
		t += r.randf_range(0.0, gap)


func test_split_rejoin() -> void:
	measure(int(env("O152_SEEDS", "300")), env("O152_CREW", "base"), OS.has_environment("O152_HOT"), true)
	pass_test("measured")


## Runs every script for seeds 1..seeds. Returns per-script totals: runs, faulty (a ledger fault:
## double cue, lost cue, orphan claim, credited twice or never), unfinished (paint still open at
## 1800 s, reported apart), cues, lines.
func measure(seeds: int, crew_kind: String, hot: bool, report: bool) -> Dictionary:
	var g := Fuzz.new_grid()
	var totals := {}
	for name: String in SCRIPTS:
		totals[name] = {"runs": 0, "faulty": 0, "unfinished": 0, "cues": 0, "lines": []}
	for s: int in range(1, seeds + 1):
		for name: String in SCRIPTS:
			var r := RandomNumberGenerator.new()
			r.seed = s * 131 + name.hash()
			var f := Fuzz.new()
			_crew(g, s, f, crew_kind)
			var ring := r.randi_range(2, 6)
			var pool := g.cells_around(Fuzz.HUB, ring)
			var start: int = pool[r.randi_range(0, pool.size() - 1)]
			var cells := chain(g, start if start != Fuzz.HUB else pool[0], 7)
			# A "gap" of 0 puts every stage in the same tick; larger gaps let robots clean in between.
			_schedule(f, cells, SCRIPTS[name], [0.0, 2.0, 15.0, 60.0][s % 4], r)
			if hot:
				# Save round trip in the very tick after any painted tile turns clean (the completion edge).
				var was := {}
				while f.t < 1800.0 and not f.finished():
					var now := {}
					for c: int in f.painted:
						if not f.crew.cells.is_dirty(c):
							now[c] = true
					for c: int in now:
						if not was.has(c):
							f.ops.insert(f._op_i, {"t": f.t, "kind": "reload", "size": 0, "r": 0})
							break
					was = now
					f.tick()
				f.run(f.t)  # the tail ticks and END checks
			else:
				f.run(1800.0)
			var tt: Dictionary = totals[name]
			tt["runs"] += 1
			tt["cues"] += f.cue_total
			var bad: Array = []
			var open := false
			for line: String in f.faults:
				if not line.contains("END") or line.contains("credited"):
					bad.append(line)
				else:
					open = true
			if open:
				tt["unfinished"] += 1
			if not bad.is_empty():
				tt["faulty"] += 1
				if (tt["lines"] as Array).size() < 6:
					(tt["lines"] as Array).append("seed %d gap-class %d: %s" % [s, s % 4, " | ".join(bad.slice(0, 3))])
			f.crew.free()
	if report:
		for name: String in SCRIPTS:
			var tt: Dictionary = totals[name]
			print("[o152] %s%s %-26s runs %d faulty %d unfinished %d cues %d" % [crew_kind, " hot" if hot else "", name, tt["runs"], tt["faulty"], tt["unfinished"], tt["cues"]])
			for line: String in tt["lines"]:
				print("[o152fault] %s %s" % [name, line])
	return totals
