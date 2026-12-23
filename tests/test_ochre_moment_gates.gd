extends GutTest
## The dry gardens (planet/planets/ochre/moments/ochre_moment_gates.gd): the water's rules, that nobody
## can lock himself out, that it is no "open everything", and what a save keeps. The whole thing in
## the game: tools/ochre_moment_preview.gd (--ochre-moment=gates).

const Rules := preload("res://planet/planets/ochre/moments/ochre_moment_gates_flow.gd")

## Without the planet: its frame is the world's own, and nothing has a prompt.
class Gardens extends "res://planet/planets/ochre/moments/ochre_moment_gates.gd":
	var said: Array[String] = []

	func site_xf(_site: int = -1) -> Transform3D:
		return Transform3D.IDENTITY

	func use_at(xf: Transform3D, _words: Variant, _on_use: Callable, _radius: float = 3.2) -> Node3D:
		return put(Node3D.new(), xf)

	func say(text: String) -> void:
		said.append(text)


var gardens: Gardens
var _old: Array


func before_each() -> void:
	_old = [GameState.flags, GameState.stats]
	GameState.flags = {}
	GameState.stats = {}
	gardens = Gardens.new()
	gardens.id = "gates"
	add_child_autofree(gardens)


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]


func _run(seconds: float) -> void:
	gardens.set_process(false)
	for i: int in int(seconds * 5.0):
		gardens._process(0.2)
	gardens.set_process(false)


# --- The rules ---------------------------------------------------------------------------------------

func test_the_spring_is_shared_by_the_open_gates() -> void:
	var one: PackedFloat32Array = Rules.flow(0b001, 0)
	assert_almost_eq(one[0], 1.0, 0.001)
	assert_eq(Rules.filling(0b001, 0), 0b001, "one open gate fills its garden")
	assert_eq(Rules.filling(0b011, 0), 0b101, "two open gates fill both: A and C")
	assert_eq(Rules.filling(0b111, 0), 0, "three are too many")
	assert_almost_eq(Rules.reach(0, 1.0 / 3.0, 0), 0.667, 0.001, "then the water stops on the way")
	var total: float = 0.0
	for w: float in Rules.flow(0b111, 0):
		total += w
	assert_almost_eq(total, 1.0, 0.001, "no more water than the spring gives")


func test_a_lower_garden_waits_for_the_one_above_and_wants_all_the_water() -> void:
	assert_eq(Rules.filling(0b1001, 0), 0b001, "A keeps the water until it is full")
	assert_eq(Rules.filling(0b1001, 0b001), 0b1000, "then it runs on to D")
	assert_eq(Rules.filling(0b1011, 0b101), 0, "with half of the spring it does not get there")
	assert_eq(Rules.filling(0b11001, 0b001), 0, "nor when A gives to two ditches")


func test_a_full_garden_stays_full() -> void:
	for gates: int in 256:
		for full: int in 64:
			assert_eq(Rules.settle(gates, full) & full, full)
			if Rules.settle(gates, full) & full != full:
				return


func test_all_six_fill_from_the_start() -> void:
	assert_eq(Rules.filling(Rules.START, 0), 0, "at the start nothing fills")
	var gates: int = Rules.START
	var full: int = 0
	var presses: int = 0
	while full != Rules.ALL_FULL and presses < 40:
		var g: int = Rules.next_gate(gates, full)
		gates ^= 1 << g
		full = Rules.settle(gates, full)
		presses += 1
	assert_eq(full, Rules.ALL_FULL)
	assert_eq(presses, 8, "the shortest way")
	assert_eq(Rules.next_gate(gates, full), -1)


## Every way the gates can stand with every set of full gardens still has a way to the end, so no
## order of presses can lock a player out.
func test_nobody_is_ever_locked_out() -> void:
	var worst: int = 0
	for gates: int in 256:
		for full: int in 64:
			worst = maxi(worst, Rules.steps_left(gates, full))
	assert_lt(worst, 20, "presses left from the worst state")
	seed(77)
	for game: int in 20:
		var gates: int = Rules.START
		var full: int = 0
		for press: int in 60:
			gates ^= 1 << (randi() % Rules.GATES)
			full |= Rules.filling(gates, full) if randf() < 0.5 else 0  # he does not always wait
			if Rules.steps_left(gates, full) == Rules.FAR:
				fail_test("locked out at gates %d full %d" % [gates, full])
				return


