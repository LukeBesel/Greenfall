extends GutTest
## On a nearly clean later planet the card stops asking for bales, so "Clean 100%" can show the way to
## the last base that still sleeps (Anvil's Old Smelt). Nor does it ask for small old goals once their reward is
## nothing beside what came in: "Burn 200 bales" stood there for 24 minutes right after the home light.

var _profile: Dictionary
var _orbit: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _pct: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile
	_orbit = GameState.orbit
	_flags = GameState.flags
	_stats = GameState.stats
	_pct = (Homeward.state()["pct"] as Dictionary).duplicate()
	CradleMode.profile = CradleMode.default_profile()
	GameState.orbit = {"schema": 1}
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.orbit = _orbit
	GameState.flags = _flags
	GameState.stats = _stats
	Homeward.state()["pct"] = _pct


## The ids the card shows with `clean` of the planet done and `burnt` bales.
func _shown(planet: String, clean: float, burnt: int, own: Array = [], earned: float = 0.0) -> Array:
	if planet != "verdance":
		CradleMode.worlds().append({"index": 1, "planet": planet})
		CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	Homeward.state()["pct"] = {planet: clean}
	GameState.stats = {"cubes_cashed": burnt, "cubes_earned_total": BigNum.from_float(earned).serialize()}
	var g := Goals.new()
	add_child_autofree(g)
	g.set_process(false)
	g.chain = own if not own.is_empty() else [
		{"id": "x_bales", "type": "stat", "key": "cubes_cashed", "target": 50},
		{"id": "x_hexes", "type": "stat", "key": "hexes_cleaned", "target": 50}]
	return g.current().map(func(i: int) -> String: return str(g.chain[i]["id"]))


func test_a_nearly_clean_planet_asks_for_no_more_bales() -> void:
	assert_eq(_shown("anvil", 0.945, 17), ["x_hexes"])


func test_bales_are_asked_for_while_there_is_trash() -> void:
	assert_eq(_shown("anvil", 0.5, 17), ["x_bales", "x_hexes"])


func test_bales_already_burnt_still_earn_the_goal() -> void:
	assert_eq(_shown("anvil", 0.945, 50), ["x_bales", "x_hexes"], "it waits for its reward")


func test_verdance_keeps_its_goals() -> void:
	assert_eq(_shown("verdance", 0.945, 17), ["x_bales", "x_hexes"])


## Anvil's own goals as they are after its story.
func _anvil(earned: float, clean: float, stats: Dictionary = {}) -> String:
	var own: Array = (PlanetFiles.read("anvil", "route.json")["goals"] as Array).filter(func(g: Dictionary) -> bool: return not stats.has(g["id"]) and g["type"] != "earned")  # (those are reached, and paid without a word)
	return _shown("anvil", clean, 0, own, earned)[0]


func test_after_anvils_story_the_card_goes_on_to_the_share_of_the_planet() -> void:
	var hands: Dictionary = {"anvil_g_cool": 1, "anvil_g_bots500": 1, "anvil_g_hex200": 1, "anvil_g_earn1m": 1, "anvil_g_crew20": 1, "anvil_g_hex300": 1}
	assert_eq(_anvil(1.8e15, 0.4, hands), "anvil_g_pct25", "reached or not, a share always comes up")
	hands.merge({"anvil_g_pct25": 1, "anvil_g_pct35": 1})
	assert_eq(_anvil(1.8e15, 0.4, hands), "anvil_g_pct50")
	assert_eq(_anvil(3000.0, 0.01), "anvil_g_scoop", "a new Anvil has its small goals")


## Things to do with his own hands stand between the stretches of cleaning, however rich he is by then.
func test_after_anvils_story_there_is_more_to_do_than_cleaning() -> void:
	assert_eq(_anvil(1.8e15, 0.4), "anvil_g_cool")
	assert_eq(_anvil(1.8e15, 0.4, {"anvil_g_cool": 1, "anvil_g_pct25": 1}), "anvil_g_bots500")
	assert_eq(_anvil(1.8e15, 0.4, {"anvil_g_cool": 1, "anvil_g_pct25": 1, "anvil_g_bots500": 1, "anvil_g_hex200": 1, "anvil_g_earn1m": 1, "anvil_g_pct35": 1}), "anvil_g_crew20")


func test_a_small_goal_that_is_reached_is_still_paid() -> void:
	assert_eq(_shown("anvil", 0.4, 200, [{"id": "x", "type": "stat", "key": "cubes_cashed", "target": 200, "reward": {"cubes": 20000}}], 1.8e15), ["x"])


## The other planets after Verdance have no small ones left: each reward is worth something when it comes.
func test_no_other_planet_has_small_change_after_its_story() -> void:
	for planet: String in ["ochre", "tidewell", "rime"]:
		var pays: Array = (PlanetFiles.read(planet, "route.json")["goals"] as Array).map(func(g: Dictionary) -> float: return float((g["reward"] as Dictionary).get("cubes", 0.0))).filter(func(n: float) -> bool: return n > 0.0)
		assert_gt(float(pays.min()) * 100.0, float(pays.max()), planet)
