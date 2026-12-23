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
		assert_true(nm in ["Pier", "Pipe", "BergA", "BergB", "Arch", "SlabA", "SlabB", "SlabC"], "only piers, pipe and ice over water, not %s" % nm)


## Free ground round `at` on a 0.5 m grid, `half` metres each way, with every collider box near
## it grown by Lumi's radius. Returns [free cells, free cells a flood from the border reaches].
func _flood(n: Node3D, at: Vector3, half: float) -> Array:
	const STEP := 0.5
	const LUMI_R := 0.45
	var up: Vector3 = at.normalized()
	var f: Basis = SphereGrid.frame(up)
	var w: int = int(half * 2.0 / STEP)
	var solid := PackedByteArray()
	solid.resize(w * w)
	for e: Array in n.call("entries_near", up, half * 2.0 + 40.0):
		for bx: Array in n.call("collider_boxes", e):
			var xf: Transform3D = bx[0]
			var sz: Vector3 = bx[1]
			if xf.origin.distance_to(at) > half * 1.5 + sz.length():
				continue
			var inv: Transform3D = xf.affine_inverse()
			for iz: int in w:
				for ix: int in w:
					# (Lumi's body from the knee to the head, at the ground's height here)
					var gp: Vector3 = at + f.x * ((ix + 0.5) * STEP - half) + f.z * ((iz + 0.5) * STEP - half)
					var gd: Vector3 = gp.normalized()
					var base: Vector3 = gd * (terrain.R + terrain.height(gd))
					for hgt: float in [0.4, 1.0, 1.6]:
						var q: Vector3 = inv * (base + gd * hgt)
						if absf(q.x) < sz.x * 0.5 + LUMI_R and absf(q.z) < sz.z * 0.5 + LUMI_R and absf(q.y) < sz.y * 0.5:
							solid[iz * w + ix] = 1
	var free: int = 0
	for v: int in solid:
		free += 1 - v
	var seen := PackedByteArray()
	seen.resize(w * w)
	var stack: Array[int] = []
	for i: int in w * w:  # (from every free cell of the border)
		if solid[i] == 0 and (i < w or i >= w * (w - 1) or i % w == 0 or i % w == w - 1):
			seen[i] = 1
			stack.append(i)
	var reached: int = 0
	while not stack.is_empty():
		var i: int = stack.pop_back()
		reached += 1
		for o: int in [i - 1, i + 1, i - w, i + w]:
			if o < 0 or o >= w * w or seen[o] == 1 or solid[o] == 1:
				continue
			if (o == i - 1 and i % w == 0) or (o == i + 1 and o % w == 0):
				continue
			seen[o] = 1
			stack.append(o)
	return [free, reached]


func test_lumi_can_walk_round_everything_solid_and_under_the_pipe() -> void:
	var wet: SphereCells = _lake(60.0, 400.0)  # (so the land has piers too)
	var n: Node3D = _make(wet)
	for ch: int in grid.chunk_count():
		n.call("_decide_chunk", ch)
	for job: Callable in n.get("_mesh_jobs"):  # (the collider boxes are set as each mesh is made)
		job.call()
	var names: PackedStringArray = n.get("NAMES")
	var seen: Dictionary = {}
	var checked: int = 0
	for e: Array in _all(n):
		var nm: String = names[int(e[0])]
		var cap: int = 6 if nm in ["HutA", "HutB", "Valve", "Riser", "Pier", "Trestle"] else 2
		if int(seen.get(nm, 0)) >= cap or not (n.get("_col") as Dictionary).has(e[0]):
			continue
		seen[nm] = int(seen.get(nm, 0)) + 1
		var p: Vector3 = (e[1] as Transform3D).origin
		var r: Array = _flood(n, p.normalized() * (terrain.R + terrain.height(p.normalized())), 22.0)
		checked += 1
		assert_eq(int(r[1]), int(r[0]), "no shut-in pocket near a %s (free %d, reached %d)" % [nm, r[0], r[1]])
	assert_gt(checked, 20)
	# Under the pipe: the gap between a trestle's legs and the headroom below its beam.
	var col: Dictionary = n.get("_col")
	var legs: Array = col[names.find("Trestle")]
	var gap: float = absf((legs[0][0] as Vector3).x - (legs[1][0] as Vector3).x) - (legs[0][1] as Vector3).x
	assert_gt(gap, 2.4, "room between a trestle's legs")
	assert_gt(float(n.get("PIPE_H")) - 0.66, 2.6, "headroom under the crossbeam")
	assert_false(col.has(names.find("Pipe")), "the pipe itself is overhead, not a wall")
	var pier: Array = col[names.find("Pier")]
	assert_gt(absf((pier[0][0] as Vector3).x - (pier[1][0] as Vector3).x) - (pier[0][1] as Vector3).x, 1.5, "room between a pier's caissons")


# --- What stands alone (rime_land.gd) ----------------------------------------------------------

