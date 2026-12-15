extends GutTest
## [missions] Verdance to 15% takes about 3.5-5 hours, with a clear
## next goal the whole way. Past the sixth base the card runs Verdance's own missions (the HUD's
## planet %, Mk II crews) up to "Clean Verdance to 15%", then the drive. Garden goals stay
## off the way out, and every reward the card names is one the player can see.


func _chain() -> Array:
	return Economy.read_json("res://data/goals.json").get("goals", [])


func _index(id: String) -> int:
	var ch: Array = _chain()
	for i: int in ch.size():
		if str(ch[i]["id"]) == id:
			return i
	return -1


func test_verdance_milestone_matches_the_drive_and_map() -> void:
	var q: int = _index("pct_25")
	assert_gt(q, -1)
	assert_eq(_index("home_drive_5"), q + 1, "the drive follows the final milestone")
	var d: Dictionary = _chain()[q]
	assert_eq(str(d["type"]), "planet_pct")
	# IDs are persisted in profiles. Retain those identifiers when balancing new thresholds.
	assert_almost_eq(float(d["target"]), Homeward.leave_pct(0), 0.0001)
	assert_almost_eq(float(Homeward.drive_def(5)["requires_planet_pct"][1]), Homeward.leave_pct(0), 0.0001)
	for id: String in ["pct_17", "pct_21", "pct_25"]:
		var goal: Dictionary = _chain()[_index(id)]
		assert_string_contains(str(goal.text), "%d%%" % roundi(float(goal.target) * 100.0))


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
	assert_almost_eq(last, 0.15, 0.0001)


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


func test_survey_goal_counts_the_actual_land_target_and_keeps_compact_percentages() -> void:
	var before := Vector2i(1313, 8757)
	assert_eq(Objectives.survey_progress(before, 0.15, false)[1], "14.99% / 15%")
	assert_eq(Objectives.survey_progress(before, 0.15, true)[1], "14.99%  ·  1313 / 1314")
	assert_eq(Objectives.survey_progress(Vector2i(1314, 8757), 0.15, true), [1.0, "15.00%  ·  1314 / 1314"])
	assert_eq(Objectives.survey_progress(Vector2i(236, 8757), 0.15, true)[1], "2.69%  ·  236 / 1314")
	assert_eq(Objectives.survey_progress(Vector2i(12, 50), 0.25, true)[1], "24.00%  ·  12 / 13")
	assert_eq(Objectives.survey_progress(Vector2i.ZERO, 0.25, true)[1], "0.00% / 25%")


class SurveyPanel extends Control:
	var expanded := false


func test_survey_card_ticks_per_hex_while_optional_work_changes() -> void:
	var panel := SurveyPanel.new()
	add_child_autofree(panel)
	var card := ObjectiveCard.new()
	panel.add_child(card)
	card.set_process(false)
	var o: Objectives = autofree(Objectives.new())
	o.revealed = true
	o.chain = [_chain()[_index("pct_25")]]
	o.chain[0]["_launch_work"] = {"price": {"cubes": 1e15}}
	o.situation = "Sell a bale."
	o.situation_kind = "bale"
	o._survey_at = Time.get_ticks_msec() + 60000  # Pin the supplied counts while fonts load.
	o._survey_counts = Vector2i(437, 8726)
	card.bind(o)
	card._process(0.1)
	assert_eq(card._bank_slots, 0, "below 13% an older final goal keeps the continuous bar")
	assert_true(card._chips.visible)
	assert_true(card._bar.visible)
	assert_true(card._hint_pic.visible)
	assert_eq(card._count.text, "5.00% / 15%")
	var width := card._count.custom_minimum_size.x
	o.chain[0].erase("_launch_work")
	o.situation = ""
	o.situation_kind = ""
	o._survey_counts.x += 1
	card._process(0.1)
	assert_false(card._chips.visible)
	assert_true(card._hint_row.visible and card._hint_pic.visible, "the icon stays with the held line")
	assert_true(card._bar.visible)
	assert_eq(card._count.text, "5.01% / 15%")
	o._survey_counts.x = 873
	card._process(ObjectiveCard.HINT_HOLD_S + 2.0)
	assert_false(card._hint_row.visible)
	assert_eq(card._count.text, "10.00% / 15%")
	assert_eq(card._count.get_combined_minimum_size().x, width)
	panel.expanded = true
	card._process(0.1)
	assert_eq(card._count.text, "10.00%  ·  873 / 1309")
	assert_lte(card.get_combined_minimum_size().x, ObjectiveCard.W)


