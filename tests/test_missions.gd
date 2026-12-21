extends GutTest
## [missions] Owner, 8 Dec: start to a quarter of Verdance clean takes about 5-6 hours, with a clear
## next goal the whole way. Past the sixth base the card runs Verdance's own missions (the HUD's
## planet %, Mk II crews) up to "Clean a quarter of Verdance", then the drive. Garden goals stay
## off the way out, and every reward the card names is one the player can see.


func _chain() -> Array:
	return Economy.read_json("res://data/goals.json").get("goals", [])


func _index(id: String) -> int:
	var ch: Array = _chain()
	for i: int in ch.size():
		if str(ch[i]["id"]) == id:
			return i
	return -1


func test_a_quarter_of_verdance_comes_right_before_the_drive() -> void:
	var q: int = _index("pct_25")
	assert_gt(q, -1)
	assert_eq(_index("home_drive_5"), q + 1, "the drive follows the quarter mark")
	var d: Dictionary = _chain()[q]
	assert_eq(str(d["type"]), "planet_pct")
	assert_almost_eq(float(d["target"]), 0.25, 0.0001)


func test_milestones_climb_between_the_sixth_base_and_the_drive() -> void:
	var w6: int = _index("hub_wake_6")
	var drive: int = _index("home_drive_5")
	var last: float = 0.0
	var n: int = 0
	for i: int in range(w6 + 1, drive):
		var d: Dictionary = _chain()[i]
		assert_true(float((d.get("reward", {}) as Dictionary).get("parts", 0.0)) > 0.0 or str(d["type"]) != "planet_pct", "%s pays Parts" % d["id"])
		if str(d["type"]) == "planet_pct":
			assert_gt(float(d["target"]), last, "%s climbs" % d["id"])
			last = float(d["target"])
			n += 1
	assert_gte(n, 3, "a mark every stretch, not one long wait")
	assert_almost_eq(last, 0.25, 0.0001)


func test_garden_goals_are_off_the_way_out() -> void:
	var b3: int = _index("base_3")
	var drive: int = _index("home_drive_5")
	for i: int in range(b3, drive + 1):
		var d: Dictionary = _chain()[i]
		var typ: String = str(d["type"])
		assert_ne(typ, "hex_level", "%s: growing goals are side goals" % d["id"])
		assert_false(str(d.get("key", "")) in ["plants_planted", "plants_bloomed", "seedling", "drip"], "%s: planting is a side goal" % d["id"])


func test_every_mission_on_the_way_out_has_a_reason() -> void:
	for id: String in ["pct_17", "pct_21", "pct_25"]:
		var d: Dictionary = _chain()[_index(id)]
		var why: String = Objectives.goal_reason(d)
		assert_ne(why, "")
		assert_lte(why.length(), 80, "%s: one short line" % id)


func test_parts_rewards_are_shown() -> void:
	var t: String = GoalsPanel.reward_text({"cubes": 15000, "parts": 40}, 1.0)
	assert_string_contains(t, "cubes")
	assert_string_contains(t.to_lower(), "parts")  # main line writes "+40 parts" (L10nFmt)
	assert_eq(GoalsPanel.reward_text({"parts": 0}, 1.0), "")


func test_planet_pct_off_the_globe_is_zero() -> void:
	assert_eq(Goals.planet_pct(null), 0.0)


func test_audit_reads_planet_pct_as_a_share() -> void:
	var closed: Dictionary = GoalAudit.closed_keys()
	assert_eq(GoalAudit.goal_problem({"id": "x", "type": "planet_pct", "target": 0.25}, null, closed), "")
	assert_ne(GoalAudit.goal_problem({"id": "x", "type": "planet_pct", "target": 25}, null, closed), "", "25 means 2500%: a share is 0..1")
	assert_ne(GoalAudit.goal_problem({"id": "x", "type": "planet_pct", "target": 0}, null, closed), "")


func test_planet_pct_has_a_picture() -> void:
	assert_eq(ObjectiveCard.icon_of({"id": "pct_17", "type": "planet_pct", "target": 0.17}), "map")
