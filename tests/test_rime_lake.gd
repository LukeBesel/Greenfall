extends GutTest
## "What a lake sounds like" (planet/planets/rime/tales/lake.gd): the lines on the ice, how they are cut,
## the skates on Lumi's motor, and what a save keeps. The whole chapter is played by
## tools/rime_tale_preview.gd (--rime-tale=lake).

const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const Lake := preload("res://planet/planets/rime/tales/lake.gd")
const Lines := preload("res://planet/planets/rime/tales/lake_lines.gd")
const Skates := preload("res://planet/planets/rime/tales/lake_skates.gd")
const DT: float = 1.0 / 60.0

class Stick extends InputSource:
	var world_space: bool = true
	var v := Vector3.ZERO
	func get_world_move(_cam_yaw: float) -> Vector3:
		return v


var lake: Node3D
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	lake = _open({})


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _open(state: Dictionary) -> Node3D:
	var n: Node3D = Lake.new()
	n.state = state
	n.set_process(false)
	add_child_autofree(n)
	n.set_process(false)
	n.trail = "lake"
	n.keep()
	n._wake()
	return n


func _at(id: String) -> void:
	for s: String in Lake.STEPS:
		if s == id:
			break
		GameState.stats[s] = Lake.target_of(s)
	if Lake.STEPS.find(id) > Lake.STEPS.find("rime_lake_4"):
		lake.state["round"] = 3
	lake._catch_up()


## Lumi glides along points of a line at a speed.
func _skate(pts: PackedVector2Array, speed: float = 7.0, ice: String = "") -> void:
	var id: String = ice if ice != "" else str(Lake.ICE_OF[lake._now()])
	for i: int in range(1, pts.size()):
		lake.glide(id, pts[i - 1], pts[i], speed, pts[i - 1].distance_to(pts[i]) / maxf(speed, 0.1))


func _back(pts: PackedVector2Array) -> PackedVector2Array:
	var r: PackedVector2Array = pts.duplicate()
	r.reverse()
	return r


# --- The lines on the ice -----------------------------------------------------------------------------

func _all_lines() -> Dictionary:
	var out: Dictionary = {}
	for id: String in Lake.LINE_STEPS:
		var ls: Array = Lines.lines_of(id, Lake.ICE_OF[id])
		for k: int in ls.size():
			out["%s:%d" % [id, k]] = ls[k]
	for r: int in 3:
		var ls: Array = Lines.lines_of("read_%d" % (r + 1), "old")
		for k: int in ls.size():
			out["read_%d:%d" % [r + 1, k]] = ls[k]
	return out


func test_the_lines_lie_on_the_ice_and_bend_no_sharper_than_he_glides() -> void:
	var lines: Dictionary = _all_lines()
	var tight: float = Skates.TOP * Skates.TOP / Skates.EDGE
	for key: String in lines:
		var l: Lines.Line = lines[key]
		assert_between(l.length(), 38.0, 210.0, "%s is a line worth skating" % key)
		var sharp: float = INF
		for i: int in l.points.size():
			assert_lt(l.points[i].length(), 34.0 - 4.0, "%s stays off the bank" % key)
			if i >= 4 and i < l.points.size() - 4:
				var turn: float = absf((l.points[i] - l.points[i - 4]).angle_to(l.points[i + 4] - l.points[i]))
				sharp = minf(sharp, l.points[i].distance_to(l.points[i + 4]) / maxf(turn, 0.0001))
		assert_gt(sharp, tight * 0.98, "%s bends with %.1f m at the tightest" % [key, sharp])


func test_only_the_right_line_of_a_round_is_dark_all_the_way() -> void:
	var lines: Dictionary = _all_lines()
	for key: String in lines:
		var l: Lines.Line = lines[key]
		var white: int = l.dead.count(1)
		if key.begins_with("read_") and int(key.get_slice(":", 1)) != int(Lines.data()["rounds"][int(key.get_slice(":", 0)) - 1]["right"]):
			assert_gt(white * Lines.STEP_M, 3.0, "%s runs into white ice one can see" % key)
			assert_gt(l.dead.find(1) * Lines.STEP_M, 2.5, "%s starts on dark ice" % key)
		else:
			assert_eq(white, 0, "%s is dark all the way" % key)
			for p: Vector2 in l.points:
				assert_gt(Lines.to_white(Lake.ice_of_line(key), p), 0.9, "%s passes white ice with room to spare" % key)


