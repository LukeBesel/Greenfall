extends GutTest
## C236-C240 (Claude 2, Fable lane): the timing model. Rig: tools/claude2/c236/timing_rig.gd.
## Evidence labels are in docs/claude2/C236.md. Production calls throughout; the frames are
## forced (stepped by hand) except test_c236_native_frames, which runs on real engine frames.

const Rig := preload("res://tools/claude2/c236/timing_rig.gd")
const SEED := 236
const TYPES: Array[String] = ["scoopie", "haulbug", "multibot", "finder"]
## Junk units in a land cell's last 5%: write_cell sweeps them free once a cell is 95% cleared.
const CRUMB := SphereWork.UNITS_PER_CELL * SphereCells.CLEAN_LEFT
const FLEET: Array = [["scoopie", 0], ["scoopie", 0], ["scoopie", 0], ["haulbug", 0]]

var _g: SphereGrid
var _t: SphereTerrain
var _old: Dictionary = {}
var _old_planet: Variant
var _old_profile: Dictionary
var _old_persist := false
var _old_dev := ""
var _old_slot := 0
var _pc: Rig.PlayClock


class Probe extends Node:
	var pd := 0.0
	var fd := 0.0
	func _process(d: float) -> void:
		pd += d
	func _physics_process(d: float) -> void:
		fd += d


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_old = GameState.to_dict()
	_old_planet = PlanetCfg.current
	_old_profile = CradleMode.profile.duplicate(true)
	_old_persist = CradleMode.persist
	_old_dev = SaveManager.dev_dir
	_old_slot = SaveManager.slot
	CradleMode.persist = false
	PlanetCfg.current = "verdance"
	var done: Array = []
	for rid: String in TYPES:
		done.append(Research.robot_requirement(rid))
	GameState.flags = {"bench_tier": 2, "research": {"done": done}}
	GameState.stats = {}
	GameState.orbit = {"bot_bays": {"1": true, "2": true}}
	GameState.world = {"hub_level": 1}
	GameState.currencies = {"cubes": BigNum.from_float(1.0e9), "parts": BigNum.from_float(1.0e7)}
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	_pc = Rig.PlayClock.new()
	_pc.take()


func after_each() -> void:
	_pc.give()
	get_tree().paused = false
	Loader.active = false
	Engine.time_scale = 1.0
	RocketTiers.now_override = -1.0
	if SaveManager.dev_dir != _old_dev:
		var dir := SaveManager.slot_path(0).get_base_dir()
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
			DirAccess.remove_absolute(dir.get_base_dir())
	SaveManager.dev_dir = _old_dev
	SaveManager.slot = _old_slot
	CradleMode.profile = _old_profile
	CradleMode.persist = _old_persist
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
	GameState.from_dict(_old)
	PlanetCfg.current = _old_planet


func _rng(salt: int = 0) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = SEED * 7919 + salt
	return r


## Two worlds with a save each; `current` is the index Lumi is on. Returns [verdance, ochre].
func _two_worlds(current: int) -> Array:
	SaveManager.dev_dir = "c2_236_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.profile = CradleMode.from_dict({"current": current, "worlds": [
		{"index": 0, "slot": 0, "name": "Verdance", "planet": "verdance"},
		{"index": 1, "slot": 12, "name": "Ochre", "planet": "ochre"}]})
	DirAccess.make_dir_recursive_absolute(SaveManager.slot_path(0).get_base_dir())
	for w: Dictionary in CradleMode.worlds():
		assert_true(SaveManager.write_dict(SaveManager.slot_path(w.slot), {"version": 7, "orbit": {"planet_id": w.planet}}))
	SaveManager.slot = int(CradleMode.current_world().slot)
	return CradleMode.worlds()


func _order(yard: Rig.BayYard, left: float) -> void:
	GameState.flags["bay_orders_" + PlanetSteps.planet()] = {yard.bay.key: {"type": "scoopie", "paid": {"parts": 1.0, "cubes": 1.0}, "left": left}}


# --- C236 · reference timeline -----------------------------------------------------------------

## The production play clock against the integer model, over every frame pattern and three time
## scales: 120 s of real time each. The clock may trail the model by one physics step (float
## accumulation of 1/120 s) and must never lead it.
func test_c236_play_clock_follows_the_reference_model() -> void:
	var worst_lag := 0
	var cases := 0
	for scale_pm: int in [500, 1000, 4000]:
		for kind: String in Rig.KINDS:
			var m := Rig.RefTimeline.new()
			GameState._sim_accum = 0.0
			GameState.stats["time_played"] = 0.0
			_pc.ticks = 0
			for us: int in Rig.partition(120_000_000, kind, _rng(scale_pm)):
				_pc.steps(m.frame(us, scale_pm), scale_pm / 1000.0)
			var lag := m.ticks - _pc.ticks
			worst_lag = maxi(worst_lag, lag)
			cases += 1
			assert_between(lag, 0, 1, "%s x%.1f: model %d ticks, game %d" % [kind, scale_pm / 1000.0, m.ticks, _pc.ticks])
			assert_almost_eq(_pc.played(), _pc.ticks / 10.0, 1.0e-7, "time_played is the tick count")
			gut.p("[c236] %-6s x%.1f real 120 s: steps %d, model ticks %d, game ticks %d, dropped %.2f s (%.1f%%), game/real %.3f, most ticks in a frame %d" % [
				kind, scale_pm / 1000.0, m.physics_steps, m.ticks, _pc.ticks, m.dropped_us / 1.0e6, m.dropped_us / 1.2e6,
				m.ticks / 10.0 / 120.0, m.max_ticks_in_frame])
	gut.p("[c236] %d patterns, worst lag %d tick" % [cases, worst_lag])


