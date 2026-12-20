extends GutTest
## O035 (docs/opus/O035.md): final water-only progress with no local Skimmer. How a player finds
## and funds the missing water tool. Production calls only; fixtures are named in each test.
## Real-globe ledger (all five planets): tools/opus/o035/water_probe.gd.

var _saved: Array


class Landing extends Node:  # as tests/test_away_objectives.gd
	var fleet: SphereFleet
	var patch: Patch
	var hub: Hub


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats, GameState.orbit, GameState.currencies, GameState.world, GameState.upgrades, PlanetCfg.current]
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {}
	GameState.currencies = {}
	GameState.world = {"hub_level": 1}
	GameState.upgrades = {}


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]
	GameState.orbit = _saved[2]
	GameState.currencies = _saved[3]
	GameState.world = _saved[4]
	GameState.upgrades = _saved[5]
	PlanetCfg.current = _saved[6]


## The whole-globe share and the HUD/gate survey skip water cells (state 5) whatever their junk.
func test_dirty_water_never_counts_in_the_globe_share() -> void:
	var c := SphereCells.new(6)
	for i: int in 6:
		c.state[i] = 1  # CLEAN land
		c.junk[i] = 0.0
	c.state[4] = 5
	c.junk[4] = 1.0  # a fully dirty lake
	c.state[5] = 5
	c.junk[5] = 1.0
	c.refresh_all()
	assert_eq(c.clean_fraction(), 1.0, "land all clean, two dirty lakes: 100%")
	c.state[0] = 0
	c.junk[0] = 1.0
	c.refresh_all()
	assert_almost_eq(c.clean_fraction(), 0.75, 1e-6, "one dirty land cell of four counts")


## Story unlocks (Haul Bug, Skimmer plans) are not research-tree nodes, so a landing kit's
## research_tier never grants them: every later planet earns its Skimmer again.
func test_arrival_kits_do_not_bring_skimmer_plans() -> void:
	assert_false("skimmer_rig" in Research.ids())
	assert_true("skimmer_rig" in Research.story_ids())
	for k: int in range(1, Homeward.planets().size()):
		GameState.flags = {}
		Homeward.apply_kit(Homeward.arrival_kit(k))
		assert_false(Research.has("skimmer_rig"), "planet %d kit" % k)
		assert_false(Research.has("haul_rig"), "planet %d kit" % k)
		assert_false(Research.robot_unlocked("skimmer"))


## How the Skimmer arrives without a purchase: Haul Bug plans first, then a level-3 base (any
## planet's best, through achievements) or 35 min of play after the first robot built here with 6
## hexes cleaned. FIXTURE: flags and stats set directly.
func test_skimmer_plans_arrive_by_base_level_or_time() -> void:
	var lvl3_anyway: bool = Achievements.best_hub_level() >= 3
	assert_false(Research.story_ready("skimmer_rig"), "no Haul Bug plans yet")
	Research.unlock_story("haul_rig")
	assert_eq(Research.story_ready("skimmer_rig"), lvl3_anyway, "level 1 base, no robot time")
	GameState.world["hub_level"] = 3
	assert_true(Research.story_ready("skimmer_rig"), "a level-3 base")
	GameState.world["hub_level"] = 1
	GameState.flags["first_robot_t"] = 0.0
	GameState.stats["time_played"] = 2100.0
	GameState.stats["hexes_cleaned"] = 6.0
	assert_true(Research.story_ready("skimmer_rig"), "35 min after the first robot, 6 hexes")
	assert_eq(Research.check_story(), ["skimmer_rig"] as Array[String])
	assert_true(Research.robot_unlocked("skimmer"))
	assert_eq(str(Economy.robots["skimmer"].get("planet", "")), "", "the Skimmer is built on every planet")


