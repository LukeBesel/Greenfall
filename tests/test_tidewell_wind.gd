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
	var doc_view: DocumentView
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


## What the beach (wind_shore.gd) asks of the game round it, in the scene tree and without a planet.
class Beach extends Node3D:
	class Ground extends RefCounted:
		func terrain() -> Ground:
			return self

		func ground(dir: Vector3) -> Vector3:
			return dir * 2387.0

	class Arm extends Node3D:
		func scoop_take(_a: float, _b: float) -> void:
			pass

	class Hero extends Node3D:
		var model := Arm.new()

		func _init() -> void:
			add_child(model)

	var state: Dictionary = {"finds": [], "beach": [], "kinds": {}}
	var mail := Mail.new()
	var hero := Hero.new()
	var place := World.new()
	var work := Ground.new()
	var saves: int = 0

	func _init() -> void:
		place.orbit = place
		for n: Node in [mail, hero, place]:
			add_child(n)

	func lumi() -> Node3D:
		return hero

	func world() -> Node:
		return place

	func phase() -> String:
		return "shore"

	func use_spot(_n: Node3D, _m: float, _w: Variant, _do: Callable, _ok: Callable = Callable()) -> void:
		pass

	func free_spot(_n: Node3D) -> void:
		pass

	func save() -> void:
		saves += 1


## A beach whose six places all lie within reach of Lumi, the sand already laid.
func _beach(run: Beach) -> Node3D:
	add_child_autofree(run)
	for k: int in 6:
		var dir: Vector3 = Vector3(0.001 * k, 1, 0).normalized()
		run.state["beach"].append([dir.x, dir.y, dir.z, k])
	run.hero.position = Vector3(0, run.mail.lane["radius"], 0)
	var shore: Node3D = Shore.new()
	shore.run = run
	shore.set_process(false)
	add_child_autofree(shore)
	shore.set_process(false)
	shore._home = TideSite.new()
	add_child_autofree(shore._home)
	return shore


func _stand(shore: Node3D, k: int) -> void:
	var p: Object = shore._places[k]
	p.root = Node3D.new()
	shore.add_child(p.root)
	p.pieces = Shore.Props.PIECES + 1


func test_a_near_place_waits_while_he_lifts_a_find() -> void:
	var run := Beach.new()
	var shore: Node3D = _beach(run)
	_stand(shore, 0)
	shore._tend(0, "shore")
	for k: int in 6:
		if k < 5:
			_stand(shore, k + 1)
		var kind: String = str(shore._places[k].kind)
		assert_ne(kind, "", "place %d has its thing" % k)
		shore._take(k)  # goes on by itself
		if k < 5:
			shore._tend(k + 1, "shore")
			assert_eq(str(shore._places[k + 1].kind), "", "place %d waits" % (k + 1))
		await wait_until(func() -> bool: return shore._busy < 0, 8.0)
		assert_eq(run.state["finds"].size(), k + 1)
		assert_eq(str(run.state["kinds"][str(k)]), kind, "what was lifted stays what it was")
		assert_not_null(shore._places[k].root, "nobody took the place away")
		if k < 5:
			shore._tend(k + 1, "shore")
	var all: Array = range(6).map(func(k: int) -> String: return str(run.state["kinds"][str(k)]))
	assert_eq(all.slice(4), ["log", "lantern"])
	all.sort()
	var want: Array = Shore.KINDS.duplicate()
	want.sort()
	assert_eq(all, want, "each of the six once")


## Takes the pages and shows none.
class Paper extends DocumentView:
	var shown: Array[Dictionary] = []

	func show_doc(doc: Dictionary) -> void:
		shown.append(doc)


## The map opens while Lumi lifts something, and the game goes on behind it.
func test_what_he_lifts_waits_for_the_map_to_close() -> void:
	var run := Beach.new()
	var shore: Node3D = _beach(run)
	var paper: Paper = autofree(Paper.new())
	run.place.doc_view = paper
	_stand(shore, 0)
	shore._tend(0, "shore")
	assert_eq(str(shore._places[0].kind), "crate", "it has a page")
	shore._take(0)
	assert_eq(run.place.given, [false] as Array[bool])
	run.place.screen = true
	await wait_until(func() -> bool: return run.state["finds"].size() == 1, 8.0)
	await wait_process_frames(5)
	assert_eq(run.state["finds"].size(), 1, "it is found all the same")
	assert_eq(run.place.given, [false] as Array[bool], "he does not walk about under the map")
	assert_eq(paper.shown.size(), 0, "no page on top of the map")
	run.place.screen = false
	await wait_until(func() -> bool: return paper.shown.size() == 1, 2.0)
	assert_eq(paper.shown.size(), 1, "the page comes after it")
	assert_eq(shore._busy, -1)
	assert_eq(run.place.given, [false, true, false] as Array[bool])
	paper.closed.emit()


