extends "res://tests/support/rime_bots.gd"
## The frosted robot at the edge of the clean ground (planet/planets/rime/fun/iced_bot.gd).

const Iced := preload("res://planet/planets/rime/fun/iced_bot.gd")
var _said: Array[String] = []


func _iced(state: Dictionary = {}) -> Iced:
	var p := Iced.new()
	p.setup("iced_bot", {"grid": _grid, "terrain": _terrain, "cells": _cells, "hubs": [_grid.centers[_hub]], "keep_out": null}, null)
	_world.add_child(p)
	p.set_process(false)
	p.open_in(_world, state)
	return p


## Trash on everything further than 25 m from Lumi.
func _trash() -> void:
	for c: int in _grid.cell_count():
		if _grid.centers[c].angle_to(_grid.centers[_hub]) * _terrain.R > 32.0:
			_cells.state[c] = 0
			_cells.junk[c] = 1.0
	_cells.refresh_all()


func _staff(n: int) -> void:
	for k: int in n:
		_crew.spawn("scoopie", 0, _hub)


func _run(p: Iced, seconds: float) -> void:
	for k: int in int(seconds / 0.05):
		p._live(0.05)
		if is_instance_valid(p._bot) and p._bot.is_processing():
			p._bot.step(0.05)
		if k % 6 == 0:
			p._tend()


func test_it_starts_only_when_it_may() -> void:
	var p: Iced = _iced()
	_trash()
	_staff(2)
	assert_false(p.can_start(), "two are too few to spare one")
	_staff(1)
	assert_true(p.can_start())
	assert_false(_iced({"n": 5.0}).can_start(), "five on a planet")
	assert_false(GameState.flags.has("rime_fun_iced_bot"))
	_cells.state.fill(1)
	_cells.junk.fill(0.0)
	_cells.refresh_all()
	assert_false(p.can_start(), "no edge of clean ground anywhere")


func test_it_stands_on_clean_ground_beside_trash_and_is_no_crew() -> void:
	var p: Iced = _iced()
	_trash()
	_staff(3)
	assert_true(p.start())
	var c: int = _grid.cell_at(p._bot.dir)
	assert_false(_cells.is_dirty(c))
	assert_true(Array(_grid.neighbors(c)).any(func(o: int) -> bool: return _cells.is_dirty(o)))
	assert_eq(_crew.units.size(), 3, "the crew has all its robots")
	assert_false(p._bot.is_processing(), "it does not move")
	assert_false(p.start(), "one at a time")


func test_e_thaws_it_and_it_drives_home() -> void:
	var p: Iced = _iced()
	_trash()
	_staff(3)
	watch_signals(p)
	p.start()
	_stand_at(p._bot.global_position + p._bot.global_basis.x * 1.4)
	p._tend()
	assert_eq(int(GameState.flags["rime_fun_iced_bot"]["n"]), 1, "Lumi has met it")
	assert_string_contains(_world.interactables.prompt(_world.patch.global_position), "thaw")
	assert_true(_world.interactables.try_use(_world.patch.global_position))
	assert_eq(_world.interactables.prompt(_world.patch.global_position), "")
	_run(p, 4.0)
	assert_signal_emitted_with_parameters(p, "ended", [true])
	assert_eq(p.phase, Iced.HOME)
	var from: Vector3 = p._bot.global_position
	_run(p, 3.0)
	assert_gt(p._bot.global_position.distance_to(from), 2.0, "off it goes") if is_instance_valid(p._bot) else pass_test("out of sight already")
	_away()
	_run(p, 6.0)
	assert_eq(p.phase, Iced.NONE)
	await get_tree().process_frame
	assert_eq(p.get_child_count(), 0, "nothing is left of it")
	assert_eq(_crew.swarm.bots.size(), 3)
	assert_eq(_world.interactables.count(), 0)


func test_left_alone_it_thaws_by_itself() -> void:
	var p: Iced = _iced()
	_trash()
	_staff(3)
	for u: Dictionary in _crew.units:
		u["mode"] = "go"  # everybody has work
	watch_signals(p)
	p.start()
	_run(p, Iced.ALONE_S - 5.0)
	assert_eq(p.phase, Iced.ICE)
	_run(p, Iced.HELP_S + 15.0)
	assert_signal_emitted_with_parameters(p, "ended", [false])


func test_a_colleague_with_nothing_to_do_knocks_it_free() -> void:
	var p: Iced = _iced()
	_trash()
	_staff(3)
	watch_signals(p)
	p.start()
	var u: Dictionary = _crew.units[0]
	var bot: SphereBot = u["bot"]
	u["idle"] = "zone clean"
	u["mode"] = "idle"
	bot.dir = (p._bot.global_position - p._bot.global_basis.x * 6.0).normalized()
	bot._apply_transform(0.0)
	p._t = Iced.ALONE_S + 1.0
	p._tend()
	assert_not_null(p._errand, "it was called")
	for k: int in 400:
		_crew._think(u, 0.05)
		bot.step(0.05)
		p._live(0.05)
		if p.phase == Iced.CRACK:
			break
	assert_eq(p.phase, Iced.CRACK)
	for k: int in 90:
		_crew._hello(u, 0.05) if u["mode"] == "hello" else null
	assert_eq(str(u["mode"]), "idle", "and it is free again")


func test_far_away_or_stopped_it_is_gone_without_a_trace() -> void:
	var p: Iced = _iced()
	_trash()
	_staff(3)
	p.start()
	p.stop()
	await get_tree().process_frame
	assert_eq(p.get_child_count(), 0)
	assert_eq(_world.interactables.count(), 0)
	watch_signals(p)
	assert_true(p.start(), "it can come again")
	_away()
	p._tend()
	assert_signal_emitted_with_parameters(p, "ended", [false])
	assert_eq(p.phase, Iced.NONE)
	assert_eq(int(p.state.get("n", 0)), 0, "Lumi never met it, so it does not count")


func test_juno_never_says_the_same_twice() -> void:
	var was: Dictionary = GameState.flags.duplicate()
	Glim.set_found(true)
	var p: Iced = _iced()
	_said.clear()
	var hear := func(text: String, _kind: String) -> void: _said.append(text)
	EventBus.toast.connect(hear)
	for k: int in 7:
		p._say_line()
	EventBus.toast.disconnect(hear)
	var once: Dictionary = {}
	for t: String in _said:
		once[t] = true
		assert_lt(t.length(), 90)
	assert_eq(_said.size(), 5)
	assert_eq(once.size(), 5)
	GameState.flags = was
