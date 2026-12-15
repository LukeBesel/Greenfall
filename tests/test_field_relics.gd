extends GutTest

const Ferry := preload("res://systems/field_relics.gd")

var flags: Dictionary
var currencies: Dictionary
var stats: Dictionary


func before_each() -> void:
	flags = GameState.flags
	currencies = GameState.currencies
	stats = GameState.stats
	GameState.flags = {}
	GameState.currencies = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = flags
	GameState.currencies = currencies
	GameState.stats = stats


func test_trail_is_spaced_off_road_at_the_clued_distances() -> void:
	for home: Vector3 in [Vector3.BACK, Vector3.UP, Vector3.DOWN]:
		var axis := SphereGrid.frame(home).x
		var i := 0
		for entry: Dictionary in Ferry.catalog():
			var at := Ferry.spot(home, axis, 1840.0, i)
			assert_almost_eq(at.length(), 1840.0, 0.001)
			assert_almost_eq(home.angle_to(at) * 1840.0, Ferry.DISTANCES[i], 2.0)
			assert_gt(absf(at.dot(axis)), 10.0, str(entry.name))
			i += 1


func test_all_models_have_a_light_and_solid_silhouette() -> void:
	for entry: Dictionary in Ferry.catalog():
		var node: Node3D = autofree(Ferry.model(entry.id))
		assert_true(node.has_node("Lens"))
		assert_gt(node.find_children("*", "MeshInstance3D", true, false).size(), 5)


func test_finds_work_in_any_order_and_do_not_pay_twice_after_reload() -> void:
	var detector: PartDetector = autofree(PartDetector.new())
	var base := detector.range_m()
	assert_true(Ferry.reward("echo"))
	assert_almost_eq(detector.range_m(), base + 5.0, 0.001)
	assert_false(Ferry.reward("echo"))
	assert_true(Ferry.reward("lenses"))
	assert_true(Ferry.reward("fare"))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_false(Ferry.reward("fare"))
	assert_eq(Codex.count("relics"), 3)
	assert_almost_eq(GameState.get_currency("parts").to_float(), 30.0, 0.001)
	assert_almost_eq(detector.range_m(), base + 5.0, 0.001)


func test_night_ferry_trail_runs_outbound_on_dry_verdance_ground() -> void:
	var live: OrbitPlanet = autofree(OrbitPlanet.new())
	live.shore_v = JourneyGround.VERSION
	live.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	var p := PlanetData.new(4471, live.grid.level, GlobeSpec.HEX_M)
	live.planet = p
	p.generate()
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, p.hubs[0], sea, live.shore_v)
	var n := int(GlobeSpec.of("verdance").get("hub_count", 10))
	live._prepare_wend(sea, n, live._shore_site(n), {})
	var home := live.grid.centers[p.hubs[0]]
	var dest := live.grid.centers[live._shore_cell]
	live.terrain = SphereTerrain.new(live.grid, 4471)
	live.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	live.terrain.service_road(home, dest, 6.0, 34.0)
	var prev := home.angle_to(dest)
	for i: int in Ferry.DISTANCES.size():
		var pos := Ferry.spot(home, live.terrain.service_normal, live.terrain.R, i)
		var cell := live.grid.cell_at_exact(pos.normalized())
		print("[night ferry] ", i, " hex ", cell, " distance ", home.angle_to(pos) * live.terrain.R)
		assert_ne(int(p.state[cell]), 5, "a dry pickup")
		assert_lt(pos.angle_to(dest), prev, "closer to Garden Row")
		assert_false(live.terrain.on_service_road(pos))
		prev = pos.angle_to(dest)
