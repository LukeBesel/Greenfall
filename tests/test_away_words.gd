extends GutTest
## The landing receipt uses the finished shift, never a projected telescope balance.

const DAY := 86400.0
const UNITS := {"verdance": "cubes", "ochre": "glass", "tidewell": "salt", "rime": "ice", "anvil": "ingots"}

var _keep: Array


func before_each() -> void:
	_keep = [TranslationServer.get_locale(), PlanetCfg.current, Economy.planet, CradleMode.profile,
		CradleMode.persist, CradleMode.unsaved, GameState.flags, GameState.stats, GameState.currencies,
		GameState.orbit, GameState.saved_unix, RemoteProgress._acc, RemoteProgress._dirty,
		RemoteProgress.sample, RemoteProgress._gains, SaveManager.dev_dir]
	TranslationServer.set_locale("en")
	PlanetCfg.current = "verdance"
	Economy.planet = Economy.planet.duplicate()
	Economy.planet["name"] = "Verdance"
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState.orbit = {}
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false
	RemoteProgress.sample = {}
	RemoteProgress._gains = {}


func after_each() -> void:
	SaveManager.dev_dir = _keep[15]
	RemoteProgress._gains = _keep[14]
	RemoteProgress.sample = _keep[13]
	RemoteProgress._dirty = _keep[12]
	RemoteProgress._acc = _keep[11]
	GameState.saved_unix = _keep[10]
	GameState.orbit = _keep[9]
	GameState.currencies = _keep[8]
	GameState.stats = _keep[7]
	GameState.flags = _keep[6]
	CradleMode.unsaved = _keep[5]
	CradleMode.persist = _keep[4]
	CradleMode.profile = _keep[3]
	Economy.planet = _keep[2]
	PlanetCfg.current = _keep[1]
	TranslationServer.set_locale(_keep[0])


func _yard() -> OrbitCrews:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = SphereGrid.new()
	globe.grid.generate(3)
	globe.grid.radius_m = SphereGrid.radius_for(3, 10.0)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	var crews: OrbitCrews = autofree(OrbitCrews.new())
	crews.setup(globe)
	crews.crew = autofree(SphereCrew.new())
	var prior := SphereCrew.active
	crews.crew.visuals = false
	crews.crew.setup(globe.grid, globe.cells, null, SphereSurface.new(globe.grid.radius_m), null, null, PlanetCfg.current)
	SphereCrew.active = prior
	crews.crew.hub_cell = 100
	crews.crew.depot_cell = 100
	crews.crew.rings = 4
	return crews


func test_real_landing_after_play_elsewhere(seconds: float = use_parameters([3600.0, DAY, 30.0 * DAY])) -> void:
	var crews := _yard()
	crews.crew.spawn("scoopie", 0, 100)
	crews.crew.spawn("haulbug", 0, 100)
	RemoteProgress.add_away(CradleMode.current_world(), seconds)
	var shift := RemoteProgress.arrive(crews)
	assert_eq(shift.get("elapsed"), minf(seconds, DAY))
	var paid := GameState.get_currency("cubes").to_float()
	assert_gte(paid, 1.0)
	var line := RemoteProgress.arrival_text(shift)
	assert_string_contains(line, "Your robots on Verdance earned " + Currencies.local_amount(Currencies.display_balance(paid)))
	assert_string_contains(line, "Open Juno and choose Goals.")
	assert_false(Subtitles.cut(line, "story"))
	assert_eq(RemoteProgress.arrival_text(RemoteProgress.arrive(crews)), "", "no second receipt")
	assert_eq(GameState.get_currency("cubes").to_float(), paid)


func test_all_five_planets_report_the_scaled_payment_and_survey_change() -> void:
	var shift := {"cubes": 60.0, "waiting_value": 90.0, "pct_gain": 0.04}
	RemoteProgress._scale_pay(shift, 37.5, 150.0)
	for pid: String in UNITS:
		PlanetCfg.current = pid
		Economy.planet["name"] = pid.capitalize()
		var line := RemoteProgress.arrival_text(shift)
		assert_string_contains(line, "Your robots on %s earned 37 %s." % [pid.capitalize(), UNITS[pid]])
		assert_string_contains(line, "They cleaned 4% of the planet.")
		assert_string_contains(line, "Open Juno and choose Goals.")
		var rows := 0
		for part: String in Subtitles.chunks(line):
			rows += 1 + Subtitles.wrap_two(part).count("\n")
		assert_lte(rows, 6)
	# Waiting bales are paid even when the crew has no hauler.
	PlanetCfg.current = "anvil"
	Economy.planet["name"] = "Anvil"
	var small := RemoteProgress.arrival_text({"waiting_value": 1.0})
	assert_string_contains(small, "1 ingot.")
	assert_false(small.contains("%"))
	assert_string_contains(RemoteProgress.arrival_text({"cubes": 3.0, "pct_gain": 0.99999}), "99.99%")
	assert_eq(RemoteProgress.arrival_text({"cubes": 0.99}), "")
	assert_eq(RemoteProgress.arrival_text({"cubes": NAN}), "")
	assert_false(RemoteProgress.arrival_text({"cubes": 4.0, "pct_gain": 0.0001}).contains("%"))


func test_no_back_pay_for_an_empty_yard_or_a_month_with_the_game_closed() -> void:
	var crews := _yard()
	var w := CradleMode.current_world()
	RemoteProgress.add_away(w, DAY)
	assert_eq(RemoteProgress.arrival_text(RemoteProgress.arrive(crews)), "")
	assert_eq(RemoteProgress.away_s(w), 0.0)
	crews.crew.spawn("scoopie", 0, 100)
	GameState.saved_unix = Time.get_unix_time_from_system() - 30.0 * DAY
	assert_eq(RemoteProgress.arrival_text(RemoteProgress.arrive(crews)), "")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)


func test_a_planet_without_a_first_visit_cannot_get_a_receipt() -> void:
	SaveManager.dev_dir = "away_words_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var unseen := {"index": 1, "slot": 1, "name": "Ochre", "planet": "ochre"}
	CradleMode.worlds().append(unseen)
	assert_false(SaveManager.has_save(1))
	RemoteProgress.tick(30.0 * DAY)
	assert_eq(RemoteProgress.away_s(unseen), 0.0)
	assert_true(RemoteProgress.landing_claim(unseen, 0).is_empty())
	CradleMode.profile["current"] = 1
	PlanetCfg.current = "ochre"
	Economy.planet["name"] = "Ochre"
	var crews := _yard()
	crews.crew.spawn("scoopie", 0, 100)
	assert_eq(RemoteProgress.arrival_text(RemoteProgress.arrive(crews)), "")
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0)
