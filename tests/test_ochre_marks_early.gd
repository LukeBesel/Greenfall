extends GutTest
## Ochre's clean marks from 1 to 45% (data/planets/ochre/marks.json, planet/planets/ochre/marks/), and that all 21
## stand at the steps of Ochre's own route.

const P := preload("res://planet/planets/ochre/marks/marks_early_props.gd")
const DIR: String = "res://planet/planets/ochre/marks/"
const PCTS: Array[float] = [0.01, 0.02, 0.03, 0.04, 0.2, 0.25, 0.3, 0.35, 0.4, 0.45]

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


## The number on the card and the thing in the world come together: a mark for each "Clean N%" step, and no other.
func test_a_mark_at_every_clean_step_of_the_route() -> void:
	var steps: Dictionary = {}
	_clean_steps(PlanetFiles.read("ochre", "route.json"), steps)
	var got: Array = (PlanetFiles.read("ochre", "marks.json")["marks"] as Array).map(func(r: Dictionary) -> int: return roundi(float(r["pct"]) * 100.0))
	var want: Array = steps.keys()
	want.sort()
	assert_eq(got, want)
	assert_eq(got.size(), 21)


func _clean_steps(v: Variant, out: Dictionary) -> void:
	if v is Dictionary:
		if str((v as Dictionary).get("type", "")) == "planet_pct":
			out[roundi(float(v["target"]) * 100.0)] = true
		for x: Variant in (v as Dictionary).values():
			_clean_steps(x, out)
	elif v is Array:
		for x: Variant in v:
			_clean_steps(x, out)


## Read one by one behind the loading picture, not all in one go (docs/CLEAN_MARKS.md).
func test_every_script_of_the_marks_is_read_ahead() -> void:
	var ahead: Array = PlanetFiles.read("ochre", "preload.json")["scripts"]
	for f: String in ResourceLoader.list_directory(DIR):
		if f.ends_with(".gd"):
			assert_has(ahead, "marks/" + f)
	for s: String in ahead:
		assert_true(ResourceLoader.exists("res://planet/planets/ochre/" + s), s)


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
	CleanMarks.st()["top"] = 0.04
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


func test_low_ball_uses_a_quarter_of_the_triangles_and_keeps_its_size() -> void:
	var ball := load(DIR + "lost_ball.gd") as GDScript
	var prior: int = Settings.quality
	Settings.quality = Settings.Quality.HIGH
	var high: ArrayMesh = ball.call("_ball")
	Settings.quality = Settings.Quality.LOW
	var low: ArrayMesh = ball.call("_ball")
	Settings.quality = prior
	assert_eq(low.surface_get_array_len(0) * 4, high.surface_get_array_len(0))
	assert_almost_eq(low.get_aabb().size, high.get_aabb().size, Vector3.ONE * 0.01)


func test_the_ball_starts_and_ends_where_it_should() -> void:
	var gd := load(DIR + "lost_ball.gd") as GDScript
	var rest: Vector3 = gd.get_script_constant_map()["REST"]
	var start: Vector3 = gd.call("roof_ball", 0.0)
	var lip: Vector3 = gd.call("roof_ball", 1.0)
	assert_gt(start.y, lip.y)
	assert_lt(start.z, 0.0)
	assert_gt(lip.z, 0.48)
	var land := Vector3(lip.x, rest.y, 1.95)
	for step: Array in [[lip, land, 0.0], [land, rest, 0.75], [land, rest, 0.0]]:
		var a: Vector3 = step[0]
		var b: Vector3 = step[1]
		var high: float = step[2]
		assert_almost_eq(gd.call("arc", a, b, 0.0, high) as Vector3, a, Vector3.ONE * 0.01)
		assert_almost_eq(gd.call("arc", a, b, 1.0, high) as Vector3, b, Vector3.ONE * 0.01)
		for k: int in 50:
			assert_gt((gd.call("arc", a, b, k / 50.0, high) as Vector3).y, rest.y - 0.02, "never into the ground")


func test_the_hands_of_the_dial_follow_the_suns() -> void:
	var gd := load(DIR + "two_lunches.gd") as GDScript
	var hand := Node3D.new()
	autofree(hand)
	gd.call("set_hand", hand, Vector3(0, -0.5, 0.5))
	assert_false(hand.visible, "no shadow at night")
	gd.call("set_hand", hand, Vector3(-1, 1, 0).normalized())
	assert_true(hand.visible)
	assert_almost_eq(hand.basis.z.normalized(), Vector3(1, 0, 0), Vector3.ONE * 0.01, "it points away from the sun")


func test_duck_appears_at_the_whistle_without_a_reload() -> void:
	var whistle := load(DIR + "duck_whistle.gd") as GDScript
	var model: Node3D = whistle.call("model", false)
	assert_false(model.has_node("Duck"))
	var count: int = model.get_child_count()
	whistle.call("_show_duck", model)
	whistle.call("_show_duck", model)
	assert_true(model.has_node("Duck"))
	assert_eq(model.get_child_count(), count + 1)
	var restored: Node3D = whistle.call("model", true)
	assert_true(restored.has_node("Duck"))
	restored.free()
	model.free()
