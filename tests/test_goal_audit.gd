extends GutTest
## [v9d] Every goal and achievement left on Verdance can complete (tools/goal_audit.gd, data checks;
## --walk-goals adds the globe's checks: eggs placed, hubs, the Recycler, Radio and Nursery).


func test_every_verdance_goal_can_complete() -> void:
	var fails: Array[String] = GoalAudit.audit(null)
	assert_eq(fails.size(), 0, "\n".join(fails))


func test_audit_catches_a_dead_goal() -> void:
	var closed: Dictionary = GoalAudit.closed_keys()
	assert_ne(GoalAudit.goal_problem({"id": "x", "type": "stat", "key": "water_tanks", "target": 1}, null, closed), "")
	assert_ne(GoalAudit.goal_problem({"id": "x", "type": "zone", "key": "B", "target": 5}, null, closed), "")
	assert_ne(GoalAudit.goal_problem({"id": "x", "type": "stat", "key": "no_such_stat", "target": 1}, null, closed), "")
	assert_ne(GoalAudit.goal_problem({"id": "x", "type": "stat", "key": "research_done", "target": 99}, null, closed), "")
	assert_eq(GoalAudit.goal_problem({"id": "x", "type": "stat", "key": "hexes_cleaned", "target": 3}, null, closed), "")


func test_flight_targets_require_reachable_distinct_planets() -> void:
	var closed := GoalAudit.closed_keys()
	var target := {"type": "stat", "key": "planets_visited", "target": 2}
	if Homeward.planet_open(1):
		assert_eq(GoalAudit.goal_problem(target, null, closed), "")
	target["target"] = Homeward.planets().size() + 1
	assert_ne(GoalAudit.goal_problem(target, null, closed), "")


func test_every_card_step_has_a_picture() -> void:
	var kinds: Dictionary = {}
	for o: Dictionary in Economy.read_json("res://data/objectives.json").get("objectives", []):
		kinds[ObjectiveCard.icon_of(o)] = true
	for g: Variant in GoalAudit.verdance_goals():
		assert_ne(ObjectiveCard.icon_of(g as Dictionary), "", "goal %s has a picture" % str((g as Dictionary).get("id", "")))
	assert_gt(kinds.size(), 4, "the story steps use several pictures, not one for all: %s" % str(kinds.keys()))


func test_design_card_docks_clear_of_the_objective_card() -> void:  # [v9d]
	var corner := Rect2(640, 20, 300, 160)
	var x: float = DesignToast.dock_x(960.0, 360.0, corner)
	assert_lte(x + 360.0, corner.position.x - 15.0, "left of the card")
	assert_eq(DesignToast.dock_x(1920.0, 360.0, Rect2(1600, 20, 300, 160)), 780.0, "centred when there is room")


func test_all_campaign_goals_and_achievements_have_reachable_targets() -> void:
	var problems := GoalAudit.campaign_problems()
	assert_eq(problems.size(), 0, "\n".join(problems))


func test_a_returning_player_can_have_chapter_awards_on_the_page() -> void:
	# Shown achievements include earlier visits. The Verdance walk used to report unknown
	# stat keys as soon as the player had been to one of these planets.
	var checked := 0
	for a: Dictionary in Achievements.defs():
		if str(a.get("planet", "")) == "" or a["cond"]["type"] == "bases":
			continue
		assert_eq(GoalAudit.achievement_problem(a["cond"], null, {}), "", str(a["id"]))
		checked += 1
	assert_gte(checked, 10)


func test_audit_rejects_a_base_or_a_find_that_does_not_exist() -> void:
	var bases := {"type": "bases", "key": "rime", "target": 16}
	assert_eq(GoalAudit.achievement_problem(bases, null, {}), "")
	bases["target"] = 17
	assert_ne(GoalAudit.achievement_problem(bases, null, {}), "")
	bases["key"] = "not_a_planet"
	assert_ne(GoalAudit.achievement_problem(bases, null, {}), "")
	var keep := {"type": "stat", "key": "others_found", "target": 17}
	assert_eq(GoalAudit.goal_problem(keep, null, {}, "tidewell"), "")
	keep["target"] = int(GoalAudit.local_limit("others_found", "rime")) + 1
	assert_ne(GoalAudit.goal_problem(keep, null, {}, "rime"), "", "finds from other planets don't count on Rime")
	var photos := {"type": "stat", "key": "ochre_m_photos", "target": 7}
	assert_ne(GoalAudit.achievement_problem(photos, null, {}), "", "Sam left six photos")


func test_impossible_collections_and_unknown_sources_fail_the_audit() -> void:
	for c: Dictionary in [
		{"type": "codex", "key": "robots", "target": Economy.robot_order.size() + 1},
		{"type": "stat", "key": "radio_songs", "target": Radio.songs().size() + 1},
		{"type": "stat", "key": "decor_kinds", "target": Decor.cfg()["types"].size() + 1},
		{"type": "stat", "key": "relics_found", "target": 5},
		{"type": "junk_kg", "key": "unknown_junk", "target": 1},
		{"type": "flag", "key": "egg_unknown"},
		{"type": "flag", "key": "bloom_unknown"},
		{"type": "list", "key": "missing_list"},
		{"type": "not_a_reader", "key": "cubes_made"}
	]:
		assert_ne(GoalAudit.achievement_problem(c, null, {}), "", str(c))


func test_later_goals_allow_the_return_trip_but_not_a_wrong_planet_robot() -> void:
	var pumps := {"type": "research", "key": "heat_pumps", "target": 1}
	if Homeward.planet_open(Homeward.planet_index("anvil")):
		assert_eq(GoalAudit.goal_problem(pumps, null, {}, "rime"), "", "the Heat Core comes from Anvil")
	var plow := {"type": "tier", "key": "frost_plow", "target": 1}
	assert_eq(GoalAudit.goal_problem(plow, null, {}, "rime"), "")
	assert_ne(GoalAudit.goal_problem(plow, null, {}, "anvil"), "")
	assert_ne(GoalAudit.goal_problem({"type": "robot", "key": "any", "target": 10000}, null, {}, "tidewell"), "")
