extends GutTest
## [f068] Launch eligibility at the exact cell where Verdance reaches 15%, through the survey
## check, a reload and events that change which cells count. The game's own gate code runs on an
## isolated profile (the setup of tests/test_planets_gate.gd). docs/fable/F068.md has the numbers.

const Gate := preload("res://systems/fable/f068/launch_gate.gd")

var _profile: Dictionary
var _flags: Dictionary
var _orbit: Dictionary
var _stats: Dictionary
var _persist: bool


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	_orbit = GameState.orbit
	_stats = GameState.stats.duplicate(true)
	_persist = CradleMode.persist
	GameState.orbit = {}
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.hud_override = -1.0


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _flags
	GameState.orbit = _orbit
	GameState.stats = _stats
	CradleMode.persist = _persist
	Homeward.hud_override = -1.0


func _reload() -> void:
	CradleMode.profile["homeward"] = Homeward.sanitize(JSON.parse_string(JSON.stringify(CradleMode.profile["homeward"])))


func test_the_gate_opens_on_the_same_cell_for_every_size_of_survey() -> void:
	var mark := Homeward.leave_pct(0)
	assert_eq(Gate.need_cells(8726, mark), 1309, "the fresh Verdance survey")
	var wrong: Array = []
	var exact := 0
	for n: int in range(20, 20001):
		var need := Gate.need_cells(n, mark)
		exact += int(need * 20 == n * 3)
		for k: int in [need - 1, need, need + 1]:
			if k < 0 or k > n:
				continue
			var share := float(k) / float(n)
			Homeward.hud_override = share
			var open := Homeward.leave_ready(0)
			var shown := str(Objectives.survey_progress(Vector2i(k, n), mark, true)[1])
			var says_15 := floori((share + Homeward.SHARE_EPS) * 100.0) >= 15
			if not Homeward.leave_text(0).contains("(%d%%" % floori((share + Homeward.SHARE_EPS) * 100.0)):
				wrong.append(["text", k, n])
			if open != (k >= need) or (share >= mark) != open or says_15 != open or not shown.ends_with("/ %d" % need) \
					or shown.begins_with("15.00") != open:
				wrong.append([k, n])
	assert_eq(wrong, [], "gate, goal rule, gate text and card agree one cell under, on and over the mark")
	assert_eq(exact, 1000, "including the 1000 surveys where the mark is a whole cell exactly")


func test_an_earned_gate_survives_the_save_file_at_every_size() -> void:
	var mark := Homeward.leave_pct(0)
	var lost: Array = []
	var gained: Array = []
	for n: int in range(20, 20001, 1):
		if n % 20 != 0 and (n < 8600 or n > 8800) and n % 37 != 0:
			continue
		var need := Gate.need_cells(n, mark)
		for k: int in [need - 1, need]:
			CradleMode.profile = CradleMode.default_profile()
			Homeward.hud_override = float(k) / float(n)
			Homeward.store_current(float(k) / float(n))
			_reload()
			_reload()
			Homeward.hud_override = -1.0  # no globe up: Continue, or looking from another planet
			var open := Homeward.leave_ready(0)
			if k >= need and not open:
				lost.append([k, n])
			if k < need and open:
				gained.append([k, n])
	assert_eq(lost, [], "never lost through two saves and loads")
	assert_eq(gained, [], "never granted by one")


func test_only_a_save_from_before_whole_cells_is_lifted_and_by_at_most_one_cell() -> void:
	var mark := Homeward.leave_pct(0)
	var lifted := 0
	var sizes := 0
	for n: int in range(8000, 9001):
		var need := Gate.need_cells(n, mark)
		sizes += 1
		var old := {"pct": {"verdance": float(need - 1) / float(n)}}
		var kept := {"pct": {"verdance": float(need - 1) / float(n)}, "whole_cells": true}
		assert_lt(float(Homeward.sanitize(kept)["pct"]["verdance"]), mark, "a current save one cell short stays short (%d)" % n)
		lifted += int(float(Homeward.sanitize(old)["pct"]["verdance"]) >= mark)
		var two_short := {"pct": {"verdance": float(need - 2) / float(n)}}
		assert_lt(float(Homeward.sanitize(two_short)["pct"]["verdance"]), mark, "two cells short is never lifted (%d)" % n)
	gut.p("old saves one cell short that load as 15%%: %d of %d survey sizes" % [lifted, sizes])
	assert_gt(lifted, 0, "the old 0.0001 allowance is kept for saves that already had it")


func test_today_the_gate_can_shut_again_inside_the_three_second_check() -> void:
	var need := Gate.need_cells(8726, Homeward.leave_pct(0))
	var found := Gate.search(Vector2i(need - 1, 8726), 4, false)
	for rule: String in ["flip", "paid_shut", "card_low"]:
		gut.p("%s: %s" % [rule, found.get(rule, "none")])
	assert_true(found.has("flip"), "open, then a cleaned cell goes under a building before the check: shut")
	assert_true(found.has("paid_shut"), "the 15% goal can be paid with the gate shut")
	assert_true(found.has("card_low"), "the gate can be open with the card reading under 15%")
	assert_eq((found["flip"] as Array).size(), 2, "two events are enough")


func test_banking_the_survey_when_it_reaches_the_mark_closes_all_three() -> void:
	for n: int in [8726, 8725, 8720, 100]:
		var need := Gate.need_cells(n, Homeward.leave_pct(0))
		var found := Gate.search(Vector2i(need - 2, n), 5, true)
		assert_false(found.has("flip"), "never shut again (%d)" % n)
		assert_false(found.has("paid_shut"), "never paid while shut (%d)" % n)
		assert_false(found.has("card_low"), "the card reads what the gate reads (%d)" % n)
		assert_gt(int(found.nodes), 2500, "every order of five events")


func test_observe_stores_once_and_only_at_the_mark() -> void:
	assert_false(Gate.observe(Vector2i(1308, 8726)))
	assert_eq(Homeward.stored_pct(0), 0.0, "below the mark the 3 s check still does the storing")
	assert_true(Gate.observe(Vector2i(1309, 8726)))
	assert_eq(Homeward.stored_pct(0), 1309.0 / 8726.0)
	assert_false(Gate.observe(Vector2i(1310, 8726)), "already banked")
	Homeward.hud_override = 1308.0 / 8725.0
	assert_true(Homeward.leave_ready(0), "and a cell lost to a building does not take it back")
