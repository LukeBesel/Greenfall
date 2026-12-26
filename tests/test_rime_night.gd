extends GutTest
## "The long night" on Rime (planet/planets/rime/tales/long_night.gd): how the light runs, that every
## board can be done and never gets stuck, what a save holds, and the words. The whole chapter with the
## real Lumi is played by tools/rime_tale_preview.gd (--rime-tale=light).

const Night := preload("res://planet/planets/rime/tales/long_night.gd")
const Rules := preload("res://planet/planets/rime/tales/night_board.gd")
const View := preload("res://planet/planets/rime/tales/night_view.gd")
const MOST: int = 4000  # ways of light a board may have, for the search below

class Steps extends Objectives:
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass


class World extends Node3D:
	var patch: Node3D
	var objectives: Objectives
	var interactables: Interactables
	var launching := false
	var orbit: SliceOrbit


class MapOrbit extends SliceOrbit:
	var over := true

	func overlay_open() -> bool:
		return over

	func set_input(_on: bool) -> void:
		pass


class Land extends Node3D:
	func is_settled() -> bool:
		return false


var _saved: Array
var _data: Dictionary


func before_each() -> void:
	_saved = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	_data = JSON.parse_string(FileAccess.get_file_as_string(Night.PATH))


func after_each() -> void:
	GameState.flags = _saved[0]
	GameState.stats = _saved[1]


func _boards() -> Array:
	return _data["boards"]


func _own_steps() -> Array:
	return PlanetFiles.read("rime", "route.json")["objectives"].filter(func(d: Dictionary) -> bool: return d.get("trail") == "light")


func _chapter(at: String) -> Night:
	var world := World.new()
	add_child_autofree(world)
	world.patch = Node3D.new()
	world.add_child(world.patch)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.objectives = Steps.new()
	world.add_child(world.objectives)
	world.objectives.chain = _own_steps()
	world.objectives.step = world.objectives.chain.map(func(d: Dictionary) -> String: return d["id"]).find(at)
	var tale := Night.new()
	tale.trail = "light"
	tale.land = autofree(Land.new())
	world.add_child(tale)
	tale.set_process(false)
	tale.open_in(world, GameState.flags.get("rime_light", {}))
	return tale


# --- How the light runs ----------------------------------------------------------------------------

func _tiny() -> Dictionary:
	return {"rect": [-3, -3, 3, 3], "lamp": [-3, 0, 2], "stands": [], "walls": [], "beds": [],
		"lenses": [{"at": [0, 0], "dir": 0}]}


func test_light_leaves_a_lens_the_way_it_points() -> void:
	var b: Dictionary = _tiny()
	var s: Dictionary = Rules.fresh(b)
	for d: int in 8:
		s["dirs"][0] = d
		var beams: Array = Rules.trace(b, s)["beams"]
		assert_eq(beams.size(), 2)
		assert_eq([beams[0]["to"], beams[0]["end"]], [Vector2i.ZERO, "lens"])
		assert_eq(beams[1]["dir"], d)
		assert_eq(beams[1]["end"], "lamp" if d == 6 else "out")
		assert_almost_eq(Vector2(View.spot([0, 0]).x, 0).x, 0.0, 0.001)
		assert_eq(Rules.dir_of(Vector2(Rules.DIRS[d])), d, "and back")
		var ahead: Vector3 = Basis(Vector3.UP, View.yaw_of(d)) * Vector3.BACK
		assert_eq(Rules.dir_of(Vector2(ahead.x, ahead.z)), d, "what is seen is turned the same way")


func test_a_bed_lets_the_light_through_and_a_wall_does_not_until_it_melts() -> void:
	var b: Dictionary = _tiny()
	b["beds"] = [[-2, 0, "white"], [2, 0, "white"]]
	b["walls"] = [[1, 0, 2]]
	var s: Dictionary = Rules.fresh(b)
	s["dirs"][0] = 2
	var t: Dictionary = Rules.trace(b, s)
	assert_eq([t["lit"], t["walls"]], [[0], [0]])
	assert_eq(Rules.melt(b, s), [0])
	assert_true(Rules.solved(b, s))
	s["dirs"][0] = 0
	assert_eq(s["thaw"], [0], "it stays melted")


