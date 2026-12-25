extends GutTest
## Ochre's odd finds: a planet's own file (data/planets/ochre/odd_finds.json) in the hands of
## story/odd_finds.gd, their models and what eight of them do (planet/planets/ochre/fun/).
## Verdance's are in test_fun_finds.gd.

const Props: GDScript = preload("res://planet/planets/ochre/fun/ochre_fun_finds_props.gd")

var _saved: Dictionary
var _calm: bool


## Play is free when the test says so, and what he would hold up is only noted.
class Finds extends OddFinds:
	var ok: bool = true
	var juno: bool = true
	var clean: float = 1.0
	var here: Array = []
	var held_up: Array = []

	func free_now() -> bool:
		return ok

	func _juno() -> bool:
		return juno

	func _share() -> float:
		return clean

	func _here() -> Array:
		return here

	func _show(id: String) -> void:
		held_up.append(id)


## Holds them up for real, in a world with nobody else in it.
class Shown extends Finds:
	func _show(id: String) -> void:
		var lumi := world.get("patch") as Patch
		held = Held.new()
		held.id = id
		held.finds = self
		held.thing = _build(id)
		held.beats = beats(id)
		lumi.add_child(held)
		held.set_process(false)


class Yard extends Node3D:
	var patch: Patch
	var orbit: SliceOrbit


class Talk extends Banter:
	var asked: Dictionary = {}

	func play_free() -> bool:
		return true

	func play(m: Dictionary) -> void:
		asked = m


func before_each() -> void:
	_saved = GameState.to_dict()
	_calm = Settings.reduced_motion
	GameState.new_game()


func after_each() -> void:
	Settings.reduced_motion = _calm
	OddFinds._cfgs.erase("many")
	GameState.from_dict(_saved)


func _new(planet: String = "ochre") -> Finds:
	var f := Finds.new()
	f.use(planet)
	add_child_autofree(f)
	f.rng.seed = 5
	return f


## Scoops a piece every two seconds for `secs` of play.
func _scoop(f: Finds, secs: float) -> void:
	for i: int in int(secs / 2.0):
		GameState.stats["time_played"] = float(GameState.stats.get("time_played", 0.0)) + 2.0
		f._on_scooped("metal", Vector3.ZERO)


func _rows() -> Array:
	return OddFinds.cfg("ochre")["finds"]


func _row(id: String) -> Dictionary:
	return OddFinds.def(id, "ochre")


func _nodes_in(n: Node) -> int:
	return n.find_children("*", "", true, false).size()


func _triangles(n: Node3D) -> int:
	var out: int = 0
	var all: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		all.append(n)
	for m: MeshInstance3D in all:
		for s: int in m.mesh.get_surface_count():
			@warning_ignore("integer_division")
			out += (m.mesh as ArrayMesh).surface_get_array_index_len(s) / 3
	return out


# --- The file --------------------------------------------------------------------------------------

func test_every_row_is_whole() -> void:
	assert_eq(_rows().size(), 24)
	var series: Array = OddFinds.cfg("ochre")["series"].map(func(s: Dictionary) -> String: return s["id"])
	var seen: Dictionary = {}
	var texts: Array = []
	for s: Dictionary in OddFinds.cfg("ochre")["series"]:
		texts.append(s["done"])
	for r: Dictionary in _rows():
		var id: String = r["id"]
		assert_false(seen.has(id), id + " is there once")
		seen[id] = true
		for key: String in ["line", "lumi", "juno"]:
			if r.has(key) or key == "line":
				texts.append(str(r.get(key, "")))
		assert_false(r.has("lumi") and r.has("juno"), id + ": one of them answers")
		assert_between(float(r["min_share"]), 0.0, 1.0)
		assert_true(OddFinds.RARITY.has(r["rarity"]), id + " rarity")
		assert_true(r["where"] in ["any", "haul road"] if r["where"] is String else int(r["where"]) in range(8), id + " where")
		assert_true(not r.has("series") or series.has(r["series"]), id + " series")
		assert_true(not r.has("after") or seen.has(r["after"]), id + ": what it follows stands before it")
	for text: String in texts:
		assert_between(text.length(), 3, 130, text)
		assert_false(text.contains("\u2014") or text.contains("!"), "calm: " + text)
		assert_eq(texts.count(text), 1, text)


