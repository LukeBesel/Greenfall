extends GutTest
## F015. Cubes and Parts traced together over the six Verdance yards
## (tools/fable/f015/scarcity.py on tools/verdance_pace.py). The analysis is
## a Python tool, like the pace model it reads. This runs it and holds its
## findings.

const TOOL := "tools/fable/f015/scarcity.py"

var _result: Dictionary


func before_all() -> void:
	var out: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://" + TOOL), "--json"], out, true)
	assert_eq(code, 0, "the tool runs: " + str(out).left(400))
	var parsed: Variant = JSON.parse_string(str(out[0])) if not out.is_empty() else null
	_result = parsed if parsed is Dictionary else {}


func test_the_tool_checks_itself() -> void:
	var out: Array = []
	var code := OS.execute("python3", [ProjectSettings.globalize_path("res://" + TOOL), "--check"], out, true)
	gut.p(str(out[0]).strip_edges())
	assert_eq(code, 0, "scarcity.py --check")


func test_parts_are_short_at_the_first_yard_and_cubes_at_the_last_three() -> void:
	assert_eq(_result.size(), 6, "six routes")
	for route: String in _result:
		var today: Dictionary = _result[route]["today"]
		var parts: Dictionary = today["parts_wait_by_yard"]
		var cash: Dictionary = today["cash_wait_by_yard"]
		assert_gt(float(parts["Landing Yard"]), 15.0, route + ": over a quarter of an hour on Parts alone at Landing Yard")
		assert_gt(float(parts["Landing Yard"]), 0.6 * float(today["parts_wait"]), route + ": most of the route's Parts wait")
		for yard: String in ["Signal Heights", "Fairground", "Stack Works"]:
			assert_lt(float(parts.get(yard, 0.0)), 2.0, "%s: no Parts wait at %s" % [route, yard])
		assert_gt(float(cash.get("Fairground", 0.0)), 10.0, route + ": cubes are the wait at Fairground")
		assert_gt(float(today["end_parts"]), 2500.0, route + ": thousands of Parts unspent at the drive")


func test_income_explodes_while_base_level_three_waits_on_parts() -> void:
	var seen := 0
	for route: String in ["low salvage", "hands off (30% active)", "crew first", "three per yard"]:
		for buy: Dictionary in _result[route]["today"]["starved"]:
			if buy["name"] != "Base level 3":
				continue
			seen += 1
			assert_eq(str(buy["yard"]), "Gantry Works")
			assert_gte(float(buy["parts_wait"]), 4.0, route + ": minutes on Parts alone")
			assert_gt(float(buy["wallet_cubes"]), 1.5 * float(buy["cubes"]), route + ": with half as much again as its 9,000 cubes in hand")
			assert_gt(float(buy["earned_meanwhile"]), 10000.0, route + ": over 10,000 cubes earned while waiting")
	assert_eq(seen, 4, "on four of six routes")
	var first: Array = (_result["direct"]["today"]["starved"] as Array).map(func(b: Dictionary) -> String: return b["name"])
	assert_has(first, "haulbug 1", "direct: the first driver waits on 40 Parts with 1,000 cubes in hand")
	assert_has(first, "Bridge", "and the bridge on 25")


func test_digging_with_the_detector_shortens_every_parts_wait() -> void:
	for route: String in _result:
		var today: Dictionary = _result[route]["today"]
		var scan: Dictionary = _result[route]["scanner"]
		assert_lt(float(scan["parts_wait"]), 0.75 * float(today["parts_wait"]), route + ": at least a quarter less waiting on Parts")
		assert_lte(float(scan["depart_min"]), float(today["depart_min"]), route + ": and never a later departure")
		assert_between(int(scan["digs"]), 1, 8, route + ": for a handful of digs")
	var hands_off: Dictionary = _result["hands off (30% active)"]
	assert_gt(float(hands_off["today"]["depart_min"]) - float(hands_off["scanner"]["depart_min"]), 10.0, "hands off: over ten minutes sooner")
	var direct: Dictionary = _result["direct"]
	assert_lt(float(direct["today"]["depart_min"]) - float(direct["scanner"]["depart_min"]), 5.0, "direct: under five, the cubes were the next wait anyway")
