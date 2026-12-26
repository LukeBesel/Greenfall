extends GutTest
## [orbit] SphereShell: the far shell's big-hex map aggregates the fine hexes it covers and
## follows them as they are cleaned and planted.


func _setup(lv: int = 4) -> Array:
	var g := SphereGrid.new()
	g.generate(lv)
	g.radius_m = SphereGrid.radius_for(lv, 10.0)
	var t := SphereTerrain.new(g, 7)
	var cells := SphereCells.new(g.cell_count())
	return [g, t, cells]


func test_every_fine_cell_has_one_owner() -> void:
	var s: Array = _setup()
	var sh := SphereShell.new(s[0], s[2], s[1], 2)
	var total: int = 0
	for c: int in sh.coarse.cell_count():
		total += sh._start[c + 1] - sh._start[c]
		assert_eq(sh.owner_of(c), c, "coarse ids are fine ids")
	assert_eq(total, (s[0] as SphereGrid).cell_count())


func test_shares_follow_cleaning_and_planting() -> void:
	var s: Array = _setup()
	var cells: SphereCells = s[2]
	var sh := SphereShell.new(s[0], cells, s[1], 2)
	var c: int = 5
	var a: Color = sh._img_a.get_pixel(c, 0)
	assert_almost_eq(a.r, 1.0, 0.01, "all junk at first")
	for k: int in range(sh._start[c], sh._start[c + 1]):
		var i: int = sh._members[k]
		cells.set_junk(i, 0.0)
		cells.set_state(i, 4)  # RESTORED
	assert_eq(sh.update(1.0), 1, "one big hex re-aggregated")
	a = sh._img_a.get_pixel(c, 0)
	assert_almost_eq(a.r, 0.0, 0.01, "no junk left")
	assert_almost_eq(a.b, 1.0, 0.01, "fully green")


func test_mesh_is_one_fan_per_hex() -> void:
	var s: Array = _setup()
	var sh := SphereShell.new(s[0], s[2], s[1], 3)
	var m: ArrayMesh = sh.build_mesh()
	var n: int = sh.coarse.cell_count()
	# 12 pentagons (5 tris) + the rest hexagons (6 tris).
	assert_eq(int(sh.stats["tris"]), 12 * 5 + (n - 12) * 6)
	assert_not_null(m)


## Round a base the flat ground meets the hills within a few fine hexes: the shell once stood over the water there.
func test_the_shell_lies_under_the_ground_round_a_base() -> void:
	var s: Array = _setup(5)
	var g: SphereGrid = s[0]
	var t: SphereTerrain = s[1]
	t.set_noise(30.0, 0.006, 0.0, 0.05)  # hills far steeper than a planet's
	var dir: Vector3 = g.centers[700]
	t.reserve_site(700, 40.0, 30.0)
	var sh := SphereShell.new(g, s[2], t, 3)
	var before: float = _worst(sh, dir, false)
	var after: float = _worst(sh, dir, true)
	assert_gt(before, 0.0, "without it the shell stands out of the ground here")
	assert_lt(after, -SphereShell.UNDER_M + 0.05)


## The most the shell stands over the ground round a base (m).
func _worst(sh: SphereShell, dir: Vector3, sunk: bool) -> float:
	var hc := PackedFloat32Array()
	for c: Vector3 in sh.coarse.centers:
		hc.append(sh.terrain.height(c))
	var ht := PackedFloat32Array()
	for c: Vector3 in sh.coarse.tri_center:
		ht.append(sh.terrain.height(c))
	if sunk:
		sh._sink(hc, ht)
	var most: float = -INF
	for i: int in sh.fine.cells_within(dir, 80.0):
		var d: Vector3 = sh.fine.centers[i]
		var fan: PackedInt32Array = sh._fan_at(d, sh.owner_of(i))
		assert_eq(fan.size(), 3)
		var a: Vector3 = sh.coarse.centers[fan[0]] * (sh.terrain.R + hc[fan[0]])
		var b: Vector3 = sh.coarse.tri_center[fan[1]] * (sh.terrain.R + ht[fan[1]])
		var c: Vector3 = sh.coarse.tri_center[fan[2]] * (sh.terrain.R + ht[fan[2]])
		var n: Vector3 = (b - a).cross(c - a)
		most = maxf(most, a.dot(n) / d.dot(n) - sh.drop - sh.terrain.R - sh.terrain.height(d))
	return most


## The later planets' grids are cut in one go, so their first cells are not the big hexes' own.
func test_every_small_hex_belongs_to_the_big_one_over_it() -> void:
	var g := SphereGrid.for_freq(36, 20.0)
	var sh := SphereShell.new(g, SphereCells.new(g.cell_count()), SphereTerrain.new(g, 7), 3)
	sh._map_cells_walk(g.cell_count(), sh.coarse.cell_count())  # not from a file
	var wrong: int = 0
	for i: int in g.cell_count():
		var at: float = g.centers[i].dot(sh.coarse.centers[sh.owner_of(i)])
		for c: int in sh.coarse.neighbors(sh.owner_of(i)):
			if g.centers[i].dot(sh.coarse.centers[c]) > at + 1e-6:
				wrong += 1
				break
	assert_eq(wrong, 0)
