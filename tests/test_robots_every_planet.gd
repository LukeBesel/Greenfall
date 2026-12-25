extends GutTest
## [planet-features] Verdance's robot features on Ochre, Tidewell, Rime and Anvil: the player's
## own Fabricator line ("robot_orders"), the crew shuttle ("crew_shuttle") and the crew habits
## ("crew_smarts"). PlanetCfg.has_feature switches each off per planet; a planet without data
## keeps the older campaign line (tests/test_bot_fabricator.gd, "test_planet").

const Ride := preload("res://robots/sphere/crew_ride.gd")
const HireLedger := preload("res://systems/fable/f001/hire_ledger.gd")
const OTHERS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]
const HOME := 100
const DONE := 3000
const THIRD := 5000

class Globe extends RefCounted:
	var spec: Dictionary = {}


class Orbit extends RefCounted:
	var globe: Globe = Globe.new()
	var crews: Object = null


class World extends Node:
	var orbit: Orbit = Orbit.new()


class Yard extends Node3D:
	var fleet: SphereFleet
	var orbit: SliceOrbit
	var launching := false


class Card extends RefCounted:
	var step: Dictionary = {}

	func current() -> Dictionary:
		return step


class CardYard extends Node:
	var objectives: Card


class CountedFleet extends SphereFleet:
	var owned := 0

	func crew_size(_role: String) -> int:
		return 7

	func crew_cap() -> int:
		return 7

	func count(_type: String) -> int:
		return owned


var grid: SphereGrid
var crew: SphereCrew
var _keep: Array


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_keep = [GameState.orbit, GameState.flags, GameState.stats, GameState.currencies, GameState._income_log,
		SphereCrew.active, PlanetCfg.current]
	GameState.orbit = {"hub_plan": {"1": {"woken": true}}, "bot_bays": {"1": true}}
	GameState.flags = {"bench_tier": 2}
	GameState.stats = {}
	GameState.currencies = {}
	GameState._income_log = []
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = autofree(SphereCrew.new())
	crew.visuals = false
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.cells.junk.fill(0.0)


func after_each() -> void:
	GameState.orbit = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.currencies = _keep[3]
	GameState._income_log = _keep[4]
	SphereCrew.active = _keep[5]
	PlanetCfg.current = _keep[6]
	BotFabricator._features.clear()


func _give(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(parts)


func _world(pid: String) -> World:
	var w := World.new()
	add_child_autofree(w)
	w.orbit.globe.spec = {"id": pid}
	return w


func _fab(pid: String) -> BotFabricator:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = pid
	f.set_process(false)
	BotFabricator.state(pid)["built"] = true
	f.cap = 4
	f.only_types = ["scoopie", "haulbug"]
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, [{"cell": HOME}], t, tier)
	return f


func test_the_three_robot_features_are_on_for_every_planet_and_can_be_switched_off() -> void:
	for pid: String in OTHERS + ["verdance"]:
		for key: String in ["robot_orders", "crew_shuttle", "crew_smarts"]:
			assert_true(PlanetCfg.has_feature(pid, key), "%s %s" % [pid, key])
		assert_true(BotFabricator.local_orders(pid))
		crew.planet_id = pid
		assert_true(crew.smart(), pid)
	assert_false(BotFabricator.local_orders("test_planet"), "no data: the older campaign line")
	crew.planet_id = "test_planet"
	assert_false(crew.smart())


