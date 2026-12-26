extends GutTest
## The outer islands' own jobs (planet/planets/tidewell/outer_play.gd): their numbers and words, the
## order of the foreman's rhyme, the chicks' way home, how the Far Light stacks, and their place in
## the story. They are played by tools/tw_outer_preview.gd (--tw-outer).

const Jobs := preload("res://planet/planets/tidewell/island_jobs.gd")
const Terns := preload("res://planet/planets/tidewell/tern_walk.gd")
const Valves := preload("res://planet/planets/tidewell/valve_play.gd")
const Crane := preload("res://planet/planets/tidewell/crane_play.gd")
const Props := preload("res://planet/planets/tidewell/outer_props.gd")


var _orbit: Dictionary


func before_each() -> void:
	_orbit = GameState.orbit
	GameState.orbit = {"schema": 1}  # no base awake: a woken one shows its work as done


func after_each() -> void:
	GameState.orbit = _orbit


func _job(site: int) -> Dictionary:
	for s: Dictionary in HubPlan.chain("tidewell", site):
		if s["do"] == "job":
			return s
	return {}


func _ids() -> Array:
	return PlanetSteps.objectives([], "tidewell").map(func(d: Dictionary) -> String: return str(d.get("id", "")))


func test_each_outer_island_has_a_play_of_its_own() -> void:
	var seen: Dictionary = {}
	for site: int in [9, 10, 11]:
		var job: Dictionary = _job(site)
		assert_true(Jobs.PLAYS.has(job.get("play", "")), "site %d" % site)
		assert_true(ResourceLoader.exists(Jobs.PLAYS[job["play"]]))
		seen[job["play"]] = true
		for text: String in ["text", "clear_text", "done"]:
			assert_ne(str(job.get(text, "")), "", "%s %s" % [job["id"], text])
	assert_eq(seen.size(), 3)


func test_the_words_each_play_asks_for_are_there() -> void:
	for words: Array in [[9, ["home_text", "lost_text", "way_text", "prompt"]], [10, ["read_text", "board_title", "board", "lines"]],
			[11, ["girder_text", "aside_text", "set_text", "lever_text", "lens_clear", "lens_text", "door_text"]]]:
		for key: String in words[1]:
			assert_true(_job(words[0]).has(key), key)


func test_every_valve_has_a_line_and_a_picture_of_its_own() -> void:
	var count: int = int(_job(10)["count"])
	assert_eq((_job(10)["lines"] as Array).size(), count)
	assert_eq(Valves.SIGNS.size(), count)
	for of: int in range(1, 7):  # a small island may have room for fewer
		var lines: Dictionary = {}
		for k: int in of:
			lines[Valves.sign_of(k, of)] = true
		assert_eq(lines.size(), of, "each line once with %d valves" % of)
		assert_eq(lines.keys().max(), of - 1)
	for s: String in Valves.SIGNS:
		assert_true(Valves.NAMES.has(s))
		for closed: bool in [false, true]:
			var look: Node3D = Props.valve(s, closed)
			assert_not_null(look.find_child("Wheel", true, false), s)
			look.free()


func test_the_far_light_stacks_up() -> void:
	assert_eq(int(_job(11)["count"]), Crane.LENS + 1, "girders, pieces, the lens")
	assert_eq(Props.PIECES.size(), Crane.PIECES)
	for k: int in range(1, Crane.PIECES):
		assert_almost_eq(Props.piece_y(k), Props.piece_y(k - 1) + Props.piece_h(k - 1), 0.001)
	assert_lt(Props.piece_y(4) + Props.piece_h(4) * 2.0 + 1.5, Props.CRANE_H, "the roof hangs clear under the arm")
	assert_between(Props.lamp_y(), Props.piece_y(3), Props.piece_y(4))


func test_the_nests_hold_every_brood() -> void:
	var boxes: int = int(_job(9)["count"])
	var tops: Array = range(boxes).map(func(k: int) -> float: return Props.box_top(k, boxes).origin.x)
	assert_almost_eq(tops[0] + tops[-1], 0.0, 0.001)
	assert_almost_eq(tops[1] - tops[0], Props.BOX_M, 0.001)


