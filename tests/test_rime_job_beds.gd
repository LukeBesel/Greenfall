extends GutTest
## Glasshouse Ridge's own job (planet/planets/rime/jobs/beds.gd): the keeper's five beds. The diary's lines
## leave exactly one way to plant them, WREN helps after the third wrong bed, and a saved state comes back.

const Rules := preload("res://planet/planets/rime/jobs/beds_rules.gd")
const Build := preload("res://planet/planets/rime/jobs/beds_build.gd")
const Plants := preload("res://planet/planets/rime/jobs/beds_plants.gd")


static func _step() -> Dictionary:
	for s: Dictionary in HubPlan.chain("rime", 6):
		if s["do"] == "job":
			return s
	return {}


static func _fresh() -> Dictionary:
	var s: Dictionary = {}
	Rules.mend(s, 5)
	return s


func test_the_diary_leaves_exactly_one_way() -> void:
	var plants: Array = _step()["plants"]
	assert_eq(plants.size(), 5)
	assert_eq((_step()["beds"] as Array).size(), 5)
	assert_eq(Rules.ways(plants), [[0, 4, 2, 3, 1]], "cress gutter, strawberries pipe, sunflower lamp, beans deep, pine draught")


func test_the_three_firm_lines_are_needed() -> void:
	for k: int in [0, 2, 3]:  # the strawberries' and the pine's beds also follow from the other four
		var plants: Array = (_step()["plants"] as Array).duplicate(true)
		plants[k]["fits"] = range(5)
		assert_gt(Rules.ways(plants).size(), 1, "without the line about %s there would be more ways" % plants[k]["id"])


func test_the_diary_names_every_plant_and_what_the_rules_say() -> void:
	var body: String = _step()["diary"]["body"]
	for word: String in ["cress", "strawberries", "sunflower", "beans", "pine", "Lamp or pipe", "draught", "away from the pipe"]:
		assert_true(body.contains(word), word)


func test_planting_right_wrong_and_swapping() -> void:
	var right: Array = Rules.ways(_step()["plants"])[0]
	var s: Dictionary = _fresh()
	s["hand"] = Rules.next_in_coat(s, -1)
	assert_eq(s["hand"], 0)
	assert_eq(Rules.next_in_coat(s, 0), 1, "the coat offers the next one")
	assert_false(Rules.plant(s, 3, right))
	assert_eq([s["hand"], s["where"][0], s["wrong"]], [-1, 3, 1])
	assert_eq(Rules.in_bed(s, 3), 0)
	s["hand"] = 3
	assert_true(Rules.plant(s, 3, right), "the beans take the deep bed")
	assert_eq(s["hand"], 0, "and the cress comes back into the hand")
	assert_eq(s["where"][0], -1)
	assert_true(Rules.plant(s, 0, right))
	assert_eq(s["wrong"], 1)


func test_the_coat_goes_round_and_runs_out() -> void:
	var s: Dictionary = _fresh()
	s["where"] = [0, -1, 2, -1, -1]
	s["hand"] = 4
	assert_eq(Rules.next_in_coat(s, 4), 1)
	s["where"] = [0, 4, 2, 3, -1]
	assert_eq(Rules.next_in_coat(s, 4), -1, "only the one in hand is left")


func test_wren_helps_after_three_wrong_beds() -> void:
	var s: Dictionary = _fresh()
	var due: Array = []
	for n: int in range(1, 8):
		s["wrong"] = n
		if Rules.hint_due(s, 2):
			due.append(n)
	assert_eq(due, [3, 5, 7])
	s["told"] = [2]
	assert_false(Rules.hint_due(s, 2), "not twice for the same plant")
	assert_true(Rules.hint_due(s, 1))


func test_a_state_from_a_save_loads() -> void:
	var s: Dictionary = {"read": true, "hand": 2, "where": [3, -1, -1, -1, 1], "wrong": 3, "told": [0], "done": [4]}
	var back: Dictionary = JSON.parse_string(JSON.stringify(s))
	Rules.mend(back, 5)
	assert_eq(back["where"], [3, -1, -1, -1, 1])
	assert_eq(Rules.in_bed(back, 3), 0, "whole numbers are found again")
	assert_true((back["told"] as Array).has(0))
	assert_eq(typeof(back["hand"]), TYPE_INT)
	var none: Dictionary = {}
	Rules.mend(none, 5)
	assert_eq(none["where"], [-1, -1, -1, -1, -1])


func test_every_text_has_its_words() -> void:
	var st: Dictionary = _step()
	for p: Dictionary in st["plants"]:
		for key: String in ["prompt", "label", "text", "hint", "done"]:
			assert_ne(str(p.get(key, "")), "", "%s %s" % [p["id"], key])
		assert_ne(str(p["text"]) % [1, 5], str(p["text"]))
		assert_lt(str(p["hint"]).length(), 90, p["id"])
	for b: Dictionary in st["beds"]:
		assert_ne(str(b["prompt"]), "")
		assert_ne(str(b["text"]), "")
	for key: String in ["coat", "lift"]:
		assert_ne(str(st[key]["text"]) % [1, 5], str(st[key]["text"]))
		assert_ne(str(st[key]["prompt"]), "")
	for line: String in st["wren"]["lines"]:
		assert_lt(line.length(), 90)
	assert_eq((st["sign"]["lines"] as Array).size(), 3)


func test_every_plant_can_be_seen_and_is_light() -> void:
	for k: int in 5:
		for what: String in ["pot", "seedling", "grown"]:
			var mi: MeshInstance3D = Plants.instance(k, what)
			var tris: int = (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			gut.p("%s %s: %d triangles, %s" % [_step()["plants"][k]["id"], what, tris, mi.mesh.get_aabb().size])
			assert_between(tris, 100, 14000, "%d %s" % [k, what])
			assert_gt(mi.mesh.get_aabb().size.y, 0.12)
			if what == "grown":
				assert_lt(mi.mesh.get_aabb().size.x, 2.1, "it stays in front of its own bay")
			mi.free()


func test_the_beds_keep_clear_of_each_other() -> void:
	for k: int in 4:
		assert_gt(Build.BED_X[k + 1] - Build.BED_X[k], Build.SIZE.x + 0.5)
