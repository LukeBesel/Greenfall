extends GutTest
## [O241] Verdance Bot Fabricator: when it unlocks and what leads to the first purchase (pinned 6762a034).
## Pins the rules docs/opus/O241.md relies on.

var _flags: Dictionary
var _orbit: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_orbit = GameState.orbit.duplicate(true)
	GameState.flags.erase("fabricator_unlocked")


func after_each() -> void:
	GameState.flags = _flags
	GameState.orbit = _orbit


func _gantry() -> Dictionary:
	for site: Dictionary in HubPlan.entries("verdance"):
		if site.id == "gantry_works":
			return site
	return {}


func test_the_table_unlocks_only_when_gantry_works_wakes() -> void:
	if DevHooks.has("fabricator") or BotFabricator.planet_of(null) != "verdance":
		pending("needs a plain Verdance profile")
		return
	var g := _gantry()
	assert_false(g.is_empty())
	assert_eq(int(g.get("order", 0)), 3, "Gantry Works is the third stop on the main path")
	assert_eq(str(BotFabricator.settings("verdance").unlock_site), "gantry_works")
	GameState.orbit["hub_plan"] = {}
	for s: Dictionary in HubPlan.entries("verdance"):
		if int(s.order) != 3:
			GameState.orbit["hub_plan"][str(int(s.site))] = {"woken": true}
	assert_false(BotFabricator.unlocked(null), "every other base woken: still locked")
	GameState.orbit["hub_plan"][str(int(g.site))] = {"woken": true}
	assert_true(BotFabricator.unlocked(null), "Gantry Works woken: unlocked")


func test_gantry_chain_asks_for_a_robot_the_bay_can_supply() -> void:
	# The Gantry stop asks for a Bench, a Bot Bay and one robot, not for the Fabricator, so a player
	# can finish the stop (and every later one) without ever buying the table.
	var chain: Array = _gantry().get("chain", [])
	var dos: Array = chain.map(func(c: Dictionary) -> String: return str(c.get("do", "")) + ":" + str(c.get("id", "")))
	assert_has(dos, "build:bot_bay")
	assert_has(dos, "robot:")
	assert_does_not_have(dos, "build:bot_fabricator")


func test_price_and_first_order_on_verdance() -> void:
	var cost := BotFabricator.cost("verdance")
	assert_eq(float(cost.cubes), 5000.0)
	assert_eq(float(cost.parts), 200.0)
	var mix: Dictionary = BotFabricator.settings("verdance").default_mix
	assert_eq(int(mix.get("scoopie", 0)), 2)
	assert_eq(int(mix.get("haulbug", 0)), 1)
