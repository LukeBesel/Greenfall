extends GutTest
## F023 numbers. Not part of the suite:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f023/measure.gd -gexit
## Same seeded town for every policy: a hub region with a lake and ground that
## is partly clean already, no paint. Prints one [f023] line per policy and
## crew size.

const Probe := preload("res://tools/fable/f021/dispatch_probe.gd")
const Outward := preload("res://systems/fable/f023/outward.gd")
const LIMIT_S := 40000.0


## A lake east of the hub and one tile in six already clean.
static func town(p: Probe, layout_seed: int) -> void:
	var g := p.grid
	var rng := RandomNumberGenerator.new()
	rng.seed = layout_seed
	var lake: int = g.cells_around(Probe.HUB, 4)[-1]
	for c: int in g.cells_around(lake, 1 + layout_seed % 2):
		p.crew.cells.set_state(c, 5)
		p.crew.cells.set_junk(c, 0.0)
	for c: int in g.cells_around(Probe.HUB, Probe.RINGS + 1):
		if p.crew.cells.state[c] != 5 and rng.randf() < 0.16:
			p.crew.cells.set_state(c, 1)
			p.crew.cells.set_junk(c, 0.0)
		elif p.crew.cells.state[c] != 5:
			p.crew.cells.set_junk(c, 0.4 + 0.6 * rng.randf())


## {travel_m, cells, done_s, idle_s, ring_s: {k: seconds}, stranded_avg, far_trips}
static func run(p: Probe, n: int, limit_s: float = LIMIT_S) -> Dictionary:
	var g := p.grid
	var crew := p.crew
	var ring_of := {}
	for r: int in range(0, Probe.RINGS + 2):
		for c: int in g.cells_around(Probe.HUB, r):
			if not ring_of.has(c):
				ring_of[c] = r
	var work := {}
	for c: int in ring_of:
		if crew.cells.is_dirty(c) and g.distance_m(c, Probe.HUB) < crew.region_m():
			work[c] = true
	var at := {}
	for i: int in n:
		var u := crew.spawn("scoopie", 0, g.neighbors(Probe.HUB)[i % 6], Probe.HUB)
		at[u["name"]] = int(u["rec"]["cell"])
	var ring_s := {}
	var stranded_sum := 0.0
	var samples := 0
	var seen := 0
	var travel := 0.0
	var far_trips := 0
	while p.t < limit_s:
		p.step(5.0)
		while seen < p.jobs.size():
			var j: Dictionary = p.jobs[seen]
			var d := g.distance_m(int(at[j["name"]]), int(j["cell"]))
			travel += d
			if d > 60.0:
				far_trips += 1
			at[j["name"]] = int(j["cell"])
			seen += 1
		var reach := 0
		var left := 0
		var dirty_ring := {}
		for c: int in work:
			if crew.cells.is_dirty(c):
				left += 1
				dirty_ring[int(ring_of[c])] = int(dirty_ring.get(int(ring_of[c]), 0)) + 1
			else:
				reach = maxi(reach, int(ring_of[c]))
		var stranded := 0
		var inner_dirty := 0
		for k: int in range(0, Probe.RINGS + 2):
			inner_dirty += int(dirty_ring.get(k, 0))
			if k <= reach - 2:
				stranded += int(dirty_ring.get(k, 0))
			if inner_dirty == 0 and not ring_s.has(k):
				ring_s[k] = p.t
		stranded_sum += stranded
		samples += 1
		if left == 0:
			break
	var idle := 0.0
	for u: Dictionary in crew.units:
		idle += float(u["log"]["idle_s"])
	return {"travel_m": travel, "cells": work.size(), "done_s": p.t, "idle_s": idle, "ring_s": ring_s,
		"stranded_avg": stranded_sum / maxf(samples, 1.0), "far_trips": far_trips}


func test_measure() -> void:
	var g := Probe.new_grid()
	for n: int in [2, 4, 8]:
		for layout: int in [1, 2]:
			for policy: Array in [["nearest-first (today)", -2], ["outward band 0", 0], ["outward band 1", 1], ["outward band 2", 2], ["outward auto band", Outward.AUTO]]:
				var p := Probe.new()
				add_child_autofree(p.build(g, 23))
				town(p, layout)
				var picker: Outward = null
				if int(policy[1]) >= Outward.AUTO:
					picker = Outward.new(int(policy[1]))
					p.crew.idle_picker = picker.pick
				var r := run(p, n)
				var rs: Dictionary = r.ring_s
				print("[f023] town %d, %d cleaners, %s: %d tiles in %.0f s, travel %.0f m (%.1f m per tile), trips over 60 m %d, rings 3/6/9 clean at %s/%s/%s s, stranded inner tiles (avg) %.1f, idle %.0f s%s" % [
					layout, n, policy[0], r.cells, r.done_s, r.travel_m, r.travel_m / maxf(r.cells, 1.0), r.far_trips,
					rs.get(3, "-"), rs.get(6, "-"), rs.get(9, "-"), r.stranded_avg, r.idle_s,
					(", band picks %d, handed back %d" % [picker.stats.banded, picker.stats.fallback]) if picker else ""])
	pass_test("measured")
