extends GutTest
## [journey] The ground of the journey's first stretch (planet/orbit/journey_ground.gd,
## data/journey.json): no lake in the start town, the second base on the sea shore at walking
## distance, the straight way there dry. The whole stretch with real keys: tools/walk_journey.gd.

var _p: PlanetData
var _sea: float


func before_all() -> void:
	var grid := SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	var lv: int = SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ)
	_p = PlanetData.new(4471, lv, GlobeSpec.HEX_M) if lv >= 0 else PlanetData.new(4471, 0, GlobeSpec.HEX_M, GeoSphere.from_grid(grid))
	_p.generate()
	var se: PackedFloat32Array = _p.elevation.duplicate()
	se.sort()
	_sea = se[int(se.size() * 0.25)]


func _water_within(c0: int, m: float) -> int:
	var n: int = 0
	for c: int in _p.cells_within(c0, int(m / 17.0) + 3):
		if _p.state[c] == PlanetData.State.WATER and _p.grid.centers[c].angle_to(_p.grid.centers[c0]) * _p.radius_m < m:
			n += 1
	return n


func test_the_start_town_is_dry_with_water_further_out() -> void:
	var home: int = _p.hubs[0]
	var dry_m: float = float((JourneyGround.cfg()["home"] as Dictionary)["dry_m"])
	assert_gt(_water_within(home, 120.0), 0, "the survey alone puts a lake in the start town (what this fixes)")
	var n: int = JourneyGround.dry_home(_p, home, _sea)
	assert_gt(n, 0, "lake hexes became land")
	assert_eq(_water_within(home, dry_m - 5.0), 0, "no water within %.0f m of the pad" % dry_m)
	assert_gt(_water_within(home, dry_m + 200.0), 0, "the lake's shore can still be seen from town")
	for c: int in _p.cells_within(home, 6):
		assert_ne(_p.state[c], PlanetData.State.WATER)
		assert_gte(_p.elevation[c], _sea, "the town's ground stands above the water line")


func test_the_second_base_stands_on_the_sea_shore() -> void:
	var home: int = _p.hubs[0]
	JourneyGround.dry_home(_p, home, _sea)
	var picks: Array[int] = [home]
	var c: int = JourneyGround.second_pick(_p, picks, 1)
	assert_gt(c, -1, "a shore spot was found")
	if c < 0:
		return
	var s: Dictionary = JourneyGround.cfg()["second"]
	var far: float = _p.grid.centers[c].angle_to(_p.grid.centers[home]) * _p.radius_m
	assert_between(far, float(s["from_home_m"][0]), float(s["from_home_m"][1]), "walking distance from home (%.0f m)" % far)
	assert_eq(_water_within(c, float(s["shore_m"][0]) - 10.0), 0, "the pad and its town stand on land")
	assert_gt(_water_within(c, float(s["shore_m"][1]) + 30.0), 0, "the sea is right there")
	assert_true(JourneyGround.dry_line(_p, home, c), "the straight way from home stays on land: the beam never leads into a lake")


func test_only_new_games_get_it() -> void:
	assert_true(JourneyGround.applies("verdance"))
	assert_false(JourneyGround.applies("rime"), "other worlds keep their survey")
	assert_gt(JourneyGround.VERSION, 0, "a save without orbit.shore (0) keeps the ground it was made on")
