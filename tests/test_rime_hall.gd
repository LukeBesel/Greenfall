extends GutTest
## The midwinter hall (planet/planets/rime/tales/hall.gd): the rules of the sliding blocks, every board
## of hall.json, and the chapter on a small globe: pushing, the bell, the sign, saves, the hall. The
## whole chapter is played by tools/rime_tale_preview.gd (--rime-tale=hall).

const Rules := preload("res://planet/planets/rime/tales/hall_board.gd")
const Hall := preload("res://planet/planets/rime/tales/hall.gd")
const BEST: Array[int] = [1, 3, 5, 6, 7, 8, 9, 12]
## The biggest board has over 100,000 positions: its proof takes half a minute, the others a few seconds.
const LOST_CAP: int = 9000


class Land extends Node3D:
	func is_settled() -> bool:
		return true
	func clear_disc(_dir: Vector3, _r: float) -> void:
		pass


class Card extends Objectives:
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass


## The world's own screens (the map, the pause menu), and a paper that only remembers what it was given.
class Screens extends Node:
	var up: bool = false

	func any_screen_open() -> bool:
		return up

	func set_input(_on: bool) -> void:
		pass


class Paper extends DocumentView:
	var shown: Array[Dictionary] = []

	func show_doc(doc: Dictionary) -> void:
		shown.append(doc)


class World extends Node3D:
	var patch: Node3D
	var objectives: Objectives
	var interactables: Interactables
	var orbit: Screens
	var doc_view: DocumentView


var _old: Array
var world: World
var hall: Hall


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, PlanetCfg.current]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	PlanetCfg.current = _old[2]


func _boards() -> Array:
	return (autofree(Hall.new()) as Hall).boards


func _open(state: Dictionary = {}) -> void:
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.objectives = Card.new()
	world.add_child(world.objectives)
	world.patch = Node3D.new()
	world.add_child(world.patch)
	var land := Land.new()
	world.add_child(land)
	var grid := SphereGrid.for_freq(40, 20.0)
	hall = Hall.new()
	hall.setup("hall", {"hubs": [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], "grid": grid, "terrain": SphereTerrain.new(grid)}, land)
	hall.set_process(false)
	world.add_child(hall)
	state["ice"] = {"hall": [0.0, 1.0, 0.0, 26.0]}
	world.patch.global_position = Vector3.UP * hall.terrain.R
	hall.open_in(world, state)
	hall._tend()


## Lets the blocks come to rest.
func _run(seconds: float = 4.0) -> void:
	for i: int in int(seconds * 20.0):
		hall._live(0.05)


## What a save gives back: the same words, every number a float.
func _load() -> void:
	var saved: Array = [JSON.parse_string(JSON.stringify(GameState.flags["rime_hall"])), JSON.parse_string(JSON.stringify(GameState.stats))]
	world.free()
	GameState.stats = saved[1]
	_open(saved[0])


func _to_board(n: int) -> void:
	GameState.stats["rime_hall_bell"] = 1
	for k: int in n:
		GameState.stats[Hall.key_of(k)] = (hall.boards[k]["marks"] as Array).size()
	hall._tend()
	world.patch.global_position = hall._ice.at(Vector2(0, 24))
	_run()


# --- The rules ----------------------------------------------------------------------------------------

func test_a_block_slides_until_something_stops_it() -> void:
	var b: Dictionary = Rules.parse(["b..#", "....", "b..b", ".x.."])
	assert_eq(Rules.slide(b, b["start"], 0, 0), 2, "a stake")
	assert_eq(Rules.slide(b, b["start"], 0, 1), 0, "it can't leave the board")
	assert_eq(Rules.slide(b, b["start"], 0, 2), 4, "another block")
	assert_eq(Rules.slide(b, b["start"], 2, 3), 7, "a block under a stake")
	assert_eq(Rules.slide(b, b["start"], 2, 2), 15, "the kerb")


