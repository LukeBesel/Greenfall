extends GutTest
## Derrick Nine's sledges (planet/planets/rime/jobs/sledges.gd): the rules without the world.

const Lead := preload("res://planet/planets/rime/jobs/sledges_lead.gd")


func _waiting(k: int) -> Array:
	return range(k, 4)


func test_the_old_road_brings_every_sledge_home() -> void:
	for k: int in 4:
		var hit: Dictionary = Lead.in_the_way(k, Lead.ROADS[k], _waiting(k))
		assert_eq(hit, {}, "sledge %d comes home by its old road" % (k + 1))
		var way: PackedVector2Array = Lead.path(k, Lead.ROADS[k])
		assert_almost_eq(way[-1].x, Lead.BAYS[k], 0.01)
		assert_almost_eq(Lead.at_s(way, Lead.start_s(k)).distance_to(Lead.SLEDGES[k]), 0.0, 0.6)
		gut.p("sledge %d: %.0f m" % [k + 1, way.size() * Lead.STEP])


func test_only_the_first_comes_straight() -> void:
	for k: int in 4:
		assert_eq(Lead.in_the_way(k, [], _waiting(k)).is_empty(), k == 0, "straight line of sledge %d" % (k + 1))


func test_the_third_needs_both_posts() -> void:
	for lead: Array in [[0], [1], [2]]:
		assert_false(Lead.in_the_way(2, lead, _waiting(2)).is_empty(), "one post %s is not enough" % [lead])


func test_order_and_floats_do_not_matter() -> void:
	assert_eq(Lead.path(2, [2, 0]), Lead.path(2, [0.0, 2.0]))
	assert_eq(Lead.in_order(JSON.parse_string("[2, 0, 0]")), [0, 2])


func test_hints_lead_to_the_road() -> void:
	for k: int in 4:
		for start: Array in [[], [0], [1], [2], [0, 1, 2]]:
			var lead: Array = start.duplicate()
			for turn: int in 8:
				var tip: Array = Lead.next_post(k, lead)
				if tip.is_empty():
					break
				if tip[1]:
					lead.append(tip[0])
				else:
					lead.erase(tip[0])
			assert_eq(Lead.in_order(lead), Lead.ROADS[k], "hints from %s" % [start])


func test_no_thing_stands_in_another() -> void:
	for p: Vector2 in Lead.POSTS:
		for r: Vector3 in Lead.RIDGES:
			assert_gt(p.distance_to(Vector2(r.x, r.y)), r.z + 1.8, "room to walk round the post at %s" % p)
		for s: Vector2 in Lead.SLEDGES:
			assert_gt(p.distance_to(s), 5.0)
	for i: int in 4:
		for r: Vector3 in Lead.RIDGES:
			assert_gt(Lead.SLEDGES[i].distance_to(Vector2(r.x, r.y)), r.z + Lead.HALF + 1.5, "room round sledge %d" % (i + 1))


func test_every_text_is_there() -> void:
	var step: Dictionary = {}
	for s: Dictionary in HubPlan.chain("rime", 2):
		if s["do"] == "job":
			step = s
	assert_eq(step["id"], "sledges")
	assert_eq(int(step["count"]), 4)
	assert_eq((step["caption"] as Array).size(), 10)
	assert_eq((step["prompt"] as Array).size(), 10)
	assert_eq((step["hint"] as Array).size(), 5)
	assert_eq((step["lines"] as Array).size(), 3)
	for key: String in ["caption", "prompt", "hint", "lines"]:
		for t: String in step[key]:
			assert_ne(t, "")
			assert_lt(t.length(), 90, t)
			assert_false(t.contains(" - ") or t.contains("—"), t)
