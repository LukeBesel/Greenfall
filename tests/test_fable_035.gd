extends GutTest
## F035: loaded return traffic against outgoing cleaners at both ramps of the Wend bridge.
## Real Verdance survey, real bridge, visible robots. Report: docs/fable/F035.md.

const Traffic := preload("res://systems/fable/f035/ramp_traffic.gd")
const Headway := preload("res://systems/fable/f035/lane_headway.gd")

const DT := 0.1

var _keep: Array
var _active: SphereCrew
# The Bellford fixture of tests/test_bellford_crew.gd.
var globe: OrbitPlanet
var town: Bellford
var home: int
var target: int
var crew: SphereCrew


func before_all() -> void:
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
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState.flags[Bellford.FLAG_FIXED] = true
	globe.cells.junk.fill(0.0)
	globe.cells.state = globe.planet.state.duplicate()
	town.shares = {"west": 0.25, "east": 0.0}
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	crew.hub_cell = home
	crew.depot_cell = home
	crew.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	crew.set_banks(5, town)
	crew.focus = town.bridge


func after_each() -> void:
	GameState.flags = _keep[0]
	GameState.currencies = _keep[1]
	GameState.stats = _keep[2]
	GameState._income_log = _keep[3]
	GameState.upgrades = _keep[4]
	SphereCrew.active = _active


## East-bank hexes near `target` get junk (cleaners go out) and bales (drivers come back loaded).
func _stock_east(dirty: int, bales: int) -> void:
	var n := 0
	for c: int in globe.grid.cells_around(target, 3):
		if not town.east_cells.has(c) or globe.cells.state[c] == 5:
			continue
		if n < dirty:
			globe.cells.state[c] = 0
			globe.cells.junk[c] = 1.0
		n += 1
	for i: int in bales:
		crew._bale_seq += 1
		crew.bales.append({"id": crew._bale_seq, "cell": target, "dir": globe.grid.centers[target], "value": 10.0, "units": 10.0,
			"claimed": "", "info": SphereBales.bale_info(10.0)})


func _drive(probe: Traffic, seconds: float, headway: Headway = null) -> void:
	var clock := 0.0
	while clock < seconds:
		var bots: Array[SphereBot] = []
		for u: Dictionary in crew.units:
			if u.bot != null:
				bots.append(u.bot)
		for bot: SphereBot in bots:
			if headway == null:
				bot.step(DT)
				continue
			# The proposed rule, applied through the bot's public speed around the real step.
			var own := bot.speed
			bot.speed = headway.limit(bot, bots, DT)
			bot.step(DT)
			bot.speed = own
		crew.tick(DT)
		clock += DT
		probe.sample(clock, DT)


func _trial(label: String, team: Array, seconds: float, dirty: int, bales: int, headway: Headway = null) -> Dictionary:
	_stock_east(dirty, bales)
	for pair: Array in team:
		crew.spawn(str(pair[0]), int(pair[1]), home)
	var probe := Traffic.new(town.bridge, crew)
	_drive(probe, seconds, headway)
	var stuck := 0.0
	for u: Dictionary in crew.units:
		stuck += float(u.log.unstuck)
	gut.p("%s%s: %s" % [label, " + headway" if headway else "", probe.line()])
	for e: String in probe.events.slice(0, 10):
		gut.p("  " + e)
	gut.p("  unstuck %d, cashed %.1f, bales left %d" % [int(stuck), crew.cashed, crew.bales.size()])
	return {"probe": probe, "cashed": crew.cashed, "unstuck": stuck, "left": crew.bales.size()}


func _team(drivers: int, driver_tier: int, cleaners: int) -> Array:
	var team: Array = []
	for i: int in drivers:
		team.append(["haulbug", driver_tier])
	for i: int in cleaners:
		team.append(["scoopie", 0])
	return team


func _lanes_hold(r: Dictionary, tag: String) -> void:
	var probe: Traffic = r.probe
	assert_eq(probe.head_on_steps, 0, tag + ": no opposing bodies overlap")
	assert_eq(probe.rail_steps, 0, tag + ": no body past a rail")
	assert_gt(probe.min_rail_m, 1.0, tag + ": a metre spare at the rail")
	assert_eq(probe.wrong_lane_steps, 0, tag + ": nobody on the oncoming half")
	assert_eq(probe.worst_reversals, 0, tag + ": no turning back on the deck")
	assert_eq(float(r.unstuck), 0.0, tag + ": nobody had to be freed")


## Today's lanes with loaded drivers coming home against cleaners going out.
func test_lane_assignment_is_stable_under_mixed_traffic() -> void:
	var r := _trial("3 Mk I Haul Bugs, 4 Scoopies", _team(3, 0, 4), 900.0, 8, 60)
	_lanes_hold(r, "mixed")
	assert_gt((r.probe as Traffic).passes, 5, "opposing robots really met on the deck")
	assert_gt((r.probe as Traffic).min_gap_m, 1.0, "with over a metre between bodies")


## The defect: in one lane a fast driver goes through a slow cleaner. Recorded on today's code.
func test_same_lane_clipping_today() -> void:
	var r := _trial("6 Mk IV Haul Bugs, 8 Scoopies", _team(6, 3, 8), 1500.0, 14, 200)
	_lanes_hold(r, "fast behind slow")
	assert_gt((r.probe as Traffic).same_way_overlap_steps, 100, "bodies overlap in the same lane today")


## The proposed following distance removes it without costing the haul.
func test_headway_removes_same_lane_clipping_and_keeps_the_haul() -> void:
	var r := _trial("6 Mk IV Haul Bugs, 8 Scoopies", _team(6, 3, 8), 1500.0, 14, 200, Headway.new())
	_lanes_hold(r, "headway")
	assert_eq((r.probe as Traffic).same_way_overlap_steps, 0, "no body inside another in the same lane")
	assert_eq(int(r.left), 0, "every bale still came home in the same time")


## The rule must not hold up opposing traffic: the mixed trial again, with the rule on.
func test_headway_leaves_opposing_traffic_alone() -> void:
	var r := _trial("3 Mk I Haul Bugs, 4 Scoopies", _team(3, 0, 4), 900.0, 8, 60, Headway.new())
	_lanes_hold(r, "mixed + headway")
	assert_gt((r.probe as Traffic).passes, 5, "opposing robots still met on the deck")
	assert_eq((r.probe as Traffic).same_way_overlap_steps, 0, "no body inside another in the same lane")
	assert_gt(float(r.cashed), 175.0, "the haul is within 5% of today's 184.7")