func test_rough_snow_stops_it_and_lets_it_go_again() -> void:
	var b: Dictionary = Rules.parse(["b.~..x"])
	assert_eq(Rules.slide(b, [0], 0, 0), 2)
	assert_eq(Rules.slide(b, [2], 0, 0), 5)


func test_a_melt_hole_takes_one_block_and_is_smooth_after_it() -> void:
	var b: Dictionary = Rules.parse(["bb.o.x"])
	assert_eq(Rules.slide(b, [0, 1], 1, 0), -4)
	assert_eq(Rules.slide(b, [0, -4], 0, 0), 5, "over the block that fills it")
	assert_eq(Rules.slide(b, [0, -4], 1, 1), -4, "what lies in it stays")
	assert_false(Rules.reach(b, [0, 1], 0).has(Rules.walk_cell(b, 3, 0)), "Lumi goes round an open hole")
	assert_true(Rules.reach(b, [0, -4], 0).has(Rules.walk_cell(b, 3, 0)))


func test_a_long_block_goes_as_a_whole() -> void:
	var b: Dictionary = Rules.parse(["ll...", "....#", "...LL"])
	assert_eq(int(b["kinds"][0]), Rules.LONG_X)
	assert_eq(Rules.slide(b, [0], 0, 0), 3)
	assert_eq(Rules.slide(b, [3], 0, 2), 3, "one half before a stake holds all of it")
	assert_eq(Rules.slide(b, [2], 0, 2), 12)
	assert_eq(Array(Rules.stands(b, [0], 0, 0)), [Rules.walk_cell(b, -1, 0)], "pushed on its end from one cell")
	assert_eq(Rules.stands(b, [0], 0, 2).size(), 2, "and on its side from two")
	assert_true(Rules.solved(b, [13]))


func test_only_the_keystone_fills_its_mark() -> void:
	var b: Dictionary = Rules.parse(["bk.Kx"])
	assert_false(Rules.solved(b, [3, 4]))
	assert_true(Rules.solved(b, [4, 3]))


# --- The boards ---------------------------------------------------------------------------------------

func test_every_board_is_solved_by_its_way_and_by_no_shorter_one() -> void:
	var boards: Array = _boards()
	assert_eq(boards.size(), BEST.size())
	for n: int in boards.size():
		var b: Dictionary = boards[n]
		var at: Array = (b["start"] as Array).duplicate()
		assert_false(Rules.solved(b, at), "board %d is not solved when it is laid" % (n + 1))
		assert_eq((b["way"] as Array).size(), BEST[n])
		var lumi: int = 0
		for m: Array in b["way"]:
			var near: Dictionary = Rules.reach(b, at, lumi)
			var from: Array = Array(Rules.stands(b, at, m[0], m[1])).filter(func(s: int) -> bool: return near.has(s))
			assert_gt(from.size(), 0, "board %d: Lumi can walk to where he pushes" % (n + 1))
			lumi = from[0]
			var to: int = Rules.slide(b, at, m[0], m[1])
			assert_ne(to, at[m[0]])
			at[m[0]] = to
		assert_true(Rules.solved(b, at), "board %d: its way fills every mark" % (n + 1))
		assert_eq((Rules.solve(b, b["start"], 0) as Array).size(), BEST[n], "board %d: there is no shorter way" % (n + 1))


func test_each_new_thing_comes_on_its_own_board_and_they_fit_the_ice() -> void:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(Hall.PATH))["boards"].map(func(d: Dictionary) -> String: return "".join(d["rows"]))
	var first: Dictionary = {"#": 1, "~": 3, "o": 4, "l": 5, "k": 6}
	for sign_: String in first:
		for n: int in int(first[sign_]):
			assert_false(str(rows[n]).contains(sign_), "%s is not on board %d" % [sign_, n + 1])
		assert_true(str(rows[first[sign_]]).contains(sign_))
	for b: Dictionary in _boards():
		var corner := Vector2(b["w"], b["h"]) * Hall.CELL * 0.5 + Vector2(1.0, 1.0)
		assert_lt(Vector2(corner.x, Hall.BOARD.y + corner.y).length(), Hall.RADIUS - 2.0)
		assert_gt(Hall.BOARD.y - corner.y, Hall.HALL.y + 8.5, "clear of the hall's door")
		assert_lt(corner.x, absf(Hall.BELL.x) - 1.5, "clear of the bell")