## Every order of moving each gate at most once, and every order of only opening them, from the start
## and from all shut, with any waiting between: never all six.
func test_pressing_everything_is_not_the_answer() -> void:
	assert_ne(Rules.settle(255, 0), Rules.ALL_FULL, "all open")
	for start: int in [Rules.START, 0]:
		assert_lt(_best(start, false), Rules.GARDENS, "each gate once, from %d" % start)
		assert_lt(_best(start, true), Rules.GARDENS, "only opening, from %d" % start)


## The most gardens that fill when each gate moves at most once.
func _best(start: int, only_open: bool) -> int:
	var seen: Dictionary = {}
	var todo: Array[Vector2i] = [Vector2i(0, 0)]  # moved gates, full gardens
	var best: int = 0
	while not todo.is_empty():
		var s: Vector2i = todo.pop_back()
		if seen.has(s):
			continue
		seen[s] = true
		best = maxi(best, Gardens._bits(s.y))
		var more: int = Rules.filling(start ^ s.x, s.y)
		for garden: int in Rules.GARDENS:  # he waits until this one is full, or does not
			if more & (1 << garden):
				todo.append(Vector2i(s.x, s.y | (1 << garden)))
		for g: int in Rules.GATES:
			if s.x & (1 << g) == 0 and not (only_open and start & (1 << g)):
				todo.append(Vector2i(s.x | (1 << g), s.y))
	return best


# --- The place ---------------------------------------------------------------------------------------

func test_played_by_its_marker_it_is_done() -> void:
	Rules.make_steps()
	gardens.build()
	for press: int in 12:
		if gardens.is_done():
			break
		assert_true(gardens.wants_press())
		var at: Vector3 = gardens.target()
		var g: int = 0
		for i: int in Rules.GATES:
			if gardens._stand(i).origin.distance_to(at) < 0.01:
				g = i
		gardens._press(g)
		_run(40.0)
	assert_eq(gardens.count(), 6)
	assert_null(gardens.target())
	assert_eq(gardens.said.size(), 2, "the first garden and the last; the welcome needs Lumi there")
	gardens._press(0)
	_run(5.0)
	assert_eq(gardens.count(), 6, "the gates still move and nothing is lost")


func test_a_save_in_the_middle_comes_back() -> void:
	gardens.build()
	gardens._press(1)  # A and B get half each
	_run(25.0)
	assert_eq(gardens.full(), 0b011)
	assert_eq(gardens.count(), 2)
	gardens._press(0)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))  # whole numbers come back as 2.0
	GameState.stats = JSON.parse_string(JSON.stringify(GameState.stats))
	gardens.clear()
	await wait_process_frames(2)
	assert_eq(gardens.get_child_count(), 0, "all of it is gone")
	gardens.build()
	assert_eq(gardens.gates(), 0b100)
	assert_eq(gardens.full(), 0b011)
	assert_eq(gardens.count(), 2)
	assert_eq(gardens._fill[0], 1.0, "full gardens are full at once")
	assert_eq(gardens._grown[1], 1.0)
	assert_eq(gardens._fill[2], 0.0)


func test_taken_down_while_the_water_runs() -> void:
	gardens.build()
	gardens._press(1)
	_run(6.0)
	gardens.clear()
	await wait_process_frames(2)
	gardens.build()
	var had: int = gardens.get_child_count()
	_run(20.0)
	assert_eq(gardens.count(), 2, "it fills when he is back")
	gardens.clear()
	gardens.build()
	await wait_process_frames(2)
	assert_almost_eq(gardens.get_child_count(), had, 12, "built again, not twice")


func test_shown_finished() -> void:
	gardens.finish_all()
	gardens.build()
	assert_true(gardens.is_done())
	assert_eq(gardens.full(), Rules.ALL_FULL)
	for g: int in Rules.GATES:
		assert_almost_eq(float(gardens._runs[g]["front"]), float(gardens._runs[g]["len"]), 0.01, "every ditch runs")


## Whoever comes to within 1.8 m of a gate has that one under E, not its neighbour.
func test_there_is_room_at_every_gate() -> void:
	for g: int in Rules.GATES:
		var p: Vector3 = Gardens._stand(g).origin
		for h: int in g:
			assert_gt(p.distance_to(Gardens._stand(h).origin), 3.8, "gates %d and %d" % [g, h])
		assert_lt(Vector2(p.x, p.z).length(), 82.0, "on the level ground")