## Gates on the play clock: loading screen (no time), time scale 0 (no time), and a mixed script.
func test_c236_play_clock_gates() -> void:
	var m := Rig.RefTimeline.new()
	var script: Array = [
		# [frames, us, scale_pm, paused, loader, launching]
		[600, 16667, 1000, false, false, false],
		[300, 16667, 1000, true, false, false],
		[300, 16667, 1000, false, true, false],
		[300, 16667, 1000, false, false, true],
		[300, 16667, 0, false, false, false],
		[150, 16667, 4000, false, false, false],
		[20, 250000, 1000, false, false, false],
	]
	for row: Array in script:
		var before := _pc.ticks
		for i: int in int(row[0]):
			var steps := m.frame(int(row[1]), int(row[2]), bool(row[3]), bool(row[4]), bool(row[5]))
			Loader.active = bool(row[4])
			if not bool(row[3]):  # a paused tree does not call a pausable node
				_pc.steps(steps, int(row[2]) / 1000.0)
			Loader.active = false
		gut.p("[c236] gate row %s: +%d ticks (model total %d)" % [str(row), _pc.ticks - before, m.ticks])
	assert_between(m.ticks - _pc.ticks, 0, 1)
	# 10 s + 0 + 0 + 5 s (the launch film counts) + 0 + 10 s (x4) + 20 frames x 8 steps
	assert_eq(m.ticks, 100 + 50 + 100 + 13, "model: pause, loading and scale 0 add nothing; a 250 ms frame adds 66.7 ms")


## Native: the same gates on real engine frames with the live GameState autoload.
func test_c236_native_frames() -> void:
	_pc.give()  # the engine drives the clock here
	GameState.set_physics_process(true)
	var p := Probe.new()
	var always := Probe.new()
	always.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child_autofree(p)
	add_child_autofree(always)
	var rows: Array = [["play", 1.0, false, false, 0.7], ["paused", 1.0, true, false, 0.5], ["loading", 1.0, false, true, 0.5],
		["scale 0", 0.0, false, false, 0.5], ["scale 4", 4.0, false, false, 0.5], ["play again", 1.0, false, false, 0.5]]
	for row: Array in rows:
		Engine.time_scale = row[1]
		get_tree().paused = row[2]
		Loader.active = row[3]
		await get_tree().process_frame
		await get_tree().process_frame  # the settings above are in force from here
		var t0 := float(GameState.stats.get("time_played", 0.0))
		var f0 := p.fd
		var a0 := always.fd
		var p0 := p.pd
		var until := Time.get_ticks_msec() + int(float(row[4]) * 1000.0)
		while Time.get_ticks_msec() < until:
			await get_tree().process_frame
		var played := float(GameState.stats.get("time_played", 0.0)) - t0
		var phys := p.fd - f0
		gut.p("[c236] native %-10s: time_played +%.2f, pausable physics +%.3f process +%.3f, always physics +%.3f" % [row[0], played, phys, p.pd - p0, always.fd - a0])
		if row[2] or row[3] or float(row[1]) == 0.0:
			assert_eq(played, 0.0, "%s: the play clock stands" % row[0])
		else:
			assert_almost_eq(played, phys, 0.1001, "%s: the play clock is the physics time, to a tick" % row[0])
			assert_gt(played, 0.2 * float(row[1]))
		if row[2]:
			assert_eq(phys, 0.0)
			assert_gt(always.fd - a0, 0.2)
	get_tree().paused = false
	Loader.active = false
	Engine.time_scale = 1.0
	_pc.take()


