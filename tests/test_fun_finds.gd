extends GutTest
## The odd things in the trash (story/odd_finds.gd), their crate and models (story/odd_props.gd) and the odd
## bales (story/odd_bales.gd); data/odd_finds.json.

var _saved: Dictionary
var _planet: String


class Talk extends Banter:
	var ok: bool = true

	func hands_free() -> bool:
		return ok


## Play is free when the test says so, and what he would hold up is only noted.
class Finds extends OddFinds:
	var ok: bool = true
	var juno: bool = true
	var held_up: Array = []

	func free_now() -> bool:
		return ok

	func _juno() -> bool:
		return juno

	func _show(id: String) -> void:
		held_up.append(id)


func before_each() -> void:
	_saved = GameState.to_dict()
	GameState.new_game()


func after_each() -> void:
	Subtitles.chat_up = false
	GameState.from_dict(_saved)


func _new() -> Finds:
	var f := Finds.new()
	add_child_autofree(f)
	f.rng.seed = 5
	return f


## Scoops a piece every two seconds for `secs` of play.
func _scoop(f: Finds, secs: float, every: float = 2.0) -> void:
	for i: int in int(secs / every):
		GameState.stats["time_played"] = float(GameState.stats.get("time_played", 0.0)) + every
		f._on_scooped("metal", Vector3.ZERO)


func _reload() -> void:
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))


func test_the_data_is_whole() -> void:
	var ids: Array = []
	var lines: Array = []
	var places: Array = []
	for d: Dictionary in OddFinds.cfg()["finds"] + OddBales.kinds():
		var line: String = d["line"]
		assert_between(line.length(), 5, 60, line)
		assert_false(line in lines, line)
		lines.append(line)
	for d: Dictionary in OddFinds.cfg()["finds"]:
		assert_false(d["id"] in ids, d["id"])
		ids.append(d["id"])
		if d.has("at"):
			assert_false(int(d["at"]) in places)
			places.append(int(d["at"]))
	assert_eq(ids.size(), 24)
	assert_lte(ids.size(), OddProps.ROW * 4, "each has a place in the crate")
	assert_eq(OddBales.kinds().size(), 8)
	var hushed: Dictionary = Banter._by_id("nine_lefts")
	assert_false(hushed.is_empty(), "the small talk that boot ten makes stale")


func test_everything_has_a_model_that_fits_its_place() -> void:
	var painted: Array = OddFinds.cfg()["painted"]["words"]
	for d: Dictionary in OddFinds.cfg()["finds"]:
		var k := OddProps.kit(d["id"])
		var box := OddProps.bounds(k)
		assert_gt(box.size.length(), 0.1, d["id"])
		assert_gt(box.position.y, -0.012, "%s stands on the ground" % d["id"])
		assert_lte(box.size.x * OddProps.shelf_scale(k), OddProps.PLACE_W, d["id"])
		assert_lte(box.end.y * OddProps.shelf_scale(k), OddProps.TIER_H - 0.05, d["id"])
		for w: Array in k.words:
			assert_true(w[0] in painted, "translated: %s" % w[0])
	for d: Dictionary in OddBales.kinds():
		if OddBales.PROPS.has(d["id"]):
			assert_false(OddProps.kit(OddBales.PROPS[d["id"]]).paint.is_empty() and OddProps.kit(OddBales.PROPS[d["id"]]).anim.is_empty())


func test_the_first_comes_between_minute_three_and_five() -> void:
	var f := _new()
	_scoop(f, 178.0)
	assert_eq(f.held_up, [])
	_scoop(f, 126.0)
	assert_eq(f.held_up, ["trophy"])


func test_the_rest_come_every_six_to_ten_minutes_of_scooping_and_never_twice() -> void:
	var f := _new()
	_scoop(f, 310.0)
	var n: int = f.held_up.size()
	_scoop(f, 350.0)
	assert_eq(f.held_up.size(), n)
	_scoop(f, 260.0)
	assert_eq(f.held_up.size(), n + 1)
	_scoop(f, 24.0 * 610.0)
	assert_eq(f.held_up.size(), 24, "all of them, then no more")
	var once: Dictionary = {}
	for id: String in f.held_up:
		once[id] = true
	assert_eq(once.size(), 24)
	assert_lt(f.held_up.find("boot_10"), f.held_up.find("boot_11"))
	assert_lt(f.held_up.find("boot_12"), f.held_up.find("boot_right"), "three left ones, then the right one")
	assert_gte(f.held_up.find("boot_right"), 20)


func test_standing_about_is_not_scooping() -> void:
	var f := _new()
	_scoop(f, 310.0)
	_scoop(f, 6000.0, 600.0)  # ten pieces, ten minutes apart
	assert_eq(f.held_up.size(), 1)


func test_it_waits_while_a_lesson_a_film_or_a_line_has_the_player() -> void:
	var f := _new()
	f.ok = false
	_scoop(f, 900.0)
	assert_eq(f.held_up, [])
	assert_eq(OddFinds.got(), [])
	f.ok = true
	_scoop(f, 4.0)
	assert_eq(f.held_up, ["trophy"])


func test_the_glove_waits_for_juno() -> void:
	var f := _new()
	f.juno = false
	_scoop(f, 26.0 * 610.0)
	assert_eq(f.held_up.size(), 23)
	assert_false("glove" in f.held_up)
	f.juno = true
	_scoop(f, 610.0)
	assert_eq(f.held_up.back(), "glove")


