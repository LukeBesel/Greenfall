extends GutTest
## Exercise the real Rime piece and interaction registry on a small globe. No player files.
## Unload between moves, re-create from GameState's JSON and visit again after payment.

const Favours := preload("res://planet/planets/rime/fun/favours.gd")
const Rules := preload("res://planet/planets/rime/fun/favour_rules.gd")
const Fun := preload("res://planet/planets/rime/fun/fun.gd")
const FLAG := "rime_fun_favours"
const MOVES := {
	"brood": [0, 1, 2, 1],
	"lamps": [0, 2],
	"beans": [0, 1, 0, 1],
	"crates": [0, 2, 0, 1, 2, 1, 0, 2, 1, 0, 1, 2, 0, 2],
	"supper": [0, 2, 1, 0],
	"vanes": [0, 1, 0, 0, 2, 2]
}


class World extends Node3D:
	var patch: Node3D
	var interactables: Interactables
	var objectives: Objectives
	var modal := false

	func any_modal_open() -> bool:
		return modal


var _grid: SphereGrid
var _terrain: SphereTerrain
var _cells: SphereCells
var _hubs: Array[Vector3] = []
var _world: World
var _piece: Favours
var _before: Array


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = 600.0
	_terrain = SphereTerrain.new(_grid, 4471)
	_terrain.set_noise(0.0, 0.01, 0.0, 0.01)
	for i: int in 16:
		var y: float = 1.0 - (i + 0.5) / 8.0
		var a: float = i * 2.399963
		_hubs.append(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)))


func before_each() -> void:
	_before = [GameState.flags, GameState.orbit, GameState.currencies, GameState.stats, GameState.saved_unix, JunkCube.planet_radius]
	GameState.flags = {}
	GameState.orbit = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	JunkCube.planet_radius = _terrain.R
	_cells = SphereCells.new(_grid.cell_count())
	_cells.junk.fill(0.0)
	_cells.state.fill(1)
	_cells.refresh_all()
	_world = World.new()
	add_child(_world)
	_world.patch = Node3D.new()
	_world.add_child(_world.patch)
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	_world.objectives = Objectives.new()
	_world.objectives.chain = [{"id": "rime_exit"}]
	_world.objectives.step = 1
	_open()


func after_each() -> void:
	_piece.free()
	_world.objectives.free()
	_world.free()
	GameState.flags = _before[0]
	GameState.orbit = _before[1]
	GameState.currencies = _before[2]
	GameState.stats = _before[3]
	GameState.saved_unix = _before[4]
	JunkCube.planet_radius = _before[5]


func _open() -> void:
	_piece = Favours.new()
	_piece.setup("favours", {"grid": _grid, "terrain": _terrain, "cells": _cells, "hubs": _hubs}, null)
	_world.add_child(_piece)
	_piece.set_process(false)
	_piece.open_in(_world, GameState.flags.get(FLAG, {}))


func _reload() -> void:
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	_piece.free()
	assert_eq(_world.interactables.count(), 0, "no old prompts")
	assert_eq(_world.patch.get_child_count(), 0, "no carried model left behind")
	GameState.flags = snapshot["flags"]
	GameState.currencies["cubes"] = BigNum.from_serialized(snapshot["currencies"]["cubes"])
	_open()


func _arrive(key: String) -> void:
	var site := int(_piece.cfg["sites"][key])
	HubPlan.state(site)["woken"] = true
	_world.patch.global_position = _terrain.ground(_hubs[site])
	for i: int in 50:
		_piece._tend()
		if _piece._key == key and _piece._anchors.size() == 4:
			break
	assert_eq(_piece._key, key)
	assert_eq(_world.interactables.count(), 4, key + " has three stands and a note")


func _press(k: int) -> void:
	var n: Node3D = _piece._anchors[k]
	var at := n.global_position + n.global_basis.z
	_world.patch.global_position = at
	assert_ne(_world.interactables.prompt(at), "")
	assert_true(_world.interactables.try_use(at))


func _wallet() -> int:
	return roundi(GameState.get_currency("cubes").to_float())


func _code(row: Array) -> String:
	return "%d/%d/%d" % [int(row[0]), int(row[1]), int(row[2])]