## The crew and the Bay orders stop for the loading screen and the launch film; the play clock
## stops for the loading screen only.
func test_c236_work_gates_on_fleet_and_crew() -> void:
	var town := Rig.CrewTown.new(self, _g, _t, SEED, FLEET)
	var yard := Rig.BayYard.new(town)
	_order(yard, 60.0)
	var seen: Dictionary = {}
	for gate: String in ["none", "loader", "launching"]:
		Loader.active = gate == "loader"
		town.yard.launching = gate == "launching"
		var l0 := yard.left()
		var c0: float = town.crew._t
		var k0 := _pc.ticks
		yard.frame(1.0)
		town.crew.tick(1.0)
		_pc.steps(120)
		seen[gate] = [l0 - yard.left(), town.crew._t - c0, _pc.ticks - k0]
	Loader.active = false
	town.yard.launching = false
	gut.p("[c236] 1 s through each gate [order, crew, play ticks]: %s" % str(seen))
	# 120 steps of 1/120 s sum to a hair under 1.0 in floats: the tenth tick may wait one step.
	assert_eq((seen["none"] as Array).slice(0, 2), [1.0, 1.0])
	assert_between(int(seen["none"][2]), 9, 10)
	assert_eq(seen["loader"], [0.0, 0.0, 0])
	assert_eq((seen["launching"] as Array).slice(0, 2), [0.0, 0.0], "the crew and the Bay stop for the launch film")
	assert_between(int(seen["launching"][2]), 9, 10, "the play clock runs through the launch film")
	assert_between(int(seen["none"][2]) + int(seen["launching"][2]), 19, 20, "2 s of play: 20 ticks less the float lag of one")
	yard.close()
	town.close()


# --- C237 · the same elapsed time in jittered frames ---------------------------------------------

## A 60 s Bay order under every frame pattern: ready within one frame of 60 s, one toast.
func test_c237_bay_order_under_frame_partitions() -> void:
	var town := Rig.CrewTown.new(self, _g, _t, SEED, FLEET)
	var yard := Rig.BayYard.new(town)
	var worst := 0.0
	for scale_pm: int in [1000, 4000]:
		for kind: String in Rig.KINDS:
			_order(yard, 60.0)
			yard.toasts.clear()
			var m := Rig.RefTimeline.new()
			var frames := 0
			var last := 0.0
			var rng := _rng(scale_pm + 1)
			while frames < 200000:
				var us: int = Rig.partition(400000, kind, rng)[0]
				var w0 := m.work_us
				m.frame(us, scale_pm)
				last = (m.work_us - w0) / 1.0e6
				yard.frame(last)
				frames += 1
				if yard.left() == 0.0:
					break
			var over := m.work_us / 1.0e6 - 60.0
			worst = maxf(worst, over)
			assert_eq(yard.left(), 0.0)
			assert_between(over, -1.0e-6, last + 1.0e-6, "%s x%d: ready %.4f s after 60 s (frame %.4f)" % [kind, scale_pm, over, last])
			assert_eq(yard.ready_toasts(), 1, "one ready toast")
			for i: int in 5:
				yard.frame(last)
			assert_eq(yard.ready_toasts(), 1, "and no second one")
			gut.p("[c237] bay %-6s x%.0f: ready after %.4f game s (%d frames, last %.4f s), real %.2f s" % [kind, scale_pm / 1000.0, 60.0 + over, frames, last, m.real_us / 1.0e6])
	# Exact landings: the float residue of 600 x 0.1 and 3600 x 1/60 must not cost a frame.
	for pair: Array in [[600, 0.1], [3600, 1.0 / 60.0], [7200, 1.0 / 120.0], [60, 1.0]]:
		_order(yard, 60.0)
		var n := 0
		while yard.left() > 0.0 and n < 10000:
			yard.frame(float(pair[1]))
			n += 1
		gut.p("[c237] bay exact %d x %.6f: ready on frame %d" % [pair[0], pair[1], n])
		assert_eq(n, int(pair[0]), "ready on the frame that completes 60 s")
	gut.p("[c237] worst overshoot %.4f s" % worst)
	yard.close()
	town.close()


## Away seconds: 1200 play ticks with saves (flush) at random ticks always make exactly 120 s
## and a claim; 1199 never do.
func test_c237_away_seconds_under_save_partitions() -> void:
	var ws := _two_worlds(1)
	var home: Dictionary = ws[0]
	var rng := _rng(3)
	var worst := 0.0
	var claims := 0
	var early := 0
	const RUNS := 200
	for run: int in RUNS:
		for n: int in [1199, 1200]:
			home.erase("away_s")
			RemoteProgress._acc = 0.0
			var p := rng.randf_range(0.0, 0.2)
			for i: int in n:
				RemoteProgress.tick(0.1)
				if rng.randf() < p:
					RemoteProgress.flush()
					if rng.randf() < 0.3:  # a save and a reload of the profile
						CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
						home = CradleMode.worlds()[0]
			RemoteProgress.flush()
			var got := RemoteProgress.away_s(home)
			worst = maxf(worst, absf(got - n / 10.0))
			var claim := RemoteProgress.landing_claim(home, 0)
			if n == 1200:
				claims += 0 if claim.is_empty() else 1
			else:
				early += 0 if claim.is_empty() else 1
	gut.p("[c237] away: %d runs each of 1199 and 1200 ticks; worst |away_s - exact| %.12f s; claims at 120.0 s %d/%d; claims at 119.9 s %d/%d" % [RUNS, worst, claims, RUNS, early, RUNS])
	assert_lt(worst, 1.0e-9)
	assert_eq(claims, RUNS, "120 s of play always earns the landing claim")
	assert_eq(early, 0, "119.9 s never does")


