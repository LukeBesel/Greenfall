extends GutTest
## [journey] The ground of the journey's first stretch (planet/orbit/journey_ground.gd,
## data/journey.json): an inland landing, the second base on the sea shore at walking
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


func test_version_two_saves_keep_the_dry_town() -> void:
	var home: int = _p.hubs[0]
	var dry_m: float = float((JourneyGround.cfg()["home"] as Dictionary)["dry_m"])
	assert_gt(_water_within(home, 120.0), 0, "the survey alone puts a lake in the start town (what this fixes)")
	var n: int = JourneyGround.dry_home(_p, home, _sea, 2)
	assert_gt(n, 0, "lake hexes became land")
	assert_eq(_water_within(home, dry_m - 5.0), 0, "no water within %.0f m of the pad" % dry_m)
	assert_gt(_water_within(home, dry_m + 200.0), 0, "the lake's shore can still be seen from town")
	for c: int in _p.cells_within(home, 6):
		assert_ne(_p.state[c], PlanetData.State.WATER)
		assert_gte(_p.elevation[c], _sea, "the town's ground stands above the water line")


func test_old_basin_is_specific_to_versions_three_and_four() -> void:
	var home: int = _p.hubs[0]
	var frame: Dictionary = BellfordRiver.frame(_p.grid.centers[home], _p.radius_m)
	var channel: int = _p.grid.nearest_from(BellfordRiver.to_dir(frame, Vector2(0, 54)), home)
	for version: int in [3, 4]:
		JourneyGround.dry_home(_p, home, _sea, version)
		for c: int in _p.cells_within(home, 1):
			assert_ne(_p.state[c], PlanetData.State.WATER)
		assert_eq(_p.state[channel], PlanetData.State.WATER)
		assert_lt(_p.elevation[channel], _sea)
		assert_gt(_water_within(home, 85), 4)


func test_new_landing_has_no_central_lake_or_ocean() -> void:
	var home: int = _p.hubs[0]
	JourneyGround.dry_home(_p, home, _sea)
	var dry: float = float(JourneyGround.cfg().home.dry_m)
	assert_gte(dry, 200.0)
	assert_eq(_water_within(home, dry), 0, "only the river may cut through town")
	for c: int in _p.cells_within(home, 5):
		assert_gte(_p.elevation[c], _sea)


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


func test_wend_and_garden_row_share_a_dry_bank_on_new_game_and_continue() -> void:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = _p
	globe.shore_v = JourneyGround.VERSION
	var n: int = int(GlobeSpec.of("verdance").get("hub_count", 10))
	var site: int = globe._shore_site(n)
	assert_gt(site, 0)
	var home: int = _p.hubs[0]
	JourneyGround.dry_home(_p, home, _sea)
	var before: Array = [_p.state.duplicate(), _p.elevation.duplicate(), _p.junk.duplicate(), _p.biome.duplicate()]
	globe._prepare_wend(_sea, n, site, {})
	var picks: Array[int] = globe._hub_picks(n)
	globe._second_on_shore(picks)
	var target: int = picks[site]
	assert_gt(globe._shore_cell, -1, "a route was selected after applying the river and all base exclusions")
	assert_true(JourneyGround.dry_line(_p, home, target), "the walk needs no bridge repair")
	var river: PackedInt32Array = globe.bellford["carved"]
	assert_gt(river.size(), 0)
	var gap: float = float(JourneyGround.cfg()["second"]["river_gap_m"])
	for c: int in river:
		assert_gte(_p.grid.centers[c].angle_to(_p.grid.centers[target]) * _p.radius_m, gap)
	var saved: Dictionary = _p.to_dict()
	var heights := _p.elevation.duplicate()
	var side: float = globe.bellford["side"]
	globe._restore_banks(before)
	globe._prepare_wend(_sea, n, site, saved)
	assert_eq(float(globe.bellford["side"]), side, "reload follows the saved bank")
	assert_true(heights == _p.elevation, "reload preserves bed and bank heights")
	assert_true(globe._hub_picks(n, PackedInt32Array(picks)) == picks, "saved site order wins")