func test_verdance_keeps_its_own_and_a_planet_without_a_file_has_none() -> void:
	assert_eq(OddFinds.cfg(), OddFinds.cfg("verdance"))
	assert_true(OddFinds.def("glove_left").is_empty(), "Ochre's are not in Verdance's list")
	assert_true(_row("trophy").is_empty(), "nor Verdance's in Ochre's")
	assert_eq(OddBales.kinds().size(), 8)
	assert_eq(OddFinds.cfg("nowhere"), {})
	for key: String in OddFinds.TIMES:
		assert_true(OddFinds.cfg("ochre").has(key), "a time it does not set is Verdance's: " + key)


# --- When and where --------------------------------------------------------------------------------

func test_the_first_one_does_something() -> void:
	var f := _new()
	_scoop(f, 238.0)
	assert_eq(f.held_up, [])
	_scoop(f, 190.0)
	assert_eq(f.held_up, ["egg_box"])


func test_all_of_them_turn_up_once_and_the_jokes_keep_their_order() -> void:
	for start: int in 5:
		GameState.new_game()
		var f := _new()
		f.rng.seed = start
		f.here = [str(start)]
		_scoop(f, 25.0 * 430.0)
		assert_eq(f.held_up.size(), 24, "all of them, then no more")
		for r: Dictionary in _rows():
			assert_eq(f.held_up.count(r["id"]), 1, r["id"])
			if r.has("after"):
				assert_lt(f.held_up.find(r["after"]), f.held_up.find(r["id"]), r["id"])


func test_some_wait_until_more_is_clean() -> void:
	var f := _new()
	f.clean = 0.0
	_scoop(f, 25.0 * 430.0)
	assert_eq(f.held_up.size(), _rows().filter(func(r: Dictionary) -> bool: return float(r["min_share"]) == 0.0).size())
	for id: String in f.held_up:
		assert_eq(float(_row(id)["min_share"]), 0.0, id)
	f.clean = 0.1
	_scoop(f, 24.0 * 430.0)
	assert_eq(f.held_up.size(), 24, "all by a tenth of the planet")


func test_what_belongs_here_comes_first_and_the_rest_can_be_found_anywhere() -> void:
	var f := _new()
	f.keep("egg_box")
	f.here = ["5"]
	assert_eq(f.next_id(), "chess_board", "the truck stop's")
	f.here = ["2", "haul road"]
	assert_has(["pet_rock", "tape_roll"], f.next_id())
	f.here = ["-1"]
	assert_eq(f.where_of(f.next_id()), "any")
	for r: Dictionary in _rows():
		if r["where"] is String and r["where"] == "any" and not r.has("after"):
			f.keep(r["id"])
	f.keep("glove_left_2")
	f.keep("glove_right")
	assert_ne(f.next_id(), "", "the others come all the same")
	assert_ne(f.where_of(f.next_id()), "any")


func test_one_that_is_ready_stays_the_next_when_he_walks_on() -> void:
	var f := _new()
	f.keep("egg_box")
	f.ok = false
	f.here = ["5"]
	_scoop(f, 900.0)
	assert_eq(f._made_id, "chess_board")
	f.here = ["2"]
	f.ok = true
	_scoop(f, 4.0)
	assert_eq(f.held_up, ["chess_board"])


func test_rare_ones_tend_to_come_late() -> void:
	var f := _new()
	var sum: Dictionary = {"common": 0.0, "uncommon": 0.0, "rare": 0.0}
	for i: int in 60:
		var order: Array = f.shuffled()
		assert_eq(order[0], "egg_box")
		for r: Dictionary in _rows():
			sum[r["rarity"]] += order.find(r["id"]) / float(_rows().filter(func(o: Dictionary) -> bool: return o["rarity"] == r["rarity"]).size())
	assert_lt(sum["common"], sum["uncommon"])
	assert_lt(sum["uncommon"], sum["rare"])


