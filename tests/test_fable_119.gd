extends GutTest
## [f119] The final seconds of a rare part signal, in every order of: an events tick, a hold
## (menu or launch), the dig, and a save with Continue. The game's own WorldEvents runs each
## order (the world of tests/test_event_save.gd). docs/fable/F119.md has the counts.

const Settle := preload("res://systems/fable/f119/signal_settle.gd")
const STEPS: Array[String] = ["tick", "hold", "release", "dig", "continue"]
const TICK_S: float = 1.0
const LEFT_S: float = 2.5  # one tick takes it under resume_saved's 2 s limit


class FakeWorld extends Node3D:
	var field: HexField
	var patch: Node3D
	var launching: bool = false


var _flags: Dictionary
var _stats: Dictionary
var _money: Dictionary
var _toasts: Array = []
var _w: FakeWorld


func before_all() -> void:
	_w = FakeWorld.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	_w.field = HexField.new(3, 10.0, 5)
	_w.field.generate(types, Vector2i(40, 50))
	_w.field.bury_parts(Economy.read_json("res://data/parts.json"))
	_w.patch = Node3D.new()
	_w.add_child(_w.patch)
	add_child(_w)


func after_all() -> void:
	_w.free()


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_money = GameState.currencies.duplicate(true)
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _money


func _on_toast(text: String, _kind: String = "") -> void:
	_toasts.append(text)


func _events() -> WorldEvents:
	var ev := WorldEvents.new()
	ev.world = _w
	_w.add_child(ev)
	ev.set_process(false)
	return ev


## One events frame. With `settle`, the proposed line runs where resume_saved() does: on the first
## frame of play after a load that nothing holds.
func _tick(ev: WorldEvents, settle: bool) -> void:
	if settle and not ev._loaded and not ev._paused():
		Settle.settle(ev)
	ev._process(TICK_S)


## One order of steps on the real events node. `settle`: the proposed call after each load.
func _play(order: Array, settle: bool) -> Dictionary:
	GameState.flags = {"has_baler": true, "has_signal_finder": true}
	GameState.stats = {"hexes_cleaned": 10}
	_w.launching = false
	_w.field.part_found.fill(0)
	_toasts = []
	var ev := _events()
	ev._process(0.1)
	assert_true(ev.start("rare_part_signal", true))
	var part: int = int(ev.active["part"])
	ev.active["left"] = LEFT_S
	ev._keep_saved()
	_toasts = []
	var dug_live := false
	var dug := false
	for step: String in order:
		match step:
			"tick":
				_tick(ev, settle)
			"hold":
				_w.launching = true
			"release":
				_w.launching = false
			"dig":
				if not dug:
					dug = true
					# The player sees a signal while its record stands: the beam and the HUD line.
					dug_live = not ev.active.is_empty() or WorldEvents.persist_state().has("active")
					_w.field.part_found[part] = 1
			"continue":
				var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
				ev.active = {}
				ev.free()
				GameState.from_dict(d)
				_w.launching = false
				ev = _events()
	_w.launching = false
	for i: int in 6:
		_tick(ev, settle)
	var st: Dictionary = WorldEvents.persist_state()
	var out := {"dug_live": dug_live, "dug": dug,
		"paid": int((st.get("done", {}) as Dictionary).get("rare_part_signal", 0)),
		"won_lines": _toasts.filter(func(t: String) -> bool: return t.begins_with("That was the signal")).size(),
		"faded_lines": _toasts.filter(func(t: String) -> bool: return t.begins_with("The signal faded")).size(),
		"hint_left": not ev.active.is_empty() or st.has("active") or ev.marker_pos() != null,
		"recent": "rare_part_signal" in (st.get("recent", []) as Array)}
	ev.active = {}
	ev.free()
	return out


func _orders(depth: int) -> Array:
	var out: Array = [[]]
	var level: Array = [[]]
	for k: int in depth:
		var next: Array = []
		for o: Array in level:
			for s: String in STEPS:
				var held: bool = o.rfind("hold") > o.rfind("release") and o.rfind("hold") > o.rfind("continue")
				if (s == "hold" and held) or (s == "release" and not held) or (s == "dig" and "dig" in o):
					continue
				var n: Array = o.duplicate()
				n.append(s)
				next.append(n)
		out.append_array(next)
		level = next
	return out