func test_every_planet_has_the_numbers_the_line_reads(pid: String = use_parameters(OTHERS)) -> void:
	var data := BotFabricator.settings(pid)
	assert_almost_eq(float(data.build_s), 240.0, 0.001, "a slow start: Rime was 15% clean in 77 minutes at a robot a minute")
	for key: String in ["cubes", "parts"]:
		assert_gt(float(data.reserve[key]), 0.0)
		assert_gt(float(BotFabricator.cost(pid)[key]), 0.0)
	assert_gt(float(data.shuttle_s), 0.0)
	assert_gte(int(data.shuttle_bases), 2)
	var f := _fab(pid)
	assert_almost_eq(f.build_seconds(), 240.0, 0.001)
	assert_almost_eq(f.build_seconds(f.max_level()), 60.0, 0.001, "one robot a minute at the end, never faster")
	var before: float = INF
	for rank: int in range(1, f.max_level() + 1):
		assert_lt(f.build_seconds(rank), before, "every arm is faster")
		before = f.build_seconds(rank)
	var verdance := BotFabricator.settings("verdance")
	assert_eq(verdance.reserve, {"cubes": 12500.0, "parts": 300.0}, "Verdance keeps its own numbers")
	assert_false(verdance.has("shuttle_bases"), "and its shuttle still waits for every town")
	assert_eq(BotFabricator.robot_cost("scoopie", "verdance").cubes, float(Economy.robots.scoopie.cost))


func test_a_new_table_starts_paused_with_protected_funds(pid: String = use_parameters(OTHERS)) -> void:
	var w := _world(pid)
	assert_eq(BotFabricator.planet_of(w), pid)
	GameState.flags["fabricator_unlocked"] = true
	_give(1e6, 1e5)
	assert_true(BotFabricator.build(w))
	var price := BotFabricator.cost(pid)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 1e6 - float(price.cubes), 0.001)
	var fab := BotFabricator.of(w)
	assert_eq(fab.planet_id, pid)
	assert_true(fab.paused(), "the player starts it")
	assert_true(fab.protected_funds())
	assert_eq(fab.mix(), BotFabricator.settings(pid).default_mix)
	assert_same(BotFabricator.pending_intro(w), fab, "Juno and the Bay point at the new controls once")
	fab.set_paused(false)
	assert_null(BotFabricator.pending_intro(w))


func test_the_line_keeps_the_reserve_writes_a_receipt_and_refunds_a_lost_slot(pid: String = use_parameters(OTHERS)) -> void:
	var f := _fab(pid)
	f.set_protected_funds(true)
	var price := BotFabricator.robot_cost("scoopie", pid)
	var base: Dictionary = BotFabricator.settings(pid).reserve
	_give(float(price.cubes) + float(base.cubes) - 1.0, float(price.parts) + float(base.parts))
	var st := BotFabricator.state(pid)
	st["mix"] = {"scoopie": 1}
	f.tick(0.1)
	assert_eq(st.cur, "", "the worker is affordable, the reserve is not")
	assert_true(f.display_status().get("saving", false))
	_give(1e9, 1e9)
	var ledger := HireLedger.new()
	ledger.watch(f)
	watch_signals(EventBus)
	f.tick(0.1)
	assert_eq(st.cur, "scoopie")
	assert_eq(st.paid, price, "the receipt")
	assert_signal_emit_count(EventBus, "fabricator_order_paid", 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 1e9 - float(price.cubes), 0.5)
	f.tick(f.build_seconds())
	assert_eq(crew.robots().size(), 1)
	assert_false(st.has("paid"))
	f.tick(0.1)
	assert_eq(st.cur, "scoopie", "the next one is paid up front")
	while crew.robots().size() < f.cap:
		crew.spawn("scoopie", 0, HOME, HOME)
		ledger.hire()
	f.tick(0.1)
	assert_eq(st.cur, "", "a hand hire took the last slot")
	assert_signal_emit_count(EventBus, "fabricator_order_refunded", 1)
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 1e9 - float(price.cubes), 0.5, "one robot paid, one refunded")
	assert_eq(ledger.check(), [] as Array[String])
	ledger.unwatch()