## The crew as far records for 600 game seconds, cut eight ways and at three time scales.
func test_c237_far_crew_work_under_frame_partitions() -> void:
	var out: Dictionary = {}
	var lo := INF
	var hi := 0.0
	for row: Array in [["u240", 1000], ["u60", 1000], ["u30", 1000], ["u15", 1000], ["jit", 1000], ["spiky", 1000], ["crawl", 1000], ["u60", 4000], ["u60", 8000], ["crawl", 4000]]:
		var town := Rig.CrewTown.new(self, _g, _t, SEED, FLEET)
		var start := town.on_ground()
		var m := Rig.RefTimeline.new()
		if int(row[1]) > 4000:  # DevHooks raises the physics rate and step limit above x4
			m.hz = 240
			m.max_steps = 16
		var rng := _rng(5)
		while m.work_us < 600.0e6:
			var w0 := m.work_us
			m.frame(Rig.partition(400000, row[0], rng)[0], int(row[1]))
			town.crew.tick((m.work_us - w0) / 1.0e6)
		var took := start - town.on_ground()
		out["%s x%d" % [row[0], int(row[1]) / 1000]] = snappedf(took, 0.1)
		lo = minf(lo, took)
		hi = maxf(hi, took)
		gut.p("[c237] far crew %-6s x%d: %.1f units off the ground in %.2f game s (%.1f real s), %.1f in hoppers" % [row[0], int(row[1]) / 1000, took, m.work_us / 1.0e6, m.real_us / 1.0e6, town.in_hand()])
		town.close()
	gut.p("[c237] far crew spread: min %.1f max %.1f units (%.2f%%)" % [lo, hi, (hi - lo) / hi * 100.0])
	assert_gt(lo, 0.0)
	assert_lt((hi - lo) / hi, 0.05, "the same 600 s buys the same work, however the frames fall: %s" % str(out))


# --- C238 · boundary ticks ----------------------------------------------------------------------

## Every sequence of five events around the frame a Bay order completes, against a model:
## one payment, at most one toast, release only at zero, one robot, never a refund.
func test_c238_bay_boundary_sequences() -> void:
	GameState.world = {"hub_level": 60}
	var town := Rig.CrewTown.new(self, _g, _t, SEED, [["scoopie", 0]])
	var yard := Rig.BayYard.new(town)
	const START := 0.05
	const EVENTS: Array[String] = ["a", "b", "z", "n", "L", "D", "R", "S"]
	const DEPTH := 5
	var total := 1
	for i: int in DEPTH:
		total *= EVENTS.size()
	var bad: Array[String] = []
	var released := 0
	var readied := 0
	var stuck_ready := 0
	var robots0 := town.crew.units.size()
	for code: int in total:
		town.crew.units.resize(robots0)
		town.yard.launching = false
		Loader.active = false
		yard.toasts.clear()
		GameState.flags.erase("bay_orders_" + PlanetSteps.planet())
		var cubes0 := GameState.get_currency("cubes").to_float()
		var parts0 := GameState.get_currency("parts").to_float()
		if not yard.fleet.start_order(yard.bay, "scoopie"):
			bad.append("start_order refused at %d" % code)
			break
		var cost_c := cubes0 - GameState.get_currency("cubes").to_float()
		var cost_p := parts0 - GameState.get_currency("parts").to_float()
		(yard.fleet.bay_orders()[yard.bay.key] as Dictionary)["left"] = START
		# the model
		var left := START
		var have := true
		var toast := 0
		var robots := 0
		var seq := ""
		var c := code
		for i: int in DEPTH:
			var ev: String = EVENTS[c % EVENTS.size()]
			@warning_ignore("integer_division")
			c = c / EVENTS.size()
			seq += ev
			var gated := town.yard.launching or Loader.active
			match ev:
				"a", "b", "z", "n":
					var d: float = {"a": START, "b": 0.03, "z": 0.0, "n": START - 5.0e-9}[ev]
					if have and not gated and left > 0.0:
						left = maxf(0.0, left - d)
						if left < 1.0e-8:
							left = 0.0
							toast += 1
					yard.frame(d)
				"L":
					town.yard.launching = not town.yard.launching
				"D":
					Loader.active = not Loader.active
				"R":
					var want := have and left == 0.0
					var got := yard.fleet.release_order(yard.bay, "scoopie")
					if got != want:
						bad.append("%s: release returned %s, model %s" % [seq, str(got), str(want)])
					if want:
						have = false
						robots += 1
				"S":
					yard.save_load()
		var got_left := yard.left()
		if have != (got_left >= 0.0) or (have and absf(got_left - left) > 1.0e-12):
			bad.append("%s: left %.12f, model %.12f (have %s)" % [seq, got_left, left, str(have)])
		if yard.ready_toasts() != toast:
			bad.append("%s: %d ready toasts, model %d" % [seq, yard.ready_toasts(), toast])
		if town.crew.units.size() - robots0 != robots:
			bad.append("%s: %d robots, model %d" % [seq, town.crew.units.size() - robots0, robots])
		var dc := cubes0 - GameState.get_currency("cubes").to_float()
		var dp := parts0 - GameState.get_currency("parts").to_float()
		if absf(dc - cost_c) > 1.0e-6 or absf(dp - cost_p) > 1.0e-6:
			bad.append("%s: wallet moved by %.3f cubes %.3f parts, paid %.3f / %.3f" % [seq, dc, dp, cost_c, cost_p])
		released += robots
		readied += toast
		if have and left > 0.0 and left < 1.0e-8:
			stuck_ready += 1
		if bad.size() > 12:
			break
	Loader.active = false
	gut.p("[c238] bay: %d sequences of %d events over %s; ready in %d, released in %d; sub-1e-8 remainders left unsnapped %d; mismatches %d" % [total, DEPTH, str(EVENTS), readied, released, stuck_ready, bad.size()])
	assert_eq(bad, [] as Array[String])
	town.crew.units.resize(robots0)
	yard.close()
	town.close()


