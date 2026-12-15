extends GutTest
## F041: Lumi's pickup, a Haul Bug's pickup and the scale's intake of the same bale,
## in every order and across save boundaries. One bale is held once and paid once.
## The harness (tests/fixtures/f041/bale_race.gd) drives the game's own code.

const BaleRace := preload("res://tests/fixtures/f041/bale_race.gd")
const ORIGINS: Array[String] = ["crew", "adopted", "loose"]

var _saved: Array


func before_each() -> void:
	_saved = [GameState.stats, GameState.upgrades, GameState.currencies, GameState.flags, GameState._income_log,
		SphereCrew.active, JunkCube.planet_radius]
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []
	GameState.upgrades = {"baler": 1}


func after_each() -> void:
	GameState.stats = _saved[0]
	GameState.upgrades = _saved[1]
	GameState.currencies = _saved[2]
	GameState.flags = _saved[3]
	GameState._income_log = _saved[4]
	SphereCrew.active = _saved[5]
	JunkCube.planet_radius = _saved[6]


func _orders(ops: String, prefix: String, out: PackedStringArray) -> void:
	out.append(prefix)
	for i: int in ops.length():
		_orders(ops.substr(0, i) + ops.substr(i + 1), prefix + ops[i], out)


func _report(failures: Array[String], runs: int) -> void:
	failures.sort_custom(func(a: String, b: String) -> bool: return a.find(":") < b.find(":"))
	assert_eq(failures.size(), 0, "%d of %d traces broke the ledger; shortest first:\n%s" % [
		failures.size(), runs, "\n".join(failures.slice(0, 8))])


## Dispatch, both pickups, the scale, a sync and a save in every order and every subset.
func test_every_order_of_the_three_takers_around_a_sync_and_a_save() -> void:
	var traces: PackedStringArray = []
	_orders("FLHDSR", "", traces)
	var failures: Array[String] = []
	for origin: String in ORIGINS:
		for trace: String in traces:
			var bad := BaleRace.run(self, origin, trace)
			if bad != "":
				failures.append("%s %s: %s" % [origin, trace, bad])
	gut.p("F041 exhaustive: %d traces x %d origins" % [traces.size(), ORIGINS.size()])
	_report(failures, traces.size() * ORIGINS.size())


## The same with Lumi putting the bale down, walking onto the scale, adoption, tweens
## ending, the unload and Lumi leaving and coming back. Seeded, so a failure replays.
func test_seeded_long_traces_over_every_operation() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(OS.get_environment("F041_SEED")) if OS.has_environment("F041_SEED") else 41
	var failures: Array[String] = []
	var runs := int(OS.get_environment("F041_RUNS")) if OS.has_environment("F041_RUNS") else 2400
	for n: int in runs:
		var trace := ""
		for k: int in rng.randi_range(4, 12):
			trace += BaleRace.OPS[rng.randi() % BaleRace.OPS.length()]
		var origin := ORIGINS[n % ORIGINS.size()]
		var bad := BaleRace.run(self, origin, trace)
		if bad != "":
			failures.append("%s %s: %s" % [origin, trace, bad])
	_report(failures, runs)


## Found by the seeded search (seed 41): Lumi lifts a crew bale and puts it straight
## down, and it is adopted before the next sync dropped its old record. The cube came
## back under the bale view, so the old record counted as owned again: two records for
## one bale, and a save wrote both.
func test_a_bale_put_straight_back_down_is_adopted_as_the_same_bale(origin: String = use_parameters(["crew", "adopted"])) -> void:
	var world := BaleRace.new(self, origin)
	for op: String in "LPTA".split(""):
		world.apply(op)
	assert_eq(world.crew.bales.size(), 1, "one record for the one bale")
	assert_eq(world.saved_count(world.snapshot()), 1, "a save holds it once")
	world.apply("R")
	assert_eq(world.crew.bales.size(), 1, "and Continue brings one bale back")
	assert_eq(world.audit(), "")
	assert_eq(world.drain(), "")
	world.close()


## The driver already sent for the old record is released for the new one.
func test_the_driver_sent_for_the_old_record_is_released() -> void:
	var world := BaleRace.new(self, "crew")
	for op: String in "FLPTA".split(""):
		world.apply(op)
	assert_eq(str(world.driver["mode"]), "idle")
	assert_eq(int(world.driver["bale"]), -1)
	assert_eq(world.drain(), "")
	world.close()
