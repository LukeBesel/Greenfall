extends GutTest
## [bellford] The Wend through the start city (planet/bellford/bellford_river.gd, data/bellford.json):
## a river past the pad town, the pad on the west bank, a straight stretch for the bridge, a span
## that covers the water, and the same river on every build (a load carves it again).
## The bridge broken, repaired and crossed with real keys: tools/walk_bellford.gd.

var _p: PlanetData
var _sea: float
var _g: Dictionary


func _survey() -> PlanetData:
	var grid := SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	var lv: int = SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ)
	var p: PlanetData = PlanetData.new(4471, lv, GlobeSpec.HEX_M) if lv >= 0 else PlanetData.new(4471, 0, GlobeSpec.HEX_M, GeoSphere.from_grid(grid))
	p.generate()
	return p


func before_all() -> void:
	_p = _survey()
	var se: PackedFloat32Array = _p.elevation.duplicate()
	se.sort()
	_sea = se[int(se.size() * 0.25)]
	JourneyGround.dry_home(_p, _p.hubs[0], _sea)
	_g = BellfordRiver.carve(_p, _p.hubs[0], _sea, Array(_p.hubs.slice(1)))


func test_site_metres_round_trip() -> void:
	for q: Vector2 in [Vector2(0, 0), Vector2(120, -40), Vector2(-300, 250), Vector2(600, 10)]:
		var back: Vector2 = BellfordRiver.to_site(_g, BellfordRiver.to_dir(_g, q))
		assert_almost_eq(back.x, q.x, 0.05)
		assert_almost_eq(back.y, q.y, 0.05)


func test_the_river_runs_past_the_pad_town() -> void:
	assert_gt(int(_g.get("cells", 0)), 120, "river hexes cut")
	assert_gt(float(_g["t1"]) - float(_g["t0"]), 800.0, "at least 800 m of river")
	var home: Vector3 = _p.grid.centers[_p.hubs[0]]
	for c: int in _p.cells_within(_p.hubs[0], 17):
		if _p.grid.centers[c].angle_to(home) * _p.radius_m < 150.0:
			assert_ne(_p.state[c], PlanetData.State.WATER, "no water in the pad town")
	assert_true(BellfordRiver.west(_g, Vector2.ZERO), "the pad is on the west bank")


func test_straight_at_the_bridge() -> void:
	var d: float = float(_g["D"])
	for t: float in [-30.0, 0.0, 30.0]:
		assert_almost_eq(BellfordRiver.mid_n(_g, t), d, 0.5, "straight round the bridge at t=%.0f" % t)


func test_the_span_covers_the_water() -> void:
	var br: Dictionary = _g["bridge"]
	assert_lt(float(br["a"]), float(br["water_a"]))
	assert_gt(float(br["b"]), float(br["water_b"]))
	assert_lt(float(br["b"]) - float(br["a"]), 90.0, "a short town bridge")
	var hint: int = _p.hubs[0]
	for n: float in [float(br["a"]) - 1.0, float(br["b"]) + 1.0]:
		var c: int = _p.grid.nearest_from(BellfordRiver.to_dir(_g, (_g["N"] as Vector2) * n), hint)
		assert_ne(_p.state[c], PlanetData.State.WATER, "both ends stand on land")


func test_the_same_river_every_build() -> void:
	var p2: PlanetData = _survey()
	JourneyGround.dry_home(p2, p2.hubs[0], _sea)
	var g2: Dictionary = BellfordRiver.carve(p2, p2.hubs[0], _sea, Array(p2.hubs.slice(1)))
	assert_eq(int(g2["cells"]), int(_g["cells"]))
	assert_eq(g2["N"], _g["N"])
	for i: int in p2.cell_count():
		if p2.state[i] != _p.state[i]:
			fail_test("cell %d differs between two builds" % i)
			return
	pass_test("identical")


func test_east_town_is_across_the_river() -> void:
	var core: Vector2 = BellfordRiver.east_core(_g)
	assert_false(BellfordRiver.west(_g, core))
	assert_true(BellfordRiver.in_east_town(_g, core))
	assert_false(BellfordRiver.in_east_town(_g, Vector2.ZERO), "the pad town is not the east town")
