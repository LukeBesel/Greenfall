extends GutTest
## O021 (docs/opus/O021.md): active and away crew earnings over 60 short trips against one long
## trip, multiplier changes and fractional remainders. Real production calls only:
## RemoteProgress.add_away / landing_claim / arrive, SphereWork.catch_up on a real SphereGrid and
## SphereCells, CrewRate, Hub.trade_mult and the real GameState wallet. The only stand-in is the
## OrbitCrews node (no loaded globe): its catch_up() hands the same arguments to SphereWork.catch_up.
##
## Two kinds of test:
##  - test_now_*: the behaviour on base 6762a034, measured and pinned.
##  - test_contract_*: what Lucas decided (15 Dec: short stays add up; away pay gets the trade
##    multiplier). They stay pending until RemoteProgress has away_trade_mult() (the O021 patch),
##    then they run. The patched copy passes them (docs/opus/O021.md, "Validation").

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


var _keep_cubes: BigNum
var _keep_persist: bool
var _keep_profile: Dictionary
var _keep_flags: Dictionary
var _keep_stats: Dictionary
var _made: Array[Object] = []


func before_each() -> void:
	_keep_cubes = GameState.get_currency("cubes")
	_keep_persist = CradleMode.persist
	_keep_profile = CradleMode.profile.duplicate(true)
	_keep_flags = GameState.flags.duplicate(true)
	_keep_stats = GameState.stats.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	RemoteProgress._acc = 0.0
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	GameState.flags.erase("landing_claim_id")


func after_each() -> void:
	GameState.currencies["cubes"] = _keep_cubes
	CradleMode.persist = _keep_persist
	CradleMode.profile = _keep_profile
	GameState.flags = _keep_flags
	GameState.stats = _keep_stats
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	for o: Object in _made:
		if is_instance_valid(o):
			o.free()
	_made.clear()


func _patched() -> bool:
	for m: Dictionary in _rp().get_script_method_list():
		if str(m["name"]) == "away_trade_mult":
			return true
	return false


func _rp() -> Script:
	return load("res://systems/remote_progress.gd")


## A fresh home world: a real level-5 grid, the crew region round HUB fully dirty.
func _crews() -> StubCrews:
	var g := SphereGrid.new()
	g.generate(5)
	g.radius_m = SphereGrid.radius_for(5, 10.0)
	var c := StubCrews.new()
	c.grid = g
	c.cells_ = SphereCells.new(g.cell_count())
	c.hubs_ = [{"cell": HUB, "robots": FLEET.duplicate(true), "rings": RINGS}]
	c.crew = SphereCrew.new()
	for u: Dictionary in FLEET:
		c.crew.units.append(u.duplicate())
	_made.append(c.crew)
	_made.append(c)
	return c


func _junk(c: StubCrews) -> float:
	return SphereWork.units_left(c.cells_, SphereWork.region(c.grid, c.cells_, HUB, RINGS))


## Lumi leaves home, plays `s` seconds elsewhere (the same add_away the 1 s tick() calls), lands
## home again (RemoteProgress.arrive), and the slot is saved (the claim id stays in GameState.flags).
## Returns the independent ledger of the whole run.
func _trips(stays: Array, tick_s: float = 1.0) -> Dictionary:
	var c := _crews()
	var w: Dictionary = CradleMode.current_world()
	var junk0: float = _junk(c)
	var cubes0: float = GameState.get_currency("cubes").to_float()
	var played: float = 0.0
	var paid_units: float = 0.0
	var landings_paid: int = 0
	for s: float in stays:
		var left: float = s
		while left > 1e-9:
			var dt: float = minf(tick_s, left)
			RemoteProgress.add_away(w, dt)
			left -= dt
		played += s
		var r: Dictionary = RemoteProgress.arrive(c)
		if not r.is_empty():
			landings_paid += 1
			paid_units += float(r["units"])
	return {
		"played": played, "paid_s": _sum(c.calls), "calls": c.calls.size(), "landings_paid": landings_paid,
		"cubes": GameState.get_currency("cubes").to_float() - cubes0, "units": paid_units,
		"removed": junk0 - _junk(c), "carried": RemoteProgress.away_s(w),
	}


func _sum(a: Array) -> float:
	var t: float = 0.0
	for v: float in a:
		t += v
	return t


## Away pay for t seconds on this fleet before any multiplier: CrewRate.fleet_work at factor().
func _raw_pay(t: float) -> float:
	var r: Dictionary = CrewRate.fleet_work(FLEET, t, INF, RemoteProgress.factor())
	return float(r["cubes"]) + float(r["waiting_value"])


# --- The base as it is -------------------------------------------------------------------

