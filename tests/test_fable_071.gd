extends GutTest
## F071: one seeded cleanup replayed with the crew beside Lumi, as distant records and
## away on another planet, and with robots switching between body and record mid-job.
## The harness (tools/fable/f071/mode_replay.gd) drives the game's own code.

const Replay := preload("res://tools/fable/f071/mode_replay.gd")
const SECONDS := 600.0

var _saved: Array


func before_each() -> void:
	_saved = [GameState.currencies, GameState.stats, JunkCube.planet_radius, SphereCrew.active, GameState._income_log]
	GameState.stats = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.stats = _saved[1]
	JunkCube.planet_radius = _saved[2]
	SphereCrew.active = _saved[3]
	GameState._income_log = _saved[4]


## Every unit taken from the ground is in a hopper, a bale or the wallet, except the
## last 5% of each finished cell, which the 95% clear rule writes off.
func _ledger_closes(s: Dictionary, what: String) -> void:
	assert_lt(float(s["gap"]), float(s["written_off"]) + 0.01, what + ": nothing lost beyond the write-off")
	assert_gt(float(s["gap"]), float(s["written_off"]) * 0.97 - 0.01, what + ": nothing created (a finishing sweep can take a little of the last 5%)")


func _row(name: String, s: Dictionary) -> String:
	return "%-8s taken %7.1f | cells clean %3d | sold %7.1f | lying %6.1f | forks %5.1f | hoppers %5.1f | unaccounted %+.4f" % [
		name, s["taken"], s["cells_clean"], s["sold"], s["lying"], s["forks"], s["hopper"], s["gap"]]


## Lumi comes and goes at seeded moments, so every robot changes between a live body
## and a record many times, in every job state. At each change: no jump, no lost job,
## route or cargo, and the unit ledger does not move.
func test_switching_modes_mid_job_moves_nothing_and_loses_nothing(p_seed: int = use_parameters([71, 72, 73, 74])) -> void:
	var world := Replay.new(self, p_seed)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed * 7
	var claim_faults: Array[String] = []
	while world.t < SECONDS:
		if rng.randf() < 0.5:
			world.beside()
		else:
			world.away()
		world.run(rng.randf_range(0.3, 25.0))
		var bad := world.claims()
		if bad != "":
			claim_faults.append("%.1f s: %s" % [world.t, bad])
	var s := world.summary()
	gut.p("F071 seed %d mixed: %s | %d switches, largest move in a switch %.2f m" % [p_seed, _row("mixed", s), world.switches, world.worst_jump_m])
	assert_gt(world.switches, 40, "the robots did change mode")
	assert_eq(world.problems.size(), 0, "\n".join(world.problems.slice(0, 8)))
	assert_eq(claim_faults.size(), 0, "\n".join(claim_faults.slice(0, 8)))
	_ledger_closes(s, "mixed")
	assert_almost_eq(float(s["cubes"]), float(s["sold"]) * world.unit_value * Hub.trade_mult(), 0.01, "the wallet is the sold units at the crew rate")
	world.close()


## The same ten minutes three ways. The ledger must close in each; how far the modes
## drift apart is measured for docs/fable/F071.md, with a loose bound so a change that
## makes one mode twice as rich as another fails here.
func test_live_distant_and_offline_agree_on_the_same_work() -> void:
	var rows: Array[String] = []
	var taken: Dictionary = {}
	for mode: String in ["live", "distant"]:
		var world := Replay.new(self, 71)
		if mode == "live":
			world.beside()
		world.run(SECONDS)
		var s := world.summary()
		rows.append(_row(mode, s))
		taken[mode] = float(s["taken"])
		_ledger_closes(s, mode)
		assert_eq(world.claims(), "", mode)
		world.close()
	var world := Replay.new(self, 71)
	var res := world.offline(SECONDS)
	taken["offline"] = world.taken()
	rows.append("%-8s taken %7.1f | cells clean %3d | sold %7.1f (cubes %.2f) | waiting value %.2f" % [
		"offline", world.taken(), res["cells"], float(res["cubes"]) / world.unit_value, res["cubes"], res["waiting_value"]])
	assert_almost_eq(world.taken(), float(res["units"]), 0.01, "offline takes from the ground exactly what it reports")
	world.close()
	gut.p("F071 same %d s, seed 71:\n%s" % [int(SECONDS), "\n".join(rows)])
	gut.p("F071 distant / live = %.3f, offline / live = %.3f" % [taken["distant"] / taken["live"], taken["offline"] / taken["live"]])
	assert_almost_eq(float(taken["distant"]) / float(taken["live"]), 1.0, 0.1, "records and bodies clean at the same pace")


## A record's travel does not depend on how the time is cut up: one catch-up step after
## a rocket flight lands where a thousand quarter-second steps do.
func test_a_records_travel_is_the_same_in_one_step_or_many(p_seed: int = use_parameters([1, 2, 3])) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var radius := 600.0
	var start := Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5).normalized()
	var path: Array = []
	var at := start
	for k: int in 6:
		at = SphereMath.advance(at, SphereMath.any_perpendicular(at).rotated(at, rng.randf() * TAU), rng.randf_range(8.0, 60.0) / radius)[0]
		path.append(at)
	var whole := {"dir": start, "heading": Vector3.ZERO, "goal": path[0], "path": path.slice(1), "speed": 3.2, "target": -1}
	var pieces := whole.duplicate(true)
	var seconds := 37.0  # ends between two waypoints
	var a := SphereCrewSim.advance(whole, seconds, radius)
	var b := 0.0
	for n: int in 148:
		b += SphereCrewSim.advance(pieces, 0.25, radius)
	assert_almost_eq(a, 3.2 * seconds, 0.001, "the whole time was driven")
	assert_almost_eq(b, a, 0.001, "same distance")
	assert_lt((whole["dir"] as Vector3).angle_to(pieces["dir"]) * radius, 0.01, "same place")
	assert_eq((whole["path"] as Array).size(), (pieces["path"] as Array).size(), "same waypoints left")
	# And to the very end: it stops on the last waypoint and never overshoots.
	SphereCrewSim.advance(whole, 1e5, radius)
	assert_lt((whole["dir"] as Vector3).angle_to(path[-1]) * radius, 0.001)
	assert_eq(whole["goal"], Vector3.ZERO)