func test_what_stands_on_the_ice_is_off_every_line() -> void:
	var lines: Dictionary = _all_lines()
	for id: String in ["cut", "old", "big"]:
		var d: Dictionary = Lines.data()["ices"][id]
		for h: Array in d["heaps"]:
			assert_lt(Lines.to_white(id, Vector2(h[0], h[1])), -float(h[2]) * 0.5, "a heap lies on white ice")
		for r: Array in d["ridges"]:
			for p: Array in r:
				assert_lt(Lines.to_white(id, Vector2(p[0], p[1])), 0.0, "a ridge lies on white ice")
	for g: Array in Lines.data()["gates"]:
		for side: float in [-1.0, 1.0]:
			var pole: Vector2 = Vector2(g[0], g[1]) + Vector2(0, side * Lake.POLE_OUT).rotated(deg_to_rad(float(g[2])))
			assert_gt(Lines.to_white("cut", pole), 0.0)
			for key: String in lines:
				if Lake.ice_of_line(key) == "cut":
					assert_lt((lines[key] as Lines.Line).at(pole, Vector2.ZERO, 1.2), 0, "a pole stands clear of %s" % key)


func test_every_hole_can_be_reached_over_dark_ice() -> void:
	for round_: Array in Lines.data()["holes"]:
		assert_between(round_.size(), 4, 5)
		for a: Array in round_:
			assert_gt(Lines.to_white("big", Vector2(a[0], a[1])), 1.2, "a hole is in dark ice")
			for b: Array in round_:
				var from := Vector2(a[0], a[1])
				for p: Vector2 in Lines.way("big", from, Vector2(b[0], b[1])):
					assert_true(Lines.clear("big", from, p), "from %s to %s" % [a, b])
					from = p


func test_the_knot_crosses_itself_eight_times() -> void:
	assert_eq(Lines.crossings(Lines.lines_of("rime_lake_5", "old")[0]).size(), 8)


# --- Cutting them -------------------------------------------------------------------------------------

func test_a_line_is_cut_from_either_end() -> void:
	for back: bool in [false, true]:
		var l: Lines.Line = Lines.lines_of("rime_lake_2", "cut")[1]
		var way: PackedVector2Array = _back(l.points) if back else l.points
		for i: int in range(1, way.size()):
			l.carve(way[i - 1], way[i], 6.0)
			if i == 30:
				assert_between(l.done.count(1), 28, 33, "only what he has passed")
		assert_true(l.is_done())
		assert_eq(l.pieces_done(), l.pieces())


func test_across_a_line_nothing_is_cut() -> void:
	var l: Lines.Line = Lines.lines_of("rime_lake_3", "cut")[1]
	var p: Vector2 = l.points[40]
	var side: Vector2 = l.way_at(40).orthogonal()
	assert_eq(int(l.carve(p - side * 2.0, p + side * 2.0, 8.0)["cut"]), 0)


func test_leaving_a_line_keeps_what_is_cut_and_going_back_goes_on() -> void:
	_at("rime_lake_2")
	var l: Lines.Line = lake._lines["rime_lake_2:0"]
	_skate(l.points.slice(0, 60))
	var n: int = l.done.count(1)
	var had: int = GameState.stats["rime_lake_2"]
	assert_gt(had, 1, "the card has moved")
	_skate(PackedVector2Array([l.points[59], Vector2(3, 3), Vector2(-3, 5)]))
	assert_between(l.done.count(1), n, n + 3)
	_skate(l.points.slice(58))
	assert_true(l.is_done())
	assert_gt(int(GameState.stats["rime_lake_2"]), had)


func test_a_bow_wants_speed() -> void:
	_at("rime_lake_3")
	var l: Lines.Line = lake._lines["rime_lake_3:0"]
	_skate(l.points, 3.0)
	assert_eq(l.done.count(1), 0, "too slow: the ice holds")
	assert_eq(lake._under, "rime_lake_3:0", "but the line knows that he is there")
	_skate(l.points, 6.5)
	assert_true(l.is_done())


func test_a_wrong_line_stops_at_white_ice_and_the_right_one_opens_the_next_round() -> void:
	_at("rime_lake_4")
	var right: int = int(Lines.data()["rounds"][0]["right"])
	var wrong: int = (right + 1) % 3
	var l: Lines.Line = lake._lines["read_1:%d" % wrong]
	_skate(l.points)
	assert_false(l.is_done())
	assert_eq(int(lake.state["round"]), 0)
	assert_lt(int(GameState.stats["rime_lake_4"]), Lake.ROUND_PIECES)
	_skate((lake._lines["read_1:%d" % right] as Lines.Line).points)
	assert_eq(int(lake.state["round"]), 1)
	assert_eq(int(GameState.stats["rime_lake_4"]), Lake.ROUND_PIECES)
	assert_false(lake._lines.has("read_1:%d" % wrong), "the wrong ones are gone")
	assert_true(lake._lines.has("read_2:0"))