func test_now_sixty_short_trips_pay_nothing_one_long_trip_pays_all() -> void:
	if _patched():
		pending("base behaviour; the patch changes it (see the contract tests)")
		return
	var short: Dictionary = _trips(_repeat(110.0, 60))
	var long: Dictionary = _trips([6600.0])
	gut.p("O021 now: 60 x 110 s -> paid %.0f s, %.2f cubes, %.2f units removed; 1 x 6600 s -> paid %.0f s, %.2f cubes, %.2f units removed" % [
		short.paid_s, short.cubes, short.removed, long.paid_s, long.cubes, long.removed])
	assert_eq(short.paid_s, 0.0, "every stay under min_away_s is erased on landing")
	assert_eq(short.cubes, 0.0)
	assert_eq(short.removed, 0.0)
	assert_eq(short.carried, 0.0, "nothing carries to the next trip")
	assert_eq(long.paid_s, 6600.0)
	assert_almost_eq(long.cubes, _raw_pay(6600.0), 0.001, "the long stay pays its full seconds")


func test_now_sixty_payable_trips_equal_one_long_trip_to_the_unit() -> void:
	# Above min_away_s the chunking is exact: same seconds, same units, same cubes.
	var short: Dictionary = _trips(_repeat(130.0, 60))
	var long: Dictionary = _trips([7800.0])
	gut.p("O021 now: 60 x 130 s -> %.4f cubes, %.4f units paid, %.4f removed; 1 x 7800 s -> %.4f cubes, %.4f units paid, %.4f removed" % [
		short.cubes, short.units, short.removed, long.cubes, long.units, long.removed])
	assert_eq(short.landings_paid, 60)
	assert_almost_eq(short.paid_s, 7800.0, 1e-6)
	assert_almost_eq(short.cubes, long.cubes, 1e-6 * long.cubes, "fractional remainders never drift")
	assert_almost_eq(short.units, long.units, 1e-6 * long.units)
	# Junk removed is never less than junk paid for (the 5% crumb of a finished cell is free).
	assert_true(short.removed + 1e-6 >= short.units, "never paid for junk that stays on the ground")
	assert_true(long.removed + 1e-6 >= long.units)
	# A landing whose budget stops inside a cell's last 5% writes that crumb off unpaid
	# (SphereWork.write_cell, SphereCells.clean_left). One long landing stops once, sixty stop
	# sixty times: the ground loses a little more junk than was paid for, never less.
	var crumb: float = SphereWork.UNITS_PER_CELL * SphereCells.CLEAN_LEFT
	assert_true(short.removed - short.units <= float(short.landings_paid) * crumb + 1e-6, "at most one crumb per landing")
	assert_true(long.removed - long.units <= crumb + 1e-6)
	gut.p("O021 now: unpaid crumbs written off: 60 landings %.2f units (%.3f%% of the paid work), 1 landing %.2f units" % [
		short.removed - short.units, 100.0 * (short.removed - short.units) / short.units, long.removed - long.units])


func test_now_ticks_of_a_tenth_add_to_whole_seconds() -> void:
	# The sim step is 0.1 s; ten steps must make exactly one second, so a 120 s stay pays.
	var w: Dictionary = {"index": 9}
	for i: int in 1200:
		RemoteProgress.add_away(w, 0.1)
	assert_eq(RemoteProgress.away_s(w), 120.0, "1200 x 0.1 s is exactly the minimum")
	assert_false(RemoteProgress.landing_claim(w, 0).is_empty(), "so the stay is payable")


func test_now_away_pay_ignores_the_trade_multiplier() -> void:
	if _patched():
		pending("the patch applies it")
		return
	var r: Dictionary = _trips([3600.0])
	var m: float = Hub.trade_mult()
	gut.p("O021 now: trade_mult here %.4f, away pay %.3f, raw %.3f" % [m, r.cubes, _raw_pay(3600.0)])
	assert_almost_eq(r.cubes, _raw_pay(3600.0), 0.001, "the stay is paid at x1")
	assert_ne(m, 1.0, "while every crew sale at play is multiplied by %.4f" % m)


func test_now_active_and_away_value_one_unit_alike_before_the_multiplier() -> void:
	# A watched crew's bale: CrewRate.units_value x Hub.trade_mult (SphereCrew.cash). An away
	# crew's: fleet_work's per-unit value. Same unit price, so the only gaps are factor() (time)
	# and the trade multiplier (price).
	var cleaners: Array = [FLEET[0], FLEET[1]]
	var units: float = 100.0
	var active_raw: float = CrewRate.units_value(cleaners, units)
	var away: Dictionary = CrewRate.fleet_work(FLEET, units / float(CrewRate._production(FLEET)["rate"]))
	assert_almost_eq(float(away["units"]), units, 1e-6)
	assert_almost_eq(float(away["cubes"]), active_raw, 1e-6, "same value per unit before the multiplier")
	var mults: Array = []
	var cfg: Dictionary = Hub.far_cfg()
	for n: int in 6:
		var m: float = pow(float(cfg.get("sell_growth", 1.0)), float(n)) / maxf(0.05, float(cfg.get("pace", 1.0)))
		mults.append("%d:x%.3f away/active %.1f%%" % [n, m, 100.0 * RemoteProgress.factor() / m])
	gut.p("O021 far bases restored -> active multiplier and away share of active income per second: " + ", ".join(mults))


