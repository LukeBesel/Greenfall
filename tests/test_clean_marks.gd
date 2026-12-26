extends GutTest
## Something new at each "Clean N%" step (systems/marks/): when a mark is passed, what it does then, once only,
## and what a save keeps. The world here is a bare node; the places are points on a line.

const DIR := "user://marks_test/"

## A mark at a point on the x axis (its row's "x"), which writes down what happens to it.
const SCRIPT := """extends CleanMark
func stand_point() -> Variant:
	return Vector3(float(def.get("x", 0.0)), 0.0, 0.0)
func plan() -> void:
	state()["plans"] = int(state().get("plans", 0)) + 1
func stand() -> void:
	state()["stands"] = int(state().get("stands", 0)) + 1
	add_child(Node3D.new())
func play() -> void:
	state()["plays"] = int(state().get("plays", 0)) + 1
	%s
	state()["ends"] = int(state().get("ends", 0)) + 1
"""

class World extends Node3D:
	var interactables: Interactables

## The share, Lumi's place and the quiet are set by hand.
class Marks extends CleanMarks:
	var part: float = 0.0
	var at := Vector3.ZERO
	var calm: bool = true
	var built: bool = true
	var fog: bool = false
	var said: Array = []
	func world_up() -> bool:
		return true
	func share() -> float:
		return part
	func lumi_at() -> Vector3:
		return at
	func play_free() -> bool:
		return true
	func quiet() -> bool:
		return calm
	func can_stand(_m: CleanMark) -> bool:
		return built
	func foggy() -> bool:
		return fog
	func _can_say(_m: CleanMark) -> bool:
		return true
	func _say(m: CleanMark) -> void:
		said.append(m.id)

var _saved: Dictionary
var _toasts: Array = []


func before_all() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	_write("quick", "pass")
	_write("low", "pass")
	_write("mid", "pass")
	_write("far", "pass")
	_write("slow", "await get_tree().create_timer(0.3).timeout")


func after_all() -> void:
	for f: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + f)
	DirAccess.remove_absolute(DIR)


func before_each() -> void:
	_saved = GameState.to_dict()
	GameState.new_game()
	_toasts = []
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.from_dict(_saved)


func _on_toast(text: String, _kind: String) -> void:
	_toasts.append(text)


func _write(id: String, body: String) -> void:
	var f := FileAccess.open(DIR + id + ".gd", FileAccess.WRITE)
	f.store_string(SCRIPT % body)
	f.close()


func _row(id: String, pct: float, x: float = 0.0, more: Dictionary = {}) -> Dictionary:
	var r: Dictionary = {"id": id, "pct": pct, "site": 0, "x": x, "juno": "Look."}
	r.merge(more, true)
	return r


func _new(rows: Array, part: float = 0.0, planet: String = "ochre") -> Marks:
	var w := World.new()
	add_child_autofree(w)
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	var m := Marks.new()
	m.world = w
	m.part = part
	w.add_child(m)
	m.setup(planet, {"marks": rows}, DIR)
	m.set_process(false)
	return m


## Play goes on for `s` seconds, a look every third of a second.
func _look(m: Marks, s: float) -> void:
	for i: int in ceili(s / 0.33):
		while m.tick(0.33):
			pass


func _n(id: String, what: String) -> int:
	return int(CleanMarks.state_of(id).get(what, 0))


## Save and load, through text as on disk.
func _reload(rows: Array, part: float) -> Marks:
	var d: Variant = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.new_game()
	GameState.from_dict(d)
	return _new(rows, part)


func test_a_mark_comes_with_its_share_and_plays_once() -> void:
	var m := _new([_row("quick", 0.3)])
	_look(m, 40.0)
	assert_eq(_n("quick", "stands"), 0)
	m.part = 0.29
	_look(m, 5.0)
	assert_eq(_n("quick", "stands"), 0)
	m.part = 0.3
	_look(m, 5.0)
	assert_eq([_n("quick", "stands"), _n("quick", "plays"), m.said], [1, 1, ["quick"]])
	_look(m, 300.0)
	assert_eq([_n("quick", "stands"), _n("quick", "plays"), m.said], [1, 1, ["quick"]])