func test_the_card_must_end_and_the_yard_must_wake() -> void:
	assert_true("favours" in Fun.PIECES)
	assert_eq(_piece.cfg["sites"].size(), 6)
	var sites: Array[int] = []
	for key: String in MOVES:
		var site := int(_piece.cfg["sites"][key])
		assert_false(site in sites, key)
		assert_false(HubPlan.entry("rime", site).is_empty(), key)
		sites.append(site)
		assert_false(_piece.words.note(key).is_empty())
		assert_false(_piece.words.thanks(key).is_empty())
	_world.patch.global_position = _terrain.ground(_hubs[1])
	_piece._tend()
	assert_eq(_world.interactables.count(), 0, "a sleeping yard")
	HubPlan.state(1)["woken"] = true
	_world.objectives.step = 0
	_piece._tend()
	assert_eq(_world.interactables.count(), 0, "the last objective is still open")
	assert_false(GameState.flags.has(FLAG))
	_world.objectives.step = 1
	_arrive("brood")
	_world.patch.global_position = _piece._anchors[Favours.NOTE].global_position
	_world.modal = true
	assert_false(_world.interactables.try_use(_world.patch.global_position))
	assert_false(GameState.flags.has(FLAG))
	_world.modal = false
	_press(Favours.NOTE)
	assert_true(GameState.flags.has(FLAG))


func test_all_six_leave_reload_finish_and_pay_once() -> void:
	for key: String in MOVES:
		_arrive(key)
		var before := _wallet()
		var path: Array = MOVES[key]
		_press(Favours.NOTE)
		assert_false(_piece._done())
		var visit := _piece._visit
		_press(int(path[0]))
		assert_ne(_code(_piece._row()), _code(Rules.FIRST[key]), key + " started")
		var first := _code(_piece._row())
		if key in ["brood", "crates"]:
			assert_eq(_world.patch.get_child_count(), 1, "one object carried")
			_world.modal = true
			_piece._tend()
			assert_eq(_world.patch.get_child_count(), 0, "the screen puts the model away")
			_world.modal = false
			_piece._tend()
			assert_eq(_world.patch.get_child_count(), 1, "the object comes back")
		_world.patch.global_position = _terrain.ground(_hubs[0])
		_piece._tend()
		assert_eq(_world.interactables.count(), 0)
		assert_eq(_world.patch.get_child_count(), 0)
		_arrive(key)
		_piece._press(int(path[1]), visit)
		assert_eq(_code(_piece._row()), first, key + " cannot use a previous visit's prompt")
		_reload()
		_arrive(key)
		assert_eq(_code(_piece._row()), first, key + " resumes after a save")
		for i: int in range(1, path.size()):
			assert_eq(_wallet(), before, key + " has not paid early")
			assert_false(_piece._done())
			_press(int(path[i]))
		assert_true(_piece._done(), key)
		var paid := before + int(_piece.cfg["reward"])
		assert_eq(_wallet(), paid, key + " paid on the final move")
		_piece._press(int(path.back()), _piece._visit)
		_press(Favours.NOTE)
		_reload()
		_arrive(key)
		assert_true(_piece._done())
		_press(Favours.NOTE)
		assert_eq(_wallet(), paid, key + " cannot pay twice")
	assert_eq(GameState.flags[FLAG].size(), 6)


func test_another_favour_and_an_occupied_pitch_leave_the_first_move_intact() -> void:
	_arrive("brood")
	_press(Favours.NOTE)
	_press(0)
	var first := _code(_piece._row())
	var old_spot := _piece._candidate
	var obstruction := Node3D.new()
	_world.add_child(obstruction)
	obstruction.global_position = _piece._anchors[1].global_position
	_arrive("lamps")
	_press(Favours.NOTE)
	_press(0)
	var lamps := _code(_piece._row())
	_reload()
	_world.interactables.register(obstruction, 0.5, "", func() -> void: pass)
	_world.patch.global_position = _terrain.ground(_hubs[1])
	for i: int in 50:
		_piece._tend()
		if not _piece._anchors.is_empty():
			break
	assert_ne(_piece._candidate, old_spot)
	assert_eq(_code(_piece._row()), first)
	_world.interactables.unregister(obstruction)
	_press(1)
	_press(2)
	_press(1)
	assert_true(_piece._done())
	_arrive("lamps")
	assert_eq(_code(_piece._row()), lamps)
	_press(2)
	assert_true(_piece._done())
	assert_eq(_wallet(), int(_piece.cfg["reward"]) * 2)