func test_a_prism_sends_green_to_its_left_and_violet_to_its_right() -> void:
	var b: Dictionary = _tiny()
	b["lenses"][0]["prism"] = true
	b["lenses"][0]["dir"] = 2
	b["beds"] = [[2, -2, "green"], [2, 2, "violet"], [1, -1, "violet"], [1, 1, "white"]]
	var t: Dictionary = Rules.trace(b, Rules.fresh(b))
	assert_eq(t["lit"], [0, 3, 1], "the violet bed in the green light stays dark")
	assert_eq((t["beams"] as Array).map(func(m: Dictionary) -> String: return m["kind"]), ["white", "green", "violet"])


func test_light_that_runs_in_a_ring_comes_to_an_end() -> void:
	var b: Dictionary = _tiny()
	b["lenses"] = [{"at": [0, 0], "dir": 2}, {"at": [2, 0], "dir": 0}, {"at": [2, -2], "dir": 6}, {"at": [0, -2], "dir": 4}]
	assert_eq((Rules.trace(b, Rules.fresh(b))["beams"] as Array).size(), 5)


# --- The boards --------------------------------------------------------------------------------------

## Every way the light can go on a board with these walls gone: only a lens the light reaches is tried in
## its eight ways. on_way(s, trace) for each. Returns how many there are.
func _every(b: Dictionary, thaw: Array, on_way: Callable) -> int:
	var n: int = 0
	var loose: int = -1
	for i: int in b["lenses"].size():
		if Rules.loose(b, i):
			loose = i
	var places: Array = [0]
	if loose >= 0:
		var s: Dictionary = Rules.fresh(b)
		s["thaw"] = thaw
		places = [int(b["lenses"][loose]["stand"])] if Rules.frozen(b, s, int(b["lenses"][loose]["stand"])) else range(b["stands"].size())
	for p: int in places:
		var s: Dictionary = Rules.fresh(b)
		s["thaw"] = thaw.duplicate()
		if loose >= 0:
			s["at"][loose] = p
		n += _branch(b, s, {}, on_way)
	return n


func _branch(b: Dictionary, s: Dictionary, chosen: Dictionary, on_way: Callable) -> int:
	var t: Dictionary = Rules.trace(b, s)
	for i: int in t["lens"]:
		if not chosen.has(i):
			var n: int = 0
			for d: int in 8:
				s["dirs"][i] = d
				chosen[i] = true
				n += _branch(b, s, chosen, on_way)
			chosen.erase(i)
			return n
	on_way.call(s, t)
	return 1


func test_every_board_can_be_done_and_is_not_done_at_the_start() -> void:
	for k: int in _boards().size():
		var b: Dictionary = _boards()[k]
		var s: Dictionary = Rules.fresh(b)
		assert_eq(Rules.trace(b, s)["lit"], [], "board %d starts dark" % (k + 1))
		assert_eq(Rules.trace(b, s)["walls"], [], "and nothing melts by itself")
		var thaw: Array = []
		var ends: Array = [0]
		while true:  # what can be melted from the start, until nothing new is
			var more: Array = []
			ends[0] = 0
			var ways: int = _every(b, thaw, func(_s: Dictionary, t: Dictionary) -> void:
				if t["lit"].size() == b["beds"].size():
					ends[0] += 1
				for w: int in t["walls"]:
					if not more.has(w):
						more.append(w))
			assert_lt(ways, MOST, "a bounded search")
			if more.is_empty():
				break
			assert_eq(ends[0], 0, "board %d needs its ice melted" % (k + 1))
			thaw.append_array(more)
		assert_between(ends[0], 1, 3, "board %d has an end, and few of them" % (k + 1))
		var all: Dictionary = Rules.fresh(b)
		all["thaw"] = range(b["walls"].size())
		assert_false(Rules.solved(b, all), "started again it is not done, with all ice gone")
		gut.p("board %d: %d ends" % [k + 1, ends[0]])