## Rocket cells on the play clock: from 3000 awkward launch times the cells are full on the exact
## tick or one tick late, never early, and the launch film's seconds count.
func test_c238_rocket_recharge_boundary() -> void:
	var rng := _rng(8)
	var late: Dictionary = {}
	var cases := 0
	for tier: int in [1, 2, 3]:
		GameState.flags["rocket_tier"] = tier
		var r := float(RocketTiers.def().get("recharge_s", 0.0))
		assert_gt(r, 0.0)
		for i: int in 1000:
			var t0 := snappedf(rng.randf_range(0.0, 400000.0), 0.1) if i % 2 == 0 else float(rng.randi_range(0, 4000000)) / 10.0
			GameState.stats["time_played"] = t0
			GameState._sim_accum = 0.0
			RocketTiers.mark_launched()
			var want := roundi(r * 10.0)
			var n := 0
			# all but the last two ticks in one go (the clock adds 0.1 at a time either way)
			for k: int in want - 2:
				GameState._physics_process(0.1)
			n = want - 2
			var early := RocketTiers.recharge_left() <= 0.0
			while RocketTiers.recharge_left() > 0.0 and n < want + 20:
				GameState._physics_process(0.1)
				n += 1
			var d := n - want
			late[d] = int(late.get(d, 0)) + 1
			cases += 1
			if early or d < 0 or d > 1:
				fail_test("tier %d launch at %.1f: full after %d ticks, want %d" % [tier, t0, n, want])
				return
	gut.p("[c238] rocket: %d launches; ticks late -> count: %s" % [cases, str(late)])
	assert_eq(int(late.get(0, 0)) + int(late.get(1, 0)), cases)
	pass_test("never early, at most one tick (0.1 s) late")


## Crew arrival: the claim at exactly min_away_s, the cap, the tick that straddles the switch of
## planet, and a second arrival. Real RemoteProgress.arrive on the real OrbitCrews.catch_up.
func test_c238_arrival_boundaries() -> void:
	var ws := _two_worlds(1)
	var home: Dictionary = ws[0]
	var minimum := RemoteProgress.min_away_s()
	# one tick short, exact, one over
	var seen: Dictionary = {}
	for n: int in [roundi(minimum * 10.0) - 1, roundi(minimum * 10.0), roundi(minimum * 10.0) + 1]:
		home.erase("away_s")
		home.erase("landing_claim")
		RemoteProgress._acc = 0.0
		for i: int in n:
			RemoteProgress.tick(0.1)
		CradleMode.bank()  # the departure credits the partial second
		seen[n] = RemoteProgress.landing_claim(home, 0).get("seconds", 0.0)
	gut.p("[c238] claim seconds by ticks away: %s" % str(seen))
	assert_eq(seen[roundi(minimum * 10.0) - 1], 0.0)
	assert_eq(seen[roundi(minimum * 10.0)], minimum)
	assert_almost_eq(float(seen[roundi(minimum * 10.0) + 1]), minimum + 0.1, 1.0e-9)
	# the tick that straddles the switch: 0.5 s counted on Ochre, then Lumi is on Verdance
	home["away_s"] = 600.0
	RemoteProgress._acc = 0.0
	for i: int in 5:
		RemoteProgress.tick(0.1)
	CradleMode.profile.current = 0  # the switch without bank(): the worst order
	SaveManager.slot = 0
	for i: int in 5:
		RemoteProgress.tick(0.1)
	RemoteProgress.flush()
	var ochre: Dictionary = CradleMode.worlds()[1]
	gut.p("[c238] straddled second: Verdance away_s %.1f (600 + what Ochre counted), Ochre away_s %.1f" % [RemoteProgress.away_s(home), RemoteProgress.away_s(ochre)])
	assert_eq(RemoteProgress.away_s(home), 600.0, "the unflushed half second is not paid to the world Lumi lands on")
	assert_almost_eq(RemoteProgress.away_s(ochre), 1.0, 1.0e-9, "it goes to the world just left: half a second too much, once")
	# arrival: paid once, the cap holds
	var town := Rig.CrewTown.new(self, _g, _t, SEED, FLEET)
	var oc := town.orbit_crews()
	GameState.orbit = {}
	var cubes0 := GameState.get_currency("cubes").to_float()
	var ground0 := town.on_ground()
	var res := RemoteProgress.arrive(oc)
	var pay := float(res.get("cubes", 0.0)) + float(res.get("waiting_value", 0.0))
	assert_eq(res.get("elapsed"), 600.0)
	assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes0, pay, 1.0e-3)
	var swept := ground0 - town.on_ground() - float(res["units"])
	gut.p("[c238] ground -%.4f, paid units %.4f: %.4f swept unpaid (the 5%% crumb rule, at most %.2f a stay)" % [ground0 - town.on_ground(), float(res["units"]), swept, CRUMB])
	assert_between(swept, -0.05, CRUMB + 0.05, "what is paid left the ground; at most one crumb more")
	assert_true(RemoteProgress.arrive(oc).is_empty(), "a second arrival pays nothing")
	assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes0, pay, 1.0e-3)
	home["away_s"] = 1.0e9
	var capped := RemoteProgress.arrive(oc)
	assert_eq(capped.get("elapsed"), RemoteProgress.CAP_S, "a stay is capped at a day of play")
	gut.p("[c238] arrival after 600 s: %.1f units, %.1f cubes; second arrival {}; capped stay elapsed %.0f s, %.1f units" % [float(res["units"]), pay, float(capped["elapsed"]), float(capped["units"])])
	Rig.CrewTown.free_crews(oc)
	town.close()