## Every position a player can come to on boards 1 to 6 (the others have too many to look at here):
## nearly all can still be solved, and where one can't, the bell takes the push back.
func test_a_wrong_push_hardly_ever_spoils_a_board() -> void:
	for n: int in 6:
		var b: Dictionary = _boards()[n]
		var ids: Dictionary = {}
		var states: Array = [b["start"]]
		var stood: Array = [0]
		var back: Dictionary = {}
		var good: Array = []
		var k: int = 0
		ids[Rules._key(b, b["start"], 0)] = 0
		while k < states.size() and k < LOST_CAP:
			var at: Array = states[k]
			var near: Dictionary = Rules.reach(b, at, stood[k])
			var moved: bool = false
			if Rules.solved(b, at):
				good.append(k)
			else:
				for i: int in at.size():
					for dir: int in 4:
						var to: int = Rules.slide(b, at, i, dir)
						for s: int in Rules.stands(b, at, i, dir):
							if to != at[i] and near.has(s):
								moved = true
								var next: Array = at.duplicate()
								next[i] = to
								var walk: Dictionary = Rules.reach(b, next, s)
								var key: int = Rules._key(b, next, 0 if walk.has(0) else int(walk.keys().min()))
								if not ids.has(key):
									ids[key] = states.size()
									states.append(next)
									stood.append(s)
								(back.get_or_add(ids[key], []) as Array).append(k)
				if not moved and not near.has(0):
					fail_test("board %d: Lumi is shut in: %s" % [n + 1, at])
			k += 1
		assert_lt(k, LOST_CAP, "board %d was looked at whole" % (n + 1))
		var ok: Dictionary = {}
		while not good.is_empty():
			var g: int = good.pop_back()
			if not ok.has(g):
				ok[g] = true
				good.append_array(back.get(g, []))
		assert_gt(float(ok.size()) / states.size(), 0.99, "board %d: %d of %d positions can still be solved" % [n + 1, ok.size(), states.size()])


# --- The chapter ----------------------------------------------------------------------------------------

func test_the_bell_lays_the_first_board() -> void:
	_open()
	assert_eq(hall.board_now(), -1)
	assert_true(hall._b.is_empty(), "nothing to push before the bell")
	hall._ring()
	hall._tend()
	assert_eq(int(GameState.stats["rime_hall_bell"]), 1)
	assert_eq(hall.state["at"], hall.boards[0]["start"])


func test_a_push_counts_at_once_and_a_save_in_the_middle_of_it_holds() -> void:
	_open()
	_to_board(1)
	var way: Array = hall.boards[1]["way"]
	hall.push(way[0][0], way[0][1])
	var at: Array = (hall.state["at"] as Array).duplicate()
	assert_ne(at, hall.boards[1]["start"], "it lies at its end already")
	assert_true(hall._any_moves(), "while it still slides")
	_load()
	assert_eq(hall.state["at"], at)
	assert_false(hall._any_moves(), "after a load it lies there")
	assert_eq(hall.state["board"], 1)
	hall._ring()
	assert_eq(hall.state["at"], hall.boards[1]["start"], "and the bell still takes the push back")


