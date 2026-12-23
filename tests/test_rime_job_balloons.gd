extends GutTest
## Weather Hut's balloons (planet/planets/rime/jobs/balloons.gd) without the world.

const Rules := preload("res://planet/planets/rime/jobs/balloons_rules.gd")
const SITE: int = 14

var _step: Dictionary


func before_all() -> void:
	for s: Dictionary in HubPlan.chain("rime", SITE):
		if s["do"] == "job":
			_step = s


func test_the_balloon_waits_for_lumi() -> void:
	assert_eq(Rules.pace(float(_step["follow_m"]), _step), 0.0, "stands still when he is far behind")
	assert_eq(Rules.pace(300.0, _step), 0.0)
	assert_gt(Rules.pace(float(_step["lead_m"]) - 1.0, _step), 3.0, "goes on when he is near")
	assert_gt(Rules.pace(0.0, _step), Rules.pace(12.0, _step), "hurries off when he is right under it")
	assert_lt(Rules.pace(10.0, _step), 4.6, "never faster than he walks at its usual distance")


func test_each_flight_has_its_steps_and_only_the_first_stops_for_the_wind() -> void:
	var flights: Array = _step["flights"]
	assert_eq(flights.size(), int(_step["count"]))
	for k: int in flights.size():
		var stage: String = "fill"
		var seen: Array[String] = []
		for i: int in 10:
			seen.append(stage)
			if stage == "read":
				break
			stage = Rules.next_stage(stage, flights[k])
		assert_eq(seen.back(), "read")
		assert_eq("wind" in seen, k == 0)
		assert_true("fly" in seen)


func test_the_stops_come_in_order_and_inside_the_flight() -> void:
	var kinds: Array = []
	for f: Dictionary in _step["flights"]:
		var last: float = 0.1
		for stop: Array in Rules.stops(f):
			assert_gt(float(stop[0]), last)
			assert_lt(float(stop[0]), 0.92)
			last = float(stop[0])
			kinds.append(stop[1])
	assert_eq(kinds, ["snag", "coil", "look"])


func test_walking_round_the_pole_frees_the_ribbon_and_the_wrong_way_only_winds_a_little() -> void:
	var most: float = float(_step["unwind_turns"])
	var coil: Dictionary = {"left": most, "wrong": 0.0}
	for i: int in 400:
		Rules.walk_round(coil, -0.1, most)
	assert_almost_eq(float(coil["left"]), most + 0.35, 0.001, "never more than a third of a turn on top")
	assert_gt(float(coil["wrong"]), 0.7, "the hint is due")
	var steps: int = 0
	while float(coil["left"]) > 0.0 and steps < 1000:
		Rules.walk_round(coil, 0.1, most)
		steps += 1
	assert_lt(steps, 110, "less than two times round")


func test_a_smooth_way_keeps_its_ends_and_has_no_gaps() -> void:
	var line: PackedVector3Array = Rules.smooth(PackedVector3Array([Vector3.ZERO, Vector3(12, 0, 4), Vector3(20, 1, 20), Vector3(8, 0, 34)]), 2.0)
	assert_eq(line[0], Vector3.ZERO)
	assert_eq(line[line.size() - 1], Vector3(8, 0, 34))
	for i: int in line.size() - 1:
		assert_lt(line[i].distance_to(line[i + 1]), 4.0)
	assert_gt(Rules.length_of(line), 40.0)


func test_every_text_has_its_words() -> void:
	for id: String in ["fill", "swell", "box", "tie", "wind", "go", "fly", "snag", "coil", "look", "fall", "read"]:
		assert_ne(str(_step["acts"][id].get("text", "")), "", id)
	for id: String in ["fill", "box", "tie", "wind", "go", "snag", "look", "read"]:
		assert_ne(str(_step["acts"][id].get("prompt", "")), "", id)
	assert_ne(str(_step["acts"]["coil"]["hint"]), "")
	assert_eq(str(_step["acts"]["fill"]["text"]).count("%d"), 2)
	for f: Dictionary in _step["flights"]:
		assert_eq((f["lines"] as Array).size(), 3)
		for l: String in f["lines"]:
			assert_lt(l.length(), 90, l)
		assert_ne(str(f["title"]), "")
		assert_gt(str(f["body"]).length(), 60)


func test_a_saved_state_reads_back() -> void:
	var state: Dictionary = JSON.parse_string(JSON.stringify({"flight": 1, "stage": "fly", "s": 41.5, "stops": 1, "done": [0]}))
	assert_eq(int(state["stops"]), 1)
	assert_eq(str(Rules.stops(_step["flights"][int(state["flight"])])[int(state["stops"])][1]), "coil")
