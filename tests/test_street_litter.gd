extends GutTest
## Street litter stays in the same four batches while the cell is unloaded
## and reloaded. Check the worker's buffers directly, including on headless.


func test_tin_and_paper_seats_follow_the_same_bank_as_their_sweep_points() -> void:
	var heights := PackedFloat32Array()
	var side := SphereLitter.HG_N
	var step := SphereLitter.CELL_R * 2.0 / float(side - 1)
	# Two slopes plus a twist, so that all four samples affect the tangent.
	for j: int in side:
		for i: int in side:
			var x := i * step - SphereLitter.CELL_R
			var z := j * step - SphereLitter.CELL_R
			heights.append(0.12 * x - 0.21 * z + 0.02 * x * z)
	for p: Vector2 in [Vector2(3.65, -1.44), Vector2(-4.5, 2.75), Vector2(0.54, 1.9)]:
		var seat := SphereLitter.BankSeat.new()
		var h := SphereLitter._grid_h(heights, p.x, p.y, seat)
		assert_almost_eq(h, 0.12 * p.x - 0.21 * p.y + 0.02 * p.x * p.y, 0.00001)
		assert_eq(h, SphereLitter._grid_h(heights, p.x, p.y))
		var normal := Vector3(-0.12 - 0.02 * p.y, 1.0, 0.21 - 0.02 * p.x).normalized()
		var paper := seat.basis * Basis(Vector3.UP, 1.23)
		assert_almost_eq(paper.y.dot(normal), 1.0, 0.00001)
		assert_almost_eq(paper.x.dot(normal), 0.0, 0.00001)
		var tin := paper * Basis(Vector3.RIGHT, PI * 0.5)
		assert_almost_eq(tin.z.dot(normal), -1.0, 0.00001)
	var flat := SphereLitter.BankSeat.new()
	flat.basis = Basis(Vector3.RIGHT, 0.5)
	heights.fill(0.3)
	SphereLitter._grid_h(heights, 0.2, -0.3, flat)
	assert_eq(flat.basis, Basis.IDENTITY)


func test_streamed_scraps_follow_the_bank_without_moving_their_sweep_origins() -> void:
	var lit := SphereLitter.new()
	lit.set_process(false)
	add_child_autofree(lit)
	await lit._build_meshes()
	lit.grid = SphereGrid.for_hex_size(5, 10.0)
	lit.terrain = SphereTerrain.new(lit.grid, 4471)
	var c := 1000
	lit._job_ctx = {"q": 0, "n_mesh": 4, "rem": {c: 0.0}, "piles": {c: []}}
	var data := lit._compute_cell(c)
	var xf: Transform3D = data["xf"]
	var heights := lit._height_grid(lit.grid.centers[c], xf.basis, xf.origin)
	var seat := SphereLitter.BankSeat.new()
	for m: int in 4:
		var stride := 16 if m == 0 else 12
		var buf: PackedFloat32Array = data["bufs"][m]
		var pts: PackedVector3Array = data["pts"][m]
		var slopes := 0
		var worst := 0.0
		for i: int in pts.size():
			var k := stride * i
			var p := Vector3(buf[k + 3], buf[k + 7], buf[k + 11])
			SphereLitter._grid_h(heights, p.x, p.z, seat)
			if seat.basis.y.y > 0.9995:
				continue
			slopes += 1
			var n := seat.basis.y
			# All four meshes roll about X. It must stay parallel to the bank.
			var side := Vector3(buf[k], buf[k + 4], buf[k + 8]).normalized()
			worst = maxf(worst, absf(side.dot(n)))
			assert_eq(pts[i], xf * p)
			if slopes == 12:
				break
		assert_gt(slopes, 0, "a sloping bank in batch %d" % m)
		assert_lt(worst, 0.0001)


