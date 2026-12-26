extends GutTest
## Ochre's clean marks from 50 to 100% (planet/planets/ochre/marks/, their rows in data/planets/ochre/marks.json).

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const Dominoes := preload("res://planet/planets/ochre/marks/mirror_dominoes.gd")
const Curling := preload("res://planet/planets/ochre/marks/glass_curling.gd")
const Sea := preload("res://planet/planets/ochre/marks/tin_sea.gd")
const DIR: String = "res://planet/planets/ochre/marks/"

var _flags: Dictionary = {}


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	GameState.flags.erase(CleanMarks.STATE)


func after_each() -> void:
	GameState.flags = _flags


func _rows() -> Array:
	return (PlanetFiles.read("ochre", "marks.json")["marks"] as Array).filter(func(r: Dictionary) -> bool: return float(r["pct"]) > 0.49)


func test_eleven_rows_five_percent_apart_on_all_eight_bases() -> void:
	var rows: Array = _rows()
	assert_eq(rows.size(), 11)
	var sites: Dictionary = {}
	for k: int in rows.size():
		var row: Dictionary = rows[k]
		assert_almost_eq(float(row["pct"]), 0.5 + 0.05 * k, 0.0001, str(row["id"]))
		sites[int(row["site"])] = true
		var said: int = 0
		for who: String in ["wren", "juno", "lumi"]:
			said += 1 if str(row.get(who, "")) != "" else 0
		assert_eq(said, 1, "%s: one line, one voice" % row["id"])
		assert_ne(str(row.get("call", "")), "", "%s has an invitation" % row["id"])
	assert_eq(sites.size(), 8, "every base has something")


## Check the original numbering even if this test runs in a translated locale.
func _slip_texts() -> Array[String]:
	var out: Array[String] = []
	for line: String in FileAccess.get_file_as_string(DIR + "marks_late_props.gd").split("\n"):
		var call: String = line.strip_edges()
		if call.begins_with('TranslationServer.translate("No. '):
			var quoted: String = call.trim_prefix("TranslationServer.translate(").trim_suffix("),")
			out.append(str(JSON.parse_string(quoted)))
	return out


func test_lines_keep_to_the_house_style() -> void:
	var said: Array[String] = []
	for row: Dictionary in _rows():
		for key: String in ["wren", "juno", "lumi", "call"]:
			said.append(str(row.get(key, "")))
	said.append_array(_slip_texts())
	for t: String in said:
		assert_lt(t.length(), 150, t)
		for bad: String in ["\u2014", "\u2013", "!", "%", " sold"]:
			assert_false(t.contains(bad), "%s in: %s" % [bad, t])


func test_every_mark_loads_and_builds_its_model() -> void:
	for row: Dictionary in _rows():
		var gd := load(DIR + str(row["id"]) + ".gd") as GDScript
		assert_not_null(gd, str(row["id"]))
		var m: Variant = gd.new()
		assert_true(m is CleanMark, "%s is a CleanMark" % row["id"])
		(m as Node).free()
		var made: Array = gd.call("bench", "")
		assert_gt(made.size(), 0, "%s has a model" % row["id"])
		for n: Node3D in made:
			add_child(n)
			assert_gt(n.find_children("*", "VisualInstance3D", true, false).size(), 0)
			n.free()


func test_slips_are_carried_out_one_a_step_from_ten_to_one() -> void:
	for c: Array in [[0.5, 0], [0.55, 1], [0.7, 4], [0.95, 9], [1.0, 10]]:
		CleanMarks.st()["top"] = c[0]
		assert_eq(P.slips_done(), c[1], "at %s" % c[0])
	var sources: Array[String] = _slip_texts()
	assert_eq(sources.size(), P.SLIPS.size(), "one source for every slip")
	for k: int in mini(sources.size(), P.SLIPS.size()):
		assert_true(sources[k].begins_with("No. %d." % (10 - k)), sources[k])
		assert_eq(P.slip(k), str(TranslationServer.translate(sources[k])), sources[k])


func test_a_pushed_domino_takes_all_behind_it_and_none_before() -> void:
	var m := Dominoes.new()
	m._path = Dominoes.path()
	m._all_up()
	m._tip(20)
	assert_eq(m._down[19], INF)
	assert_eq(m._down[20], 0.0)
	assert_almost_eq(m._down[m._path.size() - 1], Dominoes.BEAT * (m._path.size() - 21), 0.001)
	var was: float = m._over
	m._t = 1.0
	m._tip(5)
	assert_ne(m._down[19], INF, "the rest goes too")
	assert_almost_eq(m._down[20], 0.0, 0.001, "one that lies is left alone")
	assert_true(m._over >= was)
	m.free()


func test_dominoes_stand_a_step_apart_and_lie_flat() -> void:
	var at: Array[Transform3D] = Dominoes.path()
	assert_gt(at.size(), 60)
	for k: int in at.size() - 1:
		assert_between(at[k].origin.distance_to(at[k + 1].origin), Dominoes.STEP * 0.8, Dominoes.STEP * 1.01)
		assert_lt(maxf(absf(at[k].origin.x), absf(at[k].origin.z)), 8.0, "on its own ground")
	assert_eq(Dominoes.lean(-1.0, INF), 0.0)
	assert_almost_eq(Dominoes.lean(5.0, -INF), Dominoes.REST, 0.001)
	assert_almost_eq(Dominoes.lean(9.0, 2.0), 0.0, 0.001)
	var flat: Transform3D = Dominoes.tile_xf(at[at.size() - 1], Dominoes.REST)
	assert_gt((flat * Vector3(0, 1, 0)).x, at[at.size() - 1].origin.x + 0.9, "the last row falls the way it is read")


