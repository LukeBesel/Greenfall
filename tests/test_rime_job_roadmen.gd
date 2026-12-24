extends GutTest
## Ice Road Halt's snow markers (planet/planets/rime/jobs/roadmen.gd): the rolling and the rules, without
## the world.

const Snow := preload("res://planet/planets/rime/jobs/roadmen_snow.gd")
const Props := preload("res://planet/planets/rime/jobs/roadmen_props.gd")
const Job := preload("res://planet/planets/rime/jobs/roadmen.gd")
const DT := 1.0 / 60.0

var _job: Dictionary


func before_all() -> void:
	for s: Dictionary in HubPlan.chain("rime", 11):
		if s["do"] == "job":
			_job = s


func _slope(gx: float, gz: float) -> Snow:
	var snow := Snow.new()
	for j: int in Snow.N:
		for i: int in Snow.N:
			var at: Vector2 = (Vector2(i, j) / (Snow.N - 1) * 2.0 - Vector2.ONE) * Snow.HALF_M
			snow.heights[j * Snow.N + i] = at.x * gx + at.y * gz
	return snow


func _ball(at: Vector2, r: float = 0.26) -> Snow.Ball:
	var b := Snow.Ball.new()
	b.p = at
	b.r = r
	return b


func _push(snow: Snow, b: Snow.Ball, way: Vector2, seconds: float) -> void:
	for k: int in int(seconds / DT):
		snow.step(b, DT, b.p - way * (Snow.LUMI_R + b.r), way * 4.6)


func test_height_and_rise() -> void:
	var snow := _slope(0.1, -0.05)
	assert_almost_eq(snow.height(Vector2(3.3, 2.1)), 0.33 - 0.105, 0.001)
	assert_almost_eq(snow.rise(Vector2(1.0, 1.0)).x, 0.1, 0.001)


func test_a_pushed_ball_rolls_turns_grows_and_clears() -> void:
	var snow := _slope(0.0, 0.0)
	var b := _ball(Vector2(-8, 0))
	var was: Basis = b.turn
	_push(snow, b, Vector2.RIGHT, 2.0)
	assert_gt(b.p.x, -1.0, "rolled ahead")
	assert_almost_eq(b.p.y, 0.0, 0.05)
	assert_almost_eq(b.r - 0.26, b.rolled * snow.grow, 0.04, "by the metre")
	assert_false(b.turn.is_equal_approx(was))
	assert_true(snow.changed)
	assert_gt(snow._bare(Vector2(-5, 0)), 0.9)
	assert_eq(snow._bare(Vector2(-5, 3)), 0.0)


func test_rolled_snow_gives_nothing() -> void:
	var snow := _slope(0.0, 0.0)
	var b := _ball(Vector2(-8, 0))
	_push(snow, b, Vector2.RIGHT, 2.0)
	var r: float = b.r
	b.p = Vector2(-8, 0)
	b.r = 0.26
	_push(snow, b, Vector2.RIGHT, 1.2)
	assert_lt(b.r - 0.26, (r - 0.26) * 0.25)


func test_it_can_be_steered() -> void:
	var snow := _slope(0.0, 0.0)
	var b := _ball(Vector2(-6, -4), 0.4)
	var me := Vector2(-7.2, -4)
	var going := Vector2(4.0, 0)
	for k: int in 200:
		if k > 50:
			going = Vector2(4.0, 0).rotated(minf((k - 50) * 0.02, PI * 0.5))
		snow.step(b, DT, me, going)
		var d: Vector2 = b.p - me  # Lumi goes no faster than the ball
		me += going * DT if d.length() > Snow.LUMI_R + b.r else going.slide(d.normalized()) * DT + d.normalized() * maxf(b.v.dot(d.normalized()), 0.0) * DT
	assert_lt(b.p.distance_to(me), 2.0, "it turned with him")
	assert_gt(b.p.y, -1.0)


func test_let_go_it_stops_soon_even_downhill() -> void:
	for steep: float in [0.0, 0.15, 0.4, 0.8]:
		var snow := _slope(-steep, 0.0)
		var b := _ball(Vector2(-10, 0), 0.5)
		_push(snow, b, Vector2.RIGHT, 0.5)
		var from: Vector2 = b.p
		for k: int in int(8.0 / DT):
			snow.step(b, DT, Vector2.INF, Vector2.ZERO)
		assert_eq(b.v, Vector2.ZERO, "stands on a slope of %.2f" % steep)
		assert_lt(b.p.distance_to(from), 9.0)
		if steep == 0.15:
			assert_gt(b.p.distance_to(from), 1.5, "it rolls on a little")


