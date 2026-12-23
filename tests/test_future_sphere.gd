extends GutTest
## [orbE] The Future Layer on the globe: per-cell plans from SphereCells.level are deterministic,
## grow with the level and never shrink, clamp above Thriving, and sit on the cell's ground plane
## in its local frame (local up, not world up).


func test_plan_grows_with_level_and_is_deterministic() -> void:
	var last: int = 0
	for lv: int in range(0, 6):
		var n: int = FutureLayer.count(FutureLayerSphere.plan_cell(4242, lv, 5.8))
		assert_true(n >= last, "level %d keeps every piece of level %d" % [lv, lv - 1])
		last = n
	assert_lt(last, 10, "a cell holds a few real objects at most")
	assert_eq(FutureLayer.count(FutureLayerSphere.plan_cell(4242, 0, 5.8)), 0)
	assert_eq(FutureLayer.count(FutureLayerSphere.plan_cell(4242, 4, 5.8)), FutureLayer.count(FutureLayerSphere.plan_cell(4242, 4, 5.8)))


func test_show_level_clamps() -> void:
	assert_eq(FutureLayerSphere.show_level(0), 0)
	assert_eq(FutureLayerSphere.show_level(3), 3)
	assert_eq(FutureLayerSphere.show_level(15), 5)


func test_to_world_uses_the_local_frame() -> void:
	var up := Vector3(1, 1, 0).normalized()
	var f: Basis = SphereGrid.frame(up)
	var plane: Array = [f, up * 1840.0, 0.0, 0.0]
	var t := Transform3D(Basis.IDENTITY, Vector3(0, 2.0, 0))  # 2 m above the cell centre
	var w: Transform3D = FutureLayerSphere.to_world(plane, t)
	assert_almost_eq(w.origin.length(), 1842.0, 0.01)
	assert_gt(w.basis.y.normalized().dot(up), 0.999, "piece up = local up")
	var side: Transform3D = FutureLayerSphere.to_world([f, up * 1840.0, 0.1, 0.0], Transform3D(Basis.IDENTITY, Vector3(3.0, 0, 0)))
	assert_almost_eq((side.origin - up * 1840.0).dot(up), 0.3, 0.001, "follows the ground slope")


func test_cell_slots_inside_the_hex() -> void:
	for p: Vector3 in FutureLayerSphere.cell_slots(99, 5.8):
		assert_lt(p.length(), 5.8 * 0.7)


func test_planter_keeps_its_footprint_and_roots_in_the_existing_soil() -> void:
	var pot := FutureLayerSphere._planter_mesh()
	assert_eq(pot.get_surface_count(), 1, "the plant shares the rim draw")
	assert_lte(pot.surface_get_array_index_len(0), 96 * 3)
	var surface := pot.surface_get_arrays(0)
	var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = surface[Mesh.ARRAY_COLOR]
	var rooted := false
	var leaves := false
	var radius := 0.0
	for i: int in points.size():
		var p := points[i]
		radius = maxf(radius, Vector2(p.x, p.z).length())
		rooted = rooted or (absf(p.x) + absf(p.z) < 0.01 and p.y * 1.3 <= 0.2)
		leaves = leaves or (p.y > 0.23 and tones[i].g > tones[i].r)
	assert_lte(radius, 0.5)
	assert_lt(pot.get_aabb().position.y, 0.0, "the foot beds into sloping ground")
	assert_true(rooted and leaves, "green shoots emerge from the soil")


## Restored land stays quiet: most cells get nothing, nothing floats, nothing is cyan or magenta,
## nothing pulses, and no seams, signs or platforms are planned on the globe.
func test_restored_land_is_sparse_and_calm() -> void:
	var empty: int = 0
	var with_planter: int = 0
	var with_lens: int = 0
	for cell: int in range(1000, 1400):
		var p: Dictionary = FutureLayerSphere.plan_cell(cell, 5, 5.8)
		if FutureLayer.count(p) == 0:
			empty += 1
		with_planter += 1 if not (p["planter"]["xf"] as Array).is_empty() else 0
		with_lens += 1 if not (p["orb"]["xf"] as Array).is_empty() else 0
		for ch: String in ["line", "sign", "platform"]:
			assert_eq((p[ch]["xf"] as Array).size(), 0, "no %s on a restored cell" % ch)
		assert_eq((p["movers"] as Array).size() + (p["labels"] as Array).size(), 0)
		for ch: String in FutureLayerSphere.CHANNELS:
			for t: Transform3D in p[ch]["xf"]:
				assert_lt(t.origin.y, 1.5, "nothing floats: every piece stands on the ground")
		for k: int in (p["orb"]["xf"] as Array).size():
			var col: Color = p["orb"]["col"][k]
			assert_true(col.r >= col.g and col.g > col.b, "lamp lenses are warm, never cyan or magenta")
			assert_eq(float((p["orb"]["cus"][k] as Color).g), FutureLayer.K_STEADY, "lenses are steady")
	assert_gt(empty, 240, "most Thriving cells get nothing (%d of 400 empty)" % empty)
	assert_between(with_planter, 40, 140)
	assert_between(with_lens, 20, 110)