func test_the_share_never_goes_back() -> void:
	var m := _new([_row("quick", 0.3)])
	_look(m, 30.0)
	m.part = 0.31
	_look(m, 5.0)
	m.part = 0.1
	_look(m, 200.0)
	assert_true(m.reached("quick"))
	assert_true((m.marks["quick"] as CleanMark).standing)
	m.part = 0.31
	_look(m, 200.0)
	assert_eq(_n("quick", "plays"), 1)


func test_several_at_once_give_one_moment() -> void:
	var rows: Array = [_row("mid", 0.5), _row("low", 0.2), _row("quick", 0.3)]
	var m := _new(rows)
	_look(m, 30.0)
	m.part = 0.6
	_look(m, 400.0)
	assert_eq(m.said, ["mid"])
	for id: String in ["low", "quick", "mid"]:
		assert_eq(_n(id, "stands"), 1, id)


func test_two_soon_after_each_other_are_spaced() -> void:
	var m := _new([_row("low", 0.2), _row("quick", 0.3)])
	_look(m, 30.0)
	m.part = 0.2
	_look(m, 3.0)
	m.part = 0.3
	_look(m, 30.0)
	assert_eq(m.said, ["low"])
	assert_eq(_n("quick", "stands"), 0, "it does not turn up before his eyes without its moment")
	_look(m, CleanMarks.GAP_S)
	assert_eq(m.said, ["low", "quick"])


func test_nothing_plays_without_quiet() -> void:
	var m := _new([_row("quick", 0.3)])
	_look(m, 30.0)
	m.calm = false
	m.part = 0.4
	_look(m, 60.0)
	assert_eq(m.said, [])
	m.calm = true
	_look(m, 3.0)
	assert_eq(m.said, ["quick"])


func test_a_moment_waits_until_the_fog_is_over() -> void:
	var m := _new([_row("quick", 0.1)])
	_look(m, 30.0)
	m.fog = true
	m.part = 0.12
	_look(m, 120.0)
	assert_eq(_n("quick", "plays"), 0, "thick fog would hide it")
	m.fog = false
	_look(m, 2.0)
	assert_eq(_n("quick", "plays"), 1, "played in clear air")
	var n := _new([_row("low", 0.1)], 0.0, "rime")
	_look(n, 30.0)
	n.fog = true
	n.part = 0.12
	_look(n, CleanMarks.FOG_WAIT_S + 10.0)
	assert_eq(_n("low", "plays"), 1, "fog after fog does not hold it back for ever")


func test_which_weather_is_thick_fog() -> void:
	var w := PlanetWeather.new()
	autofree(w)
	for id: String in ["rime", "tidewell"]:
		w._spells.clear()
		for s: Dictionary in PlanetWeather.load_cfg(id)["spells"]:
			w._spells[str(s["id"])] = s
		w.clean = 0.1
		w.spell = ""
		assert_eq(w.thickness(), 1.0, "%s: no spell" % id)
		w.spell = "ice_fog" if id == "rime" else "sea_fog"
		assert_gt(w.thickness(), CleanMarks.FOG, "%s: %s" % [id, w.spell])
		w.spell = "diamond_dust" if id == "rime" else "sea_breeze"
		assert_lt(w.thickness(), CleanMarks.FOG, "%s: %s" % [id, w.spell])


func test_an_old_save_finds_them_standing() -> void:
	var m := _new([_row("low", 0.2), _row("quick", 0.3), _row("mid", 0.5)], 0.35)
	_look(m, 300.0)
	assert_eq([_n("low", "stands"), _n("quick", "stands"), _n("mid", "stands")], [1, 1, 0])
	assert_eq(m.said, [])
	m.part = 0.5
	_look(m, 5.0)
	assert_eq(m.said, ["mid"])


func test_a_mark_the_game_gets_later_stands_without_a_moment() -> void:
	var m := _new([_row("quick", 0.3)])
	_look(m, 30.0)
	m.part = 0.35
	_look(m, 5.0)
	m = _reload([_row("low", 0.2), _row("quick", 0.3)], 0.35)
	_look(m, 200.0)
	assert_eq([_n("low", "stands"), _n("low", "plays")], [1, 0])


