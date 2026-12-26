extends GutTest
## The walking forest (planet/planets/tidewell/grove_run.gd): its numbers against the card, its
## words, how spots are chosen on a small islet, what is saved, and older saves. The whole round is
## played by tools/tw_grove_preview.gd (--tw-grove).

const Run := preload("res://planet/planets/tidewell/grove_run.gd")
const Words := preload("res://planet/planets/tidewell/grove_words.gd")
const Props := preload("res://planet/planets/tidewell/grove_props.gd")
const SeaWay := preload("res://planet/planets/tidewell/sea_way.gd")
const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")

var _old: Array


## The mail round as far as the forest asks it.
class Mail extends Node3D:
	var ready_: bool = false
	var left_out: bool = false
	var lane: RefCounted
	var to_go: int = 0

	func steps_to(_id: String) -> int:
		return to_go


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _route() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/tidewell/route.json"))["objectives"]


func _steps() -> Array:
	return _route().filter(func(d: Dictionary) -> bool: return d.get("part", "") == "grove")


func _run() -> Node3D:
	return autofree(Run.new())


## A sea with one islet: a cell and the two rings round it.
func _islet_sea() -> Array:
	var grid := SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(Lane.WATER)
	var mid: int = grid.cell_at(Vector3(0.3, 0.8, 0.5).normalized())
	for c: int in grid.cells_around(mid, 2):
		cells.state[c] = 0
	var mail: Mail = autofree(Mail.new())
	mail.lane = Lane.new()
	mail.lane.setup(grid, cells, GlobeSpec.HEX_M * 24.0)
	return [mail, mid]


func test_the_card_asks_for_every_mangrove_and_find() -> void:
	var run := _run()
	var steps: Array = _steps()
	assert_eq(steps.size(), run.count() + 2, "the trays, each islet, the hat")
	assert_eq(str(steps[0]["key"]), Run.LOAD_STEP)
	assert_eq(str(steps[-1]["key"]), Run.QUAY_STEP)
	for i: int in run.count():
		assert_eq(str(steps[i + 1]["key"]), Run.key_of(i))
		assert_eq(int(steps[i + 1]["target"]), run.spots_of(i), Run.key_of(i))


func test_the_forest_comes_between_two_bases() -> void:
	var ids: Array = _route().map(func(d: Dictionary) -> String: return str(d.get("id", "")))
	assert_eq(ids.find(Run.LOAD_STEP), ids.find("tw_song_log") + 2, "one base after the song")
	assert_eq(ids.find(Run.QUAY_STEP), ids.find("tw_lost_log") - 2, "one base before the lost ferry")


func test_every_find_has_its_words_and_looks() -> void:
	var run := _run()
	var seen: Dictionary = {}
	for i: int in run.count():
		var find: String = run._find(i)
		seen[find] = true
		var words: Dictionary = Words.of(find)
		assert_string_contains(str(words["do"]), "%s", find)
		assert_string_ends_with(str(words["body"]), "A. Haddow", find)
		assert_ne(Words.done(find), "", find)
		for righted: bool in [false, true]:
			var look: Node3D = Props.find(find, righted)
			assert_gt(look.get_child_count(), 0, find)
			look.free()
	assert_eq(seen.size(), run.count(), "no two islets have the same")


func test_the_mangroves_go_to_the_shore_and_the_find_inland() -> void:
	var sea: Array = _islet_sea()
	var run := _run()
	run.mail = sea[0]
	var lane: RefCounted = run.mail.lane
	var got: Dictionary = run._islet(lane.grid.centers[sea[1]], 5)
	assert_eq((got["cells"] as Array).size(), 19)
	var spots: Array = got["spots"]
	assert_eq(spots.size(), 6)
	var hexes: Dictionary = {}
	for k: int in spots.size():
		hexes[int(spots[k][3])] = true
		assert_eq(run._by_water(int(spots[k][3])), k < 5, "spot %d" % k)
	assert_eq(hexes.size(), 6, "each has a hex of its own")
	assert_eq(int(spots[5][3]), sea[1])
	for k: int in range(1, 5):
		assert_lte(lane.grid.distance_m(int(got["moor"]), int(spots[0][3])), lane.grid.distance_m(int(got["moor"]), int(spots[k][3])), "the first lies nearest to the boat")


func test_no_islet_where_there_is_only_sea() -> void:
	var sea: Array = _islet_sea()
	var run := _run()
	run.mail = sea[0]
	assert_true(run._islet(-run.mail.lane.grid.centers[sea[1]], 4).is_empty())