func test_a_save_keeps_them_and_nothing_comes_twice() -> void:
	var f := _new()
	_scoop(f, 2400.0)
	var had: Array = OddFinds.got().duplicate()
	assert_gte(had.size(), 4)
	f.free()
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
	assert_eq(OddFinds.got(), had)
	var g := _new()
	_scoop(g, 24.0 * 430.0)
	assert_eq(g.held_up.size(), 24 - had.size())
	for id: String in g.held_up:
		assert_false(id in had, id)


func test_an_old_save_gets_its_first_after_some_scooping() -> void:
	GameState.stats["time_played"] = 9000.0
	assert_false(GameState.flags.has(OddFinds.FLAG))
	var f := _new()
	_scoop(f, 50.0)
	assert_eq(f.held_up, [])
	_scoop(f, 140.0)
	assert_eq(f.held_up, ["egg_box"])


## The land itself says where its haul roads are (planet/planets/ochre/hooks.gd names it).
class Road extends OchreHinter:
	func on_road(p: Vector3) -> bool:
		return p.x > 0.0


func test_the_haul_road_is_asked_of_the_land() -> void:
	var f := _new()
	assert_true(f._can("places"))
	var world: Node3D = add_child_autofree(Node3D.new())
	assert_eq(Props.places(world, Vector3.ONE), [], "no land yet")
	var land := Road.new()
	land.name = "OchreLand"
	world.add_child(land)
	assert_eq(Props.places(world, Vector3.ONE), ["haul road"])
	assert_eq(Props.places(world, -Vector3.ONE), [])


# --- What is said -----------------------------------------------------------------------------------

func test_a_second_line_and_the_word_that_closes_a_series() -> void:
	var f := _new()
	f.keep("egg_box")
	assert_eq(f.beats("egg_box"), [{"lumi": _row("egg_box")["line"]}, {"lumi": "So it worked, in a way."}])
	assert_eq(f.beats("pet_rock").size(), 1)
	assert_eq(f.beats("key_ring")[1], {"juno": _row("key_ring")["juno"]})
	f.juno = false
	assert_eq(f.beats("key_ring").size(), 1, "Juno is not there yet")
	for s: Dictionary in OddFinds.cfg("ochre")["series"]:
		var its: Array = _rows().filter(func(r: Dictionary) -> bool: return r.get("series") == s["id"])
		assert_eq(its.size(), 3)
		for r: Dictionary in its:
			f.keep(r["id"])
			assert_eq({"lumi": s["done"]} in f.beats(r["id"]), r == its[-1], "%s: over with the last" % r["id"])


func test_banter_takes_the_lines_after_the_first() -> void:
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	var b := Talk.new()
	add_child_autofree(b)
	b.set_process(false)
	assert_true(b.say("One."))
	assert_eq(b.asked["beats"], [{"lumi": "One."}])
	assert_true(b.say("One.", [{"juno": "Two."}]))
	assert_eq(b.asked["beats"], [{"lumi": "One."}, {"juno": "Two."}])


# --- The models ------------------------------------------------------------------------------------

func test_every_row_has_a_small_model() -> void:
	for r: Dictionary in _rows():
		var id: String = r["id"]
		var n: Node3D = autofree(Props.model(id))
		var box := OddFinds.bounds(n)
		var tris: int = _triangles(n)
		assert_between(box.get_longest_axis_size(), 0.35, 1.5, id + " size")
		assert_between(box.position.y, -0.2, 0.06, id + " stands on the ground")
		assert_between(tris, 50, 9000, id + " triangles")
	assert_eq(_nodes_in(autofree(Props.model("nothing_like_that"))), 0)


func test_acts_run_once_and_leave_nothing() -> void:
	var acting: int = 0
	for r: Dictionary in _rows():
		var id: String = r["id"]
		var n: Node3D = Props.model(id)
		assert_null(Props.act(id, n), id + ": nothing before it is in the world")
		add_child(n)
		n.position = Vector3(3, 1, 2)
		var before: int = _nodes_in(n)
		var parts: Array = n.find_children("*", "Node3D", true, false)
		var was: Array = parts.map(func(p: Node3D) -> Transform3D: return p.transform)
		var t: Tween = Props.act(id, n)
		assert_eq(t != null, r.has("act"), id + " does something if its row says so")
		if t != null:
			acting += 1
			t.custom_step(60.0)
			assert_false(t.is_running(), id + " comes to rest")
			assert_eq(_nodes_in(n), before, id + " leaves nothing behind")
			assert_eq(n.position, Vector3(3, 1, 2), id + ": its place is Lumi's hands")
			assert_null(Props.act(id, n), id + " only once")
			var now: Array = parts.map(func(p: Node3D) -> Transform3D: return p.transform)
			if not id in ["swivel_chair", "alarm_clock"]:  # they end as they began
				assert_ne(now, was, id + " has moved")
			for p: Node3D in parts:
				assert_true(p.global_transform.is_finite(), id)
		n.free()
	assert_eq(acting, 8)