func test_one_request_goes_ahead_of_the_mix(pid: String = use_parameters(OTHERS)) -> void:
	var f := _fab(pid)
	_give(1e9, 1e9)
	BotFabricator.state(pid)["mix"] = {"scoopie": 1}
	assert_eq(f.priority_options(), ["scoopie", "haulbug"])
	assert_true(f.prioritize("haulbug"))
	assert_eq(f.queue(), ["haulbug"])
	assert_false(f.prioritize("haulbug"), "one at a time")
	assert_true(f.cancel_priority())
	assert_true(f.prioritize("haulbug"))
	f.tick(0.1)
	assert_eq(BotFabricator.state(pid).cur, "haulbug")
	f.tick(f.build_seconds())
	f.tick(0.1)
	assert_eq(BotFabricator.state(pid).cur, "scoopie", "then back to the mix")


func test_ochre_opens_its_own_plans_after_two_bases_without_the_campaign_flag() -> void:
	var w := _world("ochre")
	GameState.orbit = {"hub_plan": {}}
	if DevHooks.has("fabricator"):
		pass_test("dev hook on")
		return
	assert_lt(Homeward.planet_index("ochre"), Homeward.planet_index(str(BotFabricator.cfg().unlock_planet)))
	var far: Array[int] = []
	for e: Dictionary in HubPlan.entries("ochre"):
		if not HubPlan.is_home("ochre", int(e.site)):
			far.append(int(e.site))
	assert_false(BotFabricator.unlocked(w))
	GameState.orbit.hub_plan[str(far[0])] = {"woken": true}
	assert_false(BotFabricator.unlocked(w), "one base is not enough")
	GameState.orbit.hub_plan[str(far[1])] = {"woken": true}
	assert_true(BotFabricator.unlocked(w))
	assert_false(GameState.flags.has("fabricator_unlocked"), "local, like Verdance's Gantry plans")
	assert_true(BotFabricator.unlocked(_world("tidewell")), "from Tidewell on it is there on arrival")
	GameState.flags.erase("fabricator_unlocked")
	assert_false(BotFabricator.unlocked(_world("verdance")), "Verdance still waits for Gantry Works")


func _three_yards(pid: String) -> OrbitSites:
	crew.planet_id = pid
	crew.hubs = PackedInt32Array([HOME, DONE, THIRD])
	crew.rings = 8
	var sm: SiteManager = autofree(SiteManager.new())
	sm.planet_id = pid
	sm.grid = grid
	sm.cells = crew.cells
	sm.sites = [{"cell": HOME}, {"cell": DONE}, {"cell": THIRD}]
	sm.built = PackedByteArray([1, 1, 1])
	sm.regions = [grid.cells_around(HOME, 5), grid.cells_around(DONE, 5), grid.cells_around(THIRD, 5)]
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.sm = sm
	sites.so = autofree(SliceOrbit.new())
	sites.so.sites = sites
	sites.so.crews = autofree(OrbitCrews.new())
	sites.so.crews.crew = crew
	var yard := Yard.new()
	sites.so.w = autofree(yard)
	yard.orbit = sites.so
	yard.fleet = autofree(SphereFleet.new())
	yard.fleet.crew = crew
	return sites


## Tidewell's bases stand on islands: nobody walks from a clean one to the next. The shuttle
## carries a spare cleaner to the base that still has work.
func test_the_shuttle_carries_a_spare_robot_to_the_base_with_work(pid: String = use_parameters(["tidewell", "anvil"])) -> void:
	var sites := _three_yards(pid)
	GameState.orbit.hub_plan["2"] = {"woken": true}
	GameState.orbit.bot_bays["2"] = true
	var cleaner := crew.spawn("scoopie", 1, DONE, DONE, "Tack")
	crew.spawn("scoopie", 1, DONE, DONE)
	for i: int in 2:
		crew.cells.set_junk(grid.neighbors(THIRD)[i], 1.0)
	crew.run_far(2.0, 0.25)
	BotFabricator._features[pid + "/crew_shuttle"] = false
	assert_true(Ride.redeploy(sites).is_empty(), "a planet can switch the shuttle off")
	BotFabricator._features.erase(pid + "/crew_shuttle")
	var slip := Ride.redeploy(sites)
	assert_eq(slip.get("from"), 1)
	assert_eq(slip.get("site"), 2)
	assert_eq(cleaner.hub if slip.get("name") == "Tack" else crew.units[1].hub, THIRD)
	assert_eq(crew.hub_robots(DONE).size(), 1, "the clean base keeps one worker")
	assert_eq(GameState.currencies, {}, "a ride is free")


