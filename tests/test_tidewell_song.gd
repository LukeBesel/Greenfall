extends GutTest
## The song under the water (planet/planets/tidewell/song_run.gd): its numbers against the card, the
## places it finds on an open sea, what frightens the whale, how it is led, what is saved, and older
## saves. The whole round is played by tools/tw_song_preview.gd (--tw-song).

const Run := preload("res://planet/planets/tidewell/song_run.gd")
const Words := preload("res://planet/planets/tidewell/song_words.gd")
const Whale := preload("res://planet/planets/tidewell/whale.gd")
const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")
const SeaWay := preload("res://planet/planets/tidewell/sea_way.gd")

var _old: Array


class Motor extends RefCounted:
	var hv: Vector3


class Lumi extends Node3D:
	var sphere_motor := Motor.new()


class Boat extends Node3D:
	var aboard: bool = true
	var lumi := Lumi.new()
	var _may: bool = true


## The mail round as far as the song asks it.
class Mail extends Node3D:
	var ready_: bool = false
	var left_out: bool = false
	var lane: RefCounted
	var boat := Boat.new()

	func boat_sea(_dir: Vector3) -> float:
		return lane.radius

	func dock_xf(stop: int) -> Transform3D:
		var up: Vector3 = Vector3.UP if stop == 7 else Vector3.UP.rotated(Vector3.RIGHT, 2.6)
		return Transform3D(SphereGrid.frame(up), up * lane.radius)

	func steps_to(_id: String) -> int:
		return 0


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _route() -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/planets/tidewell/route.json"))["objectives"]


func _steps() -> Array:
	return _route().filter(func(d: Dictionary) -> bool: return d.get("part", "") == "song")


## A run on a sea without land.
func _at_sea() -> Node3D:
	var grid := SphereGrid.for_freq(100, GlobeSpec.HEX_M)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(Lane.WATER)
	cells.junk.fill(0)
	var mail: Mail = add_child_autofree(Mail.new())
	mail.add_child(mail.boat)
	mail.add_child(mail.boat.lumi)
	mail.lane = Lane.new()
	mail.lane.setup(grid, cells, grid.radius_m)
	var run: Node3D = Run.new()
	run.set_process(false)
	run.mail = mail
	add_child_autofree(run)
	run.set_process(false)
	run.lane = mail.lane
	return run


## The whale at the start of a straight way, three places found.
func _with_whale() -> Node3D:
	var run := _at_sea()
	for k: int in 3:
		GameState.stats[Run.key_of(k)] = 1
	GameState.stats[Run.BOAT_STEP] = 1
	var grid: SphereGrid = run.lane.grid
	var cells: Array = []
	for i: int in 70:
		var c: int = grid.cell_at_exact(Vector3.UP.rotated(Vector3.RIGHT, 0.5 + i * 14.0 / run.lane.radius))
		if cells.is_empty() or cells[-1] != c:
			cells.append(c)
	run._state = {"places": [cells[0], cells[0], cells[0]], "lead": cells, "bells": [], "m": 0.0, "found": 3}
	run._lead = SeaWay.new(grid, cells, run.lane.radius)
	run.whale = Whale.new()
	run.add_child(run.whale)
	run.whale.setup(run.cfg["whale_m"])
	run.whale.set_nets(4)
	run._swim(0.01)
	return run


func test_the_card_asks_for_every_place_net_and_bell() -> void:
	var run: Node3D = autofree(Run.new())
	var keys: Array = _steps().map(func(d: Dictionary) -> String: return str(d["key"]))
	assert_eq(keys, [Run.BOAT_STEP, Run.key_of(0), Run.key_of(1), Run.key_of(2), Run.FREE_STEP, Run.BELLS_STEP, Run.DEEP_STEP, Run.LOG_STEP])
	var targets: Array = _steps().map(func(d: Dictionary) -> int: return int(d["target"]))
	assert_eq(targets, [1, 1, 1, 1, int(run.cfg["nets"]), int(run.cfg["bells"]), 1, 1])
	for d: Dictionary in _steps():
		assert_eq(d["trail"], "mail")


func test_the_song_comes_between_the_mail_and_the_forest() -> void:
	var ids: Array = _route().map(func(d: Dictionary) -> String: return str(d.get("id", "")))
	assert_eq(ids.find(Run.LOG_STEP), ids.find("tw_grove_load") - 1)
	assert_gt(ids.find(Run.BOAT_STEP), ids.find("tw_mail_home"))


func test_a_page_for_every_buoy_and_one_for_the_box() -> void:
	assert_eq(Words.pages().size(), Run.PLACES + 1)


func test_an_older_save_whose_story_is_over_skips_it() -> void:
	GameState.flags[Run.ANSWERED] = true
	var run: Node3D = add_child_autofree(Run.new())
	run._process(1.0)
	for d: Dictionary in _steps():
		assert_eq(int(GameState.stats.get(d["key"], 0)), int(d["target"]), str(d["id"]))
	assert_true(run.over())
	assert_eq(run.boat_stop(), -1)