func test_undo_and_start_again() -> void:
	_open()
	_to_board(4)
	var b: Dictionary = hall.boards[4]
	var way: Array = b["way"]
	var seen: Array = []
	for m: Array in way.slice(0, 5):
		seen.append((hall.state["at"] as Array).duplicate())
		hall.push(m[0], m[1])
		_run()
	assert_true((hall.state["at"] as Array).any(func(c: int) -> bool: return c < 0), "one block lies in the hole")
	hall._again()
	_run()
	assert_eq(hall.state["at"], b["start"])
	assert_true((hall._blocks[2]["node"] as Node3D).visible, "the block is out of the hole again")
	hall._ring()  # takes back the fresh start
	_run()
	for k: int in range(4, -1, -1):
		hall._ring()
		_run()
		assert_eq(hall.state["at"], seen[k])
	assert_eq((hall.state["undo"] as Array).size(), 0)


## It goes down for 0.7 s after it came to rest; the bell and the sign answer already.
func test_a_block_called_back_while_it_sinks_stays_in_sight() -> void:
	_open()
	_to_board(4)
	for m: Array in hall.boards[4]["way"].slice(0, 5):
		hall.push(m[0], m[1])
		for i: int in 80:
			hall._live(0.05)
			if not hall._any_moves():
				break  # at once when it lies: the hole has only begun to take it
		if (hall.state["at"] as Array).any(func(c: int) -> bool: return c < 0):
			break
	var i: int = (hall.state["at"] as Array).find_custom(func(c: int) -> bool: return c < 0)
	assert_gt(i, -1, "one block lies in the hole")
	hall._ring()
	assert_true(int(hall.state["at"][i]) >= 0, "the bell takes it out")
	await wait_seconds(1.0)
	_run()
	var node: Node3D = hall._blocks[i]["node"]
	assert_true(node.visible, "it is on the board again, and not only to bump into")
	assert_almost_eq(node.position.y, 0.0, 0.01)


## The marks of the board that hold their block.
func _covered() -> int:
	return (hall._b["marks"] as Array).filter(func(m: Dictionary) -> bool: return Hall.Rules.filled(hall._b, hall.state["at"], m)).size()


func test_a_block_pushed_off_its_mark_is_taken_back_from_the_card() -> void:
	_open()
	_to_board(4)
	var seen: Array[int] = []
	for m: Array in hall.boards[4]["way"].slice(0, -1):
		hall.push(m[0], m[1])
		_run()
		seen.append(hall.counted("rime_hall_5"))
		assert_eq(seen[-1], _covered())
	assert_eq(seen.max(), 1, "never full before the last push")
	hall._ring()
	for i: int in 12:
		hall._ring()
		_run()
	assert_eq(hall.counted("rime_hall_5"), 0, "and nothing is left when all was taken back")


func test_the_bell_and_restart_sign_only_take_a_press_they_can_use() -> void:
	_open()
	_to_board(2)
	var bell: Vector3 = hall._ice.at(Hall.BELL)
	var restart: Vector3 = hall._ice.at(Hall.SIGN)
	hall.push(1, 1)
	assert_true(hall._any_moves())
	for spot: Vector3 in [bell, restart]:
		assert_eq(world.interactables.prompt(spot), "", "no offer while a block slides")
		assert_false(world.interactables.try_use(spot), "the moving board leaves the button free")
	_run()
	var pushed: Array = hall.state["at"].duplicate()
	assert_ne(world.interactables.prompt(bell), "")
	assert_true(world.interactables.try_use(restart))
	assert_false(world.interactables.try_use(bell), "the restart is still moving the block")
	_run()
	assert_true(world.interactables.try_use(bell))
	_run()
	assert_eq(hall.state["at"], pushed, "the restart can still be taken back")