func test_the_shuttle_switch_opens_at_two_bays_off_verdance() -> void:
	var sites := _three_yards("tidewell")
	var f := _fab("tidewell")
	f.world = sites.so.w
	f.shuttle_fn = func() -> Dictionary: return {}
	assert_gte(HubPlan.next_site("tidewell"), 0, "bases still asleep")
	assert_eq(Ride.open_bases(sites), 2)
	assert_true(f.shuttle_available())
	assert_true(f.toggle_shuttle())
	assert_true(f.shuttle_on())
	assert_eq(f.display_status().tag, tr("ACTIVE"))
	assert_true(f.toggle_shuttle())
	GameState.orbit.bot_bays.erase("1")
	assert_false(f.shuttle_available(), "one Bay: nowhere to carry anyone")
	GameState.orbit.bot_bays["1"] = true
	f.planet_id = "verdance"
	BotFabricator.state("verdance")["built"] = true
	assert_false(f.shuttle_available(), "Verdance still waits until every town is awake")


## Late on Rime: every place for a robot taken, the crews of clean bases at rest, the shuttle still off. Nobody said a word.
func test_a_full_crew_with_nothing_left_to_do_asks_for_the_shuttle() -> void:
	var sites := _three_yards("rime")
	GameState.orbit.hub_plan["2"] = {"woken": true}
	GameState.orbit.bot_bays["2"] = true
	crew.spawn("scoopie", 1, DONE, DONE)
	crew.spawn("scoopie", 1, DONE, DONE)
	for i: int in 2:
		crew.cells.set_junk(grid.neighbors(THIRD)[i], 1.0)
	crew.run_far(2.0, 0.25)
	var f := _fab("rime")
	f.world = sites.so.w
	f.shuttle_fn = func() -> Dictionary: return {}
	f.cap = 3
	assert_false(f.shuttle_tip(), "a robot can still be bought: that comes first")
	f.cap = 2
	assert_true(f.shuttle_tip())
	assert_eq(crew.hub_robots(DONE).size(), 2, "the question moves nobody")
	assert_true(f.toggle_shuttle())
	assert_false(f.shuttle_tip(), "it runs")
	assert_eq(Ride.redeploy(sites).get("site"), 2, "and carries one to the base with work")
	assert_eq(crew.hub_robots(DONE).size(), 1)


func test_deliveries_only_go_to_open_bays_and_leave_a_slip() -> void:
	var sites := _three_yards("rime")
	var f := _fab("rime")
	f.world = sites.so.w
	assert_eq(f.delivery_sites(sites.sm.sites), [sites.sm.sites[0], sites.sm.sites[1]], "base 3 is still asleep")
	f.spawn_fn = func(t: String, tier: int) -> bool:
		return BotFabricator.spawn_on_globe(crew, f.delivery_sites(sites.sm.sites), t, tier, f._record_delivery.bind(sites.sm.sites))
	_give(1e9, 1e9)
	BotFabricator.state("rime")["mix"] = {"scoopie": 1}
	f.tick(0.1)
	f.tick(f.build_seconds())
	var slips: Array = BotFabricator.state("rime").get("deliveries", [])
	assert_eq(slips.size(), 1)
	assert_eq(slips[0].type, "scoopie")
	assert_has([0, 1], int(slips[0].site))


func test_crew_names_never_repeat_off_verdance() -> void:
	crew.planet_id = "ochre"
	crew.spawn("scoopie", 0, HOME, HOME, "Tack-3")
	assert_eq(crew.generated_name("Tack", 3), "Tack-4")
	crew.planet_id = "test_planet"
	assert_eq(crew.generated_name("Tack", 3), "Tack-3")