# --- C239 · compounded drift ---------------------------------------------------------------------

## A 20 hour career on the production accumulators: 40 sessions of jittered and spiky frames,
## a save a minute (JSON, as the save file), a pause and a launch film in every session, a Bay
## order whenever the Bay is free, the other world's away count. Compared with the integer model.
func test_c239_career_drift() -> void:
	var ws := _two_worlds(1)
	var home: Dictionary = ws[0]
	var town := Rig.CrewTown.new(self, _g, _t, SEED, [["scoopie", 0]])
	var yard := Rig.BayYard.new(town)
	var tick_fn := func(dt: float) -> void: RemoteProgress.tick(dt)
	EventBus.sim_tick.connect(tick_fn)
	var rng := _rng(9)
	var m := Rig.RefTimeline.new()
	GameState.stats["time_played"] = 0.0
	const SESSIONS := 40
	const SESSION_US := 1800_000_000
	var away_total := 0.0
	var away_ticks0 := 0
	var builds := 0
	var over_sum := 0.0
	var over_max := 0.0
	var order_work0 := 0.0
	var frames := 0
	var lost_remainder := 0.0
	var next_save := 60.0e6
	var away_err := 0.0
	var t_wall := Time.get_ticks_msec()
	for s: int in SESSIONS:
		var kind: String = ["jit", "spiky", "u60", "u144"][s % 4]
		var session_end := m.real_us + SESSION_US
		var pause_at := m.real_us + rng.randi_range(100, 1500) * 1000000
		while m.real_us < session_end:
			var us := Rig.partition(400000, kind, rng)[0]
			var in_pause := m.real_us >= pause_at and m.real_us < pause_at + 20_000_000
			var in_launch := m.real_us >= pause_at + 30_000_000 and m.real_us < pause_at + 38_000_000
			var w0 := m.work_us
			var steps := m.frame(us, 1000, in_pause, false, in_launch)
			frames += 1
			if in_pause:
				continue
			town.yard.launching = in_launch
			_pc.steps(steps)
			var d := (m.work_us - w0) / 1.0e6
			if yard.left() < 0.0:
				_order(yard, 60.0)
				order_work0 = m.work_us
			elif yard.left() > 0.0:
				yard.frame(d)
				if yard.left() == 0.0:
					var over := (m.work_us - order_work0) / 1.0e6 - 60.0
					builds += 1
					over_sum += over
					over_max = maxf(over_max, over)
					GameState.flags.erase("bay_orders_" + PlanetSteps.planet())
			if m.frame_us >= next_save:
				next_save += 60.0e6
				RemoteProgress.flush()
				GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
				yard.save_load()
		# quit: the game saves, the process ends (the play clock's remainder goes with it), Continue
		RemoteProgress.flush()
		lost_remainder += GameState._sim_accum
		GameState._sim_accum = 0.0
		m.sim_units = 0
		GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
		CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
		home = CradleMode.worlds()[0]
		# every fourth session Lumi lands at home: the away count is read and starts again
		away_err = maxf(away_err, absf(RemoteProgress.away_s(home) - (_pc.ticks - away_ticks0) / 10.0))
		if s % 4 == 3:
			away_total += RemoteProgress.away_s(home)
			home.erase("away_s")
			away_ticks0 = _pc.ticks
	EventBus.sim_tick.disconnect(tick_fn)
	var played := _pc.played()
	var ideal := m.frame_us / 1.0e6
	gut.p("[c239] career: %d sessions, %d frames, real %.1f h, engine dropped %.1f s; frame clock %.3f s; model ticks %d; game ticks %d; time_played %.6f" % [
		SESSIONS, frames, m.real_us / 3.6e9, m.dropped_us / 1.0e6, ideal, m.ticks, _pc.ticks, played])
	gut.p("[c239] time_played - ticks/10 = %.9f s; frame clock - time_played = %.3f s (launch film %.0f s is in both; %.3f s of tick remainders lost at %d quits); away counted %.1f s, worst |away - ticks| %.9f s" % [
		played - _pc.ticks / 10.0, ideal - played, 0.0, lost_remainder, SESSIONS, away_total, away_err])
	gut.p("[c239] Bay builds %d: mean overshoot %.4f s, max %.4f s; wall %.1f s" % [builds, over_sum / maxi(builds, 1), over_max, (Time.get_ticks_msec() - t_wall) / 1000.0])
	assert_between(m.ticks - _pc.ticks, 0, SESSIONS, "at most one tick a session behind the model")
	assert_almost_eq(played, _pc.ticks / 10.0, 1.0e-6, "no float drift in 20 h")
	assert_lt(ideal - played, 0.1 * SESSIONS + 0.2, "the play clock trails the frame clock by under a tick a session")
	assert_lt(away_err, 1.0e-6, "the away count is the tick count")
	assert_lt(over_max, 0.3, "a build never overshoots by more than its last frame")
	yard.close()
	town.close()