## Juno's robots page: it does not stop the game, and any_screen_open() leaves it out.
class Pages extends JunoHub:
	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass


func test_what_he_lifts_waits_for_junos_pages_and_a_flight() -> void:
	var run := Beach.new()
	var shore: Node3D = _beach(run)
	var paper: Paper = autofree(Paper.new())
	run.place.doc_view = paper
	var pages := Pages.new()
	pages.name = "JunoHub"
	pages.is_open = true
	run.place.add_child(pages)
	_stand(shore, 0)
	shore._tend(0, "shore")
	shore._take(0)
	await wait_until(func() -> bool: return run.state["finds"].size() == 1, 8.0)
	await wait_process_frames(5)
	assert_eq(run.state["finds"].size(), 1)
	assert_eq(paper.shown.size(), 0, "no page on top of the robots' page")
	run.mail.flying = true
	pages.is_open = false
	await wait_process_frames(5)
	assert_eq(paper.shown.size(), 0, "nor in the rocket")
	assert_eq(run.place.given, [false] as Array[bool])
	run.mail.flying = false
	await wait_until(func() -> bool: return paper.shown.size() == 1, 2.0)
	assert_eq(paper.shown.size(), 1, "it comes once he is back")
	assert_eq(run.state["finds"].size(), 1, "and counts once")
	paper.closed.emit()


class Hook extends RefCounted:
	func hook_xf() -> Transform3D:
		return Transform3D(Basis(), Vector3(0, 2389, 0))


## The evening after the sixth find.
class Evening extends Beach:
	var board := Hook.new()
	var done: bool = false

	func phase() -> String:
		return "over" if done else "lamp"

	func finish() -> void:
		done = true


func test_he_hangs_the_lantern_up_and_waits_for_the_map_to_close() -> void:
	var run := Evening.new()
	var shore: Node3D = _beach(run)
	shore.hang_lantern()
	assert_true(shore.hanging)
	run.place.screen = true
	await wait_until(func() -> bool: return run.done, 12.0)
	await wait_process_frames(5)
	assert_true(run.done, "it hangs, whatever is on the screen")
	assert_eq(run.place.given, [false] as Array[bool], "he does not walk about under the map")
	run.place.screen = false
	await wait_until(func() -> bool: return not shore.hanging, 2.0)
	assert_false(shore.hanging)
	assert_eq(run.place.given, [false, true] as Array[bool])


func test_a_save_without_the_lantern_is_set_right() -> void:
	# finds and kinds as they come out of a save: numbers with a point, places as texts
	for c: Array in [
		[[3.0, 0.0, 5.0, 1.0, 4.0, 2.0], {"3": "crate", "0": "boat", "5": "boots", "1": "cup", "2": "log"}],
		[[3.0, 0.0, 5.0, 1.0, 4.0], {"3": "crate", "0": "boat", "5": "boots", "1": "cup", "2": "log"}],
		[[3.0, 0.0, 5.0, 1.0], {"3": "crate", "0": "boat", "5": "boots", "2": "cup"}],
		[[0.0, 1.0, 2.0, 3.0, 4.0, 5.0], {"0": "crate", "1": "boat", "2": "boots", "3": "cup", "4": "log", "5": "lantern"}],
		[[], {"2": "crate"}]]:
		var run := Beach.new()
		var shore: Node3D = _beach(run)
		run.state["finds"] = c[0]
		run.state["kinds"] = (c[1] as Dictionary).duplicate()
		shore._set_right()
		var got: Array = (c[0] as Array).map(func(k: float) -> String: return str(run.state["kinds"].get(str(int(k)), "")))
		assert_false("" in got, "every found place has its thing: %s" % [got])
		assert_eq(got.slice(4), Shore.KINDS.slice(4, maxi(4, got.size())))
		var once: Dictionary = {}
		for kind: String in run.state["kinds"].values():
			once[kind] = true
		assert_eq(once.size(), run.state["kinds"].size(), "nothing lies there twice")
		assert_eq(run.saves, 0 if run.state["kinds"] == c[1] else 1)
		if run.saves == 0:
			continue
		assert_true(str(got[0]) == "crate" and str(got[1]) == "boat" and str(got[2]) == "boots", "what was right stays")
