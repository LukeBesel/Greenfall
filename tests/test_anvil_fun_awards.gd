extends GutTest
## Robot of the shift (planet/planets/anvil/fun/awards.gd): the reasons are true, nobody wins twice
## in a row. The board, the hat and the medal are walked with --fun-play=awards.

const Pick := preload("res://planet/planets/anvil/fun/awards_pick.gd")

var cfg: Dictionary = AnvilFun.data("awards")


func _unit(slot: int, role: String, logged: Dictionary) -> Dictionary:
	var u: Dictionary = {"slot": slot, "name": "Bolt-%d" % slot, "role": role, "tier": 0, "log": {}}
	for what: String in SphereCrew.LOG_KEYS:
		u["log"][what] = float(logged.get(what, 0.0))
	return u


func _crew(n: int, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	for k: int in n:
		var u: Dictionary = _unit(k, "haul" if k % 3 == 1 else "clean", {"bales": rng.randi() % 20, "hauled": rng.randi() % 20,
			"cells": rng.randi() % 12, "junk": rng.randf() * 900.0, "idle_s": rng.randf() * 900.0, "stall_s": rng.randf() * 90.0, "unstuck": rng.randi() % 6})
		var row: Array = Pick.blank_row()
		for w: int in range(Pick.LOGGED.size(), row.size()):
			row[w] = rng.randf() * 500.0
		out.append(Pick.record(u, row, k == n - 1, rng.randf()))
	return out


func test_there_are_enough_reasons_and_all_of_them_can_be_read() -> void:
	var lines: Dictionary = {}
	var probe: Dictionary = _crew(3, RandomNumberGenerator.new())[0]
	for r: Dictionary in (cfg["reasons"] as Array) + (cfg["plain"] as Array):
		for l: Dictionary in r["lines"]:
			lines[l["line"]] = true
		if r.has("of"):
			assert_true(probe.has(r["of"]), "%s is counted" % r["of"])
		assert_eq(Pick.note(r, 90.0).contains("%"), false, r["id"])
	for a: Dictionary in cfg["also"]:
		assert_true(probe.has(a["of"]), "%s is counted" % a["of"])
	assert_gte(lines.size(), 24)


func test_a_reason_names_the_one_it_is_true_of_and_a_tie_names_nobody() -> void:
	var most: Array = [{"id": "x", "of": "bales", "min": 2}]
	var row: Array = []
	for bales: int in [4, 9, 3]:
		row.append(Pick.record(_unit(row.size(), "clean", {"bales": bales}), Pick.blank_row(), false, 0.0))
	assert_eq(Pick.true_of(most, row, false), [{"id": "x", "slot": 1, "value": 9.0}])
	assert_eq(int(Pick.true_of([{"id": "x", "of": "bales", "who": "least"}], row, false)[0]["slot"]), 2)
	assert_eq(int(Pick.true_of([{"id": "x", "of": "bales", "who": "middle"}], row, false)[0]["slot"]), 0)
	row[2]["new"] = 1.0  # hired halfway: not the laziest
	assert_eq(int(Pick.true_of([{"id": "x", "of": "bales", "who": "least"}], row, false)[0]["slot"]), 0)
	row[0]["bales"] = 9.0
	assert_eq(Pick.true_of(most, row, false), [])


func test_only_the_work_of_this_shift_counts() -> void:
	var u: Dictionary = _unit(0, "clean", {"bales": 50})
	var row: Array = Pick.row_of(u)
	u["log"]["bales"] = 53.0
	var r: Dictionary = Pick.record(u, row, false, 0.0)
	assert_eq([r["bales"], r["bales_ever"]], [3.0, 53.0])


func test_nobody_wins_twice_in_a_row_and_the_reasons_change() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for size: int in [3, 32]:
		var last: int = -1
		var lately: Array = []
		var ids: Dictionary = {}
		for shift: int in 60:
			var won: Dictionary = Pick.choose(cfg, _crew(size, rng), last, lately, -1, shift == 0, rng)
			assert_ne(int(won["slot"]), last)
			last = won["slot"]
			ids[won["id"]] = true
			lately.push_front(won["id"])
			lately = lately.slice(0, 8)
		assert_gt(ids.size(), 12, "crew of %d" % size)


func test_a_crew_that_did_nothing_still_gets_a_winner() -> void:
	var rng := RandomNumberGenerator.new()
	var row: Array = []
	for k: int in 3:
		row.append(Pick.record(_unit(k, "clean", {}), Pick.blank_row(), false, 0.0))
	for shift: int in 12:
		assert_false(Pick.choose(cfg, row, 0, ["oldest"], -1, false, rng).is_empty())


func test_lumis_choice_wins_unless_he_just_did() -> void:
	var rng := RandomNumberGenerator.new()
	var row: Array = _crew(6, rng)
	var won: Dictionary = Pick.choose(cfg, row, 1, [], 4, false, rng)
	assert_eq(int(won["slot"]), 4)
	assert_true(won["pick"])
	assert_ne(int(Pick.choose(cfg, row, 4, [], 4, false, rng)["slot"]), 4)