## The save format on the three stored clocks: 20 000 save and load round trips each.
func test_c239_save_round_trips_do_not_walk() -> void:
	var rng := _rng(10)
	var worst := {"time_played": 0.0, "left": 0.0, "away_s": 0.0}
	var moved := {"time_played": 0, "left": 0, "away_s": 0}
	for key: String in worst:
		for i: int in 200:
			var v := 0.0
			match key:
				"time_played": v = float(rng.randi_range(0, 36000000)) / 10.0 + (0.0 if i % 2 == 0 else 1.0e-9 * rng.randf())
				"left": v = rng.randf_range(0.0, 60.0)
				"away_s": v = float(rng.randi_range(0, 864000)) / 10.0
			var x := v
			for k: int in 100:
				x = float((JSON.parse_string(JSON.stringify({"v": x})) as Dictionary)["v"])
			if x != v:
				moved[key] = int(moved[key]) + 1
			worst[key] = maxf(float(worst[key]), absf(x - v))
	gut.p("[c239] 100 round trips x 200 values: values moved %s, worst move %s" % [str(moved), str(worst)])
	for key: String in worst:
		assert_lt(float(worst[key]), 1.0e-9, key)


# --- C240 · bounded catch-up ----------------------------------------------------------------------

func _arrive(town: Rig.CrewTown, home: Dictionary, seconds: float) -> Dictionary:
	home["away_s"] = seconds
	var oc := town.orbit_crews()
	var res := RemoteProgress.arrive(oc)
	Rig.CrewTown.free_crews(oc)
	return res


## One stay against the same time in six stays; then stays until the region is empty.
func test_c240_catch_up_pays_the_ground_once() -> void:
	var ws := _two_worlds(0)
	var home: Dictionary = ws[0]
	GameState.orbit = {}
	var rows: Array = []
	for split: int in [1, 6, 30]:
		home.erase("landing_claim")
		GameState.flags.erase("landing_claim_id")
		var town := Rig.CrewTown.new(self, _g, _t, SEED, FLEET)
		var ground0 := town.on_ground()
		var cubes0 := GameState.get_currency("cubes").to_float()
		var units := 0.0
		var pay := 0.0
		for i: int in split:
			var res := _arrive(town, home, 3600.0 / split)
			units += float(res.get("units", 0.0))
			pay += float(res.get("cubes", 0.0)) + float(res.get("waiting_value", 0.0))
		var off := ground0 - town.on_ground()
		rows.append([split, units, pay, off])
		gut.p("[c240] x%d: %.4f units swept unpaid (%.4f a stay; bound %.2f a stay)" % [split, off - units, (off - units) / split, CRUMB])
		assert_between(off - units, -0.05, split * CRUMB + 0.05, "x%d: units paid left the ground; at most one swept crumb a stay more" % split)
		assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes0, pay, 0.01, "x%d: the wallet got what the arrivals reported" % split)
		gut.p("[c240] one hour away in %d stays of %.0f s: %.2f units, %.2f cubes, ground -%.2f" % [split, 3600.0 / split, units, pay, off])
		town.close()
	assert_almost_eq(float(rows[1][1]), float(rows[0][1]), float(rows[0][1]) * 0.01, "six stays work what one stay works (1%)")
	assert_almost_eq(float(rows[2][1]), float(rows[0][1]), float(rows[0][1]) * 0.01, "thirty stays too")
	assert_almost_eq(float(rows[1][2]), float(rows[0][2]), float(rows[0][2]) * 0.01, "and pay the same")
	assert_almost_eq(float(rows[2][2]), float(rows[0][2]), float(rows[0][2]) * 0.01)
	# to exhaustion: day-long stays until nothing is paid; the total can never pass the ground
	home.erase("landing_claim")
	GameState.flags.erase("landing_claim_id")
	var town2 := Rig.CrewTown.new(self, _g, _t, SEED + 1, FLEET)
	var start := town2.on_ground()
	var total := 0.0
	var stays := 0
	var last := 1.0
	while last > 0.0 and stays < 400:
		var res := _arrive(town2, home, 1.0e9)
		last = float(res.get("units", 0.0))
		assert_true(res.is_empty() or float(res["elapsed"]) == RemoteProgress.CAP_S)
		total += last
		stays += 1
	gut.p("[c240] day-capped stays to exhaustion: %d stays, %.1f units paid of %.1f on the ground at the start, %.1f left" % [stays, total, start, town2.on_ground()])
	assert_lt(stays, 400, "the region runs out")
	assert_almost_eq(total, start - town2.on_ground(), 1.0, "every unit paid left the ground")
	assert_lt(total, start + 1.0e-3, "never more than the ground held")
	town2.close()


