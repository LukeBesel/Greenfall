extends GutTest
## Kelp and moss for Rime (story/parcels/rime_moss.gd): the pipes by themselves, and what is kept.

const Moss := preload("res://story/parcels/rime_moss.gd")
const Props := preload("res://story/parcels/rime_moss_props.gd")

var _was: Variant
var _d: Dictionary


func before_each() -> void:
	_was = Homeward.state().get("parcels")
	Homeward.state()["parcels"] = {}
	_d = WorldParcels.all().filter(func(d: Dictionary) -> bool: return str(d["id"]) == "rime_moss")[0]


func after_each() -> void:
	if _was == null:
		Homeward.state().erase("parcels")
	else:
		Homeward.state()["parcels"] = _was


func test_its_own_words_and_plants_are_there() -> void:
	for key: String in ["turn", "turn_why", "turn_prompt", "thaw", "thaw_why", "warm_lines", "free", "free_why", "free_prompt", "last", "arrive"]:
		assert_true(_d.has(key) and not str(_d[key]).is_empty(), key)
	for kind: String in _d["offers"] + _d["packed"]:
		assert_has(["kelp", "ribbon", "moss"], kind)


func test_the_water_stops_at_the_first_piece_at_the_start() -> void:
	assert_eq(Moss.flow(Moss.turns(_d)), [])
	assert_eq(Moss.wrong_piece(Moss.turns(_d)), 0)
	assert_false(Moss.runs_through([]))


func test_the_right_turns_bring_it_to_the_pool_and_only_they() -> void:
	var way: Array = Moss.flow(Moss.RIGHT_TURNS)
	assert_true(Moss.runs_through(way))
	assert_eq(way.size(), 6)
	for all_: int in 4 ** 7:
		var turn: Array = []
		for i: int in 7:
			turn.append((all_ >> (2 * i)) & 3)
		if Moss.runs_through(Moss.flow(turn)) != (Moss.wrong_piece(turn) == -1):
			fail_test("the marker and the water disagree: %s" % str(turn))
			return


func test_following_the_marker_always_gets_there() -> void:
	for all_: int in 4 ** 7:
		var turn: Array = []
		for i: int in 7:
			turn.append((all_ >> (2 * i)) & 3)
		var presses: int = 0
		while Moss.wrong_piece(turn) >= 0 and presses < 30:
			var i: int = Moss.wrong_piece(turn)
			turn[i] = (int(turn[i]) + 1) % 4
			presses += 1
		if presses >= 30:
			fail_test("stuck from %d" % all_)
			return
	pass_test("from every position of the seven pieces")


func test_the_piece_that_leads_nowhere_shows_the_water() -> void:
	var way: Array = Moss.flow([1, 0, 0, 1, 1, 3, 3])
	assert_eq(way.map(func(e: Array) -> int: return int(e[0])), [0, 6])
	assert_false(Moss.runs_through(way))


func test_a_piece_lies_as_its_turn_says() -> void:
	# The bend's mesh joins +x and +z; a quarter turn from above goes from +x to +z.
	for turn: int in 4:
		var b := Basis(Vector3.UP, -turn * PI * 0.5)
		var open_: Array[int] = Moss.joins(0, turn)
		assert_almost_eq(b * Vector3.RIGHT, Vector3(Moss.SIDES[open_[0]].x, 0, Moss.SIDES[open_[0]].y), Vector3.ONE * 0.001)
		assert_almost_eq(b * Vector3.BACK, Vector3(Moss.SIDES[open_[1]].x, 0, Moss.SIDES[open_[1]].y), Vector3.ONE * 0.001)


func test_the_turns_come_back_from_json() -> void:
	Moss.turns(_d)[3] = 2
	var back: Dictionary = WorldParcels.sanitize(JSON.parse_string(JSON.stringify(Homeward.state()["parcels"])))
	Homeward.state()["parcels"] = back
	assert_eq(int(Moss.turns(_d)[3]), 2)
	assert_eq(Moss.flow(Moss.turns(_d)), [])
	WorldParcels.own(_d)["turns"] = [1.0, 0.0]
	assert_eq(Moss.turns(_d), Moss.FIRST_TURNS, "a broken list starts again")


func test_the_pool_keeps_clear_of_the_pipes_and_the_tubs() -> void:
	for i: int in Moss.PIECES.size():
		var p: Vector3 = Moss.cell_at(i) - Moss.POOL
		assert_gt((Vector2(p.x, p.z) / (Moss.HALF + Vector2.ONE)).length(), 1.0, "pipe %d" % i)


func test_every_plant_has_a_mesh() -> void:
	for kind: String in Props.KELP_LOOKS:
		var box: AABB = Props.kelp_mesh(kind, 0).get_aabb()
		assert_between(box.end.y, 0.8, 1.9, kind)
		assert_almost_eq(box.position.y, 0.0, 0.1)
	assert_eq(Props.stone_mesh(1, 3).surface_get_array_len(0), Props.stone_mesh(1).surface_get_array_len(0) * 3)