## A Tidewell save from before this change: the line was running, unpaused, with an order on the
## table and none of the newer keys.
func test_an_older_save_keeps_its_running_line_and_gets_a_receipt() -> void:
	GameState.flags["fabricator"] = {"tidewell": {"built": true, "paused": false, "mix": {"scoopie": 3, "haulbug": 1},
		"queue": [], "made": {"scoopie": 2}, "cur": "haulbug", "t": 0.5}}
	var f := _fab("tidewell")
	var st := BotFabricator.state("tidewell")
	assert_eq(st.paid, BotFabricator.robot_cost("haulbug", "tidewell"), "what it paid then")
	assert_false(f.paused())
	assert_false(f.protected_funds(), "nobody switched a reserve on for the player")
	assert_false(f.shuttle_on())
	_give(0.0, 0.0)
	f.tick(f.build_seconds())
	assert_eq(crew.robots().size(), 1, "the paid robot still arrives")
	assert_eq(int(st.made.haulbug), 1)
	assert_eq(st.cur, "")


func test_the_line_keeps_the_drives_parts_before_its_money_is_saved() -> void:
	var f := _fab("rime")
	f.set_protected_funds(false)
	Homeward.state()["drive"] = 0
	var bill: Dictionary = Homeward.next_drive().cost
	var bot := BotFabricator.robot_cost("scoopie", "rime")
	_give(float(bot.cubes), float(bill.parts))
	assert_eq(BotFabricator.drive_hold("rime"), {"parts": float(bill.parts)})
	assert_false(GameState.can_afford_all(f._required("scoopie")), "the drive's saved Parts are not spent on a robot")
	_give(float(bot.cubes), float(bill.parts) + float(bot.parts))
	assert_true(GameState.can_afford_all(f._required("scoopie")), "spare Parts are")
	_give(float(bot.cubes), float(bot.parts))
	assert_true(GameState.can_afford_all(f._required("scoopie")), "an early yard is not held up")
	assert_eq(BotFabricator.drive_hold("verdance"), {})


## A Rime test play filled its cleaning crew with Mops before the card asked for a Frost Plow, and
## then stood on that step for the rest of the run.
func test_a_full_crew_still_takes_the_robot_the_card_asks_for() -> void:
	var card := Card.new()
	var yard := CardYard.new()
	add_child_autofree(yard)
	yard.objectives = card
	var fleet := CountedFleet.new()
	yard.add_child(fleet)
	fleet.world = yard
	assert_eq(fleet.join_crew("scoopie"), "", "the crew is full")
	assert_eq(fleet.join_crew("frost_plow"), "", "and stays full while the card asks for nothing")
	card.step = {"type": "robot", "key": "frost_plow", "target": 1}
	assert_eq(fleet.join_crew("frost_plow"), Fleet.crew_of_type("frost_plow"))
	assert_eq(fleet.join_crew("scoopie"), "", "only the robot on the card gets the extra place")
	fleet.owned = 1
	assert_eq(fleet.join_crew("frost_plow"), "", "one was asked for, one is here")
	card.step = {"type": "robot", "key": "scoopie", "target": 9}
	assert_eq(fleet.join_crew("scoopie"), "", "Verdance's robots keep the crew limit")


func test_later_ground_slows_robots_made_elsewhere_but_not_the_planets_own() -> void:
	for row: Array in [["tidewell", "dredger"], ["rime", "frost_plow"], ["anvil", "scrap_cutter"]]:
		crew.planet_id = row[0]
		assert_almost_eq(crew.ground_pace("scoopie"), 0.7, 0.0001, row[0])
		assert_almost_eq(crew.ground_pace(row[1]), 1.0, 0.0001, row[1])
	for pid: String in ["verdance", "ochre"]:
		crew.planet_id = pid
		assert_eq(crew.ground_pace("scoopie"), 1.0, pid)


