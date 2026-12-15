extends GutTest
## F030: the randomized invariant runner (tools/fable/f030/invariant_runner.gd)
## over nine bases and over Bellford's real river and bridge, and its trace
## minimizer. A failure prints the shortest trace found; paste it into
## Runner.new().run(world, self, str_to_var(text)) to replay it.

const Runner := preload("res://tools/fable/f030/invariant_runner.gd")
const NINE_SEEDS := 12
const TOWN_SEEDS := 6

static var _nine: Runner.Nine
var globe: OrbitPlanet
var town: Bellford
var _town_world: Runner.Town
var _seen := {}


func before_all() -> void:
	if _nine == null:
		_nine = Runner.Nine.new()
	# Bellford as tests/test_bellford_crew.gd builds it.
	globe = OrbitPlanet.new()
	globe.shore_v = 5
	globe.grid = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(4471, SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ), GlobeSpec.HEX_M)
	var planet := globe.planet
	planet.generate()
	var home: int = planet.hubs[0]
	var heights := planet.elevation.duplicate()
	heights.sort()
	var sea := heights[int(heights.size() * 0.25)]
	JourneyGround.dry_home(planet, home, sea, 5)
	var geo := BellfordRiver.carve(planet, home, sea, Array(planet.hubs.slice(1)))
	globe.terrain = SphereTerrain.new(globe.grid, 4471)
	globe.terrain.set_cell_elevation(planet.elevation, 14.0, sea)
	globe.surface = SphereSurface.new(globe.grid.radius_m)
	globe.surface.height_fn = globe.terrain.height
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.cells.state = planet.state.duplicate()
	town = Bellford.new()
	town.so = SliceOrbit.new()
	town.so.globe = globe
	town.geo = geo
	town._split_banks()
	town.bridge = BellfordBridge.new()
	add_child(town.bridge)
	town.bridge.setup(globe, geo, true)
	_town_world = Runner.Town.new(globe, town, home, planet.hubs[1])


func after_all() -> void:
	town.bridge.free()
	town.so.free()
	town.free()
	globe.free()


func _fresh() -> Runner:
	return Runner.new()


## Runs the seeds; a failure is shrunk and printed. Returns the failures.
func _sweep(world: RefCounted, seeds: int, length: int, is_town: bool) -> Array:
	var failed := []
	_seen = {}
	var sim_s := 0.0
	var ops_run := 0
	for rng_seed: int in range(1, seeds + 1):
		var ops := Runner.generate(rng_seed, length, is_town)
		var res: Dictionary = _fresh().run(world, self, ops, rng_seed)
		sim_s += float(res["t"])
		for k: String in res["coverage"]:
			_seen[k] = int(_seen.get(k, 0)) + int(res["coverage"][k])
		ops_run += ops.size() if res["ok"] else int(res["op"]) + 1
		if res["ok"]:
			continue
		var small: Dictionary = Runner.minimize(_fresh, world, self, ops, res["invariant"], rng_seed)
		failed.append("seed %d, op %d, %s: %s" % [rng_seed, res["op"], res["invariant"], res["detail"]])
		gut.p("seed %d broke '%s' at op %d: %s" % [rng_seed, res["invariant"], res["op"], res["detail"]])
		gut.p("shrunk from %d to %d ops in %d runs (%s):\n%s" % [ops.size(), small["ops"].size(), small["runs"], small["result"]["detail"], Runner.format(small["ops"])])
	gut.p("%d traces, %d ops, %.1f crew hours simulated, %d failed" % [seeds, ops_run, sim_s / 3600.0, failed.size()])
	var keys := _seen.keys()
	keys.sort()
	var covered := PackedStringArray()
	for k: String in keys:
		covered.append("%s %d" % [k, _seen[k]])
	gut.p("exercised: " + ", ".join(covered))
	return failed


func test_nine_bases_hold_every_invariant() -> void:
	assert_eq(_nine.hubs.size(), 9)
	var failed := _sweep(_nine, NINE_SEEDS, 140, false)
	assert_eq(failed, [], "claims, bales, robots, regions, junk books, bale value, paint, idle robots and saves over nine bases")
	for what: String in ["spawn", "paint", "erase", "order", "transfer", "upgrade", "save", "take_bale", "lumi_clean", "redirty", "sale", "hex cleaned", "order finished"]:
		assert_gt(int(_seen.get(what, 0)), 0, "the traces exercised: %s" % what)
	var busy := 0
	for k: String in _seen:
		if k.begins_with("bases busy at once"):
			busy += int(_seen[k])
	assert_gt(busy, 0, "five or more bases at work at the same moment")


func test_bellford_holds_before_and_after_the_bridge_repair() -> void:
	var failed := _sweep(_town_world, TOWN_SEEDS, 90, true)
	assert_eq(failed, [], "the same invariants, and nobody of the home crew is sent across the broken bridge")
	for what: String in ["repair", "save", "upgrade", "sale", "checks with the bridge broken", "east-bank job after the repair", "robot on the bridge deck"]:
		assert_gt(int(_seen.get(what, 0)), 0, "the traces exercised: %s" % what)


func test_one_trace_replays_to_the_same_state() -> void:
	var ops := Runner.generate(4, 80)
	var first: Dictionary = _fresh().run(_nine, self, ops, 4)
	var again: Dictionary = _fresh().run(_nine, self, str_to_var(Runner.format(ops)), 4)
	assert_true(first["ok"])
	assert_eq(again["digest"], first["digest"], "from its printed text, to the same robots, jobs, loads and money")
	assert_eq(again["t"], first["t"])


func test_a_planted_fault_is_caught_and_shrunk_to_a_few_ops(
		kind: String = use_parameters(["ghost_claim", "lost_bale"])) -> void:
	var ops := Runner.generate(7, 110)
	ops.insert(85, ["fault", kind, 5])
	var clean: Dictionary = _fresh().run(_nine, self, ops, 7)
	assert_true(clean["ok"], "the fault op does nothing unless it is allowed")
	var faulty := func() -> Runner:
		var r := Runner.new()
		r.allow_faults = [kind]
		return r
	var res: Dictionary = faulty.call().run(_nine, self, ops, 7)
	var want := "claims" if kind == "ghost_claim" else "value"
	assert_false(res["ok"])
	assert_eq(res["invariant"], want)
	assert_eq(res["op"], 85, "caught at the op that did it")
	var small: Dictionary = Runner.minimize(faulty, _nine, self, ops, want, 7)
	var short: Array = small["ops"]
	gut.p("%s: 111 ops shrunk to %d in %d runs: %s\n%s" % [kind, short.size(), small["runs"], small["result"]["detail"], Runner.format(short)])
	assert_lte(short.size(), 1 if kind == "ghost_claim" else 6)
	assert_eq(short[-1][0], "fault")
	# The short trace is a real reproduction: twice the same failure, from text.
	var one: Dictionary = faulty.call().run(_nine, self, str_to_var(Runner.format(short)), 7)
	var two: Dictionary = faulty.call().run(_nine, self, short, 7)
	assert_false(one["ok"])
	assert_eq(one["invariant"], want)
	assert_eq(one["detail"], two["detail"])
	assert_eq(one["op"], short.size() - 1)
	# 1-minimal: dropping any single op makes it pass.
	for i: int in short.size():
		var less: Array = short.duplicate()
		less.remove_at(i)
		var r: Dictionary = faulty.call().run(_nine, self, less, 7)
		assert_true(r["ok"] or str(r["invariant"]) != want, "op %d of the short trace is needed" % i)