# --- The decided rules (pending until the patch is applied) ----------------------------

func test_contract_sixty_short_trips_pay_the_same_as_one_long_trip() -> void:
	if not _patched():
		pending("needs the O021 patch (RemoteProgress.away_trade_mult)")
		return
	var short: Dictionary = _trips(_repeat(110.0, 60))
	var long: Dictionary = _trips([6600.0])
	gut.p("O021 patched: 60 x 110 s -> %d landings paid %.0f s, %.4f cubes, carried %.0f s; 1 x 6600 s -> %.4f cubes" % [
		short.landings_paid, short.paid_s, short.cubes, short.carried, long.cubes])
	# 110 s each: every second landing pays 220 s. 6600 s in 30 landings, nothing left over.
	assert_eq(short.landings_paid, 30)
	assert_almost_eq(short.paid_s, 6600.0, 1e-6, "every second played elsewhere is paid once")
	assert_eq(short.carried, 0.0)
	assert_almost_eq(short.cubes, long.cubes, 1e-6 * long.cubes)
	assert_true(short.removed - short.units <= float(short.landings_paid) * SphereWork.UNITS_PER_CELL * SphereCells.CLEAN_LEFT + 1e-6)


func test_contract_uneven_short_trips_never_pay_twice_and_leave_under_the_minimum() -> void:
	if not _patched():
		pending("needs the O021 patch")
		return
	var rng := RandomNumberGenerator.new()
	for seed_: int in [21, 2101, 210021]:
		rng.seed = seed_
		var stays: Array = []
		for i: int in 60:
			stays.append(snappedf(rng.randf_range(0.1, 119.9), 0.1))
		before_each()
		var r: Dictionary = _trips(stays, 0.1)
		assert_almost_eq(r.paid_s + r.carried, r.played, 1e-5, "seed %d: paid + carried = played" % seed_)
		assert_lt(r.carried, RemoteProgress.min_away_s(), "seed %d: at most one minimum is still waiting" % seed_)
		assert_almost_eq(r.cubes, _raw_pay(r.paid_s) * Hub.trade_mult(), 1e-6 * maxf(r.cubes, 1.0), "seed %d" % seed_)
		after_each()


func test_contract_away_pay_and_the_estimate_use_the_landed_planets_multiplier() -> void:
	if not _patched():
		pending("needs the O021 patch")
		return
	var r: Dictionary = _trips([3600.0])
	assert_almost_eq(r.cubes, _raw_pay(3600.0) * Hub.trade_mult(), 0.001, "arrive pays x trade_mult")
	# The other planets' estimate reads the saved planet's own restored far bases.
	var cfg: Dictionary = Hub.far_cfg()
	for n: int in 6:
		var built: Array = [1]
		for i: int in 9:
			built.append(1 if i < n else 0)
		var want: float = pow(float(cfg.get("sell_growth", 1.0)), float(n)) / maxf(0.05, float(cfg.get("pace", 1.0)))
		assert_almost_eq(float(_rp().call("away_trade_mult", "verdance", built)), want, 1e-9, "%d far bases" % n)
	var od: Dictionary = {"schema": 1, "planet_id": "verdance", "robots": {"robots": FLEET.duplicate(true)},
		"site_state": {"built": [1, 1, 1, 0, 0]},
		"crew_regions": {"pct": [0, 1000], "hubs": {str(HUB): [1e9, 0.0, 1000, 1e9]}}}
	var snap: Dictionary = RemoteProgress.snapshot_from_save({"orbit": od})
	var e: Dictionary = RemoteProgress.estimate(snap, {"away_s": 3600.0})
	var two: float = pow(float(cfg.get("sell_growth", 1.0)), 2.0) / maxf(0.05, float(cfg.get("pace", 1.0)))
	assert_almost_eq(float(e["cubes"]) + float(e["waiting_value"]), _raw_pay(3600.0) * two, 0.01,
		"the HUD estimate shows what landing there pays")


func _repeat(v: float, n: int) -> Array:
	var a: Array = []
	for i: int in n:
		a.append(v)
	return a