func test_drifts_follow_the_kerb_and_leave_the_road_readable() -> void:
	var blocks := {Vector2i.ZERO: true}
	var half: float = (CityLayout.PITCH - CityLayout.ROAD_W) * 0.5
	var lane := SphereLitter._street(Vector3(18, 0, 0), 120.0, blocks)
	var kerb := SphereLitter._street(Vector3(half, 0, 0), 120.0, blocks)
	var pavement := SphereLitter._street(Vector3(0, 0, half - 0.7), 120.0, blocks)
	assert_almost_eq(lane.x, 0.03, 0.001)
	assert_almost_eq(pavement.x, 0.02, 0.001)
	assert_lt(lane.y, 0.0)
	assert_gt(kerb.y, 0.5)
	assert_almost_eq(absf(kerb.z - pavement.z), PI * 0.5, 0.001)
	assert_eq(SphereLitter._street(Vector3(12, 0, 0), 120.0, {}).x, 0.0, "no missing slab lift")
	assert_eq(SphereLitter._street(Vector3.ZERO, 120.0, blocks).x, 0.0)
	assert_eq(SphereLitter.FOLDS.size(), SphereLitter.KINDS.size())
	assert_lt(SphereLitter._lane_bias(0.86), 0.0, "wheel ruts")
	assert_gt(SphereLitter._lane_bias(2.25), 0.5, "maintenance lane shoulder")
	assert_eq(SphereLitter._lane_bias(3.6), 0.0, "outside the lane")


func test_a_part_clean_rebuild_keeps_the_same_survivors_and_draw_count() -> void:
	var lit := SphereLitter.new()
	lit.set_process(false)
	add_child_autofree(lit)
	await lit._build_meshes()
	assert_true(lit._art)
	assert_eq(lit._meshes.size(), 4)
	assert_eq(lit._item_mats.size(), 2)
	assert_eq(JunkLod._tris(lit._meshes[0]), 4)
	for slot: int in [1, 2]:
		var item: Mesh = lit._meshes[slot]
		assert_lte(JunkLod._tris(item), 24)
		assert_ne(item.surface_get_material(0), lit._item_mats[slot])
		assert_almost_eq(lit._seats[slot].y, item.get_aabb().end.z, 0.0001)
	lit.grid = SphereGrid.for_hex_size(5, 10.0)
	lit.terrain = SphereTerrain.new(lit.grid, 4471)
	var c := 1000
	var flat := lit.terrain.reserve_site(c, 90.0, 12.0)
	var inv: Transform3D = (flat["transform"] as Transform3D).affine_inverse()
	inv.origin.x += 13.5  # centre the test cell over a kerb
	var town := {"inv": inv, "radius": 86.0, "blocks": {Vector2i.ZERO: true}}
	lit._job_ctx = {"q": 0, "n_mesh": 4, "rem": {c: 0.0}, "piles": {c: []}, "towns": [town]}
	var full := lit._compute_cell(c)
	lit._job_ctx["rem"][c] = 0.5
	var partial := lit._compute_cell(c)
	for m: int in 4:
		var stride := 16 if m == 0 else 12
		var old: PackedFloat32Array = full["bufs"][m]
		var thresholds: PackedFloat32Array = full["thr"][m]
		var expected := PackedFloat32Array()
		var lowest := INF
		var highest := -INF
		for i: int in thresholds.size():
			var base := i * stride
			var point := Vector3(old[base + 3] + 13.5, 0, old[base + 11])
			var gap := old[base + 7] - SphereLitter._street(point, 86.0, town["blocks"]).x
			if m == 0:
				gap -= absf(old[base + 6]) * 0.5  # lower edge of a folded sheet
			else:
				gap -= old[base + 5] * lit._seats[m].x - old[base + 6] * lit._seats[m].y
				if m == 3:
					gap -= 0.012  # scan shader's ground sink
			lowest = minf(lowest, gap)
			highest = maxf(highest, gap)
			if thresholds[i] >= 0.45:
				expected.append_array(old.slice(i * stride, (i + 1) * stride))
		assert_gt(lowest, -0.004)
		assert_lt(highest, 0.014)
		assert_gt(expected.size(), 0)
		assert_lt(expected.size(), old.size())
		assert_true(expected == partial["bufs"][m], "same position, pose and finish in batch %d" % m)
	lit._apply_cell(c, partial)
	var count := lit.piece_count()
	assert_eq(lit._cell[c]["mms"].size(), 4)
	var mouth: Vector3 = partial["pts"][0][0]
	var swept := lit.sweep(mouth, 1.0)
	assert_gt(swept, 0)
	assert_eq(lit.piece_count(), count - swept)
	assert_eq(lit.sweep(mouth, 1.0), 0, "cannot sweep a scrap twice")
	lit._drop(c)
	assert_eq(lit.piece_count(), 0)
