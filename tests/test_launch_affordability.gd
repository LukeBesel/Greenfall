extends GutTest
## Stress the two paid interplanetary drives on a reduced globe. Start with
## six established yards, their Mk II crews, just below the local departure
## threshold and broke. Only active crew work earns funds. The clock measures crew
## simulation, excluding player actions and the earlier campaign.

const Ways := preload("res://tests/support/ways.gd")

class CampaignWorld extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch

var _scene: Node
var _profile: Dictionary
var _planet_id: String
var _persist: bool
var _hud_override: float
var _save: Dictionary
var _income: Array[Vector2]
var _world: CampaignWorld
var _crew: SphereCrew
var _hub: Hub


func before_each() -> void:
	_scene = get_tree().current_scene
	_profile = CradleMode.profile
	_planet_id = PlanetCfg.current
	_persist = CradleMode.persist
	_hud_override = Homeward.hud_override
	_save = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	CradleMode.persist = false  # Homeward.buy_drive normally writes the active profile.
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = -1.0
	GameState.new_game()


func after_each() -> void:
	get_tree().current_scene = _scene
	Hub._far_frame = -1
	_world.free()
	CradleMode.profile = _profile
	PlanetCfg.current = _planet_id
	CradleMode.persist = _persist
	Homeward.hud_override = _hud_override
	GameState.from_dict(_save)
	GameState._income_log = _income


func _make_yards(k: int) -> void:
	var planet := Homeward.planet_def(k)
	var id := str(planet["id"])
	PlanetCfg.current = id
	CradleMode.profile["worlds"] = [{"index": k, "planet": id, "seed": planet["seed"], "slot": k}]
	Homeward.state()["drive"] = int(planet["nav"])
	for earlier: int in k:
		Homeward.state()["pct"][Homeward.planet_def(earlier)["id"]] = Homeward.leave_pct(earlier)
	GameState.world["hub_level"] = 4
	_hub = Hub.new()
	_hub.visuals = false
	add_child_autofree(_hub)
	# Hub.trade_mult and Homeward.hud_fraction read the active scene's site
	# manager. The test runs synchronously and restores the scene afterwards.
	_world = CampaignWorld.new()
	get_tree().root.add_child(_world)
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.w = _world
	_world.orbit.sites = autofree(OrbitSites.new())
	var sites: SiteManager = autofree(SiteManager.new())
	_world.orbit.sites.sm = sites
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	_world.orbit.globe = globe
	var grid := SphereGrid.for_hex_size(5, 10.0)
	globe.grid = grid
	globe.terrain = SphereTerrain.new(grid, int(planet["seed"]))
	globe.cells = SphereCells.new(grid.cell_count())
	var yards: Array[Dictionary] = []
	var hubs := PackedInt32Array()
	var spots: Array[Vector3] = [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK,
		Vector3(1, 1, 1), Vector3(-1, 1, -1), Vector3(1, -1, -1), Vector3(-1, -1, 1),
		Vector3(1, 1, -1), Vector3(-1, 1, 1), Vector3(1, -1, 1), Vector3(-1, -1, -1)]
	for direction: Vector3 in spots.slice(0, HubPlan.main_total(id)):
		var hub := grid.cell_at(direction.normalized())
		hubs.append(hub)
		yards.append({"cell": hub})
	assert_eq(yards.size(), HubPlan.main_total(id), "one crew at every main yard on " + id)
	sites.setup(globe, id, yards)
	for i: int in yards.size():
		sites.set_built(i)
	GameState.stats["hubs_woken"] = yards.size() - 1
	# Recreate prior cleanup without paying the player for it a second time.
	var gate := Homeward.leave_pct(k)
	var counts := sites.planet_counts()
	var remaining := floori(float(counts.y) * (gate - 0.001)) - counts.x
	var stride := maxi(1, floori(1.0 / gate))
	for region: PackedInt32Array in sites.regions:
		for index: int in range(0, region.size(), stride):
			if remaining > 0 and sites.counts_for_pct(region[index], true) and globe.cells.is_dirty(region[index]):
				globe.cells.set_junk(region[index], 0.0)
				remaining -= 1
	assert_eq(remaining, 0, "placed all prior cleanup for " + id)
	assert_almost_eq(sites.planet_fraction(), gate - 0.001, 1.0 / float(counts.y))
	globe.field = SphereField.new(grid, globe.terrain, globe.cells, int(planet["seed"]))
	get_tree().current_scene = _world
	Hub._far_frame = -1  # discard any trade quote from the prior scene this frame
	assert_eq(Hub.far_restored(), hubs.size() - 1)
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = globe.terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	_crew = SphereCrew.new()
	_crew.visuals = false
	add_child_autofree(_crew)
	_crew.setup(grid, globe.cells, globe.field, surface, SphereSwarm.new(surface), null, id)
	_crew.hubs = hubs
	_crew.hub_cell = hubs[0]
	_crew.depot_cell = hubs[0]
	_crew.cell_cleaned.connect(_world.orbit.on_hex_clean.bind(true))
	# One Parts-only worker supplies the entire fleet. Cleaners only earn cubes.
	# A Mk I: a Mk II works half as fast again and brings the Parts before the first hex is cleaned.
	_crew.spawn("finder", 0, hubs[0], hubs[0])
	for hub: int in hubs:
		for robot: String in ["scoopie", "scoopie", "haulbug"]:
			_crew.spawn(robot, 1, hub, hub)