## Walk every legal move, then follow the edges backwards from every solved row. This also
## exercises loaded floats at each step and catches an empty stand that traps a carried crate.
func test_every_saved_position_can_still_be_finished() -> void:
	for key: String in MOVES:
		var first: Array = Rules.FIRST[key]
		var queue: Array[Array] = [first]
		var seen := {}
		seen[_code(first)] = true
		var parents := {}
		var solved: Array[String] = []
		while not queue.is_empty():
			var row: Array = queue.pop_front()
			var here := _code(row)
			var ended := Rules.complete(key, row)
			if ended:
				solved.append(here)
			for k: int in 3:
				var copy: Array = JSON.parse_string(JSON.stringify(row))
				var moved := Rules.move(key, copy, k)
				assert_eq(moved, _code(copy) != here, key + " rejected input keeps progress")
				if not moved:
					continue
				assert_false(ended, key + " finished rows stay frozen")
				var dest := _code(copy)
				(parents.get_or_add(dest, []) as Array).append(here)
				if not seen.has(dest):
					seen[dest] = true
					queue.append(copy)
		assert_eq(solved.size(), 1, key + " has one finish")
		var wins := {}
		while not solved.is_empty():
			var win: String = solved.pop_front()
			if wins.has(win):
				continue
			wins[win] = true
			for prev: String in parents.get(win, []):
				solved.append(prev)
		assert_eq(wins.size(), seen.size(), key + " can be finished from every stop")


## A long story with nothing beside it was dull: four notes hang out while the card still runs.
func test_four_notes_come_before_the_story_ends() -> void:
	var ids: Array = ["rime_ice", "rime_cd", "rime_tracks_boots", "rime_research8", "rime_telescope", "rime_hall_bell", "rime_exit"]
	_world.objectives.chain = ids.map(func(id: String) -> Dictionary: return {"id": id})
	var route := FileAccess.get_file_as_string("res://data/planets/rime/route.json")
	for key: String in _piece.cfg["opens"]:
		for id: String in _piece.cfg["opens"][key]:
			assert_string_contains(route, "\"%s\"" % id, "a step of the card")
	for step: int in ids.size():
		_world.objectives.step = step
		var open: Array = MOVES.keys().filter(func(key: String) -> bool: return _piece._open(key))
		var want: Array = [[], ["brood"], ["brood", "lamps"], ["brood", "lamps", "beans"], ["brood", "lamps", "beans", "vanes"],
			["brood", "beans", "vanes"], ["brood", "beans", "vanes"]][step]
		assert_eq(open, want, ids[step])
	_world.objectives.step = 2
	_arrive("lamps")
	_press(Favours.NOTE)
	for k: int in MOVES["lamps"]:
		_press(k)
	assert_true(_piece._done(), "and it can be finished then")
	_world.objectives.step = 0
	_piece._tend()
	assert_eq(_piece._site, -1, "no note before its step")
	_world.objectives.step = ids.size()
	assert_eq(MOVES.keys().filter(func(key: String) -> bool: return _piece._open(key)).size(), 6, "all six after the story")


## Drill Camp has no note of its own, and the story keeps sending Lumi there: that is where he hears of one.
func test_a_base_without_a_note_says_where_one_hangs() -> void:
	_world.objectives.chain = [{"id": "rime_ice"}, {"id": "rime_cd"}, {"id": "rime_tracks_boots", "trail": "tracks"},
		{"id": "rime_tracks_1", "trail": "tracks"}, {"id": "rime_hall_bell", "trail": "hall"}]
	_world.patch.global_position = _terrain.ground(_hubs[0])
	var heard: Array[String] = []
	var listen := func(text: String, _kind: String) -> void: heard.append(text)
	EventBus.toast.connect(listen)
	var wait := func(seconds: float) -> void:
		for i: int in ceili(seconds / Favours.POLL_S):
			_piece._tend()
	_world.objectives.step = 0
	wait.call(20.0)
	assert_eq(heard.size(), 0, "none is open")
	_world.objectives.step = 1
	wait.call(20.0)
	assert_eq(heard.size(), 0, "Thaw Springs still sleeps")
	HubPlan.state(1)["woken"] = true
	wait.call(20.0)
	assert_eq(heard.size(), 1, "an earlier base without a note has not used the hint up")
	assert_string_contains(heard[0], HubPlan.hub_name("rime", 1))
	HubPlan.state(3)["woken"] = true
	_world.objectives.step = 3
	wait.call(600.0)
	assert_eq(heard.size(), 1, "not in the middle of a chapter")
	_world.objectives.step = 2
	wait.call(100.0)
	assert_eq(heard.size(), 1, "one at a time")
	wait.call(600.0)
	assert_eq(heard.size(), 2, "and each of them once")
	assert_string_contains(heard[1], HubPlan.hub_name("rime", 3))
	EventBus.toast.disconnect(listen)


func test_the_lamps_hang_out_beside_the_first_step_of_the_tracks() -> void:
	_world.objectives.chain = [{"id": "rime_tracks_boots", "trail": "tracks"}, {"id": "rime_tracks_1", "trail": "tracks"},
		{"id": "rime_hall_bell"}]
	_world.objectives.step = 0
	_arrive("lamps")
	assert_true(_piece._available())
	_world.objectives.step = 1
	assert_false(_piece._available(), "Inger's tracks come first")