## The lines of a round start close together: the last stretch of the right one can go in the very stroke in
## which a wrong one lies nearer to him. The round has to end all the same (it never did, and the story stood still).
func test_the_right_line_ends_its_round_wherever_its_last_stretch_goes() -> void:
	for r: int in Lines.data()["rounds"].size():
		var right: String = Lake._right_of(r)
		var pts: PackedVector2Array = (Lines.lines_of("read_%d" % (r + 1), "old")[int(right.get_slice(":", 1))] as Lines.Line).points
		for i: int in range(0, pts.size() - 1):
			for back: bool in [false, true]:
				lake.queue_free()
				GameState.flags = {}
				GameState.stats = {}
				lake = _open({})
				_at("rime_lake_4")
				lake.state["round"] = r
				lake._lines.clear()
				lake._catch_up()
				if i > 45 and i < pts.size() - 46:
					continue  # the middle, far from every other line
				var l: Lines.Line = lake._lines[right]
				l.done.fill(1)
				l.done[i] = 0
				_skate(PackedVector2Array([pts[i + 1], pts[i]] if back else [pts[i], pts[i + 1]]), 7.0, "old")
				if int(lake.state["round"]) != r + 1:
					fail_test("round %d, stretch %d, back %s: the line is whole and the round did not end" % [r + 1, i, back])
					return
				if lake._under != "" and not lake._lines.has(lake._under):
					fail_test("round %d, stretch %d, back %s: the line under him is gone, and it is read in the same tick" % [r + 1, i, back])
					return
	pass_test("every last stretch ends its round")


func test_a_save_whose_right_line_is_whole_goes_on() -> void:
	_at("rime_lake_4")
	for r: int in 3:
		var right: String = Lake._right_of(r)
		var bits: Dictionary = {right: "1".repeat((lake._lines[right] as Lines.Line).done.size())}
		lake = _open({"on": true, "round": r, "cut": bits})
		assert_eq(int(lake.state["round"]), r + 1)
		assert_eq(int(GameState.stats["rime_lake_4"]), (r + 1) * Lake.ROUND_PIECES)
		assert_false((lake.state["cut"] as Dictionary).has(right))
	assert_eq(lake._now(), "rime_lake_5")


func test_all_the_steps_can_be_skated_to_their_targets() -> void:
	GameState.stats["rime_lake_skates"] = 1
	for g: Array in Lines.data()["gates"]:
		var w: Vector2 = Vector2.from_angle(deg_to_rad(float(g[2])))
		_skate(PackedVector2Array([Vector2(g[0], g[1]) - w * 2.0, Vector2(g[0], g[1]), Vector2(g[0], g[1]) + w * 2.0]))
	for id: String in ["rime_lake_2", "rime_lake_3"]:
		assert_eq(lake._now(), id)
		for l: Lines.Line in Lines.lines_of(id, "cut"):
			_skate(l.points)
	for r: Dictionary in Lines.data()["rounds"]:
		assert_eq(lake._now(), "rime_lake_4")
		_skate(Lines.curve(r["lines"][int(r["right"])]))
	assert_eq(lake._now(), "rime_lake_5")
	_skate(Lines.lines_of("rime_lake_5", "old")[0].points)
	assert_eq(lake._crossed.size(), 8, "every crossing rang")
	for r: int in 3:
		assert_eq(lake._now(), "rime_lake_6")
		_join_all(r)
	assert_eq(lake._now(), "rime_lake_7")
	_skate(_back(Lines.lines_of("rime_lake_7", "big")[0].points))
	assert_eq(lake._now(), "rime_lake_voice")
	assert_true((lake.state["cut"] as Dictionary).is_empty(), "what is whole needs no room in the save")


func _join_all(r: int, from: int = 0) -> void:
	for i: int in range(from, Lines.data()["holes"][r].size() - 1):
		var way := PackedVector2Array([Lake._hole(r, i)])
		way.append_array(Lines.way("big", Lake._hole(r, i), Lake._hole(r, i + 1)))
		_skate(Lines.even(way, 0.3))


