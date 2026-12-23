extends GutTest
## Melt Works' ice line (planet/planets/rime/jobs/belts.gd): its rules without the world.

const Rules := preload("res://planet/planets/rime/jobs/belts_rules.gd")
const Build := preload("res://planet/planets/rime/jobs/belts_build.gd")


func _step() -> Dictionary:
	for s: Dictionary in HubPlan.chain("rime", 4):
		if s["do"] == "job":
			return s
	return {}


func _table(turn: Array, feed: Array) -> Dictionary:
	return {"turn": turn, "feed": feed, "wait": [[], []]}


func test_the_loads_hold_as_many_blocks_as_the_card_counts() -> void:
	var step: Dictionary = _step()
	assert_eq(step["id"], "belts")
	var each: Dictionary = {"clear": 0, "blue": 0, "grey": 0}
	var last: int = 1
	for load_: Dictionary in step["loads"]:
		assert_true(int(load_["round"]) >= last, "rounds go up")
		last = int(load_["round"])
		assert_true((load_["ice"] as Array).size() <= Rules.HOLDS)
		for kind: String in load_["ice"]:
			each[kind] += 1
	assert_eq(each, {"clear": 3, "blue": 3, "grey": 3})
	assert_eq(int(step["count"]), 9)


func test_every_load_can_be_sorted_from_any_setting_without_a_wrong_one() -> void:
	for load_: Dictionary in _step()["loads"]:
		var round_: int = int(load_["round"])
		for bits: int in 8:
			var turn: Array = [bits & 1, (bits >> 1) & 1, (bits >> 2) & 1]
			if Rules.linked(round_):
				turn[2] = 1 - turn[0]
			var t: Dictionary = _table(turn, [[round_, (load_["ice"] as Array).duplicate()]])
			var way: Array = Rules.solve(t, round_)
			assert_false(way.is_empty(), "%s from %s" % [load_["ice"], turn])
			var sent: int = 0
			for act: Array in way:
				t = Rules.after(t, act, round_)
				sent += 1 if act[0] == "feed" else 0
			assert_eq(Rules.blocks(t), 0)
			assert_eq(sent, 1, "nothing had to come back")


func test_round_three_needs_the_rod_turned_while_the_grey_ice_waits() -> void:
	for first: int in 2:
		var way: Array = Rules.solve(_table([first, 0, 1 - first], [[3, ["grey"]]]), 3)
		var fed: int = way.find(["feed"])
		assert_eq(way.slice(fed), [["feed"], ["turn", 0], ["gate", 1]])


func test_the_rod_joins_two_points_only_in_round_three() -> void:
	assert_eq(Rules.turned([0, 0, 1], 0, 2), [1, 0, 1])
	assert_eq(Rules.turned([0, 0, 1], 0, 3), [1, 0, 0])
	assert_eq(Rules.turned([1, 0, 0], 2, 3), [0, 0, 1])
	assert_eq(Rules.turned([1, 0, 0], 1, 3), [1, 1, 0])


func test_a_wrong_block_comes_back_and_is_not_lost() -> void:
	var t: Dictionary = Rules.after(_table([0, 1, 0], [[1, ["clear"]], [1, ["blue"]]]), ["feed"], 1)
	assert_eq(t["feed"], [[1, ["clear"]], [1, ["blue"]]])
	assert_eq(Rules.next_act(t, 1), ["turn", 1])


func test_a_block_at_the_wrong_gate_is_still_solved() -> void:
	var t: Dictionary = {"turn": [1, 0, 0], "feed": [], "wait": [[], ["clear"]]}
	assert_eq(Rules.next_act(t, 3), ["gate", 1])


func test_what_is_left_after_some_are_in() -> void:
	var loads: Array = _step()["loads"]
	assert_eq(Rules.left_after(loads, 0).size(), loads.size())
	assert_eq(Rules.left_after(loads, 4)[0], [2, ["blue"]])
	assert_eq(Rules.left_after(loads, 9), [])


func test_a_saved_table_with_floats_loads() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(_table([1, 0, 0], [[3, ["grey"]]])))
	assert_eq(Rules.round_of(saved["feed"]), 3)
	assert_eq(Rules.next_act(saved, 3), ["feed"])
	assert_eq(Rules.turned(saved["turn"], 0, 3), [0, 0, 1])


func test_every_point_ends_at_the_hopper_the_rules_name() -> void:
	for line: int in 2:
		for way: int in 2:
			var turn: Array = [line, way, way]
			var end: Vector2 = (Build.LEAVES[line][way] as Array)[-1]
			assert_lt(end.distance_to(Build.HOPPERS[Rules.hopper(turn, line)]), 1.4)


func test_the_words_are_there_and_short() -> void:
	var step: Dictionary = _step()
	assert_eq((step["lines"] as Array).size(), 3)
	for line: String in step["lines"]:
		assert_lt(line.length(), 91, line)
	for part: String in ["text", "points", "rod", "gate", "lever", "wrong", "done"]:
		assert_true(step.has(part), part)
	for text: String in [step["text"], step["points"]["text"], step["points"]["hint"], step["gate"]["text"]]:
		assert_eq(text.count("%d"), 2, text)
