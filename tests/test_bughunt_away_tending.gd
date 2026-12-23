extends GutTest
## [bughunt] What the map and the telescope say a parked crew earned is what landing pays, also for
## a crew with a planter and a waterer: the save writes them as doing no away cleaning
## (SphereCrew.to_dict, unit_rate 0), so the landing must not pay them as cleaners either.

var _keep: Array


func before_each() -> void:
	_keep = [CradleMode.profile, CradleMode.persist, GameState.flags, GameState.stats, GameState.currencies, GameState.orbit]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState.orbit = {}
	RemoteProgress._acc = 0.0


func after_each() -> void:
	CradleMode.profile = _keep[0]
	CradleMode.persist = _keep[1]
	GameState.flags = _keep[2]
	GameState.stats = _keep[3]
	GameState.currencies = _keep[4]
	GameState.orbit = _keep[5]
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false


func _crew() -> OrbitCrews:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = SphereGrid.for_hex_size(5, 10.0)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	var crews: OrbitCrews = autofree(OrbitCrews.new())
	crews.setup(globe)
	crews.crew = autofree(SphereCrew.new())
	var prior := SphereCrew.active
	crews.crew.visuals = false
	crews.crew.setup(globe.grid, globe.cells, null, SphereSurface.new(globe.grid.radius_m))
	SphereCrew.active = prior
	crews.crew.hub_cell = 100
	crews.crew.depot_cell = 100
	crews.crew.rings = 6
	return crews


func _trip(types: Array, away_s: float, flags: Dictionary = {}, balance: float = 0.0) -> Array:
	CradleMode.profile = CradleMode.default_profile()  # each trip is its own stay
	GameState.flags = flags.duplicate(true)
	GameState.currencies = {"cubes": BigNum.from_float(balance)}
	var crews := _crew()
	for t: String in types:
		crews.crew.spawn(t, 0, 100)
	# What the departure save holds, and what another planet reads from it.
	var od := {"schema": 1, "planet_id": "verdance", "robots": crews.save_crew(), "crew_regions": crews.region_summary(null)}
	var snap := RemoteProgress.globe_snapshot({"flags": flags, "currencies": {"cubes": BigNum.from_float(balance).serialize()}}, od)
	var stay := {"away_s": away_s}
	var est := RemoteProgress.estimate(snap, stay)
	CradleMode.current_world()["away_s"] = away_s
	var got := RemoteProgress.arrive(crews)
	return [est, got, float(snap["trade_mult"])]


func test_a_cleaner_and_a_hauler_land_on_the_estimate() -> void:
	var r := _trip(["scoopie", "haulbug"], 600.0)
	assert_gt(float(r[0]["units"]), 0.0)
	assert_almost_eq(float(r[1]["units"]), float(r[0]["units"]), 0.01)


func test_planters_and_waterers_are_paid_what_the_estimate_said() -> void:
	var plain := _trip(["scoopie", "haulbug"], 600.0)
	var r := _trip(["scoopie", "haulbug", "seedling", "drip"], 600.0)
	var est: Dictionary = r[0]
	var got: Dictionary = r[1]
	assert_almost_eq(float(est["units"]), float(plain[0]["units"]), 0.01, "the save counts a planter and a waterer as no away cleaning")
	assert_almost_eq(float(got["units"]), float(est["units"]), 0.01, "landing cleans what the map said")
	var est_pay: float = (float(est["cubes"]) + float(est["waiting_value"])) / float(r[2])
	var got_pay: float = (float(got["cubes"]) + float(got["waiting_value"])) / float(got["trade_mult"])
	assert_almost_eq(got_pay, est_pay, 0.01, "and pays what the map said")


## A player who flew on before Verdance's ending film leaves no ending step in Verdance's save: the
## away estimate and the landing both read that same save, so both pay in full; once the step is
## there, both are eased by the same balance.
func test_estimate_and_landing_agree_before_and_after_the_ending_step() -> void:
	var keep := PlanetCfg.current
	PlanetCfg.current = "verdance"
	var full: float = float(Currencies.cfg()["after_ending"]["full_until"])
	var pays: Array = []
	for flags: Dictionary in [{}, {VerdanceEnding.STEP: "done"}]:
		var r := _trip(["scoopie", "haulbug"], 3600.0, flags, full * 2.0)
		var est_pay: float = (float(r[0]["cubes"]) + float(r[0]["waiting_value"])) / float(r[2])
		var got_pay: float = (float(r[1]["cubes"]) + float(r[1]["waiting_value"])) / float(r[1]["trade_mult"])
		assert_gt(est_pay, 0.0)
		assert_almost_eq(got_pay, est_pay, est_pay * 0.001, "flags %s" % str(flags))
		pays.append(got_pay)
	assert_lt(pays[1], pays[0] * 0.5, "the ending step eases a full wallet's away pay")
	PlanetCfg.current = keep
