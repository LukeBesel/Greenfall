extends GutTest
## Ochre's sand, crates and mining equipment share large meshes. Use the
## real dressed sites on a tilted globe and an actual Haul Bug round trip.

const HUB := 100
var yard: SitePrefab
var crew: SphereCrew
var _old: Array


func before_each() -> void:
	_old = [GameState.upgrades, GameState.stats, GameState.currencies, GameState._income_log, SphereCrew.active]
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var surface := SphereSurface.new(grid.radius_m)
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface), null, "ochre")
	crew.hub_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	yard = SitePrefab.new()
	yard.planet_id = "ochre"
	add_child_autofree(yard)
	var up := grid.centers[HUB]
	yard.global_transform = Transform3D(SphereGrid.frame(up), surface.ground(up))
	crew.focus = yard


func after_each() -> void:
	GameState.upgrades = _old[0]
	GameState.stats = _old[1]
	GameState.currencies = _old[2]
	GameState._income_log = _old[3]
	SphereCrew.active = _old[4]


func _at(x: float, z: float) -> Vector3:
	return crew.surface.up_at(yard.to_global(Vector3(x, 0, z)))


func _dress(site: int) -> void:
	yard.site_id = SiteBuilders.hub_prefab("ochre", site)
	yard.start_yard = site == 0
	var opts := SiteBuilders.site_opts("ochre", yard.site_id, {"hub_index": site, "seed": 4471})
	yard.builder = func(holder: Node3D, stage: int, restored: float) -> Node3D:
		return OchreSites.build(yard.site_id, holder, stage, restored, opts)
	yard.build()
	var walls := SphereObstacles.circles(yard, crew.surface)
	assert_false(walls.is_empty())
	crew.set_obstacles("site", walls)
	crew._refresh_swarm_obstacles(2.0)
	crew.depot_points[HUB] = crew.surface.up_at(yard.anchor("depot").global_position)


func _round_trip(pile: Vector3) -> void:
	var driver := crew.spawn("haulbug", 0, HUB, HUB)
	var bot: SphereBot = driver.bot
	crew.bales.append({"id": 1, "dir": pile, "cell": crew.grid.cell_at(pile), "value": 7.0, "claimed": ""})
	assert_true(crew.hauler_can_reach(pile))
	assert_true(crew._find_haul(driver, HUB))
	var entered_wall := false
	for step: int in 1800:
		bot.step(0.05)
		crew.tick(0.05)
		if crew._inside_building(bot.dir, -0.4):
			entered_wall = true
		if crew.cashed > 0.0:
			break
	assert_false(entered_wall, "the driver went around solid kit")
	assert_eq(driver.log.hauled, 1.0, "one delivery within 90 seconds")
	assert_true(driver.carry.is_empty())
	assert_almost_eq(crew.cashed, 7.0 * Hub.trade_mult(), 0.001)


func test_old_haul_depot_can_reach_the_eleven_earned_bales() -> void:
	_dress(0)
	# Coordinates from an earned three-block cleanup, before leaving for the Wheel.
	for at: Vector2 in [Vector2(18.92, 2.17), Vector2(22.93, -0.17), Vector2(26.52, -2.98),
			Vector2(30.08, -0.73), Vector2(32.08, 0.73), Vector2(32.45, 17.39),
			Vector2(31.98, 22.03), Vector2(28.54, 28.34), Vector2(23.33, 26.46),
			Vector2(20.23, 29.44), Vector2(16.11, 33.86)]:
		assert_true(crew.hauler_can_reach(_at(at.x, at.y)), str(at))
	assert_false(crew._dry_street(_at(4, -18), _at(31, -18)), "the silo still blocks the road")
	_round_trip(_at(32.45, 17.39))


func test_fallen_wheel_keeps_the_assembly_solid_and_the_lane_open() -> void:
	_dress(1)
	# The digger lies along the north side of the yard, its wheel at the east end.
	var wheel: Vector3 = Vector3.INF
	for n: Node in yard.find_children("*", "Node3D", true, false):
		if n.has_meta("wheel_at"):
			wheel = n.get_meta("wheel_at")
	assert_true(wheel.is_finite(), "the site says where its wheel lies")
	assert_false(crew._dry_street(_at(wheel.x, wheel.z + 14.0), _at(wheel.x, wheel.z - 14.0)), "the bucket wheel still blocks a straight run")
	assert_true(crew._dry_street(_at(26, 0), _at(55, 0)), "the lane beside the rig is open")
	_round_trip(_at(wheel.x, wheel.z - 14.0))