func test_freed_in_the_middle() -> void:
	for id: String in ["teeth", "card_house"]:
		var n: Node3D = Props.model(id)
		add_child(n)
		var t: Tween = Props.act(id, n)
		t.custom_step(1.0)
		n.free()
		await wait_process_frames(3)  # a tween without its node ends at the next drawn frame
		assert_false(t.is_valid(), id + ": its tween went with it")


## The crate shows a find as its act left it.
func test_kept_is_how_the_act_ends() -> void:
	for id: String in ["zero_days", "egg_box", "card_house"]:
		var n: Node3D = add_child_autofree(Props.model(id))
		Props.act(id, n).custom_step(60.0)
		var k: Node3D = autofree(Props.kept(id))
		var a: Array = n.find_children("*", "Node3D", true, false)
		var b: Array = k.find_children("*", "Node3D", true, false)
		assert_eq(a.size(), b.size())
		for i: int in a.size():
			var at: Transform3D = (a[i] as Node3D).transform
			var kept: Transform3D = (b[i] as Node3D).transform
			assert_almost_eq(at.origin, kept.origin, Vector3.ONE * 0.002, "%s %s" % [id, a[i].name])
			assert_almost_eq(at.basis.y, kept.basis.y, Vector3.ONE * 0.002, "%s %s" % [id, a[i].name])
	var board: Node3D = autofree(Props.kept("zero_days"))
	assert_lt(((board.get_node("Card") as Node3D).transform * Vector3(0, -0.29, 0.05)).z, -0.03, "the 0 hangs behind the board")
	var house: Node3D = (autofree(Props.kept("card_house")) as Node3D).get_node("House") as Node3D
	for c: Node3D in house.get_children():
		assert_between(c.position.z, -0.22, 0.22, "%s lies on the plank" % c.name)
		assert_between(c.position.x, -0.525, 0.525, "%s lies on the plank" % c.name)


# --- In his hands and in the crate -----------------------------------------------------------------

func test_he_holds_each_of_them_up_and_lets_go() -> void:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.patch = Patch.new()
	yard.add_child(yard.patch)
	yard.patch.set_process(false)
	yard.patch.set_physics_process(false)
	var f := Shown.new()
	f.use("ochre")
	f.world = yard
	yard.add_child(f)
	for calm: bool in [false, true]:
		Settings.reduced_motion = calm
		for r: Dictionary in _rows():
			var id: String = r["id"]
			f._show(id)
			var up: OddFinds.Held = f.held
			var box := OddFinds.bounds(up.thing)
			assert_between(box.get_longest_axis_size() * OddFinds.Held.SIZE, 0.3, 1.2, id + ": a good size to look at")
			assert_between(box.position.y, -0.03, 0.03, id + " stands in his hands")
			assert_between(up.hold, 3.0, 10.0, id)
			var model := up.thing.get_node("Model") as Node3D
			for i: int in 20:
				up._process(0.1)
			assert_eq(model.has_meta(&"odd_act_done"), r.has("act") and not calm, id + " does its thing, if it has one")
			assert_not_null(f.held, id + " is still up")
			for i: int in 110:
				if f.held:
					up._process(0.1)
			assert_null(f.held, id + " is on its way to the crate")
			await wait_physics_frames(1)


func test_each_fits_its_place_in_the_crate() -> void:
	var f := _new()
	for i: int in 24:
		var id: String = _rows()[i]["id"]
		var m: Node3D = autofree(f._kept(id, i))
		var size: Vector3 = OddFinds.bounds(m).size * m.transform.basis.get_scale()
		assert_lte(size.x, OddProps.PLACE_W, id)
		assert_lte(size.y, OddProps.TIER_H - 0.05, id)
		assert_lte(size.z, OddProps.DEEP, id)
		assert_eq(f._place(i), OddProps.place(i), "where Verdance's stand")