func test_robots_passed_several_while_away() -> void:
	var rows: Array = [_row("low", 0.2), _row("quick", 0.3), _row("mid", 0.5)]
	var m := _new(rows, 0.1)
	_look(m, 30.0)
	m = _reload(rows, 0.3)  # and their work goes on arriving in the first seconds
	_look(m, 3.0)
	m.part = 0.5
	_look(m, 10.0)
	assert_eq(m.said, [], "not in the first moments")
	_look(m, 400.0)
	assert_eq(m.said, ["mid"])
	assert_eq([_n("low", "stands"), _n("quick", "stands")], [1, 1])


func test_a_save_keeps_what_was_seen_and_what_waits() -> void:
	var rows: Array = [_row("quick", 0.3), _row("far", 0.4, 2000.0)]
	var m := _new(rows)
	_look(m, 30.0)
	m.part = 0.3
	_look(m, 5.0)
	m.part = 0.4
	_look(m, 200.0)
	assert_eq(m.said, ["quick"])
	m = _reload(rows, 0.4)
	_look(m, 200.0)
	assert_eq(m.said, [])
	assert_eq([_n("quick", "stands"), _n("quick", "plays")], [2, 1])
	m.at = Vector3(1980.0, 0.0, 0.0)
	_look(m, 5.0)
	assert_eq(m.said, ["far"])


func test_after_continue_it_stands_before_the_loading_picture_goes() -> void:
	var rows: Array = [_row("quick", 0.3), _row("mid", 0.4)]
	var m := _new(rows)
	_look(m, 30.0)
	m.part = 0.3
	_look(m, 5.0)
	m.calm = false
	m.part = 0.4
	_look(m, 5.0)
	m = _reload(rows, 0.4)
	var was: bool = Loader.active
	Loader.active = true
	for i: int in 5:
		m._process(1.0)
	Loader.active = was
	assert_eq([_n("quick", "stands"), _n("mid", "stands")], [2, 0], "the one whose moment is still to come waits for it")
	assert_eq([m.clock, m.said, m.playing_id], [0.0, [], ""], "and nothing else begins")


func test_a_share_raised_by_an_update_is_waited_for() -> void:
	var m := _new([_row("quick", 0.3)])
	_look(m, 30.0)
	m.calm = false
	m.part = 0.35
	_look(m, 5.0)
	m = _reload([_row("quick", 0.6)], 0.35)
	_look(m, 100.0)
	assert_eq([m.said, _n("quick", "stands")], [[], 0])
	m.part = 0.6
	_look(m, 5.0)
	assert_eq([m.said, _n("quick", "plays")], [["quick"], 1])


func test_another_planet_starts_its_own_count() -> void:
	var m := _new([_row("quick", 0.3)], 0.9)
	_look(m, 30.0)
	m = _new([_row("low", 0.2)], 0.0, "rime")
	_look(m, 30.0)
	assert_false(m.reached("low"))
	m.part = 0.2
	_look(m, 5.0)
	assert_eq(m.said, ["low"])


func test_he_leaves_and_comes_back() -> void:
	var m := _new([_row("quick", 0.3)])
	_look(m, 30.0)
	m.part = 0.3
	_look(m, 5.0)
	var first: CleanMark = m.marks["quick"]
	m.at.x = CleanMarks.NEAR_M + 50.0
	_look(m, 2.0)
	assert_true((m.marks["quick"] as CleanMark).standing, "it goes later than it comes")
	m.at.x = CleanMarks.FREE_M + 10.0
	_look(m, 2.0)
	await wait_process_frames(2)
	assert_false(is_instance_valid(first))
	m.at.x = CleanMarks.NEAR_M + 50.0
	_look(m, 2.0)
	assert_false((m.marks["quick"] as CleanMark).standing)
	m.at.x = 0.0
	_look(m, 200.0)
	assert_eq([_n("quick", "stands"), _n("quick", "plays")], [2, 1])


