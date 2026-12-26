extends GutTest
## [anvil-checks] What Anvil's 20 bases cost to wake, and the order they open in.
## The wake price is Hub.far_cost(n), n = far bases already awake (data/hub.json far_hub, a planet's
## own numbers in data/planets/<id>/homeward.json far_hub). It does not look at WHICH base is woken,
## so a base costs what its place in the player's own order costs. Run with -glog=2 to read the
## printed table.

const MAIN_PARTS_MAX: float = 700.0  # the main path (bases 2 to 8) asks for 663 Parts in all
const EXTRA_STEP_MAX: float = 1.5  # an optional base may cost up to half more Parts than the one before
const EXTRA_PARTS_MAX: float = 10000.0  # all 12 optional bases together

var _profile: Dictionary
var _orbit: Dictionary
var _active: String
var _planet: String


func before_each() -> void:
	_profile = CradleMode.profile
	_orbit = GameState.orbit
	_active = HubPlan.active_planet
	_planet = PlanetCfg.current
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.worlds().append({"index": 1, "planet": "anvil"})
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	GameState.orbit = {"schema": 1}
	HubPlan.active_planet = "anvil"
	PlanetCfg.current = "anvil"


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.orbit = _orbit
	HubPlan.active_planet = _active
	PlanetCfg.current = _planet
	HubPlan.reload()


func _wake_in_order(sites: Array) -> Array:
	GameState.orbit = {"schema": 1}
	var out: Array = []
	for s: int in sites:
		var c: Dictionary = HubPlan.wake_cost("anvil")
		out.append([s, float(c.get("cubes", 0.0)), float(c.get("parts", 0.0))])
		HubPlan.state(s)["woken"] = true
	return out


func _sum(rows: Array, col: int, from: int = 0, to: int = 999) -> float:
	var t: float = 0.0
	for i: int in range(from, mini(to, rows.size())):
		t += float(rows[i][col])
	return t


func test_the_test_stands_on_anvil() -> void:
	assert_eq(str(Homeward.planet_def(Homeward.current_planet()).get("id", "")), "anvil")
	assert_eq(HubPlan.entries("anvil").size(), 20, "Anvil has 20 bases")
	assert_eq(HubPlan.main_total("anvil"), 19, "19 of them are the story's path")


func test_a_wake_costs_its_place_in_the_order_not_the_base() -> void:
	var path: Array = range(1, 20)
	var extras_first: Array = range(8, 20) + range(1, 8)
	var a: Array = _wake_in_order(path)
	var b: Array = _wake_in_order(extras_first)
	gut.p("Anvil wake prices, bases woken in order 2..20 (base, Ingots, Parts):")
	for r: Array in a:
		gut.p("  base %2d  %16.0f  %6.0f" % [int(r[0]) + 1, r[1], r[2]])
	gut.p("  main path 2..8: %.0f Ingots, %.0f Parts; all 19: %.0f Parts" % [_sum(a, 1, 0, 7), _sum(a, 2, 0, 7), _sum(a, 2)])
	gut.p("Optional bases 9..20 woken first, then 2..8:")
	for r: Array in b:
		gut.p("  base %2d  %16.0f  %6.0f" % [int(r[0]) + 1, r[1], r[2]])
	gut.p("  main path 2..8 then costs %.0f Ingots, %.0f Parts" % [_sum(b, 1, 12), _sum(b, 2, 12)])
	for i: int in a.size():
		assert_eq(float(a[i][2]), float(b[i][2]), "wake number %d costs the same Parts whichever base it is" % (i + 1))
	assert_almost_eq(_sum(a, 2), _sum(b, 2), 0.5, "all 19 wakes cost the same in any order")
	assert_lte(_sum(a, 2, 0, 7), MAIN_PARTS_MAX, "the first seven wakes stay near 663 Parts")