func _sweep(depth: int, settle: bool) -> Dictionary:
	var res := {"orders": 0, "unpaid": 0, "double": 0, "wrongly_paid": 0, "silent": 0, "both_lines": 0, "hint_left": 0, "not_recent": 0}
	var first := {}
	for o: Array in _orders(depth):
		var r := _play(o, settle)
		res.orders += 1
		var bad := {
			"unpaid": bool(r.dug_live) and int(r.paid) == 0,
			"double": int(r.paid) > 1 or int(r.won_lines) > 1,
			"wrongly_paid": not bool(r.dug_live) and int(r.paid) > 0,
			"silent": int(r.won_lines) + int(r.faded_lines) == 0,
			"both_lines": int(r.won_lines) > 0 and int(r.faded_lines) > 0,
			"hint_left": bool(r.hint_left),
			"not_recent": not bool(r.recent)}
		for k: String in bad:
			if bad[k]:
				res[k] += 1
				if not first.has(k):
					first[k] = o
	res["first"] = first
	return res


func test_today_a_dig_or_a_fade_can_be_lost_across_continue() -> void:
	var r := _sweep(5, false)
	gut.p(str(r))
	assert_eq(int(r.orders), 911, "every order of up to five steps")
	assert_eq(int(r.double), 0, "never paid twice")
	assert_eq(int(r.wrongly_paid), 0, "never paid for a dig after the signal ended")
	assert_eq(int(r.both_lines), 0, "never both lines")
	assert_eq(int(r.hint_left), 0, "the beam and the saved record are always gone at the end")
	assert_gt(int(r.unpaid), 0, "a part dug under a live beam goes unpaid when Continue comes before the next tick")
	assert_eq((r.first["unpaid"] as Array), ["dig", "continue"], "the shortest such order")
	assert_gt(int(r.silent), 0, "and a signal can vanish with neither line")
	assert_eq((r.first["silent"] as Array), ["tick", "continue"], "saved with under 2 s left")


func test_settling_after_the_load_makes_every_order_agree() -> void:
	var r := _sweep(5, true)
	gut.p(str(r))
	for k: String in ["unpaid", "double", "wrongly_paid", "silent", "both_lines", "hint_left", "not_recent"]:
		assert_eq(int(r[k]), 0, "%s: %s" % [k, str((r.first as Dictionary).get(k, ""))])


func test_settle_leaves_other_saves_alone() -> void:
	GameState.flags = {"has_baler": true, "has_signal_finder": true}
	GameState.stats = {"hexes_cleaned": 10}
	_w.field.part_found.fill(0)
	var ev := _events()
	assert_eq(Settle.settle(ev), "", "no saved event")
	ev._process(0.1)
	assert_true(ev.start("rare_part_signal", true))
	var part: int = int(ev.active["part"])
	ev._process(0.1)
	var rec: Dictionary = (WorldEvents.persist_state()["active"] as Dictionary).duplicate(true)
	assert_eq(Settle.settle(ev), "", "a running signal is not touched")
	ev.active = {}
	ev.free()
	ev = _events()
	assert_eq(Settle.settle(ev), "", "a long-lived saved signal is left for resume_saved")
	assert_true(WorldEvents.persist_state().has("active"))
	ev._process(0.1)
	assert_eq(int(ev.active.get("part", -1)), part, "which puts the same beam back")
	ev.cancel()
	WorldEvents.persist_state()["active"] = {"id": "rain_shower", "left": 0.5}
	assert_eq(Settle.settle(ev), "", "another kind of event is not its business")
	rec["left"] = 0.4
	WorldEvents.persist_state()["active"] = rec
	_toasts = []
	assert_eq(Settle.settle(ev), "faded")
	assert_eq(Settle.settle(ev), "", "once")
	assert_eq(_toasts.size(), 1)
	ev.free()