func test_first_survey_keeps_earned_points_and_fits_the_expanded_count() -> void:
	var panel := SurveyPanel.new()
	add_child_autofree(panel)
	var card := ObjectiveCard.new()
	panel.add_child(card)
	card.set_process(false)
	var o: Objectives = autofree(Objectives.new())
	o.revealed = true
	o.chain = [_chain()[_index("pct_17")]]
	o._survey_at = Time.get_ticks_msec() + 60000
	o._survey_counts = Vector2i(416, 8726)  # Continue at the sixth repair.
	card.bind(o)
	card._process(0.1)
	assert_eq(card._count.text, "4.76% / 10%")
	assert_eq(card._bank_slots, 10)
	assert_eq(card._bank_done, 4)
	assert_almost_eq(card._bank_work, 66.0 / 87.0, 0.000001)
	assert_eq(card._segment_gap(102.0), 2.0)
	panel.expanded = true
	o.chain[0]["_launch_work"] = {"price": {"cubes": 1e15}}
	o._survey_counts.x = 701
	card._process(0.1)
	assert_eq(card._count.text, "8.03%  ·  701 / 873")
	assert_true(card._bar.visible and card._chips.visible)
	assert_eq(card._bank_done, 8)
	assert_almost_eq(card._bank_work, 2.0 / 87.0, 0.000001)
	assert_eq(card._segment_gap(48.0), 1.0)
	assert_eq(card._segment_gap(39.0), 0.0, "use a continuous bar if the count needs more space")
	assert_lte(card.get_combined_minimum_size().x, ObjectiveCard.W)
	o.chain[0].erase("_launch_work")
	var marks := [88, 175, 262, 350, 437, 524, 611, 699, 786, 873]
	for i: int in marks.size():
		o._survey_counts.x = marks[i] - 1
		card._process(0.1)
		assert_eq(card._bank_done, i, "one hex short of %d%%" % (i + 1))
		assert_lt(card._bank_work, 1.0)
		o._survey_counts.x += 1
		card._process(0.1)
		assert_eq(card._bank_done, i + 1)
		assert_eq(card._bank_work, 0.0)
	o.chain[0].target = 0.17
	card._process(0.1)
	assert_eq(card._bank_slots, 0, "an old target cannot fill the ten-point track")


func test_departure_segments_follow_whole_points_and_every_block_between_them() -> void:
	var panel := SurveyPanel.new()
	add_child_autofree(panel)
	var card := ObjectiveCard.new()
	panel.add_child(card)
	card.set_process(false)
	var o: Objectives = autofree(Objectives.new())
	o.revealed = true
	o.chain = [_chain()[_index("pct_21")], _chain()[_index("pct_25")]]
	o._survey_at = Time.get_ticks_msec() + 60000
	o._survey_counts = Vector2i(875, 8726)
	card.bind(o)
	card._process(0.1)
	assert_eq(card._count.text, "10.02% / 13%")
	assert_almost_eq(card._bank_work, 2.0 / 87.0, 0.000001, "Continue keeps both clears past 10%")
	# First block at each whole percentage on this survey. Some segments
	# take 87 blocks, others take 88.
	var marks := [873, 960, 1048, 1135, 1222, 1309]
	for i: int in 5:
		o.step = 0 if i < 3 else 1
		var first: int = marks[i]
		var last: int = marks[i + 1]
		var done := i if i < 3 else i - 3
		o._survey_counts.x = first
		card.refresh(false)
		card._process(0.1)
		assert_eq(card._bank_slots, 3 if i < 3 else 2)
		assert_eq(card._bank_done, done)
		assert_eq(card._bank_work, 0.0)
		o.chain[o.step]["_launch_work"] = {"price": {"cubes": 1e15}}
		o._survey_counts.x += 1
		card._process(0.1)
		assert_true(card._bar.visible and card._chips.visible)
		assert_almost_eq(card._bank_work, 1.0 / (last - first), 0.000001)
		o.chain[o.step].erase("_launch_work")
		o._survey_counts.x = last - 1
		card._process(0.1)
		assert_eq(card._bank_done, done, "one hex short of %d%%" % (11 + i))
		assert_lt(card._bank_work, 1.0)
		o._survey_counts.x = last
		card._process(0.1)
		assert_eq(card._bank_done, done + 1)
		assert_eq(card._bank_work, 0.0)
	panel.expanded = true
	card._process(0.1)
	assert_eq(card._count.text, "15.00%  ·  1309 / 1309")
	assert_eq(card._bank_done, 2)


func test_survey_outline_uses_the_same_cells_as_the_target() -> void:
	var sm: SiteManager = autofree(SiteManager.new())
	sm.cells = SphereCells.new(5)
	sm.cells.set_junk(0, 0.0)
	sm.cells.set_state(2, 5)
	sm.cells.flags[3] = SphereCells.F_HUB
	sm._region_of = {0: 0, 1: 1, 2: 1, 3: 0}
	sm.built = PackedByteArray([1, 0])
	var o: Objectives = autofree(Objectives.new())
	o._survey = sm
	o._survey_all = sm.all_regions_count()
	assert_eq(sm.planet_counts(), Vector2i(1, 2))
	assert_true(o._bank_allows(1), "unbuilt base still contributes")
	assert_false(o._bank_allows(2), "water")
	assert_false(o._bank_allows(3), "base floor")
	assert_false(o._bank_allows(4), "land outside all regions is saleable but does not advance the mark")
	o._set_survey({"type": "stat"})
	assert_true(o._bank_allows(4), "normal cleanup still points to any land")


func test_audit_reads_planet_pct_as_a_share() -> void:
	var closed: Dictionary = GoalAudit.closed_keys()
	assert_eq(GoalAudit.goal_problem({"id": "x", "type": "planet_pct", "target": 0.25}, null, closed), "")
	assert_ne(GoalAudit.goal_problem({"id": "x", "type": "planet_pct", "target": 25}, null, closed), "", "25 means 2500%: a share is 0..1")
	assert_ne(GoalAudit.goal_problem({"id": "x", "type": "planet_pct", "target": 0}, null, closed), "")


func test_planet_pct_has_a_picture() -> void:
	assert_eq(ObjectiveCard.icon_of({"id": "pct_17", "type": "planet_pct", "target": 0.17}), "map")