## From any mess of lenses the hint and the test player find the way: nothing gets stuck.
func test_the_stored_way_leads_to_the_end_from_anywhere() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k: int in _boards().size():
		var b: Dictionary = _boards()[k]
		for turn: int in 60:
			var s: Dictionary = Rules.fresh(b)
			for n: int in (0 if turn == 0 else rng.randi_range(1, 25)):
				var i: int = rng.randi() % int(b["lenses"].size())
				if not Rules.loose(b, i):
					s["dirs"][i] = rng.randi() % 8
				elif s["at"][i] == Rules.CARRIED:
					s["at"][i] = rng.randi() % int(b["stands"].size())
					s["dirs"][i] = rng.randi() % 8
				elif not Rules.frozen(b, s, s["at"][i]):
					s["at"][i] = Rules.CARRIED
				Rules.melt(b, s)
			var moves: int = 0
			while not Rules.solved(b, s) and moves < 40:
				var next: Dictionary = Rules.next_move(b, s)
				if next.is_empty():
					break
				moves += 1
				var was: int = Rules.right_things(b, s)
				match next["do"]:
					"turn": s["dirs"][next["lens"]] = next["dir"]
					"lift":
						assert_false(Rules.frozen(b, s, s["at"][next["lens"]]), "it is free")
						s["at"][next["lens"]] = Rules.CARRIED
					"set":
						assert_eq(Rules.lens_on(b, s, next["stand"]), -1, "the stand is free")
						s["at"][next["lens"]] = next["stand"]
						s["dirs"][next["lens"]] = next["dir"]
				Rules.melt(b, s)
				if next["do"] == "turn":
					assert_gt(Rules.right_things(b, s), was, "the hint sees it come nearer")
			assert_true(Rules.solved(b, s), "board %d, mess %d: %s" % [k + 1, turn, s])


## Things keep 3 m from each other or stand cornerwise, everything is on the ice, and one lens at most
## is carried about on a board.
func test_lumi_has_room_round_everything() -> void:
	for k: int in _boards().size():
		var b: Dictionary = _boards()[k]
		var at: Array[Vector2i] = [Rules.cell(b["lamp"])]
		for list: Array in [b["stands"], b["beds"]]:
			for c: Array in list:
				at.append(Rules.cell(c))
		var loose: int = 0
		for l: Dictionary in b["lenses"]:
			if l.has("at"):
				at.append(Rules.cell(l["at"]))
			else:
				loose += 1
		for w: Array in b["walls"]:
			if not at.has(Rules.cell(w)):
				at.append(Rules.cell(w))
		assert_lte(loose, 1, "one lens to carry")
		for i: int in at.size():
			assert_true(Rules.inside(b, at[i]), "board %d: %s is on it" % [k + 1, at[i]])
			assert_lt(Vector2(at[i]).length() * View.CELL + 1.6, float(_data["sheets"][b["ice"]]["radius"]), "off the bank")
			for j: int in i:
				var off: Vector2i = (at[i] - at[j]).abs()
				assert_gt(off.x + off.y, 1, "board %d: a way between %s and %s" % [k + 1, at[i], at[j]])


## No light of one board falls on another: it ends at a snow wall or leaves the ice.
func test_the_boards_of_one_ice_keep_their_light_to_themselves() -> void:
	for b: Dictionary in _boards():
		var stops: Array = _data["sheets"][b["ice"]]["stops"]
		for y: int in range(int(b["rect"][1]), int(b["rect"][3]) + 1):
			for x: int in range(int(b["rect"][0]), int(b["rect"][2]) + 1):
				for d: int in 8:
					var out: Vector2i = Vector2i(x, y) + Rules.DIRS[d]
					if not Rules.inside(b, Vector2i(x, y)) or Rules.inside(b, out):
						continue
					var end: Vector2 = Rules.runs_out(out, d, stops, 11.0)
					var p := Vector2(out)
					while p.distance_to(end) > 0.5:
						for other: Dictionary in _boards():
							if other["ice"] == b["ice"] and other != b:
								assert_false(Rules.inside(other, Vector2i(p)), "from %s by %d into another board at %s" % [Vector2i(x, y), d, p])
						p += Vector2(Rules.DIRS[d])


# --- The chapter -------------------------------------------------------------------------------------