func test_the_places_lie_apart_on_open_sea() -> void:
	var run := _at_sea()
	var plan: Dictionary = await run._plan()
	assert_false(plan.is_empty(), "there is room on an open sea")
	if plan.is_empty():
		return
	assert_eq((plan["places"] as Array).size(), Run.PLACES)
	var grid: SphereGrid = run.lane.grid
	for k: int in 2:
		assert_gt(grid.distance_m(plan["places"][k], plan["places"][k + 1]), float(run.cfg["leg_m"][0]) * 0.8)
	var long: float = SeaWay.new(grid, plan["lead"], run.lane.radius).length_m()
	assert_between(long, float(run.cfg["lead_m"][0]), float(run.cfg["lead_m"][1]))


func test_the_marker_helps_only_after_a_while_and_then_stays() -> void:
	var run: Node3D = autofree(Run.new())
	assert_false(run._helps())
	run._hunt_t = float(run.cfg["help_s"]) + 1.0
	assert_true(run._helps())
	run._best_t = run._hunt_t
	assert_true(run._helps(), "it does not go again once he follows it")


func test_the_song_is_louder_nearer() -> void:
	assert_gt(Run._loud(50.0), Run._loud(400.0))
	assert_gt(Run._loud(5000.0), 0.0)


func test_a_fast_boat_frightens_it_and_a_slow_one_does_not() -> void:
	var run := _with_whale()
	var lumi: Lumi = run.mail.boat.lumi
	lumi.global_position = run._alongside()
	lumi.sphere_motor.hv = run.whale.global_basis.z * 2.0
	run._caught(0.1, lumi.global_position)
	assert_eq(run._shy_t, 0.0)
	lumi.sphere_motor.hv = run.whale.global_basis.z * 12.0
	run._caught(0.1, lumi.global_position)
	assert_gt(run._shy_t, 0.0)
	run._sunk = 0.7
	run._cut()
	assert_eq(int(GameState.stats.get(Run.FREE_STEP, 0)), 0, "nothing to cut while it hides")


func test_each_cut_takes_a_net_and_it_drags_the_rest_on() -> void:
	var run := _with_whale()
	var lumi: Lumi = run.mail.boat.lumi
	var places: Array = []
	for k: int in int(run.cfg["nets"]):
		run._sunk = 0.1
		run._drag_left = 0.0
		places.append(run.whale.global_transform.affine_inverse() * run._alongside())
		assert_gte(absf((places[-1] as Vector3).x), float(run.cfg["alongside_m"]) - 0.1, "room for the boat")
		lumi.sphere_motor.hv = Vector3.ZERO
		run._cut()
		assert_eq(int(GameState.stats[Run.FREE_STEP]), k + 1)
		assert_eq(run.whale.net_parts, 3 - k)
	assert_eq(run.part_now(), 4)
	assert_true(GameState.flags.has(Run.STATE), "it is saved")


func test_it_follows_the_boat_and_waits_when_he_is_too_far() -> void:
	var run := _with_whale()
	GameState.stats[Run.FREE_STEP] = 4
	run._state["m"] = 250.0
	run._held_t = 99.0
	var ahead := func(m: float) -> float: return run._led(0.1, _put(run, m))
	assert_gt(ahead.call(290.0), 1.0)
	assert_eq(ahead.call(250.0 + float(run.cfg["wait_m"]) + 40.0), 0.0, "it can't hear him")
	assert_eq(ahead.call(230.0), 0.0, "he is behind it")
	run._state["m"] = run.bell_m(0) - float(run.cfg["bell_stop_m"])
	assert_eq(ahead.call(run.bell_m(0)), 0.0, "the bell clangs")
	_put(run, run.bell_m(0))
	run._things["bell:0"] = Node3D.new()
	run.add_child(run._things["bell:0"])
	run._quiet(0)
	assert_gt(ahead.call(run.bell_m(0)), 1.0, "and is quiet")


func _put(run: Node3D, m: float) -> Vector3:
	run.mail.boat.lumi.global_position = run._on_lead(m).origin
	return run.mail.boat.lumi.global_position


func test_no_step_or_page_says_anything_about_keys_or_dashes() -> void:
	for text: String in Array(Words.pages()) + _steps().map(func(d: Dictionary) -> String: return "%s %s %s" % [d["text"], d["desc"], d.get("lines", "")]):
		assert_false(text.contains("—") or text.contains("[E]"), text)


func test_trash_he_does_not_get_at_does_not_hold_it_for_good() -> void:
	var run := _with_whale()
	GameState.stats[Run.FREE_STEP] = 4
	run._state["m"] = 250.0
	var dirty: int = run.lane.grid.cell_at_exact(run._lead.at(270.0))
	run.lane.cells.junk[dirty] = 1.0
	var p: Vector3 = _put(run, 310.0)
	for i: int in 200:  # 20 s: it waits for him to clear it
		run._moving = move_toward(run._moving, run._led(0.1, p), 0.3)
		run._state["m"] += run._moving * 0.1
	assert_lt(float(run._state["m"]), 260.0)
	for i: int in 300:
		run._moving = move_toward(run._moving, run._led(0.1, p), 0.3)
		run._state["m"] += run._moving * 0.1
	assert_gt(float(run._state["m"]), 275.0, "then it dives under it")


func test_without_a_mail_round_there_is_no_song() -> void:
	var run: Node3D = add_child_autofree(Run.new())
	run.mail = autofree(Mail.new())
	autofree(run.mail.boat.lumi)
	autofree(run.mail.boat)
	run.mail.left_out = true
	run._process(1.0)
	assert_true(run.over())
