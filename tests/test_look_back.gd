extends GutTest
## [look-back] After a planet's finish film (story/finish/look_back.gd): this planet's own numbers and
## no others, the controls and the picture handed back however it ends, and the way to see it again.

const IDS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]


class Bar extends CanvasLayer:
	pass


class World extends Node3D:
	var hud: CanvasLayer
	var patch: Node3D
	var orbit: SliceOrbit


var _state: Dictionary
var _profile: Dictionary
var _persist: bool
var _calm: bool


## The look back stops the tree: the test's own waits have to go on.
func before_all() -> void:
	gut.process_mode = Node.PROCESS_MODE_ALWAYS
	process_mode = Node.PROCESS_MODE_ALWAYS


func after_all() -> void:
	gut.process_mode = Node.PROCESS_MODE_INHERIT


func before_each() -> void:
	_state = {"flags": GameState.flags, "stats": GameState.stats, "orbit": GameState.orbit, "world": GameState.world, "flat": GameState.flat_world}
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {}
	GameState.world = {}
	GameState.flat_world = null
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	_calm = Settings.reduced_motion


func after_each() -> void:
	GameState.flags = _state["flags"]
	GameState.stats = _state["stats"]
	GameState.orbit = _state["orbit"]
	GameState.world = _state["world"]
	GameState.flat_world = _state["flat"]
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	Settings.reduced_motion = _calm
	get_tree().paused = false


func _world() -> World:
	var w := World.new()
	w.hud = Bar.new()
	w.add_child(w.hud)
	return add_child_autofree(w) as World


func _data() -> Dictionary:
	return {"rows": [["hexes", "Hexes cleaned", 14218.0, "int"], ["time", "Time spent here", 7260.0, "time"]], "own": ["A line."]}


func _open(w: World, k: int, manual: bool = true) -> LookBack:
	var b := LookBack.open(w, k, _data(), manual)
	await wait_until(func() -> bool: return b._ready_to_run, 20.0)
	return b


func _given_back(w: World) -> void:
	assert_false(get_tree().paused, "the game runs")
	assert_false(get_viewport().disable_3d, "and is drawn")
	assert_true(w.hud.visible)
	assert_false(Audio.film_plays)
	assert_false(Subtitles.film_holds_toasts)


func _ids(d: Dictionary) -> Array:
	return (d["rows"] as Array).map(func(r: Array) -> String: return r[0])


func test_an_empty_or_old_save_shows_no_made_up_number() -> void:
	for id: String in IDS:
		var d: Dictionary = LookBack.numbers(id, 0, [])
		assert_eq(_ids(d), ["bases"], id + ": only the landing base is known")
		assert_eq(d["own"], [])
	GameState.stats = {"hexes_cleaned": "?", "time_played": null}
	assert_eq(_ids(LookBack.numbers("ochre", 0, [])), ["bases"], "a damaged count is left out")


func test_the_numbers_are_this_planets() -> void:
	GameState.stats = {"hexes_cleaned": 900, "time_played": 7260.0, "plants_sprouted": 50}
	GameState.orbit = {"hub_plan": {"1": {"woken": true}, "2": {"seen": true}}}
	var here: Array = Treasures.list("ochre")
	var other: Array = Treasures.list("rime")
	assert_gt(here.size(), 1)
	# Treasures travel with Lumi: the ones of another planet are in the same list.
	GameState.flags = {"eggs_found": ["a", "b"], "treasures": [str(here[0]["id"]), str(other[0]["id"])],
		"shards_found": ["x", "y"], "trinkets": ["t"]}
	var by: Dictionary = {}
	for r: Array in LookBack.numbers("ochre", 1000, [{"type": "scoopie"}, {"type": "haulbug"}])["rows"]:
		by[r[0]] = r[2]
	assert_eq(by, {"hexes": 1000.0, "bases": 2.0, "robots": 2.0, "plants": 50.0, "finds": 3.0, "time": 7260.0})


func test_hexes_cleaned_while_away_or_out_in_the_wild_count() -> void:
	GameState.stats = {"hexes_cleaned": 900}
	assert_eq(LookBack.numbers("rime", 1500, [])["rows"][0][2], 1500.0, "crews cleaned on while Lumi was away")
	assert_eq(LookBack.numbers("rime", 700, [])["rows"][0][2], 900.0, "hexes beyond the base areas")


func test_the_players_own_part() -> void:
	GameState.stats = {"junk_removed": {"metal": 100.0}}
	var crew: Array = [{"name": "Pip", "type": "scoopie", "log": {"cells": 12.0}}, {"name": "Dot", "type": "scoopie", "log": {"cells": 90.0}}, {"name": "Old", "type": "haulbug"}]
	var own: Array[String] = LookBack.own_lines(crew)
	assert_eq(own.size(), 2)
	assert_string_contains(own[0], CodexScreen._kg(Codex.junk_kg("*")))
	assert_string_contains(own[1], "Dot")
	GameState.flat_world = {"field": {}}
	assert_eq(LookBack.own_lines(crew).size(), 1, "a flat-ground save mixed its robots' trash in")
	assert_eq(LookBack.own_lines([{"name": "Pip", "type": "scoopie", "log": {"cells": 3.0}}]), [] as Array[String])


