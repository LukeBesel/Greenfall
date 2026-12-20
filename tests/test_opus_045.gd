extends GutTest
## [O045] Skimmers at several coastal bases with one or two Bays each, on the real seeded Verdance
## planet (seed 4471, its own lakes and sea), every yard awake. Independent ledger in
## tools/opus/o045/coast_probe.gd. Today: no Skimmer takes water nearer another base, and every
## load lands on a dry shore its own Haul Bugs can reach, beside the boat's nearest such shore;
## but after the first pick a boat works its way out from its base while water beside the base
## is still free. systems/opus/o045/o045_crew.gd keeps each pick within two rings of the
## innermost free water round its own base.

const Probe := preload("res://tools/opus/o045/coast_probe.gd")

var _base: Dictionary
var _fixed: Dictionary


func before_all() -> void:
	for fixed: bool in [false, true]:
		var p := Probe.new()
		p.build(self, 3, fixed)
		p.run(1810.0)
		if fixed:
			_fixed = p.row()
		else:
			_base = p.row()
		p.finish()


func test_ownership_and_shore_drops_hold() -> void:
	for r: Dictionary in [_base, _fixed]:
		assert_gt(int(r["picks"]), 100, "the Skimmers worked")
		assert_eq(int(r["foreign"]), 0, "no water nearer another base was taken")
		assert_gt(int(r["drops"]), 50, "loads were dropped")
		assert_eq(int(r["wet"]), 0, "no load lands on water")
		assert_eq(int(r["not_own"]), 0, "its own Haul Bugs may collect every load")
		assert_eq(int(r["no_road"]), 0, "a land road leads from its scale to every load")
		assert_lt(float(r["over_shore_max"]), 45.0, "a load lands within one slot row of the boat's nearest valid shore")


func test_today_a_boat_works_away_from_its_base() -> void:
	assert_lt(float(_base["first_excess_max"]), 35.0, "the first pick from the Bay is the water nearest the base")
	assert_gt(float(_base["far_first"]) / float(_base["picks"]), 0.3, "later picks lie 100+ m beyond the nearest free water to the base")


func test_closest_water_first_keeps_boats_home_for_little_lost_work() -> void:
	assert_eq(int(_fixed["far_first"]), 0, "no pick 100+ m beyond the nearest free water to its base")
	assert_lt(float(_fixed["excess_max"]), 60.0)
	assert_lt(int(_fixed["near_left_30"]), int(_base["near_left_30"]), "less water left beside the bases after 30 min")
	assert_gte(int(_fixed["water_cleaned"]), int(int(_base["water_cleaned"]) * 0.9), "water cleaned within 10%")
