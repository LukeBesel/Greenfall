extends GutTest
## On a nearly clean later planet the card stops asking for bales, so "Clean 100%" can show the way to
## the last base that still sleeps (Anvil's Old Smelt).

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
func _shown(planet: String, clean: float, burnt: int) -> Array:
	if planet != "verdance":
		CradleMode.worlds().append({"index": 1, "planet": planet})
		CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	Homeward.state()["pct"] = {planet: clean}
	GameState.stats = {"cubes_cashed": burnt}
	var g := Goals.new()
	add_child_autofree(g)
	g.set_process(false)
	g.chain = [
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
