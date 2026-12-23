extends GutTest
## A base's steps and its own cleaning ask again and again how many robots it has. They count them, and
## leave alone the crew's whole report, which walks every waiting bale.

const HOME := 100
const AWAY := 3000


class Town extends HubPurpose:
	var reports: int = 0

	func crew_summary(i: int) -> Dictionary:
		reports += 1
		return super(i)


var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var town: Town
var _orbit: Dictionary
var _profile: Dictionary
var _chain: Variant


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)


func before_each() -> void:
	_orbit = GameState.orbit
	_profile = CradleMode.profile
	GameState.orbit = {}
	CradleMode.profile = {"current": 0, "worlds": [{"planet": "ochre"}]}
	_chain = HubPlan.entry("ochre", 1).get("chain")
	HubPlan.entry("ochre", 1)["chain"] = [{"do": "robot", "count": 3}]  # HubPlan.chain adds the bin and the wake
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var cells := SphereCells.new(grid.cell_count())
	crew = SphereCrew.new()
	crew.visuals = false
	crew.max_near = 0
	add_child_autofree(crew)
	crew.setup(grid, cells, SphereField.new(grid, terrain, cells, 7), surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])
	crew.focus = add_child_autofree(Node3D.new())
	crew.focus.global_position = surface.ground(grid.centers[HOME])
	for i: int in 3:
		crew.spawn("scoopie", 0, HOME, HOME)
	for i: int in 2:
		crew.spawn("scoopie", 0, AWAY, AWAY)
	var so: SliceOrbit = autofree(SliceOrbit.new())
	so.crews = autofree(OrbitCrews.new())
	so.crews.crew = crew
	so.sites = autofree(OrbitSites.new())
	so.sites.so = so
	var sm := SiteManager.new()
	so.sites.add_child(sm)
	so.sites.sm = sm
	sm.planet_id = "ochre"
	sm.cells = cells
	sm.sites = [{"cell": HOME}, {"cell": AWAY}]
	sm.regions = [grid.cells_around(HOME, 2), grid.cells_around(AWAY, 2)]
	sm.levels = PackedInt32Array([1, 2])
	sm.built = PackedByteArray([1, 1])
	sm.nearest = 0
	town = autofree(Town.new())
	town.so = so
	town.sites = so.sites
	town.sm = sm
	town.planet = "ochre"
	so.sites.purpose = town


func after_each() -> void:
	if _chain == null:
		HubPlan.entry("ochre", 1).erase("chain")
	else:
		HubPlan.entry("ochre", 1)["chain"] = _chain
	HubPlan.reload()
	GameState.orbit = _orbit
	CradleMode.profile = _profile


func test_the_count_is_the_reports_number() -> void:
	assert_true(town.has_method("robots_at"))
	if not town.has_method("robots_at"):
		return
	for i: int in [-1, 0, 1, 2]:
		assert_eq(int(town.call("robots_at", i)), int(town.crew_summary(i).get("robots", 0)), "base %d" % i)
	assert_eq(int(town.call("robots_at", 0)), 3)
	assert_eq(int(town.call("robots_at", 1)), 2)


func test_a_bases_steps_count_its_robots_without_the_report() -> void:
	var steps: Array = town.steps(1).filter(func(d: Dictionary) -> bool: return d["do"] == "robot")
	assert_eq(steps.size(), 1)
	assert_eq(int(steps[0]["have"]), 2)
	assert_eq(int(steps[0]["need"]), 3)
	assert_eq(town.reports, 0, "reports asked for")


func test_a_woken_bases_cleaning_counts_its_robots_without_the_report() -> void:
	var keepers: BaseKeepers = autofree(BaseKeepers.new())
	keepers.sites = town.sites
	keepers._process(BaseKeepers.TICK_S)
	assert_eq(town.reports, 0, "reports asked for")
	var each: float = BaseKeepers.late_pace("ochre") * BaseKeepers.TICK_S / 60.0
	assert_gt(BaseKeepers.rate(2, 2), BaseKeepers.rate(2, 0), "robots help")
	assert_lt(BaseKeepers.rate(2, 2) * each, 1.0, "less than a hex in one go")
	assert_almost_eq(float(keepers._acc.get(1, 0.0)), BaseKeepers.rate(2, 2) * each, 0.0001, "both robots of that base count")
