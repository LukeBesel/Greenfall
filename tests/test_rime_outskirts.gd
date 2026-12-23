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


func _make() -> Node3D:
	var host := Node3D.new()
	add_child_autofree(host)
	var focus := Node3D.new()
	host.add_child(focus)
	focus.global_position = Vector3.UP * terrain.R
	var n: Node3D = Outskirts.build(host, {"planet": "rime", "grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "seed": 77, "keep_out": null, "focus": focus})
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
		var limit: float = end_m - 3.0 if nm in ["Riser", "Pipe", "Trestle", "Valve"] else (end_m + 6.0 if nm in ["Pole", "Lamp"] else free_m)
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
