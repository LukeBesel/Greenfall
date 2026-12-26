extends GutTest
## The odd finds of Anvil's bases (planet/planets/anvil/fun/finds.gd): who lies where and when, and
## that each fits its place on the rack. The walk in the real game: --fun-play=finds.

const Finds := preload("res://planet/planets/anvil/fun/finds.gd")
const Props := preload("res://planet/planets/anvil/fun/finds_props.gd")

var _before: Variant


func before_each() -> void:
	_before = GameState.flags.get(AnvilFun.FLAG)
	GameState.flags.erase(AnvilFun.FLAG)


func after_each() -> void:
	GameState.flags.erase(AnvilFun.FLAG)
	if _before != null:
		GameState.flags[AnvilFun.FLAG] = _before


func test_every_base_has_one_or_two_and_they_come_until_late() -> void:
	var at: Dictionary = {}
	var latest: float = 0.0
	var ids: Dictionary = {}
	for d: Dictionary in Finds.finds():
		ids[d["id"]] = true
		latest = maxf(latest, float(d.get("after", 0.0)))
		if int(d.get("shift", 0)) != 10:  # the last one waits at the first base
			at[int(d["site"])] = int(at.get(int(d["site"]), 0)) + 1
	assert_eq(ids.size(), 32)
	assert_eq(at.size(), 20)
	for site: int in at:
		assert_between(at[site], 1, 2, "site %d" % site)
	assert_between(latest, 0.8, 0.95)


func test_the_last_shift_find_waits_for_the_other_nine() -> void:
	var last: Dictionary = {}
	for d: Dictionary in Finds.finds():
		if int(d.get("shift", 0)) == 10:
			last = d
	if last.is_empty():
		fail_test("the tenth shift find is missing")
		return
	for d: Dictionary in Finds.finds():
		if d.has("shift") and d != last:
			assert_false(Finds.due(last, 1.0), "still waiting for %s" % d["id"])
			Finds.got().append(d["id"])
	assert_eq(Finds.shifts_found(), 9)
	assert_true(Finds.due(last, 0.0))
	Finds.got().append(last["id"])
	assert_false(Finds.due(last, 1.0), "found once")


func test_what_was_found_survives_a_save() -> void:
	Finds.got().append("hat")
	var saved: String = JSON.stringify(GameState.flags[AnvilFun.FLAG])
	GameState.flags[AnvilFun.FLAG] = JSON.parse_string(saved)
	assert_eq(Finds.got(), ["hat"])


func test_each_find_has_its_words_and_fits_its_place() -> void:
	for d: Dictionary in Finds.finds():
		var id: String = d["id"]
		assert_true(str(d["name"]) != "" and str(d["note"]) != "", id)
		var node: Node3D = Props.make(id, d.get("signs", []))
		var box: AABB = (node.get_child(0) as MeshInstance3D).mesh.get_aabb()
		assert_eq(node.get_child_count() - 1, (d.get("signs", []) as Array).size(), id + " shows all its words")
		assert_between(box.get_longest_axis_size(), 0.3, 1.3, id)
		assert_gt(box.position.y, -0.12, id + " stands on the ground")
		var on_rack: Vector3 = box.size * float(d["shelf"])
		assert_lt(on_rack.x, 1.0, id + " is narrow enough")
		assert_lt(box.end.y * float(d["shelf"]), 0.76, id + " is low enough")
		node.free()