## A pot planned onto a town's road stands on the pavement beside it, past anything in the way.
func test_pieces_planned_on_a_road_stand_on_the_pavement() -> void:
	var blocks := {}
	for x: int in range(-3, 4):
		for z: int in range(-3, 4):
			blocks[Vector2i(x, z)] = true
	var kerb := (CityLayout.PITCH - CityLayout.ROAD_W) * 0.5
	for q: Vector2 in [Vector2(18, 18), Vector2(17.2, 19), Vector2(-18.4, 2), Vector2(3, 17), Vector2(13.4, 0), Vector2(-20, -54.5)]:
		var s := FutureLayerSphere.off_road(q, 120.0, blocks, [])
		var l := (s - (s / CityLayout.PITCH).round() * CityLayout.PITCH).abs()
		var edge := maxf(l.x, l.y)
		assert_lt(edge, kerb - 0.65, "%s is clear of the carriageway" % q)
		assert_gt(edge, kerb - CityLayout.WALK_W, "%s is on the pavement" % q)
		assert_lt(s.distance_to(q), 10.0, "%s stays near its own cell" % q)
	assert_eq(FutureLayerSphere.off_road(Vector2(5, 3), 120.0, blocks, []), Vector2(5, 3), "a lot's pot stays")
	assert_eq(FutureLayerSphere.off_road(Vector2(200, 18), 120.0, blocks, []), Vector2(200, 18), "outside the town too")
	var car := Rect2(10.0, -1.5, 3.0, 3.0)
	var past := FutureLayerSphere.off_road(Vector2(15, 0), 120.0, blocks, [car])
	assert_false(car.grow(0.7).has_point(past), "past a wall")
	assert_eq(FutureLayerSphere.off_road(Vector2(15, 0), 120.0, blocks, [Rect2(0, -30, 20, 60)]), Vector2.INF, "no room: none")


## Pots of a laid (or half laid) chunk that stand on a carriageway of the town.
func _pots_on_the_road(job: Dictionary, town: VerdanceSite) -> int:
	var inv := town.global_transform.affine_inverse()
	var buf: PackedFloat32Array = job["bufs"]["planter"]
	var kerb := (CityLayout.PITCH - CityLayout.ROAD_W) * 0.5
	var on_road := 0
	for k: int in int(job["counts"]["planter"]):
		var o := k * 20
		var l := inv * (Vector3(buf[o + 3], buf[o + 7], buf[o + 11]) + (job["origin"] as Vector3))
		var q := Vector2(l.x, l.z)
		var lot := (q - (q / CityLayout.PITCH).round() * CityLayout.PITCH).abs()
		if q.length() < town.town_r - 1.0 and maxf(lot.x, lot.y) > kerb:
			on_road += 1
	return on_road


## A town that comes up while a chunk is being laid: what was planned before its streets were known
## is thrown away, not swapped in.
func test_a_town_built_while_a_chunk_is_being_laid_starts_that_chunk_over() -> void:
	var grid := SphereGrid.for_freq(48, 5.8)
	var cells := SphereCells.new(grid.cell_count())
	cells.level.fill(5)
	var streamer: SphereStreamer = autofree(SphereStreamer.new())
	var layer: FutureLayerSphere = add_child_autofree(FutureLayerSphere.new())
	layer.set_process(false)
	layer.setup(grid, SphereTerrain.new(grid), cells, streamer)
	var prefab: SitePrefab = add_child_autofree(SitePrefab.new())
	prefab.content = Node3D.new()
	prefab.add_child(prefab.content)
	var town := VerdanceSite.new()
	town.layout = CityLayout.new(town.seed_value, VerdanceSite.START_EXTENT)
	prefab.content.add_child(town)
	var up: Vector3 = grid.centers[0]
	town.global_transform = Transform3D(SphereGrid.frame(up), up * (grid.radius_m + layer.terrain.height(up)))
	var c := -1
	for near: int in grid.chunks_within(up, 60.0):
		var job := layer._start_job(near)
		while int(job["idx"]) < (job["cells"] as PackedInt32Array).size() * 3 / 4:
			layer._step_job(job, 20)
		if _pots_on_the_road(job, town) > 0:
			layer._job = job
			c = near
			break
	assert_gt(c, -1, "a chunk is half laid with a pot where the road will be")
	if c < 0:
		return
	layer._on_site_built(0, prefab)
	assert_true(layer._job.is_empty(), "the half laid chunk is dropped")
	assert_true(layer._queue.has(c), "and laid again")
	var again := layer._start_job(c)
	while not layer._step_job(again, 100000):
		pass
	assert_gt(int(again["counts"]["planter"]), 0)
	assert_eq(_pots_on_the_road(again, town), 0, "no pot on the road")
	# A chunk on the far side of the planet carries on.
	var far := layer._start_job(grid.cell_chunk[grid.cell_at(-up)])
	layer._job = far
	layer._on_site_built(0, prefab)
	assert_same(layer._job, far)
	layer._job = {}