## Tidewell's card has a mandatory water tool (tw_dredger). From a landing with nothing in the
## wallet: tower -> Bot Bay -> Dredger. Every price is paid from renewable income: Salt from bales
## at the scale, Parts from first clears (HexSalvage). FIXTURE: wallet emptied, crew from the kit.
func test_tidewell_dredger_can_be_funded_from_an_empty_wallet() -> void:
	PlanetCfg.current = "tidewell"
	var kit := Homeward.apply_kit(Homeward.arrival_kit(2))
	GameState.currencies = {}
	assert_eq(SignalTower.tier(), 0, "a new planet has no tower")
	var yard: Landing = autofree(Landing.new())
	yard.fleet = autofree(SphereFleet.new())
	yard.fleet.world = yard
	yard.fleet.crew = autofree(SphereCrew.new())
	for kind: String in kit.robots:
		yard.fleet.crew.units.append({"type": kind, "role": Fleet.crew_of_type(kind), "hub": 0})
	assert_eq(BenchTiers.block_reason(yard), tr("Build the signal tower first."))
	var tower: Dictionary = SignalTower.next_cost()
	assert_eq(float(tower.get("cubes", 0)), 50.0)
	GameState.flags["signal_tower"] = 1
	assert_eq(BenchTiers.block_reason(yard), BenchTiers.requirement_text(["stat", "hexes_cleaned", 1]))
	GameState.stats["hexes_cleaned"] = 1.0
	assert_eq(BenchTiers.block_reason(yard), "")
	var bay: Dictionary = BenchTiers.next_cost()
	assert_eq(bay, {"cubes": 180.0, "parts": 35.0})
	assert_false(BenchTiers.buy(yard), "broke: the Bay waits")
	GameState.flags["bench_tier"] = 2  # bought (the buy itself is covered by test_away_objectives)
	assert_true(BotBay.built())
	assert_eq(yard.fleet.build_block_reason("dredger"), tr("Not enough parts"))
	assert_eq(yard.fleet.build_cost("dredger").to_float(), 1100.0)
	assert_eq(yard.fleet.build_parts("dredger").to_float(), 80.0)
	# Parts: Lumi's first clears pay HexSalvage.per_hex() each (1 at the landing).
	assert_eq(HexSalvage.per_hex(), 1.0)
	var clears: int = 0
	while not GameState.can_afford("parts", yard.fleet.build_parts("dredger")) and clears < 1000:
		HexSalvage.pay()
		clears += 1
	assert_eq(clears, 80, "80 first clears pay the Dredger's Parts")
	assert_eq(yard.fleet.build_block_reason("dredger"), tr("Not enough %s") % Currencies.local_unit())
	GameState.add_currency("cubes", BigNum.from_float(1100.0))  # Salt from bales at the scale
	assert_true(yard.fleet.can_build("dredger"), "the starter crew leaves room for a water robot")
	assert_eq(PlanetRobots.allowed_here("dredger"), true)
	assert_true(Research.robot_unlocked("dredger"), "no research or story gate")


## Hover Jets let Lumi reach floating junk himself; they travel with him between planets.
func test_hover_jets_requirements() -> void:
	var u: Dictionary = Economy.upgrade_defs["hover_jets"]
	assert_true(bool(u.get("travels", false)))
	assert_eq(int(u.get("min_base_level", 0)), 2)
	assert_eq(int((u.get("requires", {}) as Dictionary).get("tread_speed", 0)), 1)
	assert_eq(Economy.upgrade_cost("hover_jets").to_float(), 1500.0)
	assert_false(Economy.is_unlocked("hover_jets"))


## OBSERVATION (not asserted as right or wrong): a Tidewell landing has no tower (signal_tower is
## not a carried flag), so the Dredger step first shows the Bay's blocker. Records what the card
## and its marker say then. FIXTURE: the first two Tidewell steps done by stats.
func test_tidewell_dredger_card_when_the_tower_is_missing() -> void:
	PlanetCfg.current = "tidewell"
	GameState.stats = {"hexes_cleaned": 3.0, "cubes_cashed": 3.0}
	GameState.orbit = {"hexes_paid": {}, "hub_plan": {"0": {"seen": true, "base": 0}}}
	var sm: SiteManager = autofree(SiteManager.new())
	sm.planet_id = "tidewell"
	HubPlan.active_planet = "tidewell"
	var yard: Landing = autofree(Landing.new())
	yard.fleet = autofree(SphereFleet.new())
	var obj: Objectives = autofree(Objectives.new())
	obj.chain = PlanetSteps.objectives([], "tidewell")
	obj.revealed = true
	obj.world = yard
	obj._catch_up()
	var cur: Dictionary = obj.current()
	var tgt: Dictionary = obj.step_target(cur)
	gut.p("[o035] tower=0 card: id=%s text='%s' desc='%s' hint='%s' action=%s target.to=%s row=%s price=%s" % [cur.get("id"), cur.get("text"), cur.get("desc"), cur.get("hint"), cur.get("_bay_action"), tgt.get("to"), str(tgt.get("row")), str(obj.step_price())])
	assert_eq(cur.get("id"), "tw_dredger")
	assert_eq(str(cur.get("desc")), tr("Build the signal tower first."), "the card names the tower")
	assert_eq(tgt.get("to"), "hex", "observed: the marker goes to a hex, not the bench where the tower is bought")
	HubPlan.reload()