## Seventy robots out of sight cleaned Ochre's first 15% in 67 minutes, a third of the time meant for it.
## Up to the way onward they work slowly, after it faster; robots in Lumi's sight never change.
func test_big_crews_leave_the_way_onward_to_the_story_and_speed_up_after_it() -> void:
	assert_eq(SphereCrew.late_pace_at("verdance", 0.9), 1.0)
	assert_eq(SphereCrew.late_pace_at("verdance", 0.9, "unseen"), 1.0)
	for pct: float in [0.0, 0.05, 0.15, 0.6, 1.0]:
		assert_eq(SphereCrew.late_pace_at("ochre", pct, "pace"), 1.0, "in sight, at %.2f" % pct)
	assert_almost_eq(SphereCrew.late_pace_at("ochre", 0.04, "unseen"), 0.075, 0.001, "even between two points")
	var slow := SphereCrew.late_pace_at("ochre", 0.2, "unseen")
	for pid: String in ["ochre", "tidewell", "rime", "anvil"]:
		for key: String in ["pace", "unseen", "away"]:
			for pct: float in [0.0, 0.1, 0.2, 0.9]:
				assert_between(SphereCrew.late_pace_at(pid, pct, key), 0.05, 1.0, "%s %s at %.1f" % [pid, key, pct])
	var before := CradleMode.profile
	var persist := CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	crew.planet_id = "ochre"
	Homeward.state()["pct"]["ochre"] = 0.6
	crew._late_frame = -1
	assert_almost_eq(crew.work_rate("scoopie", 1), CrewRate.unit_rate("scoopie", 1) * SphereCrew.late_pace_at("ochre", 0.6), 0.0001)
	var far := {"type": "scoopie", "tier": 1, "role": "clean", "bot": null}
	assert_almost_eq(crew._unit_rate(far) / crew.work_rate("scoopie", 1),
		SphereCrew.late_pace_at("ochre", 0.6, "unseen") / SphereCrew.late_pace_at("ochre", 0.6), 0.001, "slower out of sight")
	Homeward.mark_beat("ochre_exit")
	assert_gt(SphereCrew.late_pace_at("ochre", 0.2, "unseen"), slow, "the way is open: the crews speed up")
	CradleMode.profile = before
	CradleMode.persist = persist
	crew._late_frame = -1


## The map counts a planet left behind from its save, the landing counts it from the live crew. The
## landing took each robot at its bare rate, so on these planets it paid more than the map had said.
func test_the_landing_pays_what_the_map_promised(pid: String = use_parameters(OTHERS)) -> void:
	crew.planet_id = pid
	crew.cells.junk.fill(1.0)
	for i: int in crew.cells.state.size():
		crew.cells.state[i] = 0
	crew.spawn("scoopie", 1, HOME, HOME)
	crew.spawn("multibot", 0, HOME, HOME)
	var orbit: OrbitCrews = autofree(OrbitCrews.new())
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.grid = grid
	orbit.globe.cells = crew.cells
	orbit.crew = crew
	var land := SphereWork.units_left(crew.cells, SphereWork.region(grid, crew.cells, HOME, crew.rings))
	var saved: Array = crew.to_dict()["robots"]
	var said := SphereWork.estimate([{"cell": HOME, "robots": saved, "land_units": land}], 600.0, 0.5)
	var paid := orbit.catch_up(600.0, 0.5)
	assert_gt(float(said["units"]), 0.0)
	assert_almost_eq(float(paid["units"]), float(said["units"]), 0.01, pid)
	assert_almost_eq(float(paid["cubes"]), float(said["cubes"]), 0.01, pid)


## The shop sells higher levels of these three as faster workers too; only their driving got faster.
func test_searching_planting_and_watering_speed_up_with_the_tier() -> void:
	for id: String in ["finder", "seedling", "drip"]:
		for tier: int in Economy.robot_tiers.size():
			assert_almost_eq(Economy.robot_stat(id, "work_rate", tier) / Economy.robot_stat(id, "work_rate", 0),
				float(Economy.robot_tiers[tier]["mult"]), 0.001, "%s Mk %d" % [id, tier + 1])
