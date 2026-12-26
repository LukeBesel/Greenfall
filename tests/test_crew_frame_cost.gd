extends GutTest
## The same crew bookkeeping runs with no visible robots, a full yard, or
## a batch of stale promotion requests. Keep the order and the tick boundary.

class Crew extends SphereCrew:
	var promoted: Array[int] = []
	var demoted: Array[int] = []

	func _focus_dist(d: Vector3) -> float:
		return 0.0 if d == Vector3.UP else INF

	func _promote(u: Dictionary) -> void:
		promoted.append(int(u["slot"]))

	func _demote(u: Dictionary) -> void:
		demoted.append(int(u["slot"]))


class Piles extends Node:
	var crew: SphereCrew
	var cells: Array[int] = []

	func refresh_hex(cell: int) -> void:
		cells.append(cell)
		if cell == 0 and cells.size() == 1:
			crew._restack[0] = crew._t  # redraw queues the same pile, behind others already due


class Reading extends SphereCrew:
	var readings: Array[float] = []

	func _tick(_delta: float) -> void:
		readings.clear()
		for k: int in [0, 2, 0, 1, 2]:
			for kind: String in ["scoopie", "haulbug"]:
				for stat: String in ["speed", "capacity"]:
					readings.append(_stat(kind, stat, k))


var _restore_robot: Dictionary = {}


func after_each() -> void:
	if not _restore_robot.is_empty():
		Economy.robots["scoopie"] = _restore_robot
		_restore_robot = {}


func _unit(slot: int, direction: Vector3 = Vector3.UP) -> Dictionary:
	return {"slot": slot, "rec": {"dir": direction}, "bot": null}


func test_promote_one_in_queue_order_even_behind_stale_slots() -> void:
	var crew: Crew = autofree(Crew.new())
	for i: int in range(1, 129):
		crew._coming[i] = _unit(i, Vector3.DOWN)
	var gone := _unit(130)
	crew._coming[130] = gone
	var first := _unit(420)
	var second := _unit(0)
	crew.units.append(second)
	crew.units.append(first)
	crew._coming[420] = first
	crew._coming[0] = second  # queue order, neither numeric nor roster order
	crew._next_body()
	assert_eq(crew.promoted, [420])
	assert_eq(crew._coming.keys(), [0])
	crew._next_body()
	assert_eq(crew.promoted, [420, 0])
	assert_true(crew._coming.is_empty())
	crew._coming[0] = second
	crew.max_near = 0
	crew._next_body()
	assert_true(crew._coming.is_empty())
	assert_eq(crew.promoted, [420, 0])


func test_refresh_only_the_first_due_pile_even_if_the_view_queues_more() -> void:
	var crew: Crew = autofree(Crew.new())
	var view: Piles = autofree(Piles.new())
	view.crew = crew
	crew.junk_view = view
	crew._assign_dirty = false
	crew._talk_t = 30.0
	crew._restack = {9: 5.0, 0: 1.0, 8: 0.75}
	crew._t = 0.5
	crew._tick(0.0)
	assert_true(view.cells.is_empty())
	crew._t = 1.0
	crew._tick(0.0)
	assert_eq(view.cells, [0])
	crew._tick(0.0)
	assert_eq(view.cells, [0, 8])
	crew._tick(0.0)
	assert_eq(view.cells, [0, 8, 0])
	crew._t = 5.0
	crew.junk_view = null
	crew._tick(0.0)
	assert_true(crew._restack.is_empty())
	assert_eq(view.cells, [0, 8, 0])


func test_both_help_requests_still_get_a_turn_in_the_same_frame() -> void:
	var crew: Crew = autofree(Crew.new())
	crew._assign_dirty = false
	crew._talk_t = 30.0
	crew._tick(0.0)
	assert_true(crew.promoted.is_empty())
	crew.hiccup = _unit(9)
	crew._tick(0.0)
	assert_eq(crew.promoted, [9])
	crew.rescue = _unit(6)
	crew._tick(0.0)
	assert_eq(crew.promoted, [9, 6, 9])
	crew.hiccup = {}
	crew._tick(0.0)
	assert_eq(crew.promoted, [9, 6, 9, 6])
	var body: SphereBot = autofree(SphereBot.new())
	body.dir = Vector3.DOWN
	crew.rescue["bot"] = body
	crew._tick(0.0)
	assert_eq(crew.demoted, [6])
	assert_eq(crew.promoted, [9, 6, 9, 6])


func test_cached_stats_match_the_economy_for_each_type_stat_and_tier() -> void:
	var crew: Reading = autofree(Reading.new())
	crew.tick(0.016)
	var expected: Array[float] = []
	for k: int in [0, 2, 0, 1, 2]:
		for kind: String in ["scoopie", "haulbug"]:
			for stat: String in ["speed", "capacity"]:
				expected.append(Economy.robot_stat(kind, stat, k))
	assert_eq(crew.readings, expected)
	# An upgrade between ticks must be visible immediately to the menu and the next tick.
	_restore_robot = Economy.robots["scoopie"]
	Economy.robots["scoopie"] = _restore_robot.duplicate(true)
	var stats: Dictionary = Economy.robots["scoopie"]["stats"]
	stats["speed"] = float(stats["speed"]) + 4.0
	var fresh := Economy.robot_stat("scoopie", "speed", 0)
	var menu := crew._stat("scoopie", "speed", 0)
	crew.tick(0.016)
	assert_ne(fresh, expected[0])
	assert_eq(menu, fresh)
	assert_eq(crew.readings[0], fresh)
