extends GutTest
## F112 · Where a Skimmer's load lands as the bank fills, on the real Wend with the real Bellford
## crossing (seed 4471). Fixture as tests/test_bellford_crew.gd builds it. F042 covered a plain
## bank with stand-in ramps and F050 the throughput; this adds the real river and the question
## "what does the boat do when the nearest beach fills while it is loading".

var globe: OrbitPlanet
var town: Bellford
var crew: SphereCrew
var home: int
var river: PackedInt32Array  # water cells in the home region, nearest first
var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _income: Array[Vector2]
var _active: SphereCrew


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


func after_all() -> void:
	town.bridge.free()
	town.so.free()
	town.free()
	globe.free()


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_money = GameState.currencies
	_income = GameState._income_log
	_active = SphereCrew.active
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []
	globe.cells.junk.fill(0.0)
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(globe.grid, globe.cells, null, globe.surface, SphereSwarm.new(globe.surface))
	crew.hub_cell = home
	crew.depot_cell = home
	crew.hubs = PackedInt32Array([home, globe.planet.hubs[1]])
	crew.set_banks(5, town)
	river = PackedInt32Array()
	for c: int in globe.grid.cells_within(globe.grid.centers[home], crew.region_m() - 1.0, home):
		if globe.cells.state[c] == 5:
			river.append(c)


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money
	GameState._income_log = _income
	SphereCrew.active = _active



func _stacked(at: Vector3, upto: int) -> bool:
	for i: int in upto:
		if (crew.bales[i]["dir"] as Vector3).distance_to(at) * globe.surface.radius < 0.5:
			return true
	return false


## One boat parked on one river hex presses load after load: how many fit before two share a spot,
## and how far each lands from the boat.
func test_one_bank_capacity_and_throw_distance() -> void:
	var boat := crew.spawn("skimmer", 0, river[0], home)
	var from: Vector3 = crew.unit_dir(boat)
	var first_stack := -1
	var throws: Array[float] = []
	for i: int in 400:
		boat["hopper"] = 9.0
		crew._drop_bale(boat)
		var b: Dictionary = crew.bales[-1]
		var at: Vector3 = b["dir"]
		if first_stack < 0 and _stacked(at, crew.bales.size() - 1):
			first_stack = i
			break
		throws.append(from.angle_to(at) * globe.surface.radius)
		assert_ne(int(globe.cells.state[int(b["cell"])]), 5, "load %d is on dry ground" % i)
		assert_true(crew.can_haul(home, int(b["cell"])), "load %d can be driven home" % i)
		assert_false(crew.crossing.on_deck(at), "load %d is off the bridge deck" % i)
	throws.sort()
	print("[f112] one bank: %d loads before two share a spot; throw first %.1f m, median %.1f m, last %.1f m" % [
		first_stack, from.angle_to(crew.bales[0]["dir"]) * globe.surface.radius, throws[throws.size() / 2], throws[-1]])
	assert_gt(first_stack, 20, "the bank holds a useful pile")
	# A driver takes one: the freed spot is the next one used, not a new one farther off.
	crew.bales.remove_at(crew.bales.size() - 1)  # the stacked one
	var freed: Vector3 = crew.bales[7]["dir"]
	crew.bales.remove_at(7)
	boat["hopper"] = 9.0
	crew._drop_bale(boat)
	assert_lt((crew.bales[-1]["dir"] as Vector3).distance_to(freed) * globe.surface.radius, 0.05, "a freed spot is reused first")


