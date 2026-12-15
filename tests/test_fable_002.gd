extends GutTest
## F002. Reserve rules for the Bot Fabricator over the ten Verdance bases
## (tools/fable/f002/campaign.gd: the real line and prices, a modelled income).
## These pin the measurements behind docs/fable/F002.md. They change no game rule.

const Campaign := preload("res://tools/fable/f002/campaign.gd")

var _sim: Campaign


func before_each() -> void:
	_sim = Campaign.new(self)
	_sim.hold_game()


func after_each() -> void:
	_sim.restore_game()


func _bought_at(result: Dictionary, id: String) -> float:
	for b: Dictionary in result.bought:
		if b.id == id:
			return float(b.at)
	return -1.0


func test_the_story_list_is_the_games_own_and_two_bases_need_more_parts_than_the_reserve() -> void:
	var plan := Campaign.story()
	assert_eq(plan.size(), 9, "the Depot, seven more bases and the drive")
	assert_eq(plan[0].cost, Hub._hub_cfg()["levels"][2].cost)
	assert_eq(plan[-1].id, "lake_light")
	var floor_parts := float(BotFabricator.settings("verdance").reserve.parts)
	var over := []
	for item: Dictionary in plan:
		if float(item.cost.parts) > floor_parts:
			over.append(item.id)
	# The Depot's bill is already added to the reserve by BotFabricator.reserve_for.
	assert_eq(over, ["depot", "tank_hill", "lake_light"])


func test_scarce_parts_the_existing_reserve_holds_the_last_base_until_the_fleet_is_full() -> void:
	var existing: Dictionary = _sim.run("existing", Campaign.PROFILES.scarce, {"hours": 14.0})
	assert_eq(existing.story_left, 0)
	assert_gt(float(existing.full_at_s), 0.0)
	assert_gte(_bought_at(existing, "lake_light"), float(existing.full_at_s), "the line took every Part over 300 until it had no room left")
	var parts: Dictionary = _sim.run("parts", Campaign.PROFILES.scarce, {"hours": 14.0})
	assert_eq(parts.story_left, 0)
	assert_lt(float(parts.story_done_s), float(parts.full_at_s), "with the Parts target the base no longer waits for the line")
	assert_lt(float(parts.story_done_s), float(existing.story_done_s) - 2.0 * 3600.0, "more than two hours sooner on this income")
	assert_eq(parts.built, existing.built, "the same fleet in the end")
	assert_lt(float(parts.full_at_s) - float(existing.full_at_s), 2.0 * 3600.0, "and the fleet is full less than two hours later")
	for result: Dictionary in [existing, parts]:
		for id: String in result.min_over_reserve:
			assert_gte(float(result.min_over_reserve[id]), 0.0, "%s: no payment under the game's reserve of %s" % [result.rule, id])


func test_enough_parts_the_parts_target_changes_nothing() -> void:
	var existing: Dictionary = _sim.run("existing", Campaign.PROFILES.lean, {"hours": 10.0})
	var parts: Dictionary = _sim.run("parts", Campaign.PROFILES.lean, {"hours": 10.0})
	assert_eq(existing.story_left, 0)
	assert_eq(parts.bought, existing.bought)
	assert_eq(parts.built_by_hour, existing.built_by_hour)
	assert_eq(parts.worst_starve_s, existing.worst_starve_s)


func test_holding_the_whole_next_price_stops_the_line_for_the_whole_story() -> void:
	var strict: Dictionary = _sim.run("story", Campaign.PROFILES.lean, {"hours": 8.0})
	assert_eq(strict.built, 0, "39 million cubes for Lake Light are never spare")
	assert_gt(int(strict.story_left), 0)
	assert_almost_eq(float(strict.worst_starve_s), 8.0 * 3600.0, 60.0)
