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


# --- The job itself at its base, on the planet's bare ground --------------------------------------------

class Bare extends Node3D:
	var patch: Node3D
	var interactables: Interactables
	var field: Variant = null


class Jobs extends Node:
	var terrain: SphereTerrain
	var site: RimeHubSite
	var saved: Dictionary = {}
	var step: Dictionary

	func _state() -> Dictionary: return saved
	func _is_due() -> bool: return true
	func _is_done(k: int) -> bool: return (saved.get("done", []) as Array).any(func(v: Variant) -> bool: return int(v) == k)
	func _counted(text: String) -> String: return text % [(saved.get("done", []) as Array).size(), 4]
	func _base() -> RimeHubSite: return site
	func _pad() -> Vector3: return site.to_global(site.anchors()["rocket_pad"][0])
	func _foot() -> Vector3: return site.to_global(site.landmark_info()["pos"])
	func count_done(k: int) -> void:
		if not _is_done(k):
			saved["done"] = (saved.get("done", []) as Array) + [k]


var _w: Bare
var _j: Jobs


func _start() -> Node3D:
	_w = Bare.new()
	add_child_autofree(_w)
	_w.interactables = Interactables.new()
	_w.add_child(_w.interactables)
	_w.patch = Node3D.new()
	_w.add_child(_w.patch)
	_j = Jobs.new()
	_w.add_child(_j)
	_j.terrain = SphereTerrain.new(SphereGrid.for_freq(205), 4471)
	for s: Dictionary in HubPlan.chain("rime", 2):
		if s["do"] == "job":
			_j.step = s
	var holder := Node3D.new()
	_w.add_child(holder)
	var at: Vector3 = _j.terrain.ground(Vector3.UP)
	holder.global_transform = Transform3D(SphereGrid.frame(Vector3.UP), at)
	_j.site = RimeHubSite.place("hub_derrick", holder, 0, 0.0, {})
	return await _again()


func _again() -> Node3D:
	var game: Node3D = (load("res://planet/planets/rime/jobs/sledges.gd") as GDScript).new()
	_w.add_child(game)
	game.set_process(false)
	game.call("setup", _j, _w, _j.step)
	if not _j.saved.has("spots"):
		_j.saved["spots"] = await game.call("plan")
	await game.call("lay_out")
	return game


func _lumi_to(game: Node3D, x: float, z: float) -> void:
	_w.patch.global_position = game.call("_global", Vector2(x, z), 0.4)
	game.call("_process", 0.05)


func _run(game: Node3D, seconds: float) -> void:
	for i: int in int(seconds / 0.05):
		game.call("_process", 0.05)


## E where Lumi stands: what the prompt says, and whether it could be pressed.
func _press(says: String) -> void:
	var p: Vector3 = _w.patch.global_position
	assert_eq(_w.interactables.prompt(p), "E   " + says)
	_w.interactables.try_use(p)


func test_a_round_with_a_dropped_hook_and_lumi_in_the_way() -> void:
	var game: Node3D = await _start()
	_lumi_to(game, -1.9, -0.5)
	_press("take the hook")
	for z: int in range(0, 20):
		_lumi_to(game, -1.9, z)
	_lumi_to(game, -60, 20)  # off with the hook in hand: it slips
	assert_eq(_j.saved["hook"], "lying")
	var at: Array = _j.saved["at"]
	assert_lt(Vector2(at[0], at[1]).distance_to(Vector2(-1.9, 19)), 1.5, "it lies where he was")
	_j.saved = JSON.parse_string(JSON.stringify(_j.saved))
	game.free()
	game = await _again()
	_lumi_to(game, at[0], at[1])
	_press("pick up the hook")
	for i: int in 10:
		_lumi_to(game, -1.9 - i * 0.3, 19.0 + i * 0.7)
	_lumi_to(game, -4.4, 26.8)
	_press("hook the cable on")
	_press("tug the cable twice")
	_run(game, 4.0)
	assert_lt(float(game.get("_v")), 0.01, "it waits: he stands before its nose")
	var s: float = game.get("_s")
	_run(game, 3.0)
	assert_eq(float(game.get("_s")), s)
	assert_string_contains(str(game.call("focus")["text"]), "Step off its track")
	_lumi_to(game, 4, 20)
	var t: float = 0.0
	while not _j._is_done(0) and t < 20.0:
		_run(game, 0.5)
		t += 0.5
	gut.p("home after %.1f s" % t)
	assert_between(t, 5.0, 12.0)


func test_a_wrong_lead_holds_and_can_be_put_right() -> void:
	var game: Node3D = await _start()
	_j.saved["done"] = [0.0, 1.0]
	game.free()
	game = await _again()
	_lumi_to(game, -5.7, -0.5)
	_press("take the hook")
	var nose: Vector3 = (game.get("_at_nose") as Node3D).global_position
	_w.patch.global_position = nose
	game.call("_process", 0.05)
	_press("hook the cable on")
	for turn: int in 2:
		_w.patch.global_position = nose
		_press("tug the cable twice")
		_run(game, 4.0)
		assert_eq(int(_j.saved["tries"]), turn + 1)
		assert_false(_j._is_done(2))
	for p: int in 2:
		var tip: Dictionary = game.call("focus")
		assert_string_contains(tip["text"], "Lay the cable round this post")
		_w.patch.global_position = tip["pos"]
		_press("lay the cable round the post")
	_lumi_to(game, -11.2, 1.6)
	_press("pull the lever")
	var t: float = 0.0
	while not _j._is_done(2) and t < 30.0:
		_run(game, 0.5)
		t += 0.5
	gut.p("sledge 3 home after %.1f s" % t)
	assert_true(_j._is_done(2))
	assert_eq(_j.saved["hook"], "rest")
	assert_eq(_j.saved["ways"]["2"], [0, 2])


func test_a_base_that_was_done_long_ago() -> void:
	var game: Node3D = await _start()
	game.free()
	_j.saved = {"done": [0.0, 1.0, 2.0, 3.0]}
	game = await _again()
	assert_eq(game.call("focus"), {})
	for sledge: Node3D in game.get("_sledges"):
		assert_null(sledge.get_node_or_null("Crust"))
		assert_lt(absf(sledge.position.z), 0.5, "in the row at the dock")