func _balance(id: String) -> float:
	return GameState.get_currency(id).to_float()


func _earn(cost: Dictionary, stage: String) -> bool:
	var seconds := 0
	var start := int(GameState.stats["hexes_cleaned"])
	while not Homeward.cost_ok(cost) and seconds < 7200:
		_crew.run_far(15.0)
		seconds += 15
	Homeward.store_current(Homeward.measure_current())
	var k := Homeward.current_planet()
	var status := "[launch] %s %.0f%% gate %s | %ds simulated, %d new hexes, %d %s, %d Parts" % [
		Homeward.planet_name(k), 100.0 * Homeward.leave_pct(k), stage, seconds,
		int(GameState.stats["hexes_cleaned"]) - start, int(_balance("cubes")), Currencies.local_unit(), int(_balance("parts"))]
	print(status)
	if not Homeward.cost_ok(cost):
		fail_test("%s | crew cannot cover %s" % [status, cost])
		return false
	return true


func _exercise(k: int, tier: int, money: String) -> void:
	Ways.told()
	_make_yards(k)
	# Exercise the active planet's runtime config. BaseKeepers reads this
	# route on its two-second tick, separately from the crew simulation.
	assert_almost_eq(BaseKeepers.rate(2, 2), 3.1, 0.001, "the usual two-robot yard holds its rate")
	var marginal := BaseKeepers.rate(2, 3) - BaseKeepers.rate(2, 2)
	assert_almost_eq(marginal, 0.6 if k == 0 else 0.3, 0.001, "Verdance alone rewards staffing more")
	assert_false(bool(BaseKeepers.cfg()["home"]), "Lumi and the crew own the landing city")
	var drive := Homeward.next_drive()
	var cost: Dictionary = drive["cost"]
	assert_eq(int(drive["tier"]), tier)
	assert_eq(Currencies.local_money(), money)
	assert_false(Homeward.leave_ready(k), "still below the launch threshold")
	assert_false(Homeward.buy_drive())
	if not _earn(cost, "from empty"):
		return
	assert_true(Homeward.leave_ready(k), "crew cleanup cleared the chart gate")
	assert_eq(Homeward.drive_blocker(), "")
	assert_ne(SystemMap.launch_blocker(null, k + 1), "", "the drive is still missing")
	# Spend the savings on the optional final base level just before launch.
	assert_true(_hub.upgrade())
	assert_eq(_hub.level, 5)
	var after_upgrade := [_balance("cubes"), _balance("parts")]
	assert_false(Homeward.buy_drive(), "an unaffordable drive must be refused")
	assert_eq([_balance("cubes"), _balance("parts")], after_upgrade, "a refusal spends neither currency")
	assert_eq(int(Homeward.next_drive()["tier"]), tier)
	if not _earn(cost, "after upgrading the yard"):
		return
	var cash := _balance("cubes")
	var parts := _balance("parts")
	assert_true(Homeward.buy_drive())
	assert_eq(Homeward.drive(), tier)
	assert_almost_eq(_balance("cubes"), cash - float(cost["cubes"]), 0.001, "deduct the exact local price")
	assert_almost_eq(_balance("parts"), parts - float(cost["parts"]), 0.001, "deduct the exact Parts price")
	assert_eq(SystemMap.launch_blocker(null, k + 1), "", "the next planet is reachable after the purchase")


func test_verdance_recovers_the_mk_v_budget_after_overspending() -> void:
	_exercise(0, 5, "cubes")


func test_tidewell_recovers_the_mk_vi_budget_in_salt_after_overspending() -> void:
	_exercise(2, 6, "salt")
