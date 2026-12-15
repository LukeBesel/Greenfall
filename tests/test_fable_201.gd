extends GutTest
## F201: how often and how repetitively the real event director invites the player, across
## pauses, reloads and a new director. A flat test field here; the real game with its round
## planet and crew runs in tools/fable/f201/invite.tscn.

const Ledger := preload("res://systems/fable/f201/invite_ledger.gd")
const DT := 0.5


class FakeWorld extends Node3D:
	var field: HexField
	var patch: Node3D
	var launching: bool = false


var _flags: Dictionary
var _stats: Dictionary
var _toasts := 0


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {"has_signal_finder": true}
	GameState.stats = {"hexes_cleaned": 10}
	_toasts = 0
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.flags = _flags
	GameState.stats = _stats


func _on_toast(_text: String, kind: String = "") -> void:
	if kind == "story":
		_toasts += 1


func _world() -> FakeWorld:
	var w := FakeWorld.new()
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	w.field = HexField.new(3, 10.0, 5)
	w.field.generate(types, Vector2i(40, 50))
	w.field.bury_parts(Economy.read_json("res://data/parts.json"))
	w.patch = Node3D.new()
	w.add_child(w.patch)
	add_child_autofree(w)
	return w


func _director(w: FakeWorld, seed_n: int) -> WorldEvents:
	var ev := WorldEvents.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)
	ev.rng.seed = seed_n
	return ev


## Active play for `seconds`; `reload_every` > 0 swaps in a new director through the save's JSON.
func _play(w: FakeWorld, seconds: float, reload_every: float = 0.0, pause_every: float = 0.0) -> Dictionary:
	GameState.flags["events"] = {"next_in": 210.0, "recent": [], "done": {}}
	var ev := _director(w, 5)
	var led := Ledger.new()
	var t := 0.0
	var fresh := true
	var next_reload := reload_every if reload_every > 0.0 else INF
	var next_pause := pause_every if pause_every > 0.0 else INF
	var moved := 0
	var seeds := 5
	while t < seconds:
		if t >= next_reload:
			next_reload += reload_every
			GameState.flags["events"] = JSON.parse_string(JSON.stringify(GameState.flags["events"]))
			ev._clear_props()
			ev.active = {}
			ev.queue_free()
			seeds += 1
			ev = _director(w, seeds)
			fresh = true
		if t >= next_pause:
			next_pause += pause_every
			var before: String = JSON.stringify(GameState.flags["events"])
			w.launching = true
			for i: int in 600:
				ev._process(DT)
			w.launching = false
			moved += int(JSON.stringify(GameState.flags["events"]) != before)
		var was: String = str(ev.active.get("id", ""))
		var toasts0 := _toasts
		ev._process(DT)
		t += DT
		var now: String = str(ev.active.get("id", ""))
		if now != "":
			led.shown(DT)
		if was == "" and now != "":
			led.start(t, now, now + ":" + str(ev.active.get("part", "")), fresh and _toasts == toasts0)
		elif was != "" and now == "":
			led.end(t, was)
		fresh = false
	ev._clear_props()
	ev.active = {}
	ev.queue_free()
	var s: Dictionary = led.summary(t)
	s["moved"] = moved
	return s


func test_the_ledger_counts_gaps_runs_and_returns() -> void:
	var led := Ledger.new()
	led.start(100.0, "a", "a:1")
	led.end(160.0, "a")
	led.start(400.0, "a", "a:1")
	led.start(450.0, "a", "a:1", true)  # put back after a load: not an invitation
	led.end(500.0, "a")
	led.start(650.0, "b", "b:2")
	led.end(700.0, "b")
	led.start(1700.0, "a", "a:1")
	var s: Dictionary = led.summary(3600.0)
	assert_eq(s.invites, 4)
	assert_eq(s.returns, 1)
	assert_almost_eq(float(s.per_hour), 4.0, 0.001)
	assert_eq(s.repeats, 1, "a:1 then a:1")
	assert_eq(s.longest_run, 2)
	assert_eq(s.distinct, 2)
	assert_eq([s.gap_min, s.gap_med, s.gap_max], [250.0, 300.0, 1050.0])
	assert_eq(s.rest_min, 150.0, "650 - 500")
	assert_eq(s.close, 1, "one pair starts under 5 minutes apart")
	assert_eq(Ledger.new().summary(100.0).invites, 0)