## A landing interrupted before the slot is saved, three ways, pays the stay once.
func test_c240_interrupted_landing_pays_once() -> void:
	var ws := _two_worlds(0)
	var home: Dictionary = ws[0]
	GameState.orbit = {}
	var town := Rig.CrewTown.new(self, _g, _t, SEED, FLEET)
	var cells: SphereCells = town.crew.cells
	var junk0 := cells.junk.duplicate()
	var state0 := cells.state.duplicate()
	var crew0: Dictionary = JSON.parse_string(JSON.stringify(town.crew.to_dict()))
	var cubes0 := GameState.get_currency("cubes")
	var first := _arrive(town, home, 900.0)
	var pay := float(first["cubes"]) + float(first["waiting_value"])
	assert_gt(pay, 0.0)
	var lines: Array[String] = []
	for attempt: int in 3:
		# the game dies before the slot is written: the world's save still has the old ground, the
		# old wallet and the old claim id; the profile (written inside arrive) has the claim
		cells.junk = junk0.duplicate()
		cells.state = state0.duplicate()
		cells.refresh_all()
		town.crew.from_dict(crew0)
		GameState.currencies["cubes"] = cubes0
		GameState.flags.erase("landing_claim_id")
		CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
		home = CradleMode.worlds()[0]
		if attempt == 2:
			home["away_s"] = 0.3  # a little play elsewhere cannot have happened; a stray remainder
		var oc := town.orbit_crews()
		var again := RemoteProgress.arrive(oc)
		Rig.CrewTown.free_crews(oc)
		var got := GameState.get_currency("cubes").to_float() - cubes0.to_float()
		lines.append("retry %d: elapsed %.1f s, paid %.2f (first %.2f)" % [attempt, float(again.get("elapsed", 0.0)), got, pay])
		assert_almost_eq(float(again.get("elapsed", 0.0)), 900.0 + (0.3 if attempt == 2 else 0.0), 1.0e-9)
		assert_almost_eq(got, pay, pay * 0.002 + 0.01, "the replay pays the same stay, not two")
	# now the slot is saved (claim id kept): nothing more
	var oc2 := town.orbit_crews()
	assert_true(RemoteProgress.arrive(oc2).is_empty(), "after the save the claim is spent")
	Rig.CrewTown.free_crews(oc2)
	gut.p("[c240] %s" % " | ".join(lines))
	town.close()


## What a landing costs: the real OrbitCrews.catch_up for a day-capped stay, first call and warm.
func test_c240_catch_up_cost() -> void:
	var cold: Array[float] = []
	var warm: Array[float] = []
	for i: int in 6:
		var town := Rig.CrewTown.new(self, _g, _t, SEED + i, FLEET + FLEET + FLEET)
		var oc := town.orbit_crews()
		var t0 := Time.get_ticks_usec()
		var res := oc.catch_up(RemoteProgress.CAP_S * 0.5, RemoteProgress.factor())
		cold.append((Time.get_ticks_usec() - t0) / 1000.0)
		for k: int in 5:
			t0 = Time.get_ticks_usec()
			oc.catch_up(600.0, RemoteProgress.factor())
			warm.append((Time.get_ticks_usec() - t0) / 1000.0)
		assert_gt(float(res["units"]), 0.0)
		Rig.CrewTown.free_crews(oc)
		town.close()
	cold.sort()
	warm.sort()
	gut.p("[c240] catch_up cost, 12 robots, level-5 globe (%d cells): day-capped first call ms median %.2f max %.2f (n=%d); 600 s repeat ms median %.2f p95 %.2f max %.2f (n=%d)" % [
		_g.cell_count(), cold[cold.size() / 2], cold[-1], cold.size(), warm[warm.size() / 2], warm[int(warm.size() * 0.95)], warm[-1], warm.size()])
	assert_lt(cold[-1], 2000.0)