func test_optional_bases_open_only_after_the_main_path() -> void:
	# The rocket's list is the only way to a far base: it offers the story's bases one by one, and the
	# optional ones once those are awake.
	var plan: Array = HubPlan.entries("anvil").map(func(e: Dictionary) -> int: return int(e["site"]))
	var main: int = HubPlan.main_total("anvil")
	for done: int in range(0, main - 1):
		GameState.orbit = {"schema": 1}
		for i: int in range(1, done + 1):
			HubPlan.state(plan[i])["woken"] = true
		assert_true(HubPlan.listed("anvil", plan[done + 1]), "story base %d is offered next" % (done + 2))
		for i: int in range(done + 2, plan.size()):
			assert_false(HubPlan.listed("anvil", plan[i]), "base %d waits its turn with %d awake" % [i + 1, done])
	HubPlan.state(plan[main - 1])["woken"] = true
	for i: int in range(main, plan.size()):
		assert_true(HubPlan.listed("anvil", plan[i]), "optional base %d is offered once the story's are awake" % (i + 1))


func test_the_card_walks_the_story_bases_in_order_once_each() -> void:
	var ids: Array[String] = []
	for d: Dictionary in PlanetSteps.objectives([], "anvil"):
		ids.append(str(d.get("id", "")))
	var main: int = HubPlan.main_total("anvil")
	var at: int = -1
	for k: int in range(2, main + 1):
		var fly: int = ids.find("hub_fly_%d" % k)
		assert_gt(fly, at, "hub_fly_%d comes after base %d's steps" % [k, k - 1])
		at = ids.find("hub_wake_%d" % k)
		assert_eq(at, fly + 1, "hub_wake_%d follows its flight" % k)
		assert_eq(ids.count("hub_fly_%d" % k), 1)
		assert_eq(ids.count("hub_wake_%d" % k), 1)
	assert_eq(ids.find("hub_fly_%d" % (main + 1)), -1, "the optional bases are not card steps")
	assert_gt(ids.find("anvil_count"), at, "the story's end comes after the last wake")
	# The rocket must be able to keep every base it is sent to.
	var tier: int = 1
	for id: String in ids:
		if id.begins_with("rocket_tier_"):
			tier = int(id.trim_prefix("rocket_tier_"))
		elif id.begins_with("hub_wake_"):
			assert_gte(RocketTiers.hub_limit(tier), int(id.trim_prefix("hub_wake_")), "%s fits the rocket of that moment" % id)
	assert_gte(RocketTiers.hub_limit(RocketTiers.max_tier()), 20, "the best rocket keeps all 20 bases")


func test_the_optional_bases_stay_affordable() -> void:
	var a: Array = _wake_in_order(range(1, 20))
	var worst: float = 0.0
	for i: int in range(7, a.size()):
		worst = maxf(worst, float(a[i][2]) / maxf(1.0, float(a[i - 1][2])))
	var extra: float = _sum(a, 2, 7)
	assert_lte(extra, EXTRA_PARTS_MAX)
	assert_lte(worst, EXTRA_STEP_MAX)


func test_an_optional_base_costs_a_few_minutes_of_income() -> void:
	# Every sale pays sell_growth times more for each base awake (Hub.trade_mult), so a wake price
	# that grew slower would soon cost nothing, and one that grew much faster would never be paid.
	var growth: float = float(Hub.far_cfg().get("sell_growth", 1.0))
	assert_almost_eq(growth, 3.5, 0.01, "the prices below were set for this")
	var a: Array = _wake_in_order(range(1, 20))
	# Base 9 is the first with all eight main bases selling (16M to 52M Ingots a minute in an autoplay run).
	assert_between(float(a[7][1]), 16.0e6, 104.0e6, "base 9 costs one or two minutes of that")
	for i: int in range(7, a.size()):
		var step: float = float(a[i][1]) / float(a[i - 1][1])
		if i == 8:
			# One big step: with a price of 110M here the wallet held 8 to 20 times each later price.
			assert_between(step, 15.0, 25.0, "base 10 is where the late prices begin")
		elif i > 8:
			assert_between(step, growth, growth * 1.25, "base %d costs %.2f times base %d in Ingots" % [i + 2, step, i + 1])
		assert_between(float(a[i][2]), 200.0, 400.0, "base %d asks for a few minutes of Parts" % (i + 2))