func test_the_steps_ask_for_what_the_boards_have() -> void:
	var steps: Array = _own_steps()
	var ids: Array = steps.map(func(d: Dictionary) -> String: return d["id"])
	var want: Array = [Night.LAMP]
	for k: int in _boards().size():
		want.append(Night.key_of(k))
		assert_eq(int(steps[k + 1]["target"]), _boards()[k]["beds"].size(), "%s counts its beds" % Night.key_of(k))
	want.append(Night.DAWN)
	assert_eq(ids, want)
	for d: Dictionary in steps:
		assert_eq([d["key"], d["type"], int(d["from"])], [d["id"], "stat", 6])


func test_the_words_fit_the_card_and_the_bar() -> void:
	for d: Dictionary in _own_steps():
		assert_lte(str(d["text"]).length(), 34, d["text"])
		assert_lte(str(d["short"]).length(), 22, d["short"])
		assert_lt(str(d["desc"]).length(), 70, d["desc"])
		assert_eq(d["lines"].size(), 1)
		assert_lt(str(d["lines"][0]).length(), 90, d["lines"][0])
	for l: String in PlanetFiles.read("rime", "story.json")["light"]:
		assert_lt(l.length(), 90, l)
	var pages: Array = (autofree(Night.new()) as Night).pages()
	for b: Dictionary in _boards():
		if b.has("page"):
			assert_lt(int(b["page"]), pages.size() - 1, "the last page is for the end")
	for p: Array in pages:
		assert_lt(str(p[1]).length(), 330, "a page fits its paper: " + p[0])
		assert_false(str(p[1]).contains("!"))


func test_a_board_in_the_middle_survives_a_save_also_with_the_lens_in_the_hand() -> void:
	var last: int = _boards().size() - 1
	GameState.stats[Night.LAMP] = 1
	for k: int in last:
		GameState.stats[Night.key_of(k)] = _boards()[k]["beds"].size()
	var tale: Night = _chapter(Night.key_of(last))
	assert_eq(tale.now(), last)
	assert_true(tale.playing(last))
	var b: Dictionary = tale.boards[last]
	var s: Dictionary = tale.board_state(last)
	for n: int in 60:  # up to the lens that is lifted
		var next: Dictionary = Rules.next_move(b, s)
		if next["do"] == "lift":
			tale._lift(last, next["lens"])
			break
		tale._turn(last, next["lens"])
	assert_gte(tale._held(), 0, "he has it in his hand")
	var held: int = tale._held()
	var was: Dictionary = s.duplicate(true)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	var again: Night = _chapter(Night.key_of(last))
	assert_eq(again.board_state(last), was, "all as it was, whole numbers too")
	assert_eq(again._held(), held)
	assert_eq(again.now(), last)
	assert_eq(again.state["done"], range(last))


func test_starting_again_puts_the_lenses_back_and_leaves_the_ice_melted() -> void:
	GameState.stats[Night.LAMP] = 1
	for k: int in 2:
		GameState.stats[Night.key_of(k)] = _boards()[k]["beds"].size()
	var tale: Night = _chapter(Night.key_of(2))
	assert_eq(tale._lamp_wants(2), "", "nothing was moved yet")
	var b: Dictionary = tale.boards[2]
	var s: Dictionary = tale.board_state(2)
	while s["thaw"].is_empty():
		tale._turn(2, Rules.next_move(b, s)["lens"])
	assert_eq(tale._lamp_wants(2), "back")
	var gone: Array = s["thaw"].duplicate()
	tale._use_lamp(2)
	assert_eq(s["dirs"], Rules.fresh(b)["dirs"])
	assert_eq(s["thaw"], gone)
	assert_eq(tale._lamp_wants(2), "")


func test_the_first_lantern_is_lit_by_hand_and_a_page_is_read_once() -> void:
	var tale: Night = _chapter(Night.LAMP)
	assert_false(tale.burns(0))
	assert_eq(tale._lamp_wants(0), "light")
	tale._use_lamp(0)
	assert_true(tale.burns(0))
	assert_eq(int(GameState.stats[Night.LAMP]), 1)
	tale.finish_board(0)
	(tale.world.get("objectives") as Objectives).step = 2
	assert_eq(tale._lamp_wants(1), "page")
	tale._use_lamp(1)
	assert_eq(tale._lamp_wants(1), "")


