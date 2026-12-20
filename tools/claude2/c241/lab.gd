extends RefCounted
## [C241] Shared fixtures for the streaming lab (tests/test_c2_241.gd and tools/claude2/c241/lab_*.gd).

const Probe := preload("res://tools/claude2/c241/probe_streamer.gd")
const SEED := 4471
const HOME := Vector3(0.2, 0.9, 0.3)


## Verdance-sized world (level 7, 163,842 hexes, 642 chunks, R 1,840 m) by default.
static func world(level: int = 7, water_every: int = 0) -> Dictionary:
	var g: SphereGrid = SphereGrid.for_hex_size(level, 10.0)
	var t := SphereTerrain.new(g, SEED)
	var cells := SphereCells.new(g.cell_count())
	if water_every > 0:
		for i: int in range(0, g.cell_count(), water_every):
			cells.state[i] = 5
	return {"grid": g, "terrain": t, "cells": cells}


## quality: OrbitQuality preset (0 Low .. 3 Ultra). The far shell is not built (deferred).
static func streamer(parent: Node, w: Dictionary, quality: int = 1, script: Script = Probe) -> SphereStreamer:
	var s: SphereStreamer = script.new()
	s.set_process(false)
	parent.add_child(s)
	OrbitQuality.apply_streamer(s, quality, (w["grid"] as SphereGrid).radius_m)
	s.setup(w["grid"], w["terrain"], w["cells"], ShaderMaterial.new(), true)
	return s


static func home_dir(w: Dictionary) -> Vector3:
	var g: SphereGrid = w["grid"]
	return g.centers[g.cell_at(HOME)]


## Point on the great circle through `d0` (orbit axis fixed), `ang` radians along, `alt` m up.
static func orbit_pos(w: Dictionary, d0: Vector3, ang: float, alt: float) -> Vector3:
	var axis: Vector3 = d0.cross(Vector3(0.31, -0.2, 0.93)).normalized()
	var d: Vector3 = d0.rotated(axis, ang)
	var t: SphereTerrain = w["terrain"]
	return t.ground(d) + d * alt


static func pct(sorted: Array, p: float) -> float:
	if sorted.is_empty():
		return 0.0
	return float(sorted[clampi(int(ceil(p * sorted.size())) - 1, 0, sorted.size() - 1)])


static func summary(vals: Array) -> String:
	var v: Array = vals.duplicate()
	v.sort()
	return "median %.2f p95 %.2f peak %.2f n %d" % [pct(v, 0.5), pct(v, 0.95), float(v[-1]) if not v.is_empty() else 0.0, v.size()]
