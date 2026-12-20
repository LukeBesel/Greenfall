extends GutTest
## O061 · Tidewell landing to the first Dredger with no purchased extras.
##
## Fixtures on production state (CradleMode.prepare_new_world_state with Tidewell current, as
## the real first arrival does) and production prices: the arrival wallet alone pays the card's
## chain (radio, Bot Bay, Dredger) with no income at all. The real-game run is
## tools/opus/o061 (scripted play); see docs/opus/O061.md.
##
## test_haul_bug_sale_of_lumis_bale_ticks_the_sell_step FAILS on 6762a034 (defect O061-F1)
## and passes with the diff in docs/opus/O061.md:
## Lumi's bales that the Haul Bugs adopt and sell never count for Tidewell's "Sell three bales
## for Salt" (stats.cubes_cashed), so a player who sets bales down stalls on that card step.

const TIDEWELL := 2

var _profile: Dictionary
var _gs: Dictionary
var _planet: String
var _persist: bool
var _income: Array


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_gs = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	_planet = PlanetCfg.current
	_persist = CradleMode.persist
	CradleMode.persist = false


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.from_dict(_gs)
	GameState._income_log = _income
	PlanetCfg.current = _planet
	CradleMode.persist = _persist


## The production new-world path for planet k (Homeward.travel_to_planet minus the scene change),
## then the load-time tower migration every world runs (SignalTower.migrate from the yard).
func _arrive(k: int) -> void:
	CradleMode.profile = CradleMode.default_profile()
	PlanetCfg.current = str(Homeward.planet_def(k)["id"])
	var w := Homeward.make_planet_world(k)
	CradleMode.profile["current"] = CradleMode.worlds().find(w)
	CradleMode.prepare_new_world_state({"rocket_tier": 1})
	SignalTower.migrate(null)


func _cash(id: String) -> float:
	return GameState.get_currency(id).to_float()


func test_tidewell_lands_with_the_kit_and_a_standing_radio() -> void:
	_arrive(TIDEWELL)
	assert_eq(Homeward.current_planet(), TIDEWELL)
	assert_eq(_cash("cubes"), 5000.0, "arrival Salt (homeward.json tidewell.arrival.cubes)")
	assert_eq(_cash("parts"), 500.0)
	assert_eq((GameState.flags.get("late_start_robots", []) as Array).size(), 5, "kit robots")
	assert_eq(SignalTower.tier(), 1, "the radio stands on landing: tutorial_step done makes the tower migrate to tier 1")
	assert_eq(BenchTiers.tier(), 1, "no Bot Bay on landing")
	assert_true(PlanetRobots.allowed_here("dredger"), "Tidewell's workbench builds Dredgers")
	assert_true(Research.robot_unlocked("dredger"))


func test_kit_alone_pays_radio_bay_and_dredger_in_order() -> void:
	_arrive(TIDEWELL)
	# Radio: nothing to pay (tier 1 on landing). Bot Bay: one cleaned hex (the crews clean it).
	assert_eq(BenchTiers.block_reason(null), BenchTiers.requirement_text(["stat", "hexes_cleaned", 1]))
	GameState.stats["hexes_cleaned"] = 1.0
	assert_eq(BenchTiers.block_reason(null), "")
	assert_eq(BenchTiers.next_cost(), {"cubes": 180.0, "parts": 35.0})
	assert_true(BenchTiers.buy(null))
	assert_eq(_cash("cubes"), 4970.0, "Bay 180 minus its 150 kit")
	assert_eq(_cash("parts"), 505.0, "Bay 35 minus its 40 kit")
	# Dredger order: production price with no Dredger owned.
	var fleet := SphereFleet.new()
	var salt := fleet.build_cost("dredger").to_float()
	var parts := fleet.build_parts("dredger").to_float()
	fleet.free()
	assert_eq(salt, 1100.0)
	assert_eq(parts, 80.0)
	var order := {"cubes": salt, "parts": parts}
	assert_true(GameState.can_afford_all(order))
	assert_true(GameState.settle_order(order), "the Bay's order payment")
	assert_eq(_cash("cubes"), 3870.0, "zero-income floor after the chain")
	assert_eq(_cash("parts"), 425.0)