func test_the_line_under_the_worlds_in_any_order() -> void:
	var pct: Dictionary = Homeward.state()["pct"]
	pct["rime"] = 1.0
	assert_eq(LookBack.worlds_line(), "The first of 5 worlds is green again.")
	pct["ochre"] = 1.0
	assert_eq(LookBack.worlds_line(), "2 of 5 worlds are green again.")
	for id: String in IDS:
		pct[id] = 1.0
	assert_eq(LookBack.worlds_line(), "All 5 worlds are green again.")


func test_every_planet_plays_through_and_hands_back() -> void:
	for id: String in IDS:
		var k: int = Homeward.planet_index(id)
		(Homeward.state()["pct"] as Dictionary)[id] = 1.0
		var w: World = _world()
		GameState.stats.erase("time_played")
		var before: String = JSON.stringify([GameState.flags, GameState.stats, CradleMode.profile])
		var b: LookBack = await _open(w, k)
		var said: Array[int] = [0]
		b.finished.connect(func() -> void: said[0] += 1)
		assert_true(get_tree().paused, "the game stands still")
		assert_true(get_viewport().disable_3d)
		assert_false(w.hud.visible)
		b.show_at(1.0)
		assert_eq(b._globes[0].restoration, 0.0)
		assert_eq(b._globes[1].restoration, 1.0)
		assert_almost_eq(b._caption[0].modulate.a, 1.0, 0.01)
		assert_almost_eq(b._rows[0]["node"].modulate.a, 0.0, 0.01, "numbers come later")
		assert_lt(b._small[k].restoration, 0.01, "the new world is lit last")
		b.show_at(b._end_at + 1.0)
		assert_eq((b._rows[0]["label"] as Label).text, CodexScreen._int(14218))
		assert_almost_eq(b._caption[1].modulate.a, 1.0, 0.01)
		assert_almost_eq(b._small[k].restoration, 1.0, 0.01)
		assert_almost_eq(b._button.modulate.a, 1.0, 0.01)
		b.press()
		await wait_until(func() -> bool: return said[0] > 0, 5.0)
		assert_eq(said[0], 1, "finished, once")
		_given_back(w)
		GameState.stats.erase("time_played")  # the play clock goes on as soon as the game does
		assert_eq(JSON.stringify([GameState.flags, GameState.stats, CradleMode.profile]), before, id + ": the save is as it was")
		await wait_physics_frames(2)
		assert_null(w.get_node_or_null("LookBack"))


func test_the_first_press_brings_the_rest_and_the_second_closes() -> void:
	var w: World = _world()
	var b: LookBack = await _open(w, 1)
	b.show_at(0.2)
	b.press()
	assert_almost_eq(b._t, 0.2, 0.001, "a key held from the film")
	b.show_at(3.0)
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	b._input(esc)
	assert_almost_eq(b._t, b._end_at, 0.001)
	assert_false(b._over)
	b._input(esc)
	assert_true(b._over)
	var said: Array[int] = [0]
	b.finished.connect(func() -> void: said[0] += 1)
	await wait_until(func() -> bool: return said[0] > 0, 5.0)
	_given_back(w)


func test_freed_midway_gives_everything_back_and_stays_owed() -> void:
	var w: World = _world()
	var b: LookBack = await _open(w, 3)
	var said: Array[int] = [0]
	b.finished.connect(func() -> void: said[0] += 1)
	b.show_at(6.0)
	b.free()
	_given_back(w)
	assert_eq(said[0], 0, "a quit owes the moment")
	# And while it is still being built, under black.
	b = LookBack.open(w, 3, _data())
	await wait_process_frames(2)
	assert_true(get_tree().paused)
	b.free()
	_given_back(w)
	await wait_process_frames(3)


func test_a_run_without_a_screen_goes_on_by_itself() -> void:
	var w: World = _world()
	var said: Array[int] = [0]
	LookBack.open(w, 2, _data()).finished.connect(func() -> void: said[0] += 1)
	await wait_until(func() -> bool: return said[0] > 0, 20.0)
	assert_eq(said[0], 1)
	_given_back(w)


func test_reduced_motion_does_not_turn() -> void:
	Settings.reduced_motion = true
	var b: LookBack = await _open(_world(), 4)
	assert_eq(b._globes[0].spin_scale, 0.0)
	assert_true(b._mat.get_shader_parameter("plain"))
	b.free()


func test_the_column_fits_small_screens() -> void:
	var w: World = _world()
	var b: LookBack = await _open(w, 1)
	for size: Vector2 in [Vector2(1280, 720), Vector2(960, 540), Vector2(853, 480), Vector2(1280, 960), Vector2(2560, 1080)]:
		b._root.set_anchors_preset(Control.PRESET_TOP_LEFT)
		b._root.size = size
		b._layout()
		var r := Rect2(b._column.position, b._column.size * b._column.scale)
		assert_true(Rect2(Vector2.ZERO, size).encloses(r), "%s: %s" % [size, r])
	b.free()


func test_no_round_world_no_look_back() -> void:
	assert_null(LookBack.play(_world(), 0))
	assert_null(LookBack.play(null, 0))
	assert_false(LookBack.can_watch_again(_world()))
	LookBack.watch_again(_world())
	assert_false(get_tree().paused)


func test_every_planet_has_its_look_in_the_data() -> void:
	for id: String in IDS:
		assert_true((LookBack.config()["planets"] as Dictionary).has(id), id)