func test_curling_stones_come_to_rest_on_the_lane() -> void:
	var at: Array[Vector2] = []
	at.assign(Curling.STARTS)
	var v: Array[Vector2] = [Vector2(1.0, 5.5), Vector2(-2.0, 5.0), Vector2(0.4, 3.0), Vector2(-5.0, 0.5)]
	var steps: int = 0
	while v.any(func(q: Vector2) -> bool: return q != Vector2.ZERO) and steps < 4000:
		Curling.slide(at, v, 1.0 / 60.0)
		steps += 1
	assert_lt(steps, 1200, "within twenty seconds")
	for a: int in 4:
		assert_true(absf(at[a].x) <= Curling.HALF.x and absf(at[a].y) <= Curling.HALF.y, "still on the glass: %s" % at[a])
		for b: int in range(a + 1, 4):
			assert_gt(at[a].distance_to(at[b]), Curling.STONE_R * 1.9, "not in one another")


func test_a_straight_push_at_full_speed_ends_in_the_ring() -> void:
	var at: Array[Vector2] = [Curling.STARTS[1]]
	var v: Array[Vector2] = [Vector2.ZERO]
	var hit: int = Curling.shove(at, v, Curling.STARTS[1] - Vector2(0, 0.9), Vector2(0, 6.0))
	assert_eq(hit, 1)
	for i: int in 1200:
		Curling.slide(at, v, 1.0 / 60.0)
	assert_true(Curling.in_ring(at[0]), str(at[0]))


func test_the_boats_stay_in_the_sea_and_apart() -> void:
	for i: int in 200:
		var t: float = i * 1.7
		for a: int in 5:
			var p: Vector3 = Sea.boat_xf(a, t, 9.0).origin
			assert_lt(Vector2(p.x, p.z).length(), Sea.R - 0.3)
			for b: int in range(a + 1, 5):
				assert_gt(p.distance_to(Sea.boat_xf(b, t, 9.0).origin), 0.35)


func test_a_still_contact_and_a_save_mid_slide_keep_the_new_position() -> void:
	var lane := Curling.new()
	lane.id = "glass_curling"
	lane._record = lane.state()
	lane._at.assign(Curling.STARTS)
	lane._v.resize(4)
	lane._v.fill(Vector2.ZERO)
	lane.persist_save()
	assert_false(lane._record.has("stones"), "leave an untouched lane out of the save")
	var at: Vector2 = Curling.STARTS[0] - Vector2(0, 0.8)
	var mask: int = Curling.shove(lane._at, lane._v, at, Vector2.ZERO)
	assert_eq(mask, 1)
	assert_eq(lane._v[0], Vector2.ZERO)
	lane._dirty = mask != 0
	lane.persist_save()
	var old: Array = lane._record["stones"]
	assert_gt(float(old[0][1]), Curling.STARTS[0].y)
	lane._v[0] = Vector2(0, 4)
	Curling.slide(lane._at, lane._v, 0.1)
	lane._dirty = true
	lane.persist_save()
	assert_gt(lane._v[0].y, 0.0)
	assert_gt(float(lane._record["stones"][0][1]), float(old[0][1]))
	assert_almost_eq(float(lane._record["stones"][0][1]), lane._at[0].y, 0.006)
	lane.free()


func test_mouse_only_exit_waits_for_boarding_and_ignores_a_back_click() -> void:
	var script := load(DIR + "marks_late_ride.gd") as GDScript
	var ride: Node3D = script.new()
	add_child(ride)
	ride.set_process(false)
	ride.set("_was", {"mode": 0, "model": 0})
	var was_mouse: bool = Settings.mouse_only
	var was_back: bool = InputGuard.click_back
	Settings.mouse_only = true
	InputGuard.click_back = false
	var press := InputEventMouseButton.new()
	press.pressed = true
	press.button_index = MOUSE_BUTTON_RIGHT
	ride.call("_unhandled_input", press)
	assert_false(bool(ride.get("leaving")), "still boarding")
	ride.set("_t", 1.0)
	InputGuard.click_back = true
	ride.call("_unhandled_input", press)
	assert_false(bool(ride.get("leaving")), "returning focus")
	InputGuard.click_back = false
	ride.call("_unhandled_input", press)
	assert_eq(bool(ride.get("leaving")), SphereInput.mouse_free(MOUSE_BUTTON_RIGHT))
	ride.set("leaving", false)
	press.button_index = MOUSE_BUTTON_WHEEL_UP
	ride.call("_unhandled_input", press)
	assert_eq(bool(ride.get("leaving")), SphereInput.mouse_free(MOUSE_BUTTON_WHEEL_UP))
	Settings.mouse_only = was_mouse
	InputGuard.click_back = was_back
	ride.set("_was", {})
	ride.free()
