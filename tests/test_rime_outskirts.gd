extends GutTest
## [rime] The land between Rime's bases (planet/planets/rime/rime_outskirts.gd): the pipeline joins
## every base, nothing stands on a base, the trestles leave room to walk through, and the same
## seed gives the same land.

const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var hubs: Array[Vector3] = []


func before_all() -> void:
	grid = SphereGrid.for_freq(64)
	terrain = SphereTerrain.new(grid, 4471)
	cells = SphereCells.new(grid.cell_count())
	var a: float = 900.0 / terrain.R
	hubs = [Vector3.UP, Vector3.UP.rotated(Vector3.RIGHT, a), Vector3.UP.rotated(Vector3.FORWARD, a * 1.3), Vector3.UP.rotated(Vector3.RIGHT, -a * 1.6)]


func _make(with_cells: SphereCells = null) -> Node3D:
	var use: SphereCells = with_cells if with_cells != null else cells
	var host := Node3D.new()
	add_child_autofree(host)
	var focus := Node3D.new()
	host.add_child(focus)
	focus.global_position = Vector3.UP * terrain.R
	var n: Node3D = Outskirts.build(host, {"planet": "rime", "grid": grid, "terrain": terrain, "cells": use, "hubs": hubs, "seed": 77, "keep_out": null, "focus": focus})
	n.call("_plan_all")
	return n


func _all(n: Node3D) -> Array:
	var out: Array = []
	for store: Dictionary in [n.get("_line"), n.get("_scat")]:
		for ch: int in store:
			out.append_array(store[ch])
	return out


func test_the_pipeline_joins_every_base_as_one_tree() -> void:
	var n: Node3D = _make()
	var edges: Array = n.get("_edges")
	assert_eq(edges.size(), hubs.size() - 1, "a tree over N bases has N - 1 runs")
	var seen: Dictionary = {0: true}
	for pass_i: int in edges.size():
		for e: Dictionary in edges:
			if seen.has(e["a"]) or seen.has(e["b"]):
				seen[e["a"]] = true
				seen[e["b"]] = true
	assert_eq(seen.size(), hubs.size(), "every base is on the pipeline")
	assert_gt(int((n.get("stats") as Dictionary)["trestles"]), 100)
	assert_gt(int((n.get("stats") as Dictionary)["camps"]), 0)


func test_nothing_stands_on_a_base() -> void:
	var n: Node3D = _make()
	for ch: int in grid.chunk_count():
		n.call("_decide_chunk", ch)
	var names: PackedStringArray = n.get("NAMES")
	var end_m: float = float(n.get("HUB_END_M"))
	var free_m: float = float(n.get("HUB_FREE_M"))
	var bad: Array = []
	var kinds: Dictionary = {}
	for e: Array in _all(n):
		var nm: String = names[int(e[0])]
		kinds[nm] = true
		var p: Vector3 = (e[1] as Transform3D).origin
		var near: float = INF
		for h: Vector3 in hubs:
			near = minf(near, h.angle_to(p.normalized()) * terrain.R)
		var limit: float = end_m - 3.0 if nm in ["Riser", "Pipe", "Trestle", "Valve", "Pier"] else (end_m + 6.0 if nm in ["Pole", "Lamp"] else free_m)
		if near < limit:
			bad.append("%s at %.0f m" % [nm, near])
		assert_almost_eq(p.length() - terrain.R - terrain.height(p.normalized()), 0.0, 6.0, "%s sits on the terrain" % nm)
	assert_eq(bad, [], "nothing nearer a base than its limit")
	for want: String in ["Pipe", "Trestle", "Riser", "Pole", "HutA", "SpireA", "SlabA"]:
		assert_true(kinds.has(want) or (want == "HutA" and kinds.has("HutB")), "the land has a %s" % want)


func test_the_same_seed_gives_the_same_land() -> void:
	var a: Array = _all(_make())
	var b: Array = _all(_make())
	assert_eq(a.size(), b.size())
	var same: bool = true
	for i: int in mini(a.size(), b.size()):
		if a[i][0] != b[i][0] or not (a[i][1] as Transform3D).origin.is_equal_approx((b[i][1] as Transform3D).origin):
			same = false
			break
	assert_true(same, "kinds and places match")


## Open water as an oval on the middle of the run between bases 0 and 1 (half-sizes in metres).
func _lake(half_along: float, half_across: float) -> SphereCells:
	var wet := SphereCells.new(grid.cell_count())
	var mid: Vector3 = (hubs[0] + hubs[1]).normalized()
	var along: Vector3 = (hubs[1] - hubs[0]).normalized()
	var across: Vector3 = mid.cross(along).normalized()
	for c: int in grid.cells_within(mid, maxf(half_along, half_across) + 30.0):
		var p: Vector3 = (grid.centers[c] - mid) * terrain.R
		if Vector2(p.dot(along) / half_along, p.dot(across) / half_across).length() < 1.0:
			wet.state[c] = 5
	return wet


func _on_water(n: Node3D, wet: SphereCells) -> Dictionary:
	var names: PackedStringArray = n.get("NAMES")
	var out: Dictionary = {}
	for e: Array in _all(n):
		if wet.state[grid.cell_at((e[1] as Transform3D).origin)] == 5:
			var nm: String = names[int(e[0])]
			out[nm] = int(out.get(nm, 0)) + 1
	return out


func test_the_pipeline_goes_round_a_pond() -> void:
	var wet: SphereCells = _lake(45.0, 45.0)
	var n: Node3D = _make(wet)
	var st: Dictionary = n.get("stats")
	assert_gt(int(st["wet_straight"]), 0, "the pond lies on the plain line")
	assert_eq(int(st["piers"]), 0, "a pond is gone round, not bridged")
	assert_eq(_on_water(n, wet), {}, "nothing of the line stands in the pond")
	assert_eq(int(st["line_near_hub"]), 0)


func test_a_wide_water_is_crossed_on_piers() -> void:
	var wet: SphereCells = _lake(60.0, 400.0)
	var n: Node3D = _make(wet)
	for ch: int in grid.chunk_count():
		n.call("_decide_chunk", ch)
	var st: Dictionary = n.get("stats")
	assert_gt(int(st["piers"]), 3, "the crossing has piers")
	var on: Dictionary = _on_water(n, wet)
	assert_gt(int(on.get("Pier", 0)), 3)
	for nm: String in on:
		assert_true(nm in ["Pier", "Pipe"], "only piers and pipe over water, not %s" % nm)
