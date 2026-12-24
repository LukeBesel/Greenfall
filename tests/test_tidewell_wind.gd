extends GutTest
## The big wind (planet/planets/tidewell/wind_run.gd): its card steps against its numbers, the order
## of its parts, whose turn it is on the storm chart, how work is counted and kept, older saves, and
## what the chart (wind_chart.gd) says and does. The whole chapter is played by
## tools/tw_wind_preview.gd (--tw-wind).

const Run := preload("res://planet/planets/tidewell/wind_run.gd")
const Chart := preload("res://planet/planets/tidewell/wind_chart.gd")
const Props := preload("res://planet/planets/tidewell/wind_board_props.gd")
const Shore := preload("res://planet/planets/tidewell/wind_shore.gd")
const SITES: Array[int] = [1, 3, 5, 6, 7]

var _old: Array


## A run that knows where Lumi is without a planet.
class Here extends Run:
	var at := HubPurpose.new()
	var hero := Patch.new()
	var place: Node

	func purpose() -> HubPurpose:
		return at

	func lumi() -> Patch:
		return hero

	func world() -> Node:
		return place

	func _after_island() -> void:
		pass

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			at.free()
			hero.free()


class Mail extends Node3D:
	var ready_: bool = true
	var left_out: bool = false
	var hubs: Array[Vector3] = []
	var lane := {"radius": 2387.0}
	var flying: bool = false

	func _hopping() -> bool:
		return flying


class Wind extends Node:
	func wind_dir(_at: Vector3) -> Vector3:
		return Vector3(0, 0, 1)


## The game round the chart: whether a screen is up, and what it did with the keys.
class World extends Node:
	var orbit: World
	var screen: bool = false
	var given: Array[bool] = []

	func any_screen_open() -> bool:
		return screen

	func set_input(on: bool) -> void:
		given.append(on)

	func on_modal_closed() -> void:
		set_input(true)


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _route() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/tidewell/route.json"))["objectives"]


func _run(site: int = 0) -> Node3D:
	var run: Here = autofree(Here.new())
	run.at.site = site
	run.state = {"order": [], "next": -1, "done": {}, "places": {}, "finds": [], "beach": [], "watch": 0}
	run.mail = autofree(Mail.new())
	return run


func _make_ready(run: Node3D, site: int) -> void:
	for k: int in run.units():
		run.finish_unit(site, "0:%d" % k)


func test_the_wind_comes_right_before_the_answer() -> void:
	var ids: Array = _route().map(func(d: Dictionary) -> String: return str(d.get("id", "")))
	var want: Array = ["tw_wind_warn", "tw_wind_1", "tw_wind_2", "tw_wind_3", "tw_wind_4", "tw_wind_5", "tw_wind_watch", "tw_wind_shore", "tw_wind_lamp", "tw_answer"]
	var from: int = ids.find(want[0])
	assert_gt(from, 0)
	assert_eq(ids.slice(from, from + want.size()), want)


func test_the_card_asks_for_what_there_is_to_do() -> void:
	var run := _run()
	var shore: Node3D = autofree(Shore.new())
	assert_eq(int(shore.count()), 6)
	for d: Dictionary in _route():
		var id: String = str(d.get("id", ""))
		if not id.begins_with("tw_wind_"):
			continue
		assert_eq([str(d["type"]), str(d["key"]), str(d["trail"]), str(d["part"])], ["stat", id, "mail", "wind"], id)
		var want: int = 1
		if id.trim_prefix("tw_wind_").is_valid_int():
			want = run.units()
		elif id == Run.SHORE:
			want = int(shore.count())
		assert_eq(int(d["target"]), want, id)


func test_every_island_has_as_much_to_do() -> void:
	var run := _run()
	var sites: Array = []
	for r: Dictionary in run.rows():
		var n: int = 0
		for spec: Dictionary in r["work"]:
			n += int(spec["n"])
			assert_true((run.cfg["room"] as Dictionary).has(spec["do"]), str(spec["do"]))
		assert_eq(n, run.units(), "site %d" % int(r["site"]))
		assert_between(int(r["open"]), 0, 2)
		sites.append(int(r["site"]))
	assert_eq(sites, SITES as Array)


