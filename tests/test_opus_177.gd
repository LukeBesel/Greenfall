extends GutTest
## O177 (docs/opus/O177.md): rounding drift of many sub-minute trips against one equivalent trip.
## New boundary beyond O021 (which drove add_away directly in 0.1 / 1 s steps on one world): the
## real play-time clock path, two worlds alternating, RemoteProgress.tick at the fixed simulation
## step (1 / GameState.SIM_HZ, a float that is not exactly 0.1), autosave flushes in the middle of
## a second (RemoteProgress.flush), the bank at every flight (credit_elapsed, the partial second),
## a JSON round trip of the Cradle profile at every flight (what SaveManager.write_dict stores),
## and the real RemoteProgress.arrive on landing. The only stand-in is OrbitCrews (no globe): its
## catch_up hands the same arguments to SphereWork.catch_up on a real SphereGrid / SphereCells.
##
## Ledger per world, in whole simulation ticks (exact integers): ticks played while Lumi was on
## the other world, against seconds paid by arrive (sum of catch_up calls) plus seconds still
## carried in the profile; and cubes paid against one trip of the same seconds.
##  - test_now_*: base 6762a034 (stays under min_away_s are erased on landing).
##  - test_contract_*: with the O021 patch (short stays add up). Pending until it is in.

const HUB: int = 300
const RINGS: int = 10
const FLEET: Array = [
	{"type": "scoopie", "tier": 1, "role": "clean", "hub": HUB},
	{"type": "scoopie", "tier": 0, "role": "clean", "hub": HUB},
	{"type": "haulbug", "tier": 0, "role": "haul", "hub": HUB},
]


class StubCrews extends OrbitCrews:
	var grid: SphereGrid
	var cells_: SphereCells
	var hubs_: Array = []
	var calls: Array[float] = []

	func catch_up(play_s: float, pace: float = 1.0) -> Dictionary:
		calls.append(play_s)
		return SphereWork.catch_up(grid, cells_, null, hubs_, play_s, "verdance", pace)


var _keep: Array = []
var _keep_dir: String
var _made: Array[Object] = []
var _grid: SphereGrid


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_keep = [GameState.get_currency("cubes"), CradleMode.persist, CradleMode.profile.duplicate(true),
		GameState.flags.duplicate(true), GameState.stats.duplicate(true), SaveManager.slot, SaveManager.dev_dir]
	CradleMode.persist = false
	RemoteProgress._acc = 0.0
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	GameState.flags = {}
	SaveManager.dev_dir = "o177_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.profile = CradleMode.from_dict({"current": 0, "worlds": [
		{"index": 0, "slot": 0, "name": "Verdance", "planet": "verdance"},
		{"index": 2, "slot": 12, "name": "Ochre", "planet": "ochre"}]})
	DirAccess.make_dir_recursive_absolute(SaveManager.slot_path(0).get_base_dir())
	for w: Dictionary in CradleMode.worlds():  # visited_worlds() needs a save on disk; its content is not read here
		assert_true(SaveManager.write_dict(SaveManager.slot_path(int(w.slot)), {"saved_unix": 1.0}))


func after_each() -> void:
	var dir := SaveManager.slot_path(0).get_base_dir()
	for s: int in [0, 12]:
		DirAccess.remove_absolute(SaveManager.slot_path(s))
		DirAccess.remove_absolute(SaveManager.slot_path(s) + ".bak")
	DirAccess.remove_absolute(dir)
	GameState.currencies["cubes"] = _keep[0]
	CradleMode.persist = _keep[1]
	CradleMode.profile = _keep[2]
	GameState.flags = _keep[3]
	GameState.stats = _keep[4]
	SaveManager.slot = _keep[5]
	SaveManager.dev_dir = _keep[6]
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
	for o: Object in _made:
		if is_instance_valid(o):
			o.free()
	_made.clear()


func _patched() -> bool:
	for m: Dictionary in (load("res://systems/remote_progress.gd") as Script).get_script_method_list():
		if str(m["name"]) == "away_trade_mult":
			return true
	return false


