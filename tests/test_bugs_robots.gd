extends GutTest
## Robots that stood still for good, refused an order or lost what was paid for.
## HOME and AWAY are two bases with an open Bot Bay on flat, clean ground.

const Ride := preload("res://robots/sphere/crew_ride.gd")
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


func _dirty(site: int, n: int) -> void:
	for i: int in n:
		crew.cells.set_junk(sm.regions[site][i], 1.0)


## One Parts Finder serves the whole planet and a second one is not sold: with its own base searched it
## stood there for the rest of the game.
func test_a_parts_finder_that_searched_its_base_rides_to_the_next() -> void:
	var finder := crew.spawn("finder", 0, AWAY, AWAY)
	var cleaner := crew.spawn("scoopie", 0, AWAY, AWAY)
	_dirty(0, sm.regions[0].size() / 2)
	assert_lt(sm.planet_fraction(), 0.9)
	crew.run_far(3.0, 0.25)
	assert_eq(finder.mode, "idle")
	watch_signals(EventBus)
	assert_eq(Ride.move_on(sites), [] as Array[Dictionary], "the crews still wait for the last tenth")
	assert_eq(int(finder.hub), HOME, "but it goes where there is something to search")
	assert_eq(int(cleaner.hub), AWAY)
	assert_signal_emit_count(EventBus, "toast", 1)
	crew.run_far(90.0, 0.25)
	assert_gt(crew.searched.size(), 0)
	assert_eq(GameState.get_currency("parts").to_float(), 2.0 * (1 + Hub.far_restored()) * crew.searched.size())
	# Continue brings it back at its new base.
	crew.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	assert_eq(crew.units.filter(func(u: Dictionary) -> bool: return u.type == "finder").map(func(u: Dictionary) -> int: return int(u.hub)), [HOME])


func test_a_parts_finder_stays_while_it_has_work_or_nowhere_to_go() -> void:
	var finder := crew.spawn("finder", 0, AWAY, AWAY)
	_dirty(0, 5)
	_dirty(1, 1)
	Ride.move_on(sites)
	assert_eq(int(finder.hub), AWAY, "its own base first")
	crew.searched[sm.regions[1][0]] = true
	for i: int in 5:
		crew.searched[sm.regions[0][i]] = true
	Ride.move_on(sites)
	assert_eq(int(finder.hub), AWAY, "every dirty hex has been searched")
	crew.searched.erase(sm.regions[0][3])
	GameState.flags.bench_tier = 1
	Ride.move_on(sites)
	assert_eq(int(finder.hub), AWAY, "HOME has no open Bot Bay")
	GameState.flags.bench_tier = 2
	crew.focus = add_child_autofree(Node3D.new())
	crew.focus.global_position = crew.surface.ground(grid.centers[AWAY])
	crew._promote(finder)
	Ride.move_on(sites)
	assert_eq(int(finder.hub), AWAY, "never in front of Lumi")
	crew._demote(finder)
	Ride.move_on(sites)
	assert_eq(int(finder.hub), HOME)


class LooseYard extends Node3D:
	var _cubes_root := Node3D.new()
	var depot: Node3D = null


## An idle Multibot carries Lumi's bales to the scale. One dirty islet in the lake ended that for good:
## the bales lay there, and the Bay asked for a Haul Bug.
func test_a_multibot_with_only_an_islet_left_still_carries_lumis_bales() -> void:
	var islet: int = grid.cells_around(HOME, 4)[-1]
	for nb: int in grid.neighbors(islet):
		crew.cells.set_state(nb, 5)
	crew.cells.set_junk(islet, 1.0)
	var world := LooseYard.new()
	add_child_autofree(world)
	world.add_child(world._cubes_root)
	crew.world = world
	crew.focus = add_child_autofree(Node3D.new())
	crew.focus.global_position = crew.surface.ground(grid.centers[HOME])
	var view := SphereBales.new()
	crew.add_child(view)
	view.set_process(false)
	view.crew = crew
	crew.bale_view = view
	var cube := JunkCube.create(BigNum.from_float(42.0), SphereBales.bale_info(10.0))
	world._cubes_root.add_child(cube)
	cube.freeze = true
	var up: Vector3 = grid.centers[HOME]
	var at: Vector3 = SphereMath.advance(up, SphereMath.any_perpendicular(up), 3.0 / crew.surface.radius)[0]
	cube.global_position = crew.surface.ground(at) + at * 0.3
	var bot := crew.spawn("multibot", 0, HOME, HOME)
	assert_false(crew._find_job(bot))
	assert_eq(str(bot.idle), "islands")
	assert_eq(view.adopt_loose(SphereBales.ADOPT_REST_S), 1, "the bale at rest is the crew's")
	assert_true(crew._find_job(bot))
	assert_eq(str(bot.mode), "to_bale")
	assert_false(SphereBales.available_to_haul(bot), "one load at a time")


## A robot that finds its way out of a corner drives carefully. An upgrade bought in those seconds was
## taken away from it again at the end of the corner.
func test_a_speed_bought_on_the_way_out_of_a_corner_is_kept(what: String = use_parameters(["speed", "level"])) -> void:
	GameState.currencies = {"cubes": BigNum.from_float(1.0e6), "parts": BigNum.from_float(1.0e5)}
	crew.focus = add_child_autofree(Node3D.new())
	crew.focus.global_position = crew.surface.ground(grid.centers[HOME])
	var own: SphereFleet = add_child_autofree(SphereFleet.new())
	own.crew = crew
	var u := crew.spawn("scoopie", 0, HOME, HOME)
	var bot: SphereBot = u.bot
	assert_not_null(bot)
	var before := bot.speed
	var out: Vector3 = grid.centers[grid.neighbors(HOME)[0]]
	bot.go_via([out] as Array[Vector3])
	u.mode = "go"
	u["way_out"] = out
	u["way_line"] = [bot.dir, out]
	u["way_at"] = 0
	crew._yard_drive.guide(u, bot, 0.1)
	assert_true(u.has("way_speed"), "it drives carefully now")
	if what == "speed":
		assert_eq(Economy.buy_upgrade("bot_scoopie_speed"), 1)
	else:
		assert_true(own.upgrade_tier("scoopie"))
	assert_lte(bot.speed, 2.4, "still careful in the bends")
	crew._yard_drive.leave(u, bot)
	var paid := SphereRobotKinds.speed("scoopie", int(u.tier))
	assert_gt(paid, before)
	assert_almost_eq(bot.speed, paid, 0.001)
	crew._demote(u)
	assert_almost_eq(float(u.rec.speed), paid, 0.001, "also far away from Lumi")


## The marker over a robot with the hiccups shows where Lumi can help it. The shuttle flew both away.
func test_a_robot_with_the_hiccups_is_not_flown_to_another_base() -> void:
	_dirty(0, 3)
	var sick := crew.spawn("scoopie", 0, AWAY, AWAY, "Tack")
	var well := crew.spawn("scoopie", 0, AWAY, AWAY, "Dot")
	crew.run_far(2.0, 0.25)
	crew.start_hiccup(sick)
	assert_eq(Ride.options(sites, 1, 0), [well] as Array[Dictionary], "the free one gets the seat")
	assert_true(Ride.board(sites, 1, 0, sick).is_empty())
	assert_gt(sm.planet_fraction(), 0.9)
	Ride.move_on(sites)
	assert_eq(int(well.hub), HOME)
	assert_eq(int(sick.hub), AWAY)
	crew.end_hiccup()
	Ride.move_on(sites)
	assert_eq(int(sick.hub), HOME, "it follows once Lumi has helped")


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