func test_earlier_river_cuts_rebuild_the_saved_bank_on_either_side() -> void:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	var lv: int = SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ)
	var p := PlanetData.new(4471, lv, GlobeSpec.HEX_M) if lv >= 0 else PlanetData.new(4471, 0, GlobeSpec.HEX_M, GeoSphere.from_grid(globe.grid))
	p.generate()
	globe.planet = p
	globe.shore_v = 2
	JourneyGround.dry_home(p, p.hubs[0], _sea, globe.shore_v)
	var before: Array = [p.state.duplicate(), p.elevation.duplicate(), p.junk.duplicate(), p.biome.duplicate()]
	for side: float in [1.0, -1.0]:
		var cut: Dictionary = BellfordRiver.carve(p, p.hubs[0], _sea, Array(p.hubs.slice(1)), side)
		var saved: Dictionary = p.to_dict()
		var heights: PackedFloat32Array = p.elevation.duplicate()
		globe._restore_banks(before.duplicate(true))
		globe._prepare_wend(_sea, 10, 9, saved)
		assert_eq(float(globe.bellford["side"]), side)
		assert_true(cut["carved"] == globe.bellford["carved"])
		assert_true(heights == p.elevation)
		assert_eq(globe._shore_cell, -1, "an old save never reselects Garden Row")
		globe._restore_banks(before.duplicate(true))


func test_road_boards_face_both_towns_and_stay_on_the_dry_shoulder() -> void:
	const Posts := preload("res://planet/sites/coast_mileposts.gd")
	var lane := SphereTerrain.new(SphereGrid.for_freq(5, 260.0))
	var origin := Vector3.UP.rotated(Vector3.LEFT, -1000.0 / lane.R)
	var dest := Vector3.UP.rotated(Vector3.LEFT, 750.0 / lane.R)
	var pilot := Node3D.new()
	add_child_autofree(pilot)
	var dry := func(_dir: Vector3) -> bool: return false
	var legacy := Posts.new()
	add_child_autofree(legacy)
	legacy.setup(pilot, lane, origin, dest, 9, dry)
	assert_false(legacy.is_processing(), "a save with no service road keeps its old landscape")
	lane.service_road(origin, dest, 6.0, 34.0)
	var signs := Posts.new()
	add_child_autofree(signs)
	signs.setup(pilot, lane, origin, dest, 9, func(up: Vector3) -> bool: return up.x > 0)
	assert_eq(signs._frames.size(), 6)
	assert_eq(signs.get_child_count(), 0, "no meshes built until the road comes into view")
	var reduced := Settings.reduced_motion
	Settings.reduced_motion = false
	var rotor: MeshInstance3D
	for i: int in signs._frames.size():
		var frame: Transform3D = signs._frames[i]
		assert_lt(frame.origin.x, -3.5, "the other shoulder was wet")
		assert_almost_eq(lane.altitude(frame.origin), 0.0, 0.001)
		assert_true(lane.on_service_road(frame.origin))
		var remaining := (i + 1) * 250.0
		assert_almost_eq(dest.angle_to(frame.origin) * lane.R, remaining, 0.1)
		pilot.position = lane.ground(frame.origin.slide(lane.service_normal))
		signs._process(0.1)
		assert_true(signs.visible)
		assert_eq(signs._letters[0].text, "Garden Row")
		assert_eq(signs._letters[1].text, Objectives.dist_text(remaining))
		assert_eq(signs._letters[2].text, "Landing Yard")
		assert_eq(signs._letters[3].text, Objectives.dist_text(1750.0 - remaining))
		assert_gt(signs._letters[0].global_basis.z.dot(origin), 0.0)
		assert_gt(signs._letters[2].global_basis.z.dot(dest), 0.0)
		if rotor:
			assert_same(signs._rotor, rotor, "the line uses one assembly")
		rotor = signs._rotor
	var angle := rotor.rotation.z
	Settings.reduced_motion = true
	signs._process(0.2)
	assert_eq(rotor.rotation.z, angle, "no spin under reduced motion")
	Settings.reduced_motion = reduced
	var camera := Camera3D.new()
	add_child_autofree(camera)
	camera.position = signs.to_global(Vector3(0, 3.1, 5))
	assert_true(signs._blocks_view(Vector3(0, 0, -5), camera))
	assert_false(signs._blocks_view(Vector3(-4.35, 0, -5), camera))
	pilot.position = signs.global_position
	signs._process(0.1)
	assert_false(signs.visible, "give the pilot the verge without a collision")
	pilot.position = signs.to_global(Vector3(-4.35, 0, 0))
	signs._process(0.1)
	assert_true(signs.visible, "back in view from the road")
	pilot.position = lane.ground(dest)
	signs._process(0.1)
	assert_false(signs.visible, "no board on the arrival pad")