func test_stops_at_the_bank_and_at_what_stands() -> void:
	var snow := _slope(0.0, 0.0)
	snow.solids = [Vector3(3, 0, 0.8)]
	var b := _ball(Vector2(-2, 0), 0.4)
	_push(snow, b, Vector2.RIGHT, 3.0)
	assert_almost_eq(b.p.distance_to(Vector2(3, 0)), 0.8 + b.r, 0.1)
	b.p = Vector2(0, 5)
	_push(snow, b, Vector2(0, 1), 5.0)
	assert_lt(b.p.length(), Snow.PLAY_M + 0.01)


func test_places_from_the_bottom() -> void:
	var gate: Array = [[0.56, 0.42], [0.56, 0.42]]
	assert_eq(Snow.next_place(gate, []), [0, 0])
	assert_eq(Snow.next_place(gate, [0.6]), [1, 0])
	assert_eq(Snow.next_place(gate, [0.6, 0.6]), [0, 1])
	assert_eq(Snow.next_place(gate, [0.6, 0.6, 0.4, 0.4]), [])
	assert_eq(Snow.columns(gate, [0.6, 0.58, 0.43]), [[0.6, 0.43], [0.58]])


func test_a_big_ball_is_trimmed_so_the_top_stays_smallest() -> void:
	for stand: Dictionary in _job["stands"]:
		for col: Array in stand["cols"]:
			for k: int in range(1, col.size()):
				assert_lt(Snow.trimmed(5.0, float(col[k])), Snow.trimmed(0.0, float(col[k - 1])), "always smaller than the one below")


func test_the_job_has_what_it_needs() -> void:
	assert_eq((_job["stands"] as Array).size(), int(_job["count"]))
	assert_eq((_job["places"] as Array).size(), int(_job["count"]))
	assert_eq((_job["lines"] as Array).size(), int(_job["count"]) - 1)
	var words: Dictionary = _job["words"]
	for stand: Dictionary in _job["stands"]:
		assert_eq((stand["finds"] as Array)[-1], "lamp")
		for find: String in stand["finds"]:
			for key: String in ["text", "prompt", "body", "title"]:
				assert_true((words[find] as Dictionary).has(key), "%s: %s" % [find, key])
	for pair: Array in [["start", "text"], ["start", "prompt"], ["again", "prompt"], ["roll", "text"], ["roll", "hint"], ["roll", "desc"], ["small", "text"], ["push", "text"], ["push", "hint"], ["lift", "text"], ["lift", "prompt"]]:
		assert_true((words[pair[0]] as Dictionary).has(pair[1]), "%s" % [pair])
	for line: String in _job["lines"]:
		assert_lt(line.length(), 90)


func test_a_state_from_a_save_is_read() -> void:
	var up: Array = JSON.parse_string("[0.62, 0.5, 0.34]")
	var stand: Dictionary = _job["stands"][0]
	var seats: Array[Transform3D] = Props.seats(stand, up, _slope(0.0, 0.0))
	assert_eq(seats.size(), 3)
	assert_gt(seats[2].origin.y, seats[1].origin.y)
	assert_gt(seats[1].origin.y, seats[0].origin.y)


class Jobs extends Node:
	var saved: Dictionary = JSON.parse_string('{"st": {"0": {"up": [0.6], "on": 2, "b": [[1, 1, 0.3]]}, "1": {"up": [], "on": 1, "b": []}}, "done": []}')
	func _state() -> Dictionary:
		return saved
	func _is_done(k: int) -> bool:
		return k in (saved["done"] as Array)
	func count_done(k: int) -> void:
		(saved["done"] as Array).append(k)


func test_a_lamp_that_was_still_flying_at_the_save_counts() -> void:
	var game: Node3D = autofree(Job.new())
	var jobs: Jobs = autofree(Jobs.new())
	game.jobs = jobs
	for k: int in 2:
		var s := Job.Stand.new()
		s.k = k
		game._settle(s)
		game._settle(s)
	assert_eq(jobs.saved["done"], [0], "the first marker once, the second still waits for its lamp")
	assert_eq(jobs.saved["st"]["0"]["b"], [])