func test_the_parts_follow_one_another() -> void:
	var run := _run()
	run.shore = autofree(Shore.new())
	assert_eq(run.phase(), "warn")
	GameState.stats[Run.WARN] = 1
	for site: int in SITES:
		assert_eq(run.phase(), "ready")
		_make_ready(run, site)
	assert_eq(run.phase(), "watch")
	run.morning()
	assert_eq(run.phase(), "shore")
	GameState.stats[Run.SHORE] = 5
	assert_eq(run.phase(), "shore")
	GameState.stats[Run.SHORE] = 6
	assert_eq(run.phase(), "lamp")
	run.finish()
	assert_eq(run.phase(), "over")


func test_whose_turn_it_is() -> void:
	var run := _run()
	assert_eq(run.site_now(), 1, "the first, while nothing is picked")
	run.pick(6)
	assert_eq(run.site_now(), 6, "the picked one")
	run.at.site = 5
	assert_eq(run.site_now(), 5, "the one Lumi stands on")
	run.at.site = 4
	assert_eq(run.site_now(), 6, "an island without work changes nothing")
	_make_ready(run, 6)
	assert_eq(run.site_now(), 1, "a finished pick is over")
	run.at.site = 6
	assert_eq(run.site_now(), 1, "nor does a finished island hold him")
	for site: int in [1, 3, 5, 7]:
		_make_ready(run, site)
	assert_eq(run.site_now(), -1)


func test_work_counts_once_and_in_the_order_it_is_done() -> void:
	var run := _run()
	watch_signals(run)
	run.finish_unit(5, "0:0")
	run.finish_unit(5, "0:0")
	assert_eq(run.units_done(5), 1)
	assert_eq(int(GameState.stats["tw_wind_1"]), 1)
	assert_true(GameState.flags.has(Run.STATE))
	run.pick(5)
	_make_ready(run, 5)
	assert_signal_emit_count(run, "site_ready", 1)
	assert_eq(run.order(), [5])
	assert_eq(int(run.state["next"]), -1)
	_make_ready(run, 1)
	assert_eq(run.order(), [5, 1])
	assert_eq(int(GameState.stats["tw_wind_2"]), run.units(), "the second island, whichever it is")
	run.finish_unit(5, "9:9")
	assert_eq(run.units_done(5), run.units())
	assert_eq(run.waiting(), [3, 6, 7] as Array[int])


func test_it_goes_on_after_a_load() -> void:
	var run := _run()
	_make_ready(run, 3)
	run.finish_unit(7, "0:1")
	var again := _run()
	again.state = JSON.parse_string(JSON.stringify(GameState.flags[Run.STATE]))
	assert_true(again.is_ready(3))
	assert_true(again.unit_done(7, "0:1"))
	assert_false(again.unit_done(7, "0:0"))
	assert_eq(again.site_now(), 1)


func test_a_save_that_has_answered_has_the_wind_behind_it() -> void:
	var run := _run()
	GameState.flags[Run.ANSWERED] = true
	run._process(1.0)
	for d: Dictionary in _route():
		if str(d.get("part", "")) == "wind":
			assert_gte(int(GameState.stats.get(d["key"], 0)), int(d["target"]), d["id"])
	assert_false(GameState.flags.has(Run.STATE))
	assert_false(run.is_processing())


func test_without_a_mail_round_the_wind_is_left_out_too() -> void:
	var run := _run()
	run.mail.left_out = true
	run.mail.ready_ = false
	run._process(1.0)
	for d: Dictionary in _route():
		if str(d.get("part", "")) == "wind":
			assert_gte(int(GameState.stats.get(d["key"], 0)), int(d["target"]), d["id"])
	assert_false(run.is_processing())


# --- The storm chart ------------------------------------------------------------------------------

func test_the_chart_tells_what_is_to_be_done() -> void:
	var run := _run()
	_make_ready(run, 5)
	var rows: Array[Dictionary] = Chart.rows_of(run)
	assert_eq(rows.map(func(r: Dictionary) -> int: return r["site"]), SITES as Array)
	assert_eq(str(rows[0]["work"]), "Two boats, four lamps")
	assert_eq(str(rows[3]["work"]), "Grandad's chair, five shutters")
	for i: int in rows.size():
		assert_ne(str(rows[i]["name"]), "")
		assert_eq(rows[i]["ready"], SITES[i] == 5)
		for spec: Dictionary in run.rows()[i]["work"]:
			assert_ne(Chart._piece(spec), "", str(spec))
	assert_eq(Chart.open_words(0), "Sheltered")
	assert_eq(Chart.open_words(2), "Wide open")