func test_every_base_has_something_to_look_at_all_round() -> void:
	var n: Node3D = _make()
	var land: Array = n.get("_land")
	var tall: Array = n.get("LAND_TALL")
	var first: int = (n.get("NAMES") as PackedStringArray).find("CragA")
	assert_gt(land.size(), 30)
	for h: Vector3 in hubs:
		var near: int = 0
		var high: int = 0
		var kinds: Dictionary = {}
		for l: Array in land:
			var m: float = h.angle_to(l[0]) * terrain.R
			if m < 440.0:
				assert_gte(int(l[1]), first)
				near += 1
				high += 1 if tall.has(l[1]) else 0
				kinds[l[1]] = true
		assert_gt(near, 7, "things within 440 m of a base")
		assert_gt(high, 1, "tall ones that show over the horizon")
		assert_gt(kinds.size(), 5, "and they differ")


func test_what_stands_alone_keeps_clear_of_bases_pipe_trail_and_each_other() -> void:
	var n: Node3D = _make()
	for ch: int in grid.chunk_count():
		n.call("_decide_chunk", ch)
	var names: PackedStringArray = n.get("NAMES")
	var info: Dictionary = n.get("LAND")
	var land: Array = n.get("_land")
	var line := PackedVector3Array()
	for e: Array in _all(n):
		if names[int(e[0])] in ["Trestle", "Pole", "HutA", "HutB", "Lamp", "Valve"]:
			line.append((e[1] as Transform3D).origin)
	for i: int in land.size():
		var at: Vector3 = land[i][0]
		var r: float = land[i][2]
		for h: Vector3 in hubs:
			assert_gt(h.angle_to(at) * terrain.R - r, float(n.get("HUB_FREE_M")))
		var gap: float = INF
		for p: Vector3 in line:
			gap = minf(gap, p.angle_to(at) * terrain.R - r)
		assert_gt(gap, 3.0, "%s and the pipe or trail" % names[int(land[i][1])])
		for j: int in i:
			var m: float = (land[j][0] as Vector3).angle_to(at) * terrain.R
			assert_gt(m, r + float(land[j][2]) + 2.2, "room to walk between two")
			if land[j][1] == land[i][1]:
				assert_gt(m, float(info[land[i][1]][3]) - 1.0, "not the same thing twice in one view")


func test_the_shapes_are_light_grounded_and_solid_where_they_look_it() -> void:
	var n: Node3D = _make()
	for job: Callable in n.get("_mesh_jobs"):
		job.call()
	var names: PackedStringArray = n.get("NAMES")
	var col: Dictionary = n.get("_col")
	for k: int in range(names.find("CragA"), names.size()):
		var m: Mesh = ((n.get("_mm") as Array)[k] as MultiMeshInstance3D).multimesh.mesh
		var box: AABB = m.get_aabb()
		assert_lt(box.position.y, 0.0, "%s reaches under the ground" % names[k])
		var tris: int = 0
		for s: int in m.get_surface_count():
			tris += AutoLod.triangles(m.surface_get_arrays(s))
		var works: bool = k >= names.find("Derrick")
		assert_lt(tris, 40000 if works else 4500, "%s: triangles" % names[k])  # (the works have a far version)
		if names[k] == "Sastrugi":
			assert_lt(box.end.y, 0.7, "carved snow is walked over")
			continue
		assert_true(col.has(k), "%s is solid" % names[k])
		for c: Array in col.get(k, []):
			var part := AABB((c[0] as Vector3) - (c[1] as Vector3) * 0.5, c[1])
			assert_true(box.grow(0.3).intersects(part))
			assert_gt(part.position.x, box.position.x - 0.3, "%s: no unseen wall" % names[k])
			assert_lt(part.end.x, box.end.x + 0.3)


## Every hex must stay cleanable: what stands on it leaves most of it open for the junk that lies there.
func test_no_hex_is_lost_under_what_stands_alone() -> void:
	var n: Node3D = _make()
	for job: Callable in n.get("_mesh_jobs"):
		job.call()
	var info: Dictionary = n.get("LAND")
	var names: PackedStringArray = n.get("NAMES")
	var worst: Dictionary = {}
	for e: Array in _all(n):
		if not info.has(e[0]):
			continue
		var boxes: Array = n.call("collider_boxes", e)
		var at: Vector3 = (e[1] as Transform3D).origin.normalized()
		for c: int in grid.cells_around(grid.cell_at(at), 1):
			var f: Basis = SphereGrid.frame(grid.centers[c])
			var open: int = 0
			var all: int = 0
			for ix: int in range(-10, 11):
				for iz: int in range(-10, 11):
					var d: Vector3 = (grid.centers[c] + (f.x * ix + f.z * iz) / terrain.R).normalized()
					if grid.cell_at_from(d, c) != c:
						continue
					all += 1
					var p: Vector3 = d * (terrain.R + terrain.height(d) + 0.8)
					var hit: bool = false
					for bx: Array in boxes:
						var q: Vector3 = (bx[0] as Transform3D).affine_inverse() * p
						hit = hit or (absf(q.x) < bx[1].x * 0.5 and absf(q.z) < bx[1].z * 0.5)
					open += 0 if hit else 1
			var share: float = float(open) / maxf(all, 1.0)
			worst[names[int(e[0])]] = minf(share, float(worst.get(names[int(e[0])], 1.0)))
	gut.p(worst)
	for k: String in worst:
		assert_gt(float(worst[k]), 0.35, "%s leaves room on every hex" % k)