func _crews() -> StubCrews:
	var c := StubCrews.new()
	c.grid = _grid
	c.cells_ = SphereCells.new(_grid.cell_count())
	c.hubs_ = [{"cell": HUB, "robots": FLEET.duplicate(true), "rings": RINGS}]
	c.crew = SphereCrew.new()
	for u: Dictionary in FLEET:
		c.crew.units.append(u.duplicate())
	_made.append(c.crew)
	_made.append(c)
	return c


func _sum(a: Array) -> float:
	var t: float = 0.0
	for v: float in a:
		t += v
	return t


## Lumi alternates between the two worlds. Each stay is `stays[i]` simulation ticks long; an
## autosave (RemoteProgress.flush) falls on a tick with probability `save_p`. At every flight:
## the bank (credit_elapsed), the profile through JSON, the other world current, its slot's own
## flags, arrive() with that world's crews. Returns the per-world ledger.
func _alternate(stays: Array, save_p: float, seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var step: float = 1.0 / GameState.SIM_HZ
	var crews: Array = [_crews(), _crews()]
	var flags: Array = [{}, {}]  # each slot's GameState.flags (landing_claim_id lives there)
	var away_ticks: Array[int] = [0, 0]
	var cubes: Array[float] = [0.0, 0.0]
	var cur: int = 0
	CradleMode.profile["current"] = 0
	GameState.flags = flags[0]
	RemoteProgress._acc = 0.0
	for w: Dictionary in CradleMode.worlds():  # each run starts with nothing carried
		for key: String in ["away_s", "boost_left_s", "boost_used_s", "landing_claim"]:
			w.erase(key)
	for n: int in stays:
		for i: int in n:
			RemoteProgress.tick(step)
			if rng.randf() < save_p:
				RemoteProgress.flush()
		away_ticks[1 - cur] += n
		RemoteProgress.credit_elapsed()  # CradleMode.bank before the switch
		CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
		flags[cur] = GameState.flags
		cur = 1 - cur
		CradleMode.profile["current"] = cur
		GameState.flags = flags[cur]
		var c0: float = GameState.get_currency("cubes").to_float()
		RemoteProgress.arrive(crews[cur])
		cubes[cur] += GameState.get_currency("cubes").to_float() - c0
	var out: Dictionary = {"worlds": []}
	for k: int in 2:
		var c: StubCrews = crews[k]
		(out["worlds"] as Array).append({"played": float(away_ticks[k]) / GameState.SIM_HZ, "ticks": away_ticks[k],
			"paid_s": _sum(c.calls), "landings_paid": c.calls.size(), "carried": RemoteProgress.away_s(CradleMode.worlds()[k]),
			"cubes": cubes[k]})
	return out


## One landing after `s` seconds away on a fresh crew: the equivalent single trip.
func _one_trip(s: float) -> float:
	var c := _crews()
	GameState.flags = {}
	CradleMode.profile["current"] = 0
	var w: Dictionary = CradleMode.current_world()
	w["away_s"] = s
	w.erase("landing_claim")
	var c0: float = GameState.get_currency("cubes").to_float()
	RemoteProgress.arrive(c)
	return GameState.get_currency("cubes").to_float() - c0


func _stays(seed_v: int, n: int, lo: int, hi: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var out: Array = []
	for i: int in n:
		out.append(rng.randi_range(lo, hi))
	return out


func test_tick_clock_counts_exact_seconds_over_sub_minute_stays() -> void:
	# The clock half holds on base and patched alike: seconds never drift, whatever arrive() does.
	for seed_v: int in [177, 17700, 1770077]:
		var r: Dictionary = _alternate(_stays(seed_v, 400, 1, 599), 0.02, seed_v)
		for k: int in 2:
			var w: Dictionary = r["worlds"][k]
			var accounted: float = float(w["paid_s"]) + float(w["carried"])
			var dropped: float = float(w["played"]) - accounted
			gut.p("seed %d world %d: played %.1f s (%d ticks), paid %.6f s in %d landings, carried %.6f s, dropped %.6f s" % [
				seed_v, k, float(w["played"]), int(w["ticks"]), float(w["paid_s"]), int(w["landings_paid"]), float(w["carried"]), dropped])
			assert_true(dropped >= -1e-6, "never pays seconds that were not played")
			if _patched():
				assert_almost_eq(dropped, 0.0, 1e-6, "short stays add up: every played tick is paid or carried")
				assert_lt(float(w["carried"]), RemoteProgress.min_away_s(), "at most one minimum waits")


func test_now_sub_minute_stays_pay_nothing() -> void:
	if _patched():
		pending("base-only: the O021 patch is in")
		return
	var r: Dictionary = _alternate(_stays(177, 400, 1, 599), 0.02, 177)
	for k: int in 2:
		var w: Dictionary = r["worlds"][k]
		assert_eq(int(w["landings_paid"]), 0)
		assert_eq(float(w["cubes"]), 0.0)
		assert_almost_eq(float(w["carried"]), 0.0, 1e-9, "the last stay is erased at its landing")
	var single: float = _one_trip(float((r["worlds"][0] as Dictionary)["played"]))
	gut.p("base: 400 sub-minute stays paid 0 + 0 cubes; one trip of world 0's %.1f s pays %.4f" % [float((r["worlds"][0] as Dictionary)["played"]), single])
	assert_gt(single, 0.0)


func test_contract_sub_minute_stays_pay_like_one_trip() -> void:
	if not _patched():
		pending("needs the O021 patch (short stays add up)")
		return
	for seed_v: int in [177, 17700, 1770077]:
		var r: Dictionary = _alternate(_stays(seed_v, 400, 1, 599), 0.02, seed_v)
		for k: int in 2:
			var w: Dictionary = r["worlds"][k]
			var single: float = _one_trip(float(w["paid_s"]))
			var rel: float = (float(w["cubes"]) - single) / single
			gut.p("seed %d world %d: %d landings paid %.6f cubes; one trip of %.3f s pays %.6f (rel %+.12f)" % [
				seed_v, k, int(w["landings_paid"]), float(w["cubes"]), float(w["paid_s"]), single, rel])
			assert_almost_eq(rel, 0.0, 1e-9, "no rounding drift in pay")


## A stay of a single simulation tick, 1 200 times in a row on each side: the smallest possible
## trip. The partial second is banked at each flight and must neither vanish nor double.
func test_single_tick_stays() -> void:
	var stays: Array = []
	for i: int in 2400:
		stays.append(1)
	var r: Dictionary = _alternate(stays, 0.0, 1)
	for k: int in 2:
		var w: Dictionary = r["worlds"][k]
		assert_eq(int(w["ticks"]), 1200)
		var accounted: float = float(w["paid_s"]) + float(w["carried"])
		gut.p("1-tick stays, world %d: played %.1f s, paid %.6f s in %d landings, carried %.6f s" % [
			k, float(w["played"]), float(w["paid_s"]), int(w["landings_paid"]), float(w["carried"])])
		if _patched():
			assert_almost_eq(accounted, float(w["played"]), 1e-6)
		else:
			assert_eq(int(w["landings_paid"]), 0)


## The wallet side: many small away credits on a large balance against one credit of their sum,
## through the real GameState.add_away_cubes (BigNum). Measured; bounded by float64 resolution.
func test_wallet_many_small_credits_vs_one() -> void:
	for start: float in [0.0, 1e6, 1e12, 1e15, 1e18]:
		var small: float = 14.261437  # about one 140 s landing of this fleet
		GameState.currencies["cubes"] = BigNum.from_float(start)
		for i: int in 400:
			GameState.add_away_cubes(small)
		var many: float = GameState.get_currency("cubes").to_float() - start
		GameState.currencies["cubes"] = BigNum.from_float(start)
		GameState.add_away_cubes(small * 400.0)
		var one: float = GameState.get_currency("cubes").to_float() - start
		gut.p("wallet %.0f: 400 credits of %.6f add %.6f, one credit adds %.6f (diff %.6f)" % [start, small, many, one, many - one])
		# float64 spacing at the balance, per credit, is the most each credit can lose or gain.
		var ulp: float = maxf(start, 1.0) * 2.3e-16
		assert_lt(absf(many - one), 400.0 * ulp + 1e-6, "drift within float resolution at %.0f" % start)
