extends GutTest
## Ochre's marks from 2 to 45% (data/planets/ochre/marks_early.json, planet/planets/ochre/marks/).

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const DIR: String = "res://planet/planets/ochre/marks/"
const PCTS: Array[float] = [0.02, 0.05, 0.08, 0.11, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45]

var _flags: Dictionary = {}


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	GameState.flags.erase(CleanMarks.STATE)


func after_each() -> void:
	GameState.flags = _flags


func _mark(id: String) -> CleanMark:
	var m: CleanMark = (load(DIR + id + ".gd") as GDScript).new()
	m.id = id
	autofree(m)
	return m


func test_ten_rows_one_for_each_step() -> void:
	var ids: Array[String] = []
	var got: Array[float] = []
	for row: Dictionary in P.rows():
		var id: String = row["id"]
		assert_false(id in ids, "%s is there once" % id)
		ids.append(id)
		got.append(float(row["pct"]))
		assert_true(ResourceLoader.exists(DIR + id + ".gd"), "%s has a script" % id)
		assert_between(int(row["site"]), 0, 7, "%s stands at a base" % id)
		assert_ne(str(row.get("title", "")), "", "%s is a job on the board" % id)
		assert_ne(str(row.get("call", "")), "", "%s has an invitation" % id)
		var said: int = 0
		for who: String in ["wren", "juno", "lumi"]:
			said += 1 if row.has(who) else 0
		assert_eq(said, 1, "%s has one line by one voice" % id)
	assert_eq(got, PCTS)


func test_the_first_four_stand_at_the_first_bases() -> void:
	for i: int in 4:
		assert_lt(int((P.rows()[i] as Dictionary)["site"]), 3, "awake long before its share")


func test_lines_are_short_and_plain() -> void:
	for row: Dictionary in P.rows():
		for key: String in ["wren", "juno", "lumi", "call", "title"]:
			var text: String = str(row.get(key, ""))
			assert_lt(text.length(), 125, text)
			for bad: String in ["\u2014", "\u2013", "!", "%", " sold"]:
				assert_false(text.contains(bad), "%s in: %s" % [bad, text])


func test_every_model_builds() -> void:
	for row: Dictionary in P.rows():
		var made: Array[Node3D] = (load(DIR + str(row["id"]) + ".gd") as GDScript).call("bench", "all")
		assert_gt(made.size(), 0, str(row["id"]))
		for n: Node3D in made:
			assert_gt(n.find_children("*", "MeshInstance3D", true, false).size(), 0, str(row["id"]))
			n.free()


func test_the_board_ticks_what_is_reached() -> void:
	var board := load(DIR + "sams_board.gd") as GDScript
	CleanMarks.st()["top"] = 0.11
	var ticks: Array[bool] = []
	for i: int in P.rows().size():
		ticks.append(bool(board.call("done", i)))
	assert_eq(ticks, [true, true, true, true, false, false, false, false, false, false] as Array[bool])
	CleanMarks.st()["top"] = 0.45
	assert_true(bool(board.call("done", 9)), "the last job at its own share, not above it")


func test_a_mark_waits_as_it_was_only_until_its_moment() -> void:
	var m: CleanMark = _mark("new_starter")
	assert_false(P.fresh(m), "an old save finds it finished")
	CleanMarks.st()["wait"] = ["new_starter"]
	assert_true(P.fresh(m))
	(CleanMarks.st()["wait"] as Array).erase("new_starter")
	assert_false(P.fresh(m))


func test_counts_survive_a_save() -> void:
	var whistle: CleanMark = _mark("duck_whistle")
	var ball: CleanMark = _mark("lost_ball")
	assert_eq(int(whistle.call("pulls")), 0)
	whistle.state()["pulls"] = 6
	ball.state()["goals"] = 41
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(int(whistle.call("pulls")), 6)
	assert_eq(int(ball.call("goals")), 41)


func test_the_lift_goes_up_waits_and_comes_down() -> void:
	var lift := load(DIR + "lunch_lift.gd") as GDScript
	var half: float = float(lift.get_script_constant_map()["RIDE_S"]) + float(lift.get_script_constant_map()["WAIT_S"])
	assert_almost_eq(float(lift.call("along", 0.0)), 0.0, 0.001)
	assert_almost_eq(float(lift.call("along", half)), 1.0, 0.001, "waits at the top")
	assert_almost_eq(float(lift.call("along", half * 2.0 - 0.01)), 0.0, 0.001)
	var was: float = 0.0
	for k: int in 400:
		var f: float = float(lift.call("along", half * 2.0 * k / 400.0))
		assert_lt(absf(f - was), 0.03, "it never jumps")
		was = f


func test_the_ball_starts_and_ends_where_it_should() -> void:
	var gd := load(DIR + "lost_ball.gd") as GDScript
	var rest: Vector3 = gd.get_script_constant_map()["REST"]
	var wall := Vector3(1.2, 1.5, 0.4)
	for hops: float in [0.0, 0.35, 0.75]:
		assert_almost_eq(gd.call("arc", wall, rest, 0.0, 0.6, hops) as Vector3, wall, Vector3.ONE * 0.01)
		assert_almost_eq(gd.call("arc", wall, rest, 1.0, 0.6, hops) as Vector3, rest, Vector3.ONE * 0.01)
		for k: int in 50:
			assert_gt((gd.call("arc", wall, rest, k / 50.0, 0.6, hops) as Vector3).y, rest.y - 0.02, "never into the ground")


func test_the_hands_of_the_dial_follow_the_suns() -> void:
	var gd := load(DIR + "two_lunches.gd") as GDScript
	var hand := Node3D.new()
	autofree(hand)
	gd.call("set_hand", hand, Vector3(0, -0.5, 0.5))
	assert_false(hand.visible, "no shadow at night")
	gd.call("set_hand", hand, Vector3(-1, 1, 0).normalized())
	assert_true(hand.visible)
	assert_almost_eq(hand.basis.z.normalized(), Vector3(1, 0, 0), Vector3.ONE * 0.01, "it points away from the sun")
