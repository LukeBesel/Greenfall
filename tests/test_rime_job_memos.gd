extends GutTest
## Relay Ridge's memos (planet/planets/rime/jobs/memos.gd), the rules without the world: can each dish and
## each channel be found, do the words come clear, does a save load, and does every text have its words.

const Radio := preload("res://planet/planets/rime/jobs/memos_radio.gd")

var _step: Dictionary


func before_all() -> void:
	for e: Dictionary in HubPlan.entries("rime"):
		for s: Dictionary in HubPlan.chain("rime", int(e["site"])):
			if s["do"] == "job" and s["id"] == "memos":
				_step = s


func _signals() -> Array:
	return _step["signals"]


func test_signals_come_in_order_and_the_last_memo_in_two_halves() -> void:
	var heard: Array[int] = []
	assert_eq(Radio.on_air(_signals(), heard), [0] as Array[int])
	for i: int in 4:
		heard.append(i)
	assert_eq(Radio.on_air(_signals(), heard), [4, 5] as Array[int])
	assert_eq(Radio.on_air(_signals(), [0, 1, 2, 3, 5]), [4] as Array[int], "either half may come first")
	assert_eq(Radio.on_air(_signals(), [0, 1, 2, 3, 4, 5]), [] as Array[int])


func test_every_memo_the_card_counts_is_there() -> void:
	var memos: Dictionary = {}
	for s: Dictionary in _signals():
		if s.has("memo"):
			memos[int(s["memo"])] = true
	assert_eq(memos.size(), int(_step["count"]))


func test_a_dish_can_be_found_by_walking_up_the_needle() -> void:
	for d: Dictionary in _step["dishes"]:
		assert_gt(Radio.off(d["start"], d["want"]), float(_step["good_deg"]) * 3.0, "it does not start out right")
	var first: Dictionary = _step["dishes"][0]
	var aim: Array = (first["start"] as Array).duplicate()
	assert_gt(_hears(aim, first), 0.0, "the first dish's needle moves from the start")
	for round_: int in 200:
		for move: Array in [[2.0, 0.0], [-2.0, 0.0], [0.0, 2.0], [0.0, -2.0]]:
			var next: Array = [aim[0] + move[0], clampf(aim[1] + move[1], 0.0, 80.0)]
			if _hears(next, first) > _hears(aim, first):
				aim = next
	assert_eq(_hears(aim, first), 1.0)


func _hears(aim: Array, d: Dictionary) -> float:
	return Radio.strength(Radio.off(aim, d["want"]), float(_step["good_deg"]), float(d["wide_deg"]))


func test_turning_past_north_is_no_jump() -> void:
	assert_almost_eq(Radio.off([359.0, 10.0], [1.0, 10.0]), 2.0, 0.1)


func test_dish_two_is_like_dish_one_and_the_note_has_dish_three() -> void:
	assert_eq(_step["dishes"][1]["want"], _step["dishes"][0]["want"])
	var third: Array = _step["dishes"][2]["want"]
	var note: String = str(_signals()[2]["body"])
	assert_string_contains(note, "turn %d, tilt %d" % [int(third[0]), int(third[1])])


func test_channels_are_on_the_strip_and_apart() -> void:
	var at: Array = _signals().map(func(s: Dictionary) -> float: return float(s["channel"]))
	for i: int in at.size():
		assert_between(at[i], 5.0, 95.0)
		if i > 0:
			assert_gt(absf(at[i] - at[i - 1]), float(_step["wide_ch"]), "the next one is not under the last one")


func test_words_come_clear_and_never_go_back() -> void:
	var line: String = "The lakes have frozen."
	assert_eq(Radio.garble(line, 1.0, 3), line)
	var before: int = 0
	for share: float in [0.0, 0.3, 0.6, 0.9]:
		var now: String = Radio.garble(line, share, 7)
		assert_eq(now.length(), line.length())
		var right: int = 0
		for i: int in line.length():
			right += 1 if now[i] == line[i] and line[i] not in Radio.NOISE else 0
		assert_gte(right, before)
		before = right
	assert_gt(before, 8)


class Screens extends Node:
	var orbit: Screens
	var up: bool = false

	func any_screen_open() -> bool:
		return up


## The receiver without its desk: the dial stands on the first channel.
class Dial extends "res://planet/planets/rime/jobs/memos.gd":
	var kept: Dictionary = {}
	var clear: Array[int] = []

	func state() -> Dictionary:
		return kept

	func _dress_desk() -> void:
		pass

	func _hear(i: int) -> void:
		clear.append(i)


func test_no_memo_comes_in_over_the_map() -> void:
	var w: Screens = autofree(Screens.new())
	w.orbit = w
	var dial: Dial = autofree(Dial.new())
	dial.world = w
	dial.step = _step
	dial._air = [0] as Array[int]
	dial.kept["channel"] = float(_signals()[0]["channel"])
	w.up = true
	for k: int in 20:
		dial._work_dial(0.0, 0.1)
	assert_eq(dial.clear.size(), 0, "its page would lie on top of the map")
	w.up = false
	for k: int in 8:
		dial._work_dial(0.0, 0.1)
	assert_eq(dial.clear, [0] as Array[int], "it is read when the map is shut")


func test_lines_fit_the_screen() -> void:
	for s: Dictionary in _signals():
		var halves: bool = int(s.get("memo", -1)) == 3
		var rows: PackedStringArray = Radio.lines(Radio.excerpt(str(s["body"])), 99)
		assert_lte(rows.size(), Radio.ROWS / 2 + 1 if halves else Radio.ROWS, str(s["title"]))
		for r: String in rows:
			assert_lte(r.length(), Radio.COLUMNS)
	assert_eq(Radio.lines("湖".repeat(60)).size(), 3, "a language without spaces is broken too")


func test_a_save_with_floats_loads() -> void:
	var saved: Array = JSON.parse_string("[0, 1, 2]")
	assert_eq(Radio.heard_in(saved, _signals(), func(k: int) -> bool: return k < 2), [0, 1, 2] as Array[int])
	assert_eq(Radio.heard_in([], _signals(), func(_k: int) -> bool: return true).size(), 6, "a base that was awake before has heard it all")
	assert_eq(Radio.heard_in([], _signals(), func(k: int) -> bool: return k < 3), [0, 1, 2, 3] as Array[int])


func test_every_text_is_there_and_short_enough() -> void:
	for key: String in ["grip", "let_go_dish", "dial", "let_go", "silent", "note", "again"]:
		assert_ne(str(_step["says"][key]["prompt"]), "")
	for key: String in ["turn", "set", "sit", "tune", "rest"]:
		assert_ne(str(_step["says"][key]["text"]), "")
	var spoken: Array = [_step["done"], _step["half"]["line"]]
	for s: Dictionary in _signals():
		for key: String in ["header", "title", "body"]:
			assert_ne(str(s.get(key, "")), "")
		if s.has("line"):
			spoken.append(s["line"])
	for line: String in spoken:
		assert_lt(line.length(), 90, line)
	assert_false("—" in JSON.stringify(_step) or "–" in JSON.stringify(_step), "no dashes")
