extends GutTest
## The country houses and field landmarks between Verdance's towns (planet/sites/hinter_houses.gd,
## hinter_landmarks.gd), and how Hinterland mends them.


func _box(g: BuildingDetail.Geo) -> AABB:
	var b := AABB(g.v[0], Vector3.ZERO)
	for p: Vector3 in g.v:
		b = b.expand(p)
	return b


func test_a_house_stays_on_its_plot() -> void:
	for a: Array in [Hinterland.ARCH[0], Hinterland.ARCH[1]]:
		for vi: int in Hinterland.VARIANTS:
			for fine: bool in [true, false]:
				var g := BuildingDetail.Geo.new()
				HinterHouses.build(g, a[1], a[2], a[3], vi, fine)
				var b: AABB = _box(g)
				var say: String = "%s %d %s" % [a[0], vi, "near" if fine else "far"]
				assert_lt(maxf(-b.position.x, b.end.x), float(a[1]) * 0.5 + 0.1, say + " across")
				assert_lt(maxf(-b.position.z, b.end.z), float(a[2]) * 0.5 + 0.35, say + " deep, steps and gutter aside")
				assert_lt(b.position.y, -2.5, say + " reaches down a slope")
				assert_lt(g.tri_count(), 4500 if fine else 400, say)


func test_landmarks_stand_on_their_plots_and_their_solids_in_them() -> void:
	for what: String in HinterLandmarks.KINDS:
		assert_has(Hinterland.PROPS, what)
		assert_lte(-Hinterland.PROPS.find(what) - 1, Hinterland.K_FIELD, "a landmark's kind")
		var k: Array = HinterLandmarks.KINDS[what]
		var g := BuildingDetail.Geo.new()
		HinterLandmarks.build(g, what)
		assert_lt(g.tri_count(), 3000, what)
		assert_lt(_box(g).position.y, -2.5, what + " reaches down a slope")
		var plot := Rect2(-float(k[0]) * 0.5, -float(k[1]) * 0.5, k[0], k[1])
		for part: Array in k[3]:
			assert_true(plot.encloses(part[0]), what + ": a solid part outside the plot")


## Wherever a ruin has a hole or a board, the mended house has the pane or the tiles for it.
func test_a_ruin_has_pieces_to_lose_and_to_gain() -> void:
	for vi: int in Hinterland.VARIANTS:
		var g := BuildingDetail.Geo.new()
		HinterHouses.build(g, 9.0, 8.0, 1, vi, true)
		var gone: int = 0
		var fresh: int = 0
		for w: Vector2 in g.u2:
			gone += 1 if int(w.y + 0.5) & BuildingDetail.F_GONE else 0
			fresh += 1 if int(w.y + 0.5) & BuildingDetail.F_NEW else 0
		assert_gt(gone, 0, "look %d" % vi)
		assert_gt(fresh, 0, "look %d" % vi)


func test_a_house_is_mended_when_the_ground_round_it_is_clean() -> void:
	var h := Hinterland.new()
	h.grid = SphereGrid.for_hex_size(5, 10.0)
	h.cells = SphereCells.new(h.grid.cell_count())
	var c: int = h.grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	for o: int in h.grid.cells_around(c, 1):
		h.cells.state[o] = 0
		h.cells.junk[o] = 1.0
	assert_false(h._share_clean(c), "all dirty")
	h.cells.state[c] = 1
	h.cells.junk[c] = 0.0
	assert_false(h._share_clean(c), "its own hex is not enough")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.instance_count = 1
	h._drawn = [[mm, PackedInt32Array([c])]]
	h._mended[c] = 0.0
	assert_false(h._mend_step(), "nothing to do yet")
	for o: int in h.grid.neighbors(c):
		h.cells.state[o] = 1
		h.cells.junk[o] = 0.0
	assert_true(h._share_clean(c))
	var steps: int = 0
	while h._mend_step() and steps < 100:
		steps += 1
	assert_between(steps, 5, 40, "it takes a moment")
	assert_almost_eq(float(h._mended[c]), 1.0, 0.001)
	h.free()
