extends GutTest
## [X010] Juno's builder_plans reminder and the Parts it waits on (pinned 6762a034).
## Pins the numbers docs/opus/X010.md uses, and measures the Parts Finder's own find rate with the
## game's crew code (same small test world as tests/test_crew_v6.gd).

var _g: SphereGrid
var _t: SphereTerrain


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	return crew


func test_juno_offer_needs_17650_cubes_and_530_parts_at_least() -> void:
	# _builder_ready (systems/glim/glim_guide.gd): table + max(reserve, objective) + first order.
	var table := BotFabricator.cost("verdance")
	var reserve := BotFabricator.reserve_for(null, "verdance")
	var allowed: Array[String] = ["scoopie", "haulbug"]
	var first := BotFabricator.next_type(BotFabricator.settings("verdance").default_mix, {}, allowed)
	var order := BotFabricator.robot_cost(first, "verdance")
	assert_eq(first, "scoopie")
	assert_eq(table, {"cubes": 5000.0, "parts": 200.0})
	assert_eq(reserve, {"cubes": 12500.0, "parts": 300.0})
	assert_eq(order, {"cubes": 150.0, "parts": 30.0})
	assert_eq(float(table.cubes) + reserve.cubes + order.cubes, 17650.0)
	assert_eq(float(table.parts) + reserve.parts + order.parts, 530.0)


func test_parts_finder_unlocks_with_the_haul_bug_plans() -> void:
	var finder: Dictionary = Economy.robots.get("finder", {})
	assert_eq(finder.get("requires_research"), "haul_rig")
	assert_eq((Economy.robots.get("haulbug", {}) as Dictionary).get("requires_research"), "haul_rig")
	assert_eq(int(finder.get("cost")), 450)
	assert_eq(int(finder.get("parts")), 15)
	assert_false("finder" in BotFabricator.types(), "the table never builds a finder")


func test_measure_parts_finder_rate_over_ten_minutes() -> void:
	var old := GameState.currencies
	GameState.currencies = {}
	var crew := _crew()
	crew.spawn("finder", 0, 100)
	var seconds := 600.0
	var dt := 0.1
	for i: int in int(seconds / dt):
		for u: Dictionary in crew.robots():
			if u["bot"] != null:
				(u["bot"] as SphereBot).step(dt)
		crew.tick(dt)
	var finds := crew.searched.size()
	var parts := GameState.get_currency("parts").to_float()
	gut.p("[X010] finder, 600 s, tier 0, no far bases: %d finds, %.0f Parts, %.2f finds/min" % [finds, parts, finds / 10.0])
	assert_eq(parts, 2.0 * finds, "no far base in a test world: 2 Parts a find")
	assert_gt(finds, 10)
	GameState.currencies = old