func test_the_chicks_go_round_the_trash_when_that_is_shorter() -> void:
	var grid := SphereGrid.for_freq(24, GlobeSpec.HEX_M)
	var field: SphereField = autofree(SphereField.new(grid, null, SphereCells.new(grid.cell_count())))
	field.hex_clean.resize(grid.cell_count())
	field.hex_clean.fill(1)
	field.hex_water.resize(grid.cell_count())
	field.hex_water.fill(0)
	var from: int = grid.cell_at(Vector3(0.3, 0.8, 0.5).normalized())
	var to: int = grid.cells_around(from, 3)[-1]
	var way: Array[int] = Terns.way_home(field, from, to)
	assert_eq(way[-1], to)
	assert_true(grid.neighbors(from).has(way[0]))
	for i: int in range(1, way.size()):
		assert_true(grid.neighbors(way[i - 1]).has(way[i]), "step %d" % i)
	assert_eq(way.size(), 3, "straight home")
	field.hex_clean[way[1]] = 0
	var other: Array[int] = Terns.way_home(field, from, to)
	assert_false(other.has(way[1]), "one more clean hex rather than a dirty one")
	assert_true(other.all(field.is_clean))
	assert_lt(other.size(), 6)


func test_the_outer_islands_come_after_the_mail_and_before_the_answer() -> void:
	var ids: Array = _ids()
	assert_eq(HubPlan.main_total("tidewell"), 12)
	for k: int in [10, 11, 12]:
		assert_gt(ids.find("hub_wake_%d" % k), ids.find("tw_mail_home"), "base %d" % k)
		assert_lt(ids.find("hub_wake_%d" % k), ids.find("tw_answer"), "base %d" % k)
	assert_lt(ids.find("hub_wake_11"), ids.find("tw_grove_load"))
	assert_gt(ids.find("hub_wake_12"), ids.find("tw_grove_quay"))


class Work extends Node3D:
	var closed: Array = []

	func _state() -> Dictionary:
		return {"spots": [0, 0, 0, 0, 0, 0], "done": closed}

	func _is_done(k: int) -> bool:
		return closed.has(k)


func test_the_wheel_of_a_closed_valve_is_the_new_one() -> void:
	var play: Node3D = autofree(Valves.new())
	play.jobs = autofree(Work.new())
	play._valves.append(autofree(Node3D.new()))
	play._dress(0)
	var old: Node = play._valves[0].find_child("Wheel", true, false)
	play.jobs.closed = [0]
	play._dress(0)
	var wheel: Node = play._valves[0].find_child("Wheel", true, false)
	assert_not_null(wheel)
	assert_ne(wheel, old, "the turning is seen on the valve that stays")


func test_only_things_in_reach_are_asked_whether_they_are_open() -> void:
	var use: Interactables = autofree(Interactables.new())
	var asked: Array = []
	for far: float in [1.0, 50.0]:
		var at: Node3D = add_child_autofree(Node3D.new())
		at.position = Vector3(far, 0, 0)
		use.register(at, 3.0, "E", func() -> void: pass, func() -> bool:
			asked.append(far)
			return true)
	assert_false(use.nearest(Vector3.ZERO).is_empty())
	assert_eq(asked, [1.0])


func test_a_play_left_behind_stops_in_the_same_frame() -> void:
	var jobs: Node = Jobs.new()
	jobs.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(jobs)
	var play := Node3D.new()
	play.process_mode = Node.PROCESS_MODE_ALWAYS
	jobs.add_child(play)
	jobs.set("_play", play)
	assert_true(play.can_process())
	jobs.call("_leave")
	assert_false(play.can_process(), "flying off empties the step it would ask for")
	assert_null(jobs.get("_play"))


func test_a_spot_asked_after_he_flew_off_says_no_and_the_work_is_kept() -> void:
	var jobs: Node = Jobs.new()
	jobs.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(jobs)
	jobs.set("_site", 9)
	jobs.set("_step", Jobs._step_of(9))
	jobs.call("_state")["done"] = [2]
	assert_true(jobs.call("_is_done", 2))
	jobs.call("_leave")
	jobs.set("_site", -1)
	jobs.set("_step", {})
	assert_false(jobs.call("_is_done", 2))
	assert_false(jobs.call("_is_loaded", 2))
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))  # saved and loaded on the way
	jobs.set("_site", 9)
	jobs.set("_step", Jobs._step_of(9))
	assert_true(jobs.call("_is_done", 2), "back again")
	assert_false(jobs.call("_is_done", 1))