func test_a_broken_glide_goes_on_from_the_last_hole() -> void:
	_at("rime_lake_6")
	var way := PackedVector2Array([Lake._hole(0, 0)])
	way.append_array(Lines.way("big", Lake._hole(0, 0), Lake._hole(0, 1)))
	_skate(Lines.even(way, 0.3))
	assert_eq(lake.state["joined"], [0, 1])
	var w: Array = Lines.data()["ices"]["big"]["white"][2]
	_skate(PackedVector2Array([Lake._hole(0, 1), Vector2(w[0], w[1])]))
	assert_true(lake._glide.is_empty(), "white ice ends the glide")
	assert_eq(lake.state["joined"], [0, 1], "but not what was joined")
	_skate(PackedVector2Array([Lake._hole(0, 2) + Vector2(2, 0), Lake._hole(0, 2)]))
	assert_eq(lake.state["joined"], [0, 1], "another hole does not count before he is back at the last")
	_join_all(0, 1)
	assert_eq(int(lake.state["holes"]), 1)
	assert_eq(int(GameState.stats["rime_lake_6"]), 4)


func test_standing_still_ends_a_glide() -> void:
	_at("rime_lake_6")
	var h: Vector2 = Lake._hole(0, 0)
	_skate(PackedVector2Array([h, h + Vector2(0, 2)]))
	assert_false(lake._glide.is_empty())
	for i: int in 60:
		lake.glide("big", h + Vector2(0, 2), h + Vector2(0, 2), 0.0, DT)
	assert_true(lake._glide.is_empty())


# --- The skates and his motor -------------------------------------------------------------------------

func _lumi(stick: Stick) -> Patch:
	var p := Patch.new()
	autofree(p)
	p.input = stick
	p.sphere_motor = SphereMotor.new(SphereSurface.new(1840.0))
	p.apply_move_cfg(Economy.read_json("res://data/patch.json").get("move", {}))
	return p