## All boards done, the last ice laid with its glasshouse, Lumi beside it.
func _at_the_last_lamp() -> Night:
	GameState.stats[Night.LAMP] = 1
	for k: int in _boards().size():
		GameState.stats[Night.key_of(k)] = _boards()[k]["beds"].size()
	var tale: Night = _chapter(Night.DAWN)
	var it := Night.Ice.new()
	it.radius = 22.0
	tale.add_child(it)
	tale._ices[tale.boards[-1]["ice"]] = it
	tale._lay_house(it)
	return tale


func _films() -> Array[Node]:
	return get_tree().get_nodes_in_group(StoryScene.FILMS)


## The film is up: skip it, and wait until it has given everything back.
func _skip_the_scene(tale: Night) -> void:
	await wait_until(func() -> bool: return not _films().is_empty(), 4.0)
	assert_eq(_films().size(), 1, "the last scene plays")
	for film: Node in _films():
		film.set("skipped", true)
	await wait_until(func() -> bool: return not tale._busy, 6.0)
	assert_eq(int(GameState.stats.get(Night.DAWN, 0)), 1, "and the step is done")
	Subtitles.film_hold(false)


## M or the rocket's list in the two seconds between the last lamp and the scene: it began over the map, took
## the map's camera for Lumi's, and gave that back at the end.
func test_the_last_scene_waits_until_the_map_is_closed() -> void:
	var tale: Night = _at_the_last_lamp()
	var world: World = tale.world
	world.orbit = autofree(MapOrbit.new())
	(world.orbit as MapOrbit).w = world
	var story := HomewardDirector.new()
	story.name = "HomewardDirector"
	story.world = world
	story.set_process(false)
	world.add_child(story)
	tale._last_lamp()
	await wait_seconds(2.4)
	assert_eq(_films().size(), 0, "no film over the open map")
	assert_true(tale._busy, "it is still to come")
	(world.orbit as MapOrbit).over = false
	await _skip_the_scene(tale)


func test_the_last_scene_comes_later_when_lumi_has_flown_off() -> void:
	var tale: Night = _at_the_last_lamp()
	var world: World = tale.world
	tale._last_lamp()
	world.patch.position = Vector3(0, 0, 500)
	await wait_seconds(2.4)
	assert_eq(_films().size(), 0, "no film of a place he has left")
	assert_eq(int(GameState.stats.get(Night.DAWN, 0)), 0, "and the step waits for it")
	tale._tend()
	assert_false(tale._busy, "not from afar")
	world.patch.position = Vector3.ZERO
	tale._tend()
	await _skip_the_scene(tale)


func test_after_a_while_the_next_lens_glows_until_it_is_right() -> void:
	GameState.stats[Night.LAMP] = 1
	for k: int in 2:
		GameState.stats[Night.key_of(k)] = _boards()[k]["beds"].size()
	var tale: Night = _chapter(Night.key_of(2))
	var it := Night.Ice.new()
	it.radius = 22.0
	tale.add_child(it)
	tale._lay_board(it, 2)
	var view: View = tale._views[2]
	var glows: Callable = func() -> Array: return view.lenses.filter(func(n: Node3D) -> bool: return (n.get_node("Glow") as Node3D).visible)
	tale._think_of_hint(2, view, Night.HINT_S - 1.0)
	assert_eq(glows.call(), [])
	tale._think_of_hint(2, view, 2.0)
	var next: int = Rules.next_move(tale.boards[2], tale.board_state(2))["lens"]
	assert_eq(glows.call(), [view.lenses[next]])
	tale._turn(2, next)
	assert_eq(glows.call(), [view.lenses[next]], "not right yet")
	tale._turn(2, next)
	assert_eq(glows.call(), [], "it came right")
	assert_eq(tale._idle, 0.0)
	assert_eq(view.lit, [], "no bed yet")
	assert_eq((tale.world.get("interactables") as Interactables).count(), 5, "four lenses and the lantern")
