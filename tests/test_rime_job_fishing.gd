extends GutTest
## The magnet fishing on Rime's Lantern Lake without the world (planet/planets/rime/jobs/fishing_rules.gd):
## every thing can be found in two to four tries by reading the float, and every line has its words.

const Rules := preload("res://planet/planets/rime/jobs/fishing_rules.gd")


func _step() -> Dictionary:
	for s: Dictionary in HubPlan.chain("rime", 3):
		if s["do"] == "job":
			return s
	return {}


func test_the_shipped_seed_and_others_are_fair() -> void:
	for seed_: int in [int(_step()["seed"])] + range(1, 25):
		var lies: Array[Vector2] = Rules.lay(seed_)
		assert_true(Rules.fair(lies), "seed %d" % seed_)
		assert_eq(lies, Rules.lay(seed_), "the same after a reload")
	var found: Array = []
	var lies_: Array[Vector2] = Rules.lay(int(_step()["seed"]))
	while found.size() < Rules.THINGS:
		var t: Vector2i = Rules.tries(lies_, found)
		gut.p("thing %d: %d tries, lies at %s" % [t.x, t.y, lies_[t.x]])
		found.append(t.x)


func test_what_holds_where() -> void:
	var lies: Array[Vector2] = Rules.lay(int(_step()["seed"]))
	for k: int in Rules.THINGS:
		var by: Array = range(Rules.HOLES.size()).filter(func(h: int) -> bool: return Rules.holds(h, lies[k]))
		assert_eq(by.size(), 2 if k == Rules.BETWEEN else 1, "holes that hold thing %d" % k)
		assert_false(by.has(Rules.START), "never at the hole the marker shows first")
	assert_true(Rules.holds(Rules.SHUT, lies[Rules.LAST]), "the last one under the frozen hole")


func test_rounds_with_a_saved_list_of_floats() -> void:
	assert_eq(Rules.waiting([]), [0] as Array[int])
	assert_eq(Rules.waiting([0.0, 1.0].map(func(v: float) -> int: return int(v))), [2, 3] as Array[int])
	assert_eq(Rules.waiting([0, 1, 3]), [2] as Array[int])
	assert_eq(Rules.waiting([0, 1, 2, 3]), [4] as Array[int])
	assert_eq(Rules.waiting([0, 1, 2, 3, 4]), [] as Array[int])


func test_the_nearer_the_harder_it_tugs() -> void:
	var at: Vector2 = Rules.HOLES[0]
	var last: float = 2.0
	for h: int in [1, 6, 3]:
		assert_lt(Rules.tug(h, at), last)
		last = Rules.tug(h, at)


func test_every_text_has_its_words() -> void:
	var s: Dictionary = _step()
	assert_eq((s["things"] as Array).size(), Rules.THINGS)
	assert_eq(int(s["count"]), Rules.THINGS)
	for id: String in ["rod", "read", "next", "pull", "shelf"]:
		assert_ne(str(s["texts"][id]["text"]), "")
	for id: String in ["take", "lower", "wind_in", "pull", "knock", "wind"]:
		assert_ne(str(s["words"][id]["prompt"]), "")
	var lines: Array = (s["things"] as Array) + (s["says"] as Dictionary).values()
	for l: Dictionary in lines:
		assert_lt(str(l["line"]).length(), 90, str(l["line"]))