func test_a_player_who_stands_still_is_offered_the_same_part_every_time() -> void:
	var w := _world()
	if w.field.part_pos.is_empty():
		pass_test("no hidden parts in the test field")
		return
	var s: Dictionary = _play(w, 4.0 * 3600.0)
	gut.p("still player, 4 h: %s" % str(s))
	assert_between(int(s.invites), 14, 20, "one about every 14 minutes")
	assert_eq(s.by_id, {"rare_part_signal": int(s.invites)}, "nothing else is offered")
	assert_eq(s.repeats, int(s.invites) - 1, "every invitation after the first is the same part")
	assert_eq(s.distinct, 1)
	assert_gte(float(s.rest_min), 240.0, "never less than the scheduled rest after an event")
	assert_gt(float(s.shown_share), 0.5, "the banner is up for more than half of play")
	assert_eq(_toasts, int(s.invites), "one toast per invitation")


func test_reloads_and_pauses_add_no_invitation() -> void:
	var w := _world()
	if w.field.part_pos.is_empty():
		pass_test("no hidden parts in the test field")
		return
	var base: Dictionary = _play(w, 2.0 * 3600.0)
	_toasts = 0
	var loads: Dictionary = _play(w, 2.0 * 3600.0, 45.0)
	assert_lte(int(loads.invites), int(base.invites), "160 reloads in two hours start no extra event")
	assert_eq(_toasts, int(loads.invites), "and no extra toast")
	assert_gt(int(loads.returns), 30, "the running event comes back after a load, counted apart")
	assert_gte(float(loads.rest_min), 240.0)
	_toasts = 0
	var paused: Dictionary = _play(w, 2.0 * 3600.0, 0.0, 200.0)
	assert_eq(paused.moved, 0, "a pause moves neither the countdown nor the event's clock")
	assert_eq(int(paused.invites), int(base.invites), "same seed, same invitations with 3 h of pauses added")
	assert_eq([paused.gap_min, paused.gap_max], [base.gap_min, base.gap_max])


func _seq(eligible: Array, can_start: Array, n: int = 4000) -> Array[String]:
	var e := {}
	var c := {}
	for id: String in eligible:
		e[id] = true
	for id: String in can_start:
		c[id] = true
	var order: Array = WorldEvents.defs().map(func(d: Dictionary) -> String: return str(d["id"]))
	var pick := func(el: Dictionary, recent: Array, r: float) -> String:
		return WorldEvents.pick_event(WorldEvents.defs(), el, recent, r, int(WorldEvents.sched().get("no_repeat", 2)))
	return Ledger.pick_sequence(pick, order, e, c, n, 201)


func _repeat_share(seq: Array[String]) -> float:
	var n := 0
	for i: int in range(1, seq.size()):
		n += int(seq[i] == seq[i - 1])
	return float(n) / maxi(1, seq.size() - 1)


func test_the_no_repeat_rule_by_number_of_events_that_can_run() -> void:
	var one := _seq(["rare_part_signal"], ["rare_part_signal"])
	assert_eq(_repeat_share(one), 1.0)
	var two := _seq(["wildlife_visit", "rare_part_signal"], ["wildlife_visit", "rare_part_signal"])
	gut.p("two events: same event twice running %.0f%%" % (100.0 * _repeat_share(two)))
	assert_between(_repeat_share(two), 0.30, 0.37, "with two events the rule only stops a third in a row: one in three is a straight repeat")
	var run := 1
	var longest := 1
	for i: int in range(1, two.size()):
		run = run + 1 if two[i] == two[i - 1] else 1
		longest = maxi(longest, run)
	assert_eq(longest, 2)
	var three := _seq(["rain_shower", "wildlife_visit", "rare_part_signal"], ["rain_shower", "wildlife_visit", "rare_part_signal"])
	assert_eq(_repeat_share(three), 0.0)
	var rotation := true
	for i: int in range(5, three.size()):
		rotation = rotation and three[i] == three[i - 3]
	assert_true(rotation, "with three events the order is a fixed rotation, no chance left in it")
	# The round planet: the hiccup is eligible with a robot but cannot start there (probe). Its
	# pick falls through to the first event in the list that can start.
	var globe := _seq(["robot_hiccup", "wildlife_visit", "rare_part_signal"], ["wildlife_visit", "rare_part_signal"])
	var share := float(globe.count("wildlife_visit")) / globe.size()
	gut.p("hiccup eligible but unable to start: wildlife %.0f%%, signal %.0f%%, same event twice running %.0f%%" % [
		100.0 * share, 100.0 * (1.0 - share), 100.0 * _repeat_share(globe)])
	assert_gt(share, 0.6, "the animal visit, earlier in the list, takes the hiccup's turns")