func test_restart_keeps_a_bounded_save_and_undo_restores_the_card() -> void:
	_open()
	_to_board(2)
	for m: Array in hall.boards[2]["way"].slice(0, -1):
		hall.push(m[0], m[1])
		_run()
	assert_eq(hall.counted("rime_hall_3"), 1)
	# Earlier tries alternated the first push and the sign.
	var undo: Array = hall.state["undo"]
	for i: int in Hall.UNDO_MAX - undo.size():
		undo.push_front((undo[1] as Array).duplicate())
	var pushed: Array = hall.state["at"].duplicate()
	hall._again()
	_run()
	assert_eq(hall.counted("rime_hall_3"), 0)
	assert_eq(hall.state["undo"].size(), Hall.UNDO_MAX)
	_load()
	assert_eq(hall.state["undo"].size(), Hall.UNDO_MAX, "the save keeps the last moves")
	hall._ring()
	_run()
	assert_eq(hall.state["at"], pushed)
	assert_eq(hall.counted("rime_hall_3"), 1, "the card shows the restored mark")


func test_a_full_board_counts_once_and_the_hall_grows() -> void:
	_open()
	_to_board(2)
	assert_eq(hall._hall_stage, 2)
	for m: Array in hall.boards[2]["way"]:
		assert_eq(hall.counted("rime_hall_3"), _covered(), "the card counts along")
		assert_lt(hall.counted("rime_hall_3"), 2)
		hall.push(m[0], m[1])
		_run()
	assert_eq(hall.counted("rime_hall_3"), 2)
	await wait_seconds(7.0)
	_run()
	assert_eq(hall.state["board"], 3)
	assert_eq(hall._hall_stage, 3)
	assert_false(hall._busy)


func test_a_game_closed_on_the_last_push_counts_it_after_the_load() -> void:
	_open()
	_to_board(0)
	hall.push(0, 0)
	assert_eq(hall.counted("rime_hall_1"), 0)
	_load()
	_run(0.2)
	assert_eq(hall.counted("rime_hall_1"), 1)


func test_a_block_waits_for_lumi_in_its_way_and_he_is_never_inside_one() -> void:
	_open()
	_to_board(0)
	world.patch.global_position = hall._ice.at(Hall.BOARD + hall._xy(3))
	hall.push(0, 0)
	_run()
	assert_true(hall._any_moves(), "it stops short of him")
	var n: Node3D = hall._blocks[0]["node"]
	assert_gt((hall._xy(3) - Vector2(n.position.x, n.position.z)).length(), 0.85 + 0.5)
	world.patch.global_position = hall._ice.at(Vector2(0, 24))
	_run()
	assert_eq(hall.counted("rime_hall_1"), 1, "and goes on when he has stepped aside")


func test_lumi_pushes_the_block_he_stands_at_away_from_him() -> void:
	_open()
	_to_board(1)
	var c: Vector2 = Hall.BOARD + hall._xy(hall.boards[1]["start"][0])
	for dir: int in 4:
		world.patch.global_position = hall._ice.at(c - Vector2(Rules.DIRS[dir]) * 1.5)
		assert_eq(hall._aimed(), {"i": 0, "dir": dir})
	world.patch.global_position = hall._ice.at(c + Vector2(1.5, 1.5))
	assert_eq(hall._aimed(), {}, "not from a corner")


func test_the_glow_comes_late_and_names_the_next_block_only() -> void:
	_open()
	_to_board(2)
	var glows := func() -> Array: return range(hall._blocks.size()).filter(func(i: int) -> bool: return (hall._blocks[i]["node"].get_node("Glow") as Node3D).visible)
	_run(60.0)
	assert_eq(glows.call(), [])
	_run(35.0)
	assert_eq(glows.call(), [hall.boards[2]["way"][0][0]])
	hall.push(hall.boards[2]["way"][0][0], hall.boards[2]["way"][0][1])
	_run()
	assert_eq(glows.call(), [], "gone after a push")


func test_the_test_player_finds_a_way_after_wrong_pushes() -> void:
	_open()
	_to_board(3)
	hall.push(0, 0)
	_run()
	hall.push(1, 1)
	_run()
	var next: Dictionary = {}
	for i: int in 200:
		next = hall._next_move()
		if not next.is_empty():
			break
		await wait_physics_frames(2)
	assert_true(next.get("pos") is Vector3)
	assert_gt((hall._known[str(hall.state["at"])] as Array).size(), 0)