func test_he_leaves_in_the_middle_of_it() -> void:
	var m := _new([_row("slow", 0.3), _row("quick", 0.4)])
	_look(m, 30.0)
	m.part = 0.3
	_look(m, 0.5)
	assert_eq([m.playing_id, _n("slow", "plays")], ["slow", 1])
	m.at.x = 900.0
	_look(m, 1.0)
	assert_eq(m.playing_id, "")
	await wait_seconds(0.6)
	assert_eq(_n("slow", "ends"), 0, "the rest of play() never runs on freed things")
	m.at.x = 0.0
	m.part = 0.4
	_look(m, CleanMarks.GAP_S + 5.0)
	assert_eq([_n("slow", "stands"), _n("slow", "plays"), _n("quick", "plays")], [2, 1, 1])


func test_a_slow_moment_ends_by_itself() -> void:
	var m := _new([_row("slow", 0.3)])
	_look(m, 30.0)
	m.part = 0.3
	_look(m, 2.0)
	assert_eq(m.playing_id, "slow")
	await wait_seconds(0.6)
	_look(m, 1.0)
	assert_eq([m.playing_id, _n("slow", "ends"), m.said], ["", 1, ["slow"]])


func test_a_far_base_is_called_out_once() -> void:
	var m := _new([_row("low", 0.2, 1500.0, {"call": "Come and see."}), _row("far", 0.3, 2500.0, {"call": "And here."})])
	_look(m, 30.0)
	m.part = 0.2
	_look(m, 3.0)
	assert_eq(_toasts, ["Come and see."])
	m.part = 0.3
	_look(m, 60.0)
	assert_eq(_toasts, ["Come and see."])
	_look(m, CleanMarks.CALL_GAP_S)
	assert_eq(_toasts, ["Come and see.", "And here."])
	_look(m, CleanMarks.CALL_GAP_S * 3.0)
	assert_eq(_toasts.size(), 2)
	assert_eq(m.said, [])


func test_one_is_put_up_at_a_time() -> void:
	var m := _new([_row("low", 0.2), _row("quick", 0.3), _row("mid", 0.4)], 0.5)
	assert_true(m.tick(0.33))
	assert_eq([_n("low", "stands"), _n("quick", "stands")], [1, 0])
	assert_true(m.tick(0.33))
	assert_false(m.tick(0.33))
	assert_eq(_n("mid", "stands"), 1)


func test_it_waits_for_the_base_to_be_built() -> void:
	var m := _new([_row("quick", 0.3)], 0.5)
	m.built = false
	_look(m, 20.0)
	assert_eq(_n("quick", "stands"), 0)
	m.built = true
	_look(m, 1.0)
	assert_eq(_n("quick", "stands"), 1)


func test_no_script_and_no_base_is_only_a_line() -> void:
	var m := _new([{"id": "words", "pct": 0.3, "lumi": "Hm."}])
	assert_eq((m.marks["words"] as CleanMark).site(), -1)
	_look(m, 30.0)
	m.part = 0.3
	m.at.x = 5000.0
	_look(m, 5.0)
	assert_eq(m.said, ["words"])


func test_bad_data_only_warns() -> void:
	var m := _new(["x", 5, {}, {"id": "a"}, {"id": "b", "pct": 30}, {"id": "c", "pct": "0.3"}, {"id": "", "pct": 0.3},
		{"id": "../up", "pct": 0.3}, {"id": "d", "pct": 0.3, "site": "depot"}, _row("quick", 0.3), _row("quick", 0.4)])
	assert_eq(m.marks.keys(), ["quick"])
	assert_almost_eq((m.marks["quick"] as CleanMark).pct, 0.3, 0.0001)
	for data: Dictionary in [{}, {"marks": 3}, {"marks": {}}, {"marks": []}]:
		m.marks.clear()
		m.setup("ochre", data, DIR)
		_look(m, 1.0)
		assert_eq(m.marks.size(), 0)
	var f := FileAccess.open(DIR + "wrong.gd", FileAccess.WRITE)
	f.store_string("extends Node\n")
	f.close()
	m = _new([_row("wrong", 0.3, 0.0, {"site": -1})])
	_look(m, 30.0)
	m.part = 0.3
	_look(m, 3.0)
	assert_eq(m.said, ["wrong"], "a script that is no CleanMark: only the line")
	GameState.flags[CleanMarks.STATE] = {"top": 0.1, "seen": "no", "wait": 4, "own": 7}
	m = _new([_row("quick", 0.3)], 0.5)
	_look(m, 30.0)
	assert_eq(_n("quick", "stands"), 1)


