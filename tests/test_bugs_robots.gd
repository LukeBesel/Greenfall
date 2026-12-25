extends GutTest
## Robots that stood still for good, refused an order or lost what was paid for.
## HOME and AWAY are two bases with an open Bot Bay on flat, clean ground.

const HOME := 100
const AWAY := 3000


class Yard extends Node3D:
	var fleet: SphereFleet
	var patch: Patch
	var launching := false


var grid: SphereGrid
var sites: OrbitSites
var sm: SiteManager
var crew: SphereCrew
var fleet: SphereFleet
var _keep: Array


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_keep = [GameState.orbit, GameState.flags, GameState.stats, GameState.currencies, GameState.upgrades, GameState._income_log, SphereCrew.active]
	GameState.orbit = {"hub_plan": {"1": {"woken": true}}, "bot_bays": {"1": true}}
	GameState.flags = {"bench_tier": 2}
	GameState.stats = {}
	GameState.currencies = {}
	GameState.upgrades = {}
	GameState._income_log = []
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.set_process(false)
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])
	crew.rings = 8
	crew.cells.junk.fill(0.0)
	sm = autofree(SiteManager.new())
	sm.grid = grid
	sm.cells = crew.cells
	sm.sites = [{"cell": HOME}, {"cell": AWAY}]
	sm.built = PackedByteArray([1, 1])
	sm.regions = [grid.cells_around(HOME, 5), grid.cells_around(AWAY, 5)]
	for i: int in sm.regions.size():
		for c: int in sm.regions[i]:
			sm._region_of[c] = i
	sites = autofree(OrbitSites.new())
	sites.sm = sm
	sites.so = autofree(SliceOrbit.new())
	sites.so.crews = autofree(OrbitCrews.new())
	sites.so.crews.crew = crew
	var yard := Yard.new()
	sites.so.w = autofree(yard)
	fleet = autofree(SphereFleet.new())
	yard.fleet = fleet
	fleet.crew = crew


func after_each() -> void:
	GameState.orbit = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.currencies = _keep[3]
	GameState.upgrades = _keep[4]
	GameState._income_log = _keep[5]
	SphereCrew.active = _keep[6]


func _command() -> SphereCommand:
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.crew = crew
	cmd.grid = grid
	cmd.surface = crew.surface
	return cmd


## Juno's view said that no robot can get there while a second one stood beside the hex.
func test_a_robot_with_the_hiccups_does_not_stop_the_order_for_the_others() -> void:
	var sick := crew.spawn("scoopie", 0, HOME, HOME, "Tack")
	var well := crew.spawn("scoopie", 0, grid.cells_around(HOME, 3)[-1], HOME, "Dot")
	var goal: int = grid.neighbors(HOME)[0]
	crew.cells.set_junk(goal, 1.0)
	crew.start_hiccup(sick)
	var sent := _command().order_nearest(goal, {}, "clean")
	assert_true(is_same(sent, well), "the free robot goes")
	assert_eq(int(well.job), goal)
	assert_eq(int(sick.job), -1, "the other one stands still until Lumi comes")


func test_a_row_sends_everyone_who_can_go() -> void:
	var sick := crew.spawn("scoopie", 0, HOME, HOME, "Tack")
	crew.spawn("scoopie", 0, grid.cells_around(HOME, 3)[-1], HOME, "Dot")
	crew.spawn("scoopie", 0, grid.cells_around(HOME, 3)[-2], HOME, "Tin")
	for i: int in 3:
		var c: int = grid.neighbors(HOME)[i]
		crew.cells.set_junk(c, 1.0)
		crew.set_zone_cell("clean", c, true)
	crew.start_hiccup(sick)
	_command().send_to_selection("clean")
	var going := crew.units.filter(func(u: Dictionary) -> bool: return int(u.job) >= 0)
	assert_eq(going.size(), 2)
	assert_false(going.any(func(u: Dictionary) -> bool: return is_same(u, sick)))