func test_the_lamps_the_table_and_the_book() -> void:
	_open()
	_to_board(8)
	assert_true(hall._b.is_empty(), "no board is left on the ice")
	assert_eq(hall._lamps.size(), Hall.LAMPS)
	assert_null(hall._table)
	for i: int in Hall.LAMPS:
		hall._light_lamp(i)
	assert_eq(hall.counted("rime_hall_lamps"), Hall.LAMPS)
	hall._tend()
	assert_not_null(hall._table)
	GameState.stats["rime_hall_feast"] = 1
	_load()
	assert_not_null(hall._table, "the hall stays as it was left")
	assert_eq(hall._table_words(), tr("read the guest book"))


## Esc twice in the last scene: the second one opens the pause menu as the picture comes back, and the guest
## book lay on top of it.
func test_the_guest_book_waits_for_a_free_screen() -> void:
	_open()
	_to_board(8)
	for i: int in Hall.LAMPS:
		hall._light_lamp(i)
	hall._tend()
	var paper: Paper = autofree(Paper.new())
	world.doc_view = paper
	world.orbit = autofree(Screens.new())
	var films := func() -> Array: return get_tree().get_nodes_in_group(StoryScene.FILMS)
	hall._feast()
	((films.call() as Array)[0] as Cine).skipped = true
	await wait_until(func() -> bool: return hall.counted("rime_hall_feast") > 0, 5.0)
	world.orbit.up = true
	await wait_until(func() -> bool: return (films.call() as Array).is_empty(), 8.0)
	await wait_process_frames(5)
	assert_eq((films.call() as Array).size(), 0, "the film is over")
	assert_eq(paper.shown.size(), 0, "no page on top of the menu")
	world.orbit.up = false
	await wait_until(func() -> bool: return paper.shown.size() == 1, 2.0)
	assert_eq(paper.shown.size(), 1, "then the book lies open")
	assert_false(hall._busy)


# --- The card and the words -------------------------------------------------------------------------------

func test_the_steps_ask_for_the_marks_of_their_boards() -> void:
	var steps: Array = (PlanetFiles.read("rime", "route.json")["objectives"] as Array).filter(func(d: Dictionary) -> bool: return str(d.get("trail")) == "hall")
	var ids: Array = ["rime_hall_bell"] + range(8).map(Hall.key_of) + ["rime_hall_lamps", "rime_hall_feast"]
	assert_eq(steps.map(func(d: Dictionary) -> String: return str(d["id"])), ids)
	for d: Dictionary in steps:
		assert_eq(str(d["key"]), str(d["id"]))
		assert_eq(int(d["from"]), Hall.SITE)
		assert_lte(str(d["text"]).length(), 34, d["text"])
		assert_lte(str(d["short"]).length(), 22, d["short"])
		assert_lt(str(d["desc"]).length(), 70, d["desc"])
		assert_lt(str(d["lines"][0]).length(), 90, d["lines"][0])
	for n: int in 8:
		assert_eq(int(steps[n + 1]["target"]), (_boards()[n]["marks"] as Array).size())
	assert_eq(int(steps[9]["target"]), Hall.LAMPS)


func test_the_pages_are_short_and_name_tomas() -> void:
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Hall.PATH))
	var pages: Array = cfg["notes"].map(func(d: Dictionary) -> String: return str(d["body"])) + [cfg["guest_book"]]
	for p: String in pages:
		assert_lt(p.length(), 480)
		for w: String in ["!", "station", "outpost", "cubes", "credits", "garbage"]:
			assert_false(p.to_lower().contains(w), "%s in: %s" % [w, p])
	assert_true(str(cfg["guest_book"]).contains("Tomas"))
	assert_true(str(cfg["guest_book"]).ends_with("____"), "there is room for one more")
	assert_eq((PlanetFiles.read("rime", "story.json")["hall"] as Array).size(), 3)
