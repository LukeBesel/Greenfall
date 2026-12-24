extends GutTest
## The Cold Store's balance (planet/planets/rime/jobs/scales.gd): its weights are fair, its hints are true
## and its state survives a save. Played for real by --rime-jobs-at=9 and by the picture stage's --play.

const Scales := preload("res://planet/planets/rime/jobs/scales.gd")


static func _step() -> Dictionary:
	for s: Dictionary in HubPlan.chain("rime", 9):
		if s["do"] == "job":
			return s
	return {}


static func _used(at: Dictionary) -> Array:
	return at.keys().filter(func(id: String) -> bool: return int(at[id]) != Scales.RACK)


func test_every_crate_can_be_levelled_in_few_ways() -> void:
	var step: Dictionary = _step()
	assert_eq((step["orders"] as Array).size(), int(step["count"]))
	for o: Dictionary in step["orders"]:
		var all: int = Scales.answers(step["goods"], int(o["weight"]), true).size()
		assert_between(all, 1, 8, "%s: %d ways" % [o["name"], all])


func test_one_good_then_two_then_three_and_only_one_plain_way_each() -> void:
	var step: Dictionary = _step()
	for k: int in 3:
		var plain: Array[Dictionary] = Scales.answers(step["goods"], int(step["orders"][k]["weight"]), false)
		assert_eq(plain.size(), 1, str(step["orders"][k]["name"]))
		assert_eq(_used(plain[0]).size(), k + 1)
		assert_eq(Scales.short_answer(step["goods"], int(step["orders"][k]["weight"])), plain[0])


func test_the_fourth_needs_something_beside_the_crate() -> void:
	var step: Dictionary = _step()
	var crate: int = int(step["orders"][3]["weight"])
	assert_eq(Scales.answers(step["goods"], crate, false).size(), 0, "not without the trick")
	var short: Dictionary = Scales.short_answer(step["goods"], crate)
	assert_eq(_used(short).size(), 2)
	assert_true(Scales.RIGHT in short.values())
	for g: Dictionary in step["goods"]:
		assert_gt(int(g["weight"]), crate, "the card says it is lighter than anything on the rack")


func test_the_lean_tells_one_step_from_the_next_and_which_side() -> void:
	assert_eq(Scales.lean_for(0), 0.0)
	assert_lt(Scales.lean_for(-3), 0.0)
	for d: int in 60:
		assert_gt(Scales.lean_for(d + 1), Scales.lean_for(d))
	assert_gt(rad_to_deg(Scales.lean_for(1)) * Scales.NEEDLE, 6.0, "one step shows on the scale")
	assert_lt(Scales.lean_for(60) * Scales.Props.ARM, Scales.Props.PAN_Y - 0.2, "a full pan stays off the deck")


func test_the_hints_say_true_things() -> void:
	var goods: Array = _step()["goods"]
	var w: Callable = func(id: String) -> int: return Scales.weight_of(goods, id)
	assert_eq(w.call("flour") - w.call("tins"), 1, "only just")
	assert_gt(w.call("cheese"), w.call("flour"))
	assert_gt(w.call("herring"), w.call("cheese"))
	assert_gt(w.call("herring") + w.call("cheese"), 21)
	assert_lt(w.call("herring") + w.call("jars"), 21)
	assert_eq(w.call("cheese") - w.call("tins"), 2, "about one small box")


func test_hints_come_one_by_one_and_all_have_words() -> void:
	var step: Dictionary = _step()
	assert_lt(str(step["line"]).length(), 90)
	for o: Dictionary in step["orders"]:
		assert_eq((o["lines"] as Array).size(), (o["hint_after"] as Array).size())
		assert_eq(Scales.hints_for(o, 2), 0, "two tries are free")
		assert_eq(Scales.hints_for(o, 40), 3)
		assert_ne(str(o["text"]) % [1, 4], str(o["text"]))
		for line: String in o["lines"]:
			assert_lt(line.length(), 90, line)
	for g: Dictionary in step["goods"]:
		assert_ne(str(g["prompt"]), "")


func test_a_saved_state_with_floats_loads() -> void:
	var goods: Array = _step()["goods"]
	var saved: Variant = JSON.parse_string(JSON.stringify({"tins": Scales.LEFT, "jars": Scales.RIGHT, "gone": 2}))
	var at: Dictionary = Scales.places(goods, saved)
	assert_eq(at, {"jars": Scales.RIGHT, "tins": Scales.LEFT, "flour": 0, "cheese": 0, "herring": 0})
	assert_eq(Scales.difference(goods, at, 0), 5 - 8)
	assert_eq(Scales.places(goods, null).size(), goods.size())


func test_every_sledge_finds_its_door() -> void:
	for k: int in Scales.DOORS.size():
		var way: Curve3D = Scales._way_to(k)
		var end: Vector3 = way.sample_baked(way.get_baked_length())
		assert_almost_eq(end.x, Scales.DOORS[k], 0.05)
		assert_almost_eq(end.z, Scales.DOOR_Z, 0.05)
		for s: int in int(way.get_baked_length() * 5.0):
			assert_gt(way.sample_baked(s * 0.2).z, -15.1, "off the dock")