func test_e_works_beside_a_bale_and_goes_with_the_mark() -> void:
	var m := _new([_row("quick", 0.3)], 0.5)
	_look(m, 1.0)
	var mark: CleanMark = m.marks["quick"]
	var rung: Array = []
	var use: Interactables = (m.world as World).interactables
	var n: Node3D = mark.use_at(Transform3D(), "%s   ring", func() -> void: rung.append(1))
	assert_eq(use.prompt(Vector3.ZERO), "E   ring", "the form in which the HUD shows the player's own key")
	assert_true(use.at_build(Vector3.ZERO, Vector3.UP))
	assert_true(use.try_use(Vector3.ZERO))
	assert_eq(rung.size(), 1)
	mark.drop_use(n)
	assert_eq(use.prompt(Vector3.ZERO), "")
	mark.use_at(Transform3D(), "%s   again", func() -> void: pass)
	m.at.x = 900.0
	_look(m, 1.0)
	await wait_process_frames(2)
	assert_eq(use.prompt(Vector3.ZERO), "")


## Ground kept free in a lake (CleanMark.keep_free): what floats there keeps off it, nothing is lost, and all
## else lies as it always did.
func test_floating_trash_keeps_off_a_mark_in_the_water() -> void:
	var grid := SphereGrid.for_hex_size(7, 10.0)
	var terrain := SphereTerrain.new(grid, 4471)
	var lake: int = grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	var at := Transform3D(SphereGrid.frame(grid.centers[lake]), grid.centers[lake] * grid.radius_m)
	var dirs := func(kept_free: YardKeepOut) -> Array:
		var cells := SphereCells.new(grid.cell_count())
		cells.state[lake] = 5
		cells.junk[lake] = 1.0
		var f := SphereField.new(grid, terrain, cells, 4471)
		if kept_free != null:
			f.keep_out = kept_free.blocks
		return Array(f.materialize(lake)).map(func(pid: int) -> Vector3: return f.piece_pos[pid].normalized())
	var small := YardKeepOut.new()
	small.radius = grid.radius_m
	small.add_world("mark", [[at, Rect2(-3.0, -3.0, 6.0, 6.0)]], true)
	var before: Array = dirs.call(null)
	var after: Array = dirs.call(small)
	assert_eq(after.size(), before.size(), "nothing is lost")
	var moved: int = 0
	for i: int in before.size():
		assert_false(small.blocks(after[i]), "piece %d keeps off" % i)
		if small.blocks(before[i]):
			moved += 1
		else:
			assert_eq(after[i], before[i], "piece %d lies as it did" % i)
	assert_gt(moved, 0, "some had to move")
	assert_eq(dirs.call(small), after, "the same after a load")
	var whole := YardKeepOut.new()
	whole.radius = grid.radius_m
	whole.add_world("mark", [[at, Rect2(-30.0, -30.0, 60.0, 60.0)]], true)
	assert_eq(dirs.call(whole), before, "no other room: it stays, so that the lake can still be cleaned")


## Every planet's own list: ids once, shares in range, a script that loads, one line.
func test_the_planets_own_marks() -> void:
	for planet: String in PlanetCfg.ids():
		var list: Array = PlanetFiles.read(planet, "marks.json").get("marks", [])
		var ids: Array = []
		for row: Dictionary in list:
			var id: String = row["id"]
			assert_false(id in ids, "%s %s twice" % [planet, id])
			ids.append(id)
			assert_between(float(row["pct"]), 0.001, 1.0, id)
			assert_eq(CleanMarks.LINES.filter(func(who: String) -> bool: return row.has(who)).size(), 1, "%s %s: one line" % [planet, id])
			assert_lt(int(row.get("site", 0)), HubPlan.entries(planet).size(), "%s %s: a base there is" % [planet, id])
			var path: String = "res://planet/planets/%s/marks/%s.gd" % [planet, id]
			if ResourceLoader.exists(path):
				var m: Variant = (load(path) as GDScript).new()
				assert_true(m is CleanMark, path)
				if m is Node:
					(m as Node).free()
	pass_test("every list there is was read")