func _values(m: SphereMotor) -> Dictionary:
	var out: Dictionary = {}
	for prop: Dictionary in m.get_property_list():
		if int(prop["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and typeof(m.get(prop["name"])) in [TYPE_FLOAT, TYPE_INT, TYPE_BOOL]:
			out[prop["name"]] = m.get(prop["name"])
	return out


func test_the_motor_is_put_back_exactly() -> void:
	var stick := Stick.new()
	var p: Patch = _lumi(stick)
	var before: Dictionary = _values(p.sphere_motor)
	var s: Node = autofree(Skates.new())
	s.put_on(p)
	assert_ne(_values(p.sphere_motor), before)
	stick.v = Vector3(1, 0, 0)
	p.sphere_motor.hv = Vector3(5, 0, 1)
	for i: int in 50:
		s.tick(DT, i > 25, Vector3.ZERO)
	s.take_off()
	assert_eq(_values(p.sphere_motor), before)
	s.take_off()
	s.put_on(p)
	s.take_off()
	assert_eq(_values(p.sphere_motor), before, "again and again")


func test_the_sled_keeps_his_real_values_when_he_boards_it_on_skates() -> void:
	var p: Patch = _lumi(Stick.new())
	add_child(p)
	p.set_physics_process(false)
	var before: Dictionary = _values(p.sphere_motor)
	var s: Node = autofree(Skates.new())
	s.put_on(p)
	var sled := HoverSled.new()
	sled.name = "HoverSled"
	sled.lumi = p
	add_child(sled)
	sled.mounted_changed.connect(s._on_sled)
	sled.mount()
	assert_false(s.on)
	assert_gt(p.sphere_motor.speed_mult, 2.5, "he rides at the sled's speed")
	sled.dismount()
	assert_eq(_values(p.sphere_motor), before)
	sled.queue_free()


func test_he_holds_his_speed_in_a_bow_and_brakes_when_he_steers_back() -> void:
	var stick := Stick.new()
	var p: Patch = _lumi(stick)
	var s: Node = autofree(Skates.new())
	s.put_on(p)
	p.sphere_motor.hv = Vector3(8, 0, 0)
	stick.v = Vector3(0, 0, 1)
	var n: int = 0
	while p.sphere_motor.hv.normalized().z < 0.99 and n < 200:
		s.tick(DT, false, Vector3.ZERO)
		n += 1
	assert_between(n * DT, 0.4, 1.1, "a quarter turn is a bow, not a corner")
	assert_almost_eq(p.sphere_motor.hv.length(), 8.0, 0.01)
	stick.v = Vector3(0, 0, -1)
	for i: int in 30:
		s.tick(DT, false, Vector3.ZERO)
	assert_lt(p.sphere_motor.hv.length(), 3.5)


## With all his speed upgrades he skated at 15 m/s, and the bends of the ferrymen's knot threw him off.
func test_a_fast_lumi_still_gets_round_the_bends() -> void:
	var stick := Stick.new()
	var p: Patch = _lumi(stick)
	var s: Node = autofree(Skates.new())
	s.put_on(p)
	var fast: float = Skates.TOP_FAST
	p.sphere_motor.hv = Vector3(fast, 0, 0)
	stick.v = Vector3(0, 0, 1)
	s.tick(DT, false, Vector3.ZERO)
	assert_lte(p.sphere_motor.speed_mult * maxf(p.stat("move_speed"), 0.1), fast + 0.01, "never faster than the lines are drawn for")
	var turned: float = Vector3(fast, 0, 0).angle_to(p.sphere_motor.hv)
	assert_almost_eq(fast * DT / turned, Skates.BOW, 0.05, "the same bow as at the usual speed")


# --- Saving, and the card -----------------------------------------------------------------------------

func test_a_save_in_the_middle_of_a_line_goes_on_there() -> void:
	_at("rime_lake_3")
	lake.state["on"] = true
	var l: Lines.Line = lake._lines["rime_lake_3:1"]
	_skate(l.points.slice(0, 50))
	var bits: String = l.bits()
	assert_true(bits.contains("1") and bits.contains("0"))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	var again: Node3D = _open(JSON.parse_string(JSON.stringify(lake.state)))
	assert_eq((again._lines["rime_lake_3:1"] as Lines.Line).bits(), bits)
	assert_true(again.state["on"])
	assert_eq(again._now(), "rime_lake_3")
	assert_true((again._lines["rime_lake_2:0"] as Lines.Line).is_done())
	lake = again
	_skate((again._lines["rime_lake_3:1"] as Lines.Line).points.slice(48))
	assert_true((again._lines["rime_lake_3:1"] as Lines.Line).is_done())


func test_a_save_between_two_holes_goes_on_from_the_last() -> void:
	_at("rime_lake_6")
	_join_all(0)
	var way := PackedVector2Array([Lake._hole(1, 0)])
	way.append_array(Lines.way("big", Lake._hole(1, 0), Lake._hole(1, 1)))
	_skate(Lines.even(way, 0.3))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	lake = _open(JSON.parse_string(JSON.stringify(lake.state)))
	assert_eq(lake.state["joined"], [0, 1], "whole numbers again")
	_join_all(1, 1)
	assert_eq(int(lake.state["holes"]), 2)
	assert_eq(int(GameState.stats["rime_lake_6"]), 9)


## The big ice is put away when he is far off. His crack between the holes he has joined came back only with his
## next glide, and it shows which hole was the last.
func test_his_crack_lies_there_again_when_the_ice_is_laid_again() -> void:
	_at("rime_lake_6")
	var way := PackedVector2Array([Lake._hole(0, 0)])
	way.append_array(Lines.way("big", Lake._hole(0, 0), Lake._hole(0, 1)))
	_skate(Lines.even(way, 0.3))
	lake._leave_ice()
	for k: int in 2:
		var it: Node3D = Ice.new()
		lake.add_child(it)
		lake._ices["big"] = it
		lake._nodes["big"] = {"holes": {}, "gates": []}
		lake._tend_holes()
		assert_not_null(lake._glide_mesh, "laid for the %d. time: from hole to hole" % (k + 1))
		if lake._glide_mesh != null:
			assert_eq(lake._glide_mesh.get_parent(), it)
		lake._undress("big")
		lake._ices.erase("big")
		it.free()


func test_the_card_asks_for_what_there_is_and_its_words_fit() -> void:
	var list: Array = PlanetFiles.read("rime", "route.json")["objectives"]
	var at: int = -1
	for i: int in list.size():
		if int(list[i].get("hub", 0)) == 9:
			at = i
	for k: int in Lake.STEPS.size():
		var d: Dictionary = list[at + 1 + k]
		assert_eq(d["id"], Lake.STEPS[k], "right after Ferry Cut, in order")
		assert_eq(d["key"], d["id"])
		assert_eq(int(d["target"]), Lake.target_of(d["id"]), d["id"])
		assert_eq(d["trail"], "lake")
		assert_eq(int(d["from"]), Lake.trail_site_of(Lake.ICE_OF[d["id"]]))
		assert_lte(str(d["text"]).length(), 34, d["text"])
		assert_lte(str(d["short"]).length(), 24, d["short"])
		assert_lte(str(d["desc"]).length(), 70, d["desc"])
		assert_lt(str(d["lines"][0]).length(), 90, d["lines"][0])
	var said: Array = PlanetFiles.read("rime", "story.json")["lake_voice"]
	assert_between(said.size(), 2, 3)
	for l: String in said:
		assert_lt(l.length(), 90)
		assert_false(l.contains("!"))