func test_a_board_is_one_mesh_with_all_of_them_in_it() -> void:
	var f := _new()
	var things: Dictionary = {}
	var tris: int = 0
	var box := AABB()
	for i: int in 6:
		things[i] = _rows()[i + 11]["id"]
		var m: Node3D = f._kept(things[i], i)
		tris += _triangles(m)
		for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = m.transform * OddFinds._within(g, m) * g.mesh.get_aabb()
			box = b if box.size == Vector3.ZERO else box.merge(b)
		m.free()
	var board: MeshInstance3D = autofree(f._board(things))
	assert_eq(board.get_child_count(), 0)
	assert_lte(board.mesh.get_surface_count(), 2)
	assert_eq(_triangles(board), tris, "nothing is lost")
	var got: AABB = board.mesh.get_aabb()
	assert_true(box.grow(0.002).encloses(got), "each at its place")
	assert_gt(got.size.x, OddProps.PLACE_W * 5.0)
	var made := board.mesh as ArrayMesh
	for s: int in made.get_surface_count():
		assert_not_null(made.surface_get_material(s))
		assert_true(made.surface_get_format(s) & Mesh.ARRAY_FORMAT_CUSTOM0 != 0, "the paint's colours are still there")


func test_one_he_brings_joins_the_crate_as_it_is_kept() -> void:
	var f := _new()
	f.crate = add_child_autofree(OddProps.build("crate"))
	f.keep("glove_left")
	f.keep("card_house")
	var had: int = f.crate.get_child_count()
	var thing: Node3D = f._build("card_house")
	f._put("card_house", thing)
	assert_eq(f.crate.get_child_count(), had + 1)
	assert_true(thing.is_queued_for_deletion())
	assert_eq(f._solo.keys(), ["card_house"])
	var kept: MeshInstance3D = f._solo["card_house"]
	assert_eq(kept.get_child_count(), 0, "sixteen things, drawn as one")
	assert_lte(kept.mesh.get_surface_count(), 2)
	assert_true(kept.mesh.get_aabb().has_point(OddProps.place(1) + Vector3(0, 0.02, 0)), "at its place")
	assert_eq(kept.visibility_range_end, 60.0, "not drawn from across the town")
	await wait_physics_frames(1)


## The next planet may bring more than 24: the crate stays as it is and they stand closer.
func test_thirty_two_fit_the_same_crate() -> void:
	var many: Dictionary = OddFinds.cfg("ochre").duplicate()
	many["finds"] = range(32).map(func(i: int) -> Dictionary: return {"id": "thing_%d" % i, "line": "A thing."})
	OddFinds._cfgs["many"] = many
	var f := _new("many")
	var spots: Dictionary = {}
	for i: int in 32:
		var at := f._place(i)
		spots[at] = true
		assert_lt(absf(at.x), OddProps.PLACE_W * OddProps.ROW * 0.5 - 0.08)
		assert_between(at.y, OddProps.BOARD_Y, OddProps.BOARD_Y + OddProps.TIER_H * 3.1)
	assert_eq(spots.size(), 32)
	_scoop(f, 34.0 * 430.0)
	assert_eq(f.held_up.size(), 32, "a row needs no more than an id and a line")


## They came out washed: a red glove pink, a white mug glowing in the sun.
func test_the_colours_come_out_as_they_are_written() -> void:
	var n: Node3D = Props.model("megaphone")
	autofree(n)
	var dark: float = 1.0
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for s: int in m.mesh.get_surface_count():
			var paint: Variant = m.mesh.surface_get_arrays(s)[Mesh.ARRAY_CUSTOM0]
			for i: int in range(0, (paint as PackedFloat32Array).size() if paint is PackedFloat32Array else 0, 4):
				if paint[i] > paint[i + 2] * 2.0:  # its red
					dark = minf(dark, paint[i + 1])
	assert_lt(dark, 0.08, "the red paint's green, as light and not as written (0.21)")