func test_a_save_keeps_them_and_nothing_comes_twice() -> void:
	var f := _new()
	_scoop(f, 1800.0)
	var had: Array = OddFinds.got().duplicate()
	assert_gte(had.size(), 3)
	var next: float = f.st()["next"]
	var order: Array = f.st()["order"].duplicate()
	f.free()
	_reload()
	assert_eq(OddFinds.got(), had)
	var g := _new()
	assert_eq(g.held_up, [], "a load holds nothing up")
	assert_almost_eq(float(g.st()["next"]), next, 0.01)
	assert_eq(g.st()["order"], order)
	_scoop(g, 24.0 * 610.0)
	for id: String in g.held_up:
		assert_false(id in had, id)
	assert_eq(g.held_up.size(), 24 - had.size())


func test_an_old_save_gets_its_first_after_some_scooping() -> void:
	GameState.stats["time_played"] = 9000.0
	var f := _new()
	_scoop(f, 50.0)
	assert_eq(f.held_up, [])
	_scoop(f, 140.0)
	assert_eq(f.held_up, ["trophy"])


func test_boot_ten_ends_the_nine_boots_chat() -> void:
	var f := _new()
	f.keep("boot_10")
	assert_true("nine_lefts" in Banter.st()["seen"])


func test_the_crate_holds_all_of_them_in_a_few_meshes() -> void:
	var row: Dictionary = {}
	for i: int in OddProps.ROW:
		row[i] = OddFinds.cfg()["finds"][i + 5]["id"]
	var n := OddProps.shelf(row)
	assert_lte(n.find_children("*", "MeshInstance3D", true, false).size(), 3)
	n.free()
	var spots: Dictionary = {}
	for i: int in 24:
		spots[OddProps.place(i)] = true
	assert_eq(spots.size(), 24)


func test_a_thought_about_it_is_no_small_talk() -> void:
	var b := Talk.new()
	add_child_autofree(b)
	b.set_process(false)
	Banter.st()["t"] = 700.0
	b.playing = {"id": "odd", "guest": true, "beats": [{"lumi": "x"}]}
	b._shown = 5.0
	b.stop()
	assert_eq(Banter.st()["seen"], [])
	assert_eq(int(Banter.st()["heard"]), 0)
	assert_eq(float(Banter.st()["next"]), 790.0, "the next chat waits a moment")
	assert_eq(b.playing, {})


# --- Odd bales -------------------------------------------------------------------------------------

func test_one_bale_in_25_to_40_is_odd_and_every_kind_comes_before_one_repeats() -> void:
	var since: int = 0
	var met: Array = []
	for i: int in 8 * 40 + 1:
		since += 1
		var info: Dictionary = {"fill": 1.0}
		var first: bool = OddBales.mark(info)
		if info.has("odd"):
			assert_between(since, 25, 40)
			since = 0
			if met.size() < 8:
				assert_true(first)
				assert_false(info["odd"] in met)
			met.append(info["odd"])
	assert_gte(met.size(), 8)
	_reload()
	assert_eq((OddBales.st()["seen"] as Array).size(), 8)


func test_an_odd_bale_is_an_ordinary_bale_with_something_on_top() -> void:
	for d: Dictionary in OddBales.kinds():
		var plain: Dictionary = {"fill": 0.95, "volume": 11.0, "dominant": "metal", "colors": [Color(0.5, 0.4, 0.3)]}
		var info: Dictionary = plain.duplicate()
		info["odd"] = d["id"]
		var a := JunkCube.create(BigNum.from_float(42.0), plain)
		var b := JunkCube.create(BigNum.from_float(42.0), info)
		add_child_autofree(a)
		add_child_autofree(b)
		assert_null(a.odd)
		assert_not_null(b.odd, d["id"])
		assert_eq(b.mass, a.mass)
		assert_eq(b.size, a.size)
		assert_eq((b._shape.shape as BoxShape3D).size, (a._shape.shape as BoxShape3D).size)
		assert_eq(b.collision_layer, a.collision_layer)
		b.odd.fresh(false)
		b.odd._act()
		b.set_carried(true)
		b.set_carried(false)
		var kept: Dictionary = JSON.parse_string(JSON.stringify(b.to_dict()))
		assert_eq(kept["odd"], d["id"])
		assert_false(a.to_dict().has("odd"), "an ordinary bale is saved as before")
		var back := JunkCube.from_dict(kept)
		assert_eq(back.info["odd"], d["id"])
		assert_eq(back.value.to_float(), 42.0)
		back.free()
	await wait_physics_frames(3)


func test_an_unknown_kind_is_an_ordinary_bale() -> void:
	var c := JunkCube.create(BigNum.from_float(1.0), {"odd": "from_a_later_version"})
	add_child_autofree(c)
	assert_null(c.odd)


func test_what_sticks_out_is_on_the_side_that_is_up() -> void:
	var r: float = JunkCube.planet_radius
	JunkCube.planet_radius = 0.0
	for turn: Vector3 in [Vector3.ZERO, Vector3(PI, 0, 0), Vector3(0, 0, PI * 0.5), Vector3(-PI * 0.5, 0.4, 0)]:
		var c := JunkCube.create(BigNum.from_float(1.0), {"odd": "hat"})
		add_child_autofree(c)
		c.freeze = true
		c.rotation = turn
		c.odd._seat()
		assert_gt((c.odd.global_position - c.global_position).y, c.size * 0.45, str(turn))
		assert_gt(c.odd.global_basis.y.normalized().y, 0.95, str(turn))
	JunkCube.planet_radius = r
