extends GutTest
## Ochre's odd finds (planet/planets/ochre/fun/ochre_fun_finds.gd): every row has a model and a text, the
## eight that do something do it once and leave nothing behind, series close, jokes keep their order.

const Finds: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_finds.gd")


func _ids() -> Array:
	return Finds.rows().map(func(r: Dictionary) -> String: return r["id"])


func _nodes_in(n: Node) -> int:
	return n.find_children("*", "", true, false).size()


func test_every_row_is_whole() -> void:
	var ids: Array = _ids()
	assert_eq(ids.size(), 24)
	var series: Array = Finds.data()["series"].map(func(s: Dictionary) -> String: return s["id"])
	var seen: Dictionary = {}
	for r: Dictionary in Finds.rows():
		var id: String = r["id"]
		assert_false(seen.has(id), id + " is there once")
		seen[id] = true
		for key: String in ["name", "line", "lumi", "juno"]:
			if r.has(key) or key in ["name", "line"]:
				var text: String = str(r.get(key, ""))
				assert_true(text.length() > 2 and text.length() < 130, "%s %s: a short text" % [id, key])
				assert_false(text.contains("\u2014") or text.contains("!"), "%s %s: calm" % [id, key])
		assert_false(r.has("lumi") and r.has("juno"), id + ": one reaction")
		assert_between(float(r["min_share"]), 0.0, 1.0)
		assert_has(["common", "uncommon", "rare"], r["rarity"])
		assert_true(r["where"] in ["any", "haul road"] if r["where"] is String else int(r["where"]) in range(8), id + " where")
		assert_true(not r.has("series") or series.has(r["series"]), id + " series")
		assert_true(not r.has("after") or seen.has(r["after"]), id + ": what it follows stands before it")


func test_every_row_has_a_small_model() -> void:
	for id: String in _ids():
		var n: Node3D = add_child_autofree(Finds.model(id))
		var box := AABB()
		var tris: int = 0
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = n.global_transform.affine_inverse() * m.global_transform * m.mesh.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
			for s: int in m.mesh.get_surface_count():
				@warning_ignore("integer_division")
				tris += (m.mesh as ArrayMesh).surface_get_array_index_len(s) / 3
		assert_between(box.get_longest_axis_size(), 0.35, 1.5, id + " size")
		assert_between(box.position.y, -0.2, 0.06, id + " stands on the ground")
		assert_lt(tris, 9000, "%s has %d triangles" % [id, tris])
	assert_eq(_nodes_in(autofree(Finds.model("nothing_like_that"))), 0)


func test_acts_run_once_and_leave_nothing() -> void:
	var acting: int = 0
	for r: Dictionary in Finds.rows():
		var id: String = r["id"]
		var n: Node3D = Finds.model(id)
		assert_null(Finds.act(id, n), id + ": nothing before it is in the world")
		add_child(n)
		n.position = Vector3(3, 1, 2)
		var before: int = _nodes_in(n)
		var parts: Array = n.find_children("*", "Node3D", true, false)
		var was: Array = parts.map(func(p: Node3D) -> Transform3D: return p.transform)
		var t: Tween = Finds.act(id, n)
		assert_eq(t != null, r.has("act"), id + " does something if its row says so")
		if t != null:
			acting += 1
			t.custom_step(60.0)
			assert_false(t.is_running(), id + " comes to rest")
			assert_eq(_nodes_in(n), before, id + " leaves nothing behind")
			assert_eq(n.position, Vector3(3, 1, 2), id + ": its place is the system's")
			assert_null(Finds.act(id, n), id + " only once")
			var now: Array = parts.map(func(p: Node3D) -> Transform3D: return p.transform)
			if not id in ["swivel_chair", "alarm_clock"]:  # they end as they began
				assert_ne(now, was, id + " has moved")
			for p: Node3D in parts:
				assert_true(p.global_transform.is_finite(), id)
		n.free()
	assert_eq(acting, 8)


func test_freed_in_the_middle() -> void:
	for id: String in ["teeth", "card_house"]:
		var n: Node3D = Finds.model(id)
		add_child(n)
		var t: Tween = Finds.act(id, n)
		t.custom_step(1.0)
		n.free()
		await wait_physics_frames(3)
		assert_false(t.is_valid(), id + ": its tween went with it")


func test_the_board_shows_its_one() -> void:
	var n: Node3D = add_child_autofree(Finds.model("zero_days"))
	Finds.act("zero_days", n).custom_step(60.0)
	var card: Node3D = n.get_node("Card") as Node3D
	assert_lt((card.transform * Vector3(0, -0.29, 0.05)).z, -0.03, "the 0 hangs behind the board")


func test_where_and_when() -> void:
	var manual: Dictionary = Finds.row("safety_manual")
	assert_true(Finds.may_turn_up(manual, [], 0.0, 1, false))
	assert_false(Finds.may_turn_up(manual, [], 0.0, 2, true), "another base")
	assert_false(Finds.may_turn_up(manual, ["safety_manual"], 0.5, 1, false), "found already")
	var tape: Dictionary = Finds.row("tape_roll")
	assert_true(Finds.may_turn_up(tape, [], 0.0, -1, true))
	assert_false(Finds.may_turn_up(tape, [], 0.0, 0, false), "off the road")
	assert_false(Finds.may_turn_up(Finds.row("card_house"), [], 0.01, -1, false), "too early")
	assert_false(Finds.may_turn_up(Finds.row("glove_left_2"), [], 0.5, -1, false), "another needs a first")
	assert_true(Finds.may_turn_up(Finds.row("glove_left_2"), ["glove_left"], 0.5, -1, false))


## Whatever turns up first, every find can be reached.
func test_all_can_be_found() -> void:
	var found: Array = []
	for lap: int in 24:
		for r: Dictionary in Finds.rows():
			for site: int in 8:
				if Finds.may_turn_up(r, found, 0.15, site, true):
					found.append(r["id"])
	assert_eq(found.size(), 24, "all by 15% clean")


func test_series_close_on_the_last() -> void:
	for s: Dictionary in Finds.data()["series"]:
		var its: Array = Finds.rows().filter(func(r: Dictionary) -> bool: return r.get("series") == s["id"])
		assert_gt(its.size(), 2)
		var found: Array = []
		for r: Dictionary in its:
			assert_false(Finds.reaction(r, found).has("done"), "%s is not over yet" % s["id"])
			found.append(r["id"])
		assert_eq(Finds.reaction(its[-1], found), {"done": s["done"]})
	assert_eq(Finds.reaction(Finds.row("pet_rock"), ["pet_rock"]), {})


## The texts are listed for translation once tools/extract_strings.py has the rule for this file.
func test_extractor_knows_the_file() -> void:
	var tool_: String = FileAccess.get_file_as_string("res://tools/extract_strings.py")
	if not tool_.contains("\"odd_finds.json\""):
		pending("tools/extract_strings.py needs: \"odd_finds.json\": {\"keys\": COMMON_KEYS | {\"line\", \"lumi\", \"juno\", \"done\"}}")
		return
	for key: String in ["line", "lumi", "juno", "done"]:
		assert_string_contains(tool_.get_slice("\"odd_finds.json\"", 1).get_slice("\n", 0), "\"%s\"" % key)