func test_what_is_planted_counts_and_is_saved() -> void:
	var run := _run()
	var islets: Array = []
	for i: int in run.count():
		var spots: Array = []
		for k: int in run.spots_of(i):
			spots.append([0, 1, 0, k])
		islets.append({"cells": [1, 2], "moor": 3, "spots": spots})
	run._state = JSON.parse_string(JSON.stringify({"islets": islets, "done": ["0:0", "0:4"]}))
	run._count(0)
	assert_eq(int(GameState.stats[Run.key_of(0)]), 2)
	assert_eq(run.islet_now(), 0)
	assert_true(GameState.flags.has(Run.STATE))
	run._state["islets"][0]["spots"].resize(2)
	run._state["done"] = ["0:0", "0:1"]
	run._count(0)
	assert_eq(run.islet_now(), 1, "an islet with less room asks for less")


func test_a_save_whose_story_is_over_has_the_forest_planted() -> void:
	var run := _run()
	run.mail = autofree(Mail.new())
	GameState.flags[Run.ANSWERED] = true
	run._process(1.0)
	for d: Dictionary in _steps():
		assert_gte(int(GameState.stats.get(d["key"], 0)), int(d["target"]), d["id"])


func test_a_way_over_the_sea_knows_where_one_is_on_it() -> void:
	var grid := SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	var cells: Array = [grid.cell_at(Vector3.UP)]
	for k: int in 8:
		cells.append(grid.neighbors(int(cells[-1]))[0])
	var way := SeaWay.new(grid, cells, GlobeSpec.HEX_M * 24.0)
	assert_gt(way.length_m(), 60.0)
	assert_almost_eq(way.nearest_m(way.at(0.0)), 0.0, 0.01)
	assert_almost_eq(way.nearest_m(way.at(way.length_m())), way.length_m(), 0.01)
	assert_lt(way.off_m(way.at(way.length_m() * 0.5)), GlobeSpec.HEX_M)


func test_the_boat_is_the_songs_while_the_card_is_back_there() -> void:
	var run := _run()
	run.mail = autofree(Mail.new())
	run.ready_ = true
	GameState.stats[Run.LOAD_STEP] = 1
	assert_eq(run.boat_stop(), int(run.cfg["quay"]))
	run.mail.to_go = 3  # a save from before the song, its forest half planted
	assert_eq(run.boat_stop(), -1)


func test_without_a_mail_round_the_forest_is_left_out_too() -> void:
	var run := _run()
	run.mail = autofree(Mail.new())
	run.mail.left_out = true
	run._process(1.0)
	for d: Dictionary in _steps():
		assert_gte(int(GameState.stats.get(d["key"], 0)), int(d["target"]), d["id"])


## A small planted islet of `n` spots in a row, all still dirty but the first.
class Rooted extends "res://planet/planets/tidewell/grove_run.gd":
	var dirty: Array[int] = []

	func _clean(_i: int, k: int) -> bool:
		return not dirty.has(k)

	func _full() -> bool:
		return false

	func _clear_spot(_i: int, k: int) -> void:
		dirty.erase(k)


func test_the_roots_clear_the_hexes_ahead_from_the_third_islet_on() -> void:
	for i: int in 5:
		var run := Rooted.new()
		add_child_autofree(run)
		run.set_process(false)
		var n: int = run.spots_of(i)
		var spots: Array = []
		for k: int in n:
			spots.append([sin(k * 0.01), cos(k * 0.01), 0.0, k])
			if k > 0:
				run.dirty.append(k)
		var islets: Array = []
		islets.resize(5)
		islets[i] = {"spots": spots}
		run._state = {"islets": islets, "done": ["%d:0" % i]}
		assert_eq(run._ahead(i, 0), Array(range(1, n), TYPE_INT, "", null), "the nearest first, one after another")
		run._help(i, 0)
		for t: Tween in get_tree().get_processed_tweens():
			t.custom_step(30.0)
		var helped: int = n - 1 - run.dirty.size()
		assert_eq(helped, [0, 0, 1, 1, n - 1][i], "islet %d" % (i + 1))
		if helped == 1:
			assert_false(run.dirty.has(1), "the nearest one")


## Fewer mangroves are asked for now than in a save that has its islets laid out already.
func test_a_half_planted_older_save_can_still_be_finished() -> void:
	var run := _run()
	var spots: Array = []
	for k: int in 6:
		spots.append([0, 1, 0, k])
	run._state = {"islets": [{}, {}, {"spots": spots}], "done": []}
	run._count(2)
	assert_eq(int(GameState.stats[Run.key_of(2)]), 0)
	for k: int in 6:
		assert_lt(int(GameState.stats[Run.key_of(2)]), run.spots_of(2), "not over before the last")
		run._state["done"].append("2:%d" % k)
		run._count(2)
	assert_eq(int(GameState.stats[Run.key_of(2)]), run.spots_of(2))