func test_the_islands_lie_apart_on_the_chart() -> void:
	var hubs: Array[Vector3] = [Vector3(1, 0.1, 0).normalized()]
	for k: int in 7:  # all in one corner of the sea
		hubs.append(Vector3(1, 0.5 + 0.02 * k, 0.5).normalized())
	var at: Array[Vector2] = Chart.places(hubs, SITES)
	assert_eq(at.size(), 5)
	for i: int in at.size():
		assert_true(absf(at[i].x) <= 1.0 and absf(at[i].y) <= 1.0, str(at[i]))
		for j: int in i:
			assert_gt(at[i].distance_to(at[j]), 0.25, "%d and %d" % [i, j])


func _chart(run: Node3D) -> CanvasLayer:
	run.hero.input = PlayerInput.new()
	run.sky = autofree(Wind.new())
	run.place = autofree(World.new())
	run.place.orbit = run.place
	run.mail.hubs.assign(range(8).map(func(k: int) -> Vector3: return Vector3(1, 0.2 * k, 0.3 * sin(k)).normalized()))
	GameState.stats[Run.WARN] = 1
	var chart: CanvasLayer = Chart.new()
	chart.run = run
	add_child_autofree(chart)
	return chart


func test_a_pick_closes_the_chart_and_gives_everything_back() -> void:
	var run := _run()
	_make_ready(run, 1)
	var chart: CanvasLayer = _chart(run)
	var hud := CanvasLayer.new()
	hud.layer = 5
	add_child_autofree(hud)
	run.pick(6)
	chart.open()
	assert_true(chart.is_open)
	assert_true(get_tree().paused)
	assert_false(hud.visible)
	assert_eq(chart.buttons.keys(), [3, 5, 6, 7], "a ready island cannot be picked")
	assert_true((chart.buttons[6] as Button).has_focus(), "the pick there is")
	(chart.buttons[7] as Button).pressed.emit()
	assert_true(chart.is_open, "a key pressed as it opened picks nothing")
	chart._process(0.5)
	(chart.buttons[7] as Button).pressed.emit()
	assert_false(chart.is_open)
	assert_false(get_tree().paused)
	assert_true(hud.visible)
	assert_eq(run.site_now(), 7)
	assert_eq(run.place.given, [false, true] as Array[bool])


func test_closing_the_chart_keeps_the_pick() -> void:
	var run := _run()
	var chart: CanvasLayer = _chart(run)
	run.pick(5)
	chart.open()
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	chart._input(esc)
	assert_false(chart.is_open)
	assert_false(get_tree().paused)
	assert_eq(run.site_now(), 5)


func test_the_chart_waits_for_another_screen() -> void:
	var run := _run()
	var chart: CanvasLayer = _chart(run)
	run.place.screen = true
	chart.open()
	chart._process(1.0)
	assert_false(chart.is_open)
	run.place.screen = false
	chart._process(1.0)
	assert_true(chart.is_open)
	chart.close()
	run.place.screen = true
	chart.open()
	run.mail.flying = true
	chart._process(1.0)
	run.mail.flying = false
	run.place.screen = false
	chart._process(1.0)
	assert_false(chart.is_open, "not after a flight")
	GameState.stats[Run.WARN] = 0
	chart.open()
	chart._process(1.0)
	assert_false(chart.is_open, "only while islands are made ready")


func test_the_storm_board_shows_how_far_it_is() -> void:
	var ready: Array = [true, false, false, true, false]
	var at: Array = [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(0, 1)]
	var board: Node3D = autofree(Props.assembled(["a", "b", "c", "d", "e"], at, ready, 1.0))
	var up: int = 0
	for k: int in 5:
		assert_almost_eq((board.get_node("Flap%d" % k) as Node3D).rotation.y, PI if ready[k] else 0.0, 0.001)
		up += 1 if (board.get_node("Cone%d" % k) as Node3D).position.y > 3.2 else 0
	assert_eq(up, 2, "a cone for each island made ready")
	assert_almost_eq((board.get_node("Needle") as Node3D).rotation.z, Props.NEEDLE_LOW, 0.001)
