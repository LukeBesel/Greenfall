extends GutTest
## F009: the Fabricator's cached site demand after offscreen cleanup, a new yard and the
## bridge repair. Real crews, the real line. Report: docs/fable/F009.md.

const Probe := preload("res://systems/fable/f009/survey_probe.gd")
const Arena := preload("res://systems/fable/f007/yard_arena.gd")

const DT := 0.05
const HUB := 100
const FAR := 3000

var _grid: SphereGrid
var _keep: Array
var _active: SphereCrew
# The Bellford fixture of tests/test_bellford_crew.gd: the real Verdance survey and bridge.
var globe: OrbitPlanet
var town: Bellford
var home: int
var target: int


func before_all() -> void:
	_grid = Arena.new_grid()
	globe = OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(4471, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var p := globe.planet
	p.generate()
	home = p.hubs[0]
	var heights := p.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(p, home, sea, 5)
	var geo := BellfordRiver.carve(p, home, sea, Array(p.hubs.slice(1)))
	globe.terrain = SphereTerrain.new(globe.grid, 4471)
	globe.terrain.set_cell_elevation(p.elevation, 14.0, sea)
	globe.surface = SphereSurface.new(globe.grid.radius_m)
	globe.surface.height_fn = globe.terrain.height
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.cells.state = p.state.duplicate()
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = geo
	town._split_banks()
	town.bridge = BellfordBridge.new()
	add_child(town.bridge)
	town.bridge.setup(globe, geo, true)
	var center := BellfordRiver.to_dir(geo, BellfordRiver.east_core(geo))
	var best := INF
	for c: int in town.east_cells:
		var d := center.angle_to(globe.grid.centers[c])
		if d < best and globe.grid.distance_m(c, home) > 348.0:
			best = d
			target = c


func after_all() -> void:
	town.bridge.free()
	town.so.free()
	town.free()
	globe.free()


func before_each() -> void:
	_keep = [GameState.flags, GameState.currencies, GameState.stats, GameState._income_log, GameState.upgrades]
	_active = SphereCrew.active
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState._income_log = []
	GameState.currencies = {"cubes": BigNum.from_float(0.0), "parts": BigNum.from_float(0.0)}


func after_each() -> void:
	GameState.flags = _keep[0]
	GameState.currencies = _keep[1]
	GameState.stats = _keep[2]
	GameState._income_log = _keep[3]
	GameState.upgrades = _keep[4]
	SphereCrew.active = _active


## A paused Verdance line wired to `crew` the way BotFabricator._wire does it, over a
## delivery list the test can grow.
func _line(crew: SphereCrew, sites: Array) -> BotFabricator:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = "verdance"
	f.set_process(false)
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["paused"] = true
	st["protected"] = false
	st["mix"] = {"scoopie": 2, "haulbug": 1}
	f.cap = 40
	f.only_types = ["scoopie", "haulbug"]
	f._survey_crew = crew
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
	f.work_fn = func(t: String) -> bool: return crew.can_employ(sites, t)
	f.sites_open_fn = func() -> int: return sites.size()
	return f


func _arena(layout: Dictionary) -> Arena:
	var a := Arena.new()
	add_child_autofree(a.build(_grid, layout))
	return a


## The last dirty hex of a far yard is cleaned while the panel is open.
func test_offscreen_cleanup_reaches_the_panel_the_same_frame() -> void:
	var a := _arena({"hubs": [HUB], "rings": 6, "dirt": {HUB: 1}})
	for i: int in 3:
		a.crew.spawn("scoopie", 0, HUB, HUB)
	var f := _line(a.crew, a.sites)
	var probe := Probe.new()
	probe.types = ["scoopie"]
	probe.attach(f)
	var done_at := [-1.0]
	var advance := func(clock: float, delta: float) -> void:
		a.crew.tick(delta)
		if done_at[0] < 0.0 and not a.crew.can_employ(a.sites, "scoopie"):
			done_at[0] = clock
	while done_at[0] < 0.0 or probe.clock < done_at[0] + 4.0:
		probe.frame(f, DT, advance, func(t: String) -> bool: return a.crew.can_employ(a.sites, t))
		if probe.clock > 900.0:
			break
	gut.p("offscreen cleanup: " + probe.line())
	assert_gt(done_at[0], 0.0, "the crew finished the yard")
	assert_gt(int(probe.flips.get("scoopie", 0)), 0)
	assert_lte(probe.worst_stale_s(), DT + 1e-6, "the offer drops within a frame of the last hex")
	assert_lte(probe.wrong_offers, int(probe.flips.scoopie), "at most the frame of each change")


const PHASES: Array[float] = [2.05, 2.6, 3.3, 3.95]


## A second yard opens for deliveries (its Bay is built) while the home yard has no work.
## The old survey window restarts every 2 s: the event is tried early, mid and late in it.
func test_new_yard_is_offered_the_frame_it_opens() -> void:
	var worst := 0.0
	var missed := 0
	for at: float in PHASES:
		var a := _arena({"hubs": [HUB, FAR], "rings": 6, "dirt": {FAR: 4}})
		var open: Array = [a.sites[0]]
		var f := _line(a.crew, open)
		var probe := Probe.new()
		probe.attach(f)
		var advance := func(clock: float, delta: float) -> void:
			a.crew.tick(delta)
			if open.size() == 1 and clock >= at:
				open.append(a.sites[1])
		for i: int in int(7.0 / DT):
			probe.frame(f, DT, advance, func(t: String) -> bool: return a.crew.can_employ(open, t))
		assert_eq(int(probe.flips.get("scoopie", 0)), 1, "cleaning work appears with the yard")
		worst = maxf(worst, probe.worst_stale_s())
		missed += probe.missed_offers
		gut.p("new yard at %.2f s: %s" % [at, probe.line()])
	assert_lte(worst, DT + 1e-6)
	assert_eq(missed, 0, "the Scoopie is offered in the frame the yard opens")


## The Wend bridge is repaired: the east bank's junk becomes home work.
func test_bridge_repair_is_offered_the_frame_it_completes() -> void:
	var worst := 0.0
	var missed := 0
	for at: float in PHASES:
		GameState.flags = {}
		globe.cells.junk.fill(0.0)
		globe.cells.state[target] = 0
		globe.cells.junk[target] = 0.9
		town.shares = {"west": 0.25, "east": 0.0}
		var crew := SphereCrew.new()
		crew.visuals = false
		add_child_autofree(crew)
		crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
		crew.hub_cell = home
		crew.depot_cell = home
		crew.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
		crew.set_banks(5, town)
		var sites: Array = [{"cell": home}]
		var f := _line(crew, sites)
		var probe := Probe.new()
		probe.types = ["scoopie"]
		probe.attach(f)
		var advance := func(clock: float, delta: float) -> void:
			crew.tick(delta)
			if clock >= at:
				GameState.flags[Bellford.FLAG_FIXED] = true
		for i: int in int(7.0 / DT):
			probe.frame(f, DT, advance, func(t: String) -> bool: return crew.can_employ(sites, t))
		assert_eq(int(probe.flips.get("scoopie", 0)), 1, "the far bank opens exactly once")
		worst = maxf(worst, probe.worst_stale_s())
		missed += probe.missed_offers
		gut.p("bridge repair at %.2f s: %s" % [at, probe.line()])
	assert_lte(worst, DT + 1e-6)
	assert_eq(missed, 0)


## The stamp must not turn the shared survey into a survey per frame.
func test_a_quiet_yard_still_shares_one_survey_for_two_seconds() -> void:
	var a := _arena({"hubs": [HUB], "rings": 6, "dirt": {}})
	var f := _line(a.crew, a.sites)
	var probe := Probe.new()
	probe.attach(f)
	for i: int in int(10.0 / DT):
		probe.frame(f, DT, func(_c: float, delta: float) -> void: a.crew.tick(delta), func(t: String) -> bool: return a.crew.can_employ(a.sites, t))
	gut.p("quiet yard: " + probe.line())
	assert_lte(probe.fresh_calls, 2 * 6, "two types, one survey each per two seconds over ten seconds")


## A busy yard changes every few seconds, not every frame: the surveys stay far below the frame count.
func test_a_working_yard_surveys_far_less_than_once_a_frame() -> void:
	var a := _arena({"hubs": [HUB], "rings": 6, "dirt": {HUB: 5}})
	for kind: String in ["scoopie", "scoopie", "scoopie", "haulbug"]:
		a.crew.spawn(kind, 0, HUB, HUB)
	var f := _line(a.crew, a.sites)
	var probe := Probe.new()
	probe.attach(f)
	var frames := int(120.0 / DT)
	for i: int in frames:
		probe.frame(f, DT, func(_c: float, delta: float) -> void: a.crew.tick(delta), func(t: String) -> bool: return a.crew.can_employ(a.sites, t))
	gut.p("working yard, 120 s, %d frames: %s" % [frames, probe.line()])
	assert_lt(probe.fresh_calls, frames / 5, "under one survey per five frames with three cleaners and a driver")
	assert_lte(probe.worst_stale_s(), 2.0 + DT, "never worse than the old two-second window")


## Recorded, not changed: a request is checked for work when it is made, not when it is paid.
## tests/test_bot_fabricator.gd pins this ("explicit orders can stage a worker ahead of cleanup"),
## so a request whose job is finished while it waits for funds still buys its robot.
func test_request_whose_job_vanished_is_still_paid_by_design() -> void:
	var a := _arena({"hubs": [HUB], "rings": 6, "dirt": {HUB: 1}})
	for i: int in 3:
		a.crew.spawn("scoopie", 0, HUB, HUB)
	var f := _line(a.crew, a.sites)
	f.set_mix({})
	f.set_paused(false)
	assert_true(f.prioritize("scoopie"), "there is work when the player asks")
	var guard := 0
	while a.crew.can_employ(a.sites, "scoopie") and guard < 40000:
		a.crew.tick(DT)
		f.tick(DT)
		guard += 1
	assert_false(a.crew.can_employ(a.sites, "scoopie"), "the crew took the last hex")
	assert_eq(str(BotFabricator.state("verdance").cur), "", "nothing was paid without funds")
	GameState.currencies["cubes"] = BigNum.from_float(1e6)
	GameState.currencies["parts"] = BigNum.from_float(1e6)
	for i: int in int(130.0 / DT):
		a.crew.tick(DT)
		f.tick(DT)
	assert_eq(a.crew.units.size(), 4, "the requested Scoopie arrives with no hex left for it")
	assert_false(f.priority_options().has("scoopie"), "and the panel no longer offers another")


## The stamp runs every tick: it has to stay cheap with a late-game crew.
func test_stamp_cost_with_three_hundred_robots() -> void:
	var a := _arena({"hubs": [HUB], "rings": 6, "dirt": {HUB: 5}})
	for i: int in 300:
		a.crew.spawn("scoopie" if i % 3 else "haulbug", 0, HUB, HUB)
	var f := _line(a.crew, a.sites)
	var t0 := Time.get_ticks_usec()
	for i: int in 200:
		f._survey_stamp()
	var each := float(Time.get_ticks_usec() - t0) / 200.0
	gut.p("stamp with 300 robots: %.0f us per tick" % each)
	assert_lt(each, 500.0, "well under a tenth of a 16 ms frame")