## The nearest beach fills while a second boat is still loading. Its load must land somewhere a
## driver can reach, and the boat must not wait.
func test_beach_fills_while_a_boat_is_loading() -> void:
	var filler := crew.spawn("skimmer", 0, river[0], home)
	filler["mode"] = "passenger"  # held still: it only presses the loads this test hands it
	globe.cells.set_junk(river[0], 1.0)
	var worker := crew.spawn("skimmer", 0, river[0], home)
	var t := 0.0
	var full_at := -1.0
	var before := 0
	var landed := -1.0
	while t < 600.0 and landed < 0.0:
		crew.tick(0.25)
		t += 0.25
		if full_at < 0.0 and float(worker["hopper"]) > 0.0:
			# The worker has started its load. The other boat now fills every spot on this bank.
			for i: int in 400:
				filler["hopper"] = 9.0
				crew._drop_bale(filler)
				if _stacked(crew.bales[-1]["dir"], crew.bales.size() - 1):
					break
			full_at = t
			before = crew.bales.size()
			globe.cells.set_junk(river[0], 1.0)
		elif full_at >= 0.0:
			if globe.cells.junk[river[0]] < 0.5:
				globe.cells.set_junk(river[0], 1.0)  # keep the hex dirty until the hopper is full
			if float(worker["log"]["bales"]) >= 1.0:
				landed = t
	assert_gt(full_at, 0.0, "the bank filled mid-load")
	assert_gt(landed, 0.0, "the worker pressed its load")
	var b: Dictionary = crew.bales[-1]
	var shared := _stacked(b["dir"], crew.bales.size() - 1)
	print("[f112] beach full at %.1f s with %d loads; worker pressed at %.1f s; stall %.2f s; its load: cell state %d, can_haul %s, shares a spot %s, %.1f m from the boat" % [
		full_at, before, landed, float(worker["log"]["stall_s"]), int(globe.cells.state[int(b["cell"])]), crew.can_haul(home, int(b["cell"])), shared,
		crew.unit_dir(worker).angle_to(b["dir"]) * globe.surface.radius])
	assert_eq(float(worker["log"]["stall_s"]), 0.0, "the boat never stalls: it does not travel to the beach")
	assert_ne(int(globe.cells.state[int(b["cell"])]), 5, "the load is on dry ground")
	assert_true(crew.can_haul(home, int(b["cell"])), "a driver can reach it")
	assert_true(shared, "REPRODUCED (F042): with the bank full the load is put on top of another one")


## Two boats, the whole Wend kept dirty, no driver for an hour, then one driver.
func test_hour_on_the_wend_with_no_driver() -> void:
	var main := PackedInt32Array()
	for c: int in river:
		main.append(c)
		globe.cells.set_junk(c, 1.0)
	var boats := [crew.spawn("skimmer", 0, home, home), crew.spawn("skimmer", 0, home, home)]
	var t := 0.0
	while t < 3600.0:
		crew.tick(0.25)
		t += 0.25
		if int(t * 4.0) % 40 == 0:
			for c: int in main:
				if not crew.water_dirty(c):
					globe.cells.set_junk(c, 1.0)
	var n := crew.bales.size()
	var wet := 0
	var cut := 0
	var deck := 0
	var shared := 0
	var far := 0.0
	for i: int in n:
		var b: Dictionary = crew.bales[i]
		wet += 1 if globe.cells.state[int(b["cell"])] == 5 else 0
		cut += 0 if crew.can_haul(home, int(b["cell"])) else 1
		deck += 1 if crew.crossing.on_deck(b["dir"]) else 0
		shared += 1 if _stacked(b["dir"], i) else 0
		far = maxf(far, globe.grid.distance_m(int(b["cell"]), home))
	var piles := {}
	var centre := 0
	for b: Dictionary in crew.bales:
		var key := "%.6f,%.6f,%.6f" % [b["dir"].x, b["dir"].y, b["dir"].z]
		piles[key] = int(piles.get(key, 0)) + 1
		centre += 1 if (b["dir"] as Vector3).distance_to(globe.grid.centers[int(b["cell"])]) * globe.surface.radius < 0.01 else 0
	var tall := 0
	var spots := 0
	for k: String in piles:
		tall = maxi(tall, int(piles[k]))
		spots += 1 if int(piles[k]) > 1 else 0
	print("[f112] piles: %d spots hold more than one load, tallest %d; %d loads lie exactly on a hex centre (the fallback point)" % [spots, tall, centre])
	var stall := float(boats[0]["log"]["stall_s"]) + float(boats[1]["log"]["stall_s"])
	var idle := float(boats[0]["log"]["idle_s"]) + float(boats[1]["log"]["idle_s"])
	print("[f112] hour, 2 boats, no driver: %d loads; in water %d, cut off %d, on deck %d, sharing a spot %d; farthest %.0f m from the scale; boats stalled %.1f s, idle %.1f s" % [n, wet, cut, deck, shared, far, stall, idle])
	assert_gt(n, 60)
	assert_eq(wet, 0)
	assert_eq(cut, 0)
	assert_eq(deck, 0)
	assert_eq(stall, 0.0)
	GameState.flags[Bellford.FLAG_FIXED] = true
	var driver := crew.spawn("haulbug", 0, home, home)
	var t2 := 0.0
	while t2 < 1800.0:
		crew.tick(0.25)
		t2 += 0.25
		if int(t2 * 4.0) % 40 == 0:
			for c: int in main:
				if not crew.water_dirty(c):
					globe.cells.set_junk(c, 1.0)
	print("[f112] then one driver for 30 min: hauled %d, waiting %d, driver stall %.1f s, last idle reason '%s'" % [int(driver["log"]["hauled"]), crew.bales.size(), float(driver["log"]["stall_s"]), str(driver.get("idle", ""))])
	assert_gt(float(driver["log"]["hauled"]), 10.0, "the pile is collectable")