func test_a_missing_baler_costs_less_than_the_slack() -> void:
	# Not reachable in a campaign (Verdance's card buys the Baler and it travels), but bounded:
	# a Tidewell Lumi without it can buy it from the kit and still afford the chain.
	_arrive(TIDEWELL)
	var baler := Economy.upgrade_cost("baler").to_float()
	assert_lte(baler, 5000.0 - 30.0 - 1100.0)
	assert_true(bool(Economy.upgrade_defs["baler"].get("travels", false)))


# --- O061-F1: hauled Lumi bales and the "Sell three bales" step ------------------------------

class Yard extends Node3D:
	var launching := false
	var hub := Hub.new()
	var depot := Depot.new()
	var outposts: Outposts = null
	var orbit: SliceOrbit
	var objectives: Node = null


## The card as SphereCrew sees it: only current() is read.
class Card extends Node:
	var step: Dictionary = {}

	func current() -> Dictionary:
		return step


const HOME := 100


## Haul Bug sale of one bale Lumi pressed and set down, at the yard scale. Returns
## [crew.cashed, stats.cubes_cashed, hauler carry left].
func _haul_lumis_bale(card_step: Dictionary) -> Array:
	var old := [GameState.flags, GameState.upgrades, GameState.stats, GameState.currencies, SphereCrew.active, JunkCube.planet_radius, GameState.world]
	GameState.world = {}
	GameState.flags = {}
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var surface := SphereSurface.new(grid.radius_m)
	JunkCube.planet_radius = grid.radius_m
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.bale_view = SphereBales.new()
	crew.bale_view.crew = crew
	crew.add_child(crew.bale_view)
	var yard := Yard.new()
	add_child_autofree(yard)
	crew.world = yard
	yard.hub.visuals = false
	yard.add_child(yard.hub)
	yard.depot.bare = true
	yard.depot.world = yard
	yard.add_child(yard.depot)
	var origin := grid.centers[HOME]
	yard.depot.global_position = surface.ground(origin)
	if not card_step.is_empty():
		var card := Card.new()
		card.step = card_step
		yard.objectives = card
		yard.add_child(card)
	var pickup := grid.cell_at(SphereMath.advance(origin, SphereGrid.frame(origin).x, 60.0 / grid.radius_m)[0])
	var hauler := crew.spawn("haulbug", 0, pickup, HOME)
	var cube := JunkCube.create(BigNum.from_float(20.0), SphereBales.bale_info(18.0))  # a bale Lumi pressed and set down
	yard.add_child(cube)
	cube.freeze = true
	cube.global_position = surface.ground(grid.centers[pickup])
	crew.bale_view.adopt(cube)
	crew.run_far(120.0, 0.5)
	var sold := crew.cashed
	var cashed := int(GameState.stats.get("cubes_cashed", 0))
	GameState.flags = old[0]
	GameState.upgrades = old[1]
	GameState.stats = old[2]
	GameState.currencies = old[3]
	SphereCrew.active = old[4]
	JunkCube.planet_radius = old[5]
	GameState.world = old[6]
	return [sold, cashed, hauler.carry.size()]


func test_haul_bug_sale_of_lumis_bale_ticks_the_sell_step() -> void:
	var tw_salt: Dictionary = {}
	for d: Dictionary in Economy.read_json("res://data/chains/tidewell.json").objectives:
		if d.get("id") == "tw_salt":
			tw_salt = d
	assert_eq([tw_salt.get("type"), tw_salt.get("key")], ["stat", "cubes_cashed"])
	var r := _haul_lumis_bale(tw_salt)
	assert_eq(r[2], 0, "the Haul Bug delivered")
	assert_gt(r[0], 0.0, "Lumi's bale was sold at the yard scale")
	assert_eq(r[1], 1, "O061-F1: while the card asks for bales sold, Lumi's bale sold by a Haul Bug counts")


func test_without_a_sell_step_an_automatic_sale_stays_out_of_the_manual_count() -> void:
	var r := _haul_lumis_bale({})
	assert_gt(r[0], 0.0)
	assert_eq(r[1], 0, "test_crew_handoff's invariant: an automatic sale cannot count as a manual sale")
	r = _haul_lumis_bale({"type": "stat", "key": "hexes_cleaned", "target": 25})
	assert_eq(r[1], 0)
