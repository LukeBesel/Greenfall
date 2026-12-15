extends GutTest
## [F159] The bounded deferral prototype (systems/fable/f159/event_gate.gd): order, delivery and the
## two bounds, on made-up signals and on the game's own EventBus with whatever listens in a test
## run. The same-frame measurements on the running game are tools/fable/f159/same_frame.tscn.

const Gate := preload("res://systems/fable/f159/event_gate.gd")

signal done(id: int)
signal found(kind: String, n: int)
signal woke

var seen: Array = []


func before_each() -> void:
	seen = []


func _slow(tag: String, us: int, what: Variant) -> void:
	seen.append([tag, what])
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < us:
		pass


func _script_run(gate: Gate) -> void:
	done.connect(func(id: int) -> void: _slow("a", 300, id))
	done.connect(func(id: int) -> void: _slow("b", 300, id))
	found.connect(func(kind: String, n: int) -> void: _slow("c", 300, "%s%d" % [kind, n]))
	woke.connect(func() -> void: _slow("d", 300, "woke"))
	if gate:
		gate.hold(done, 1)
		gate.hold(found, 2)
		gate.hold(woke, 0)
	for i: int in 6:
		done.emit(i)
		found.emit("part", i)
		if i % 3 == 0:
			woke.emit()


func _unplug() -> void:
	for sig: Signal in [done, found, woke]:
		for conn: Dictionary in sig.get_connections():
			sig.disconnect(conn["callable"])


func test_same_calls_in_the_same_order_as_straight_delivery() -> void:
	_script_run(null)
	var straight := seen.duplicate(true)
	_unplug()
	seen = []
	var gate := Gate.new()
	gate.budget_us = 1000
	_script_run(gate)
	assert_eq(seen.size(), 0, "nothing runs in the frame of the burst")
	var frames := 0
	while gate.pending() > 0:
		gate.drain()
		frames += 1
	assert_eq(seen, straight, "20 calls, same listeners, same arguments, same order")
	assert_eq(straight.size(), 20)
	assert_between(frames, 4, 6, "6 ms of handlers at 1 ms a frame, less the one that crosses the line")
	assert_eq(gate.delivered, 20)
	assert_gt(gate.carried, 0)
	gate.release()
	_unplug()


func test_a_frame_spends_the_budget_plus_at_most_one_handler() -> void:
	var gate := Gate.new()
	gate.budget_us = 2000
	gate.max_frames = 1000
	done.connect(func(id: int) -> void: _slow("a", 700, id))
	gate.hold(done, 1)
	for i: int in 40:
		done.emit(i)
	var worst := 0
	var frames := 0
	while gate.pending() > 0:
		worst = maxi(worst, gate.drain())
		frames += 1
	assert_lt(worst, 2000 + 700 + 400, "worst frame %d us" % worst)
	assert_eq(frames, 14, "three handlers a frame, 40 handlers")
	assert_eq(gate.forced, 0)
	assert_eq(seen.size(), 40)
	for i: int in 40:
		assert_eq(seen[i][1], i)
	gate.release()
	_unplug()


func test_an_overdue_event_is_delivered_whatever_the_budget() -> void:
	var gate := Gate.new()
	gate.budget_us = 500
	gate.max_frames = 3
	done.connect(func(id: int) -> void: _slow("a", 600, id))
	gate.hold(done, 1)
	for i: int in 12:
		done.emit(i)
	var frames := 0
	while gate.pending() > 0:
		gate.drain()
		frames += 1
	assert_lte(gate.max_wait, 3, "no event waits more than max_frames")
	assert_eq(frames, 4, "one a frame for three frames, then the rest at once")
	assert_eq(gate.forced, 8, "8 calls made past the budget: 12 - 3 - 1")
	assert_eq(seen.size(), 12)
	gate.release()
	_unplug()


func test_an_event_raised_by_a_handler_joins_the_back() -> void:
	var gate := Gate.new()
	done.connect(func(id: int) -> void:
		seen.append(["done", id])
		if id == 0:
			found.emit("inside", 7))
	found.connect(func(kind: String, n: int) -> void: seen.append([kind, n]))
	gate.hold(done, 1)
	gate.hold(found, 2)
	done.emit(0)
	done.emit(1)
	gate.drain()
	assert_eq(seen, [["done", 0], ["done", 1], ["inside", 7]], "straight delivery would nest it after done 0")
	gate.release()
	_unplug()


func test_one_shot_gone_and_unhooked_listeners() -> void:
	var gate := Gate.new()
	var once := func(id: int) -> void: seen.append(["once", id])
	var gone := Node.new()
	gone.set_script(preload("res://systems/fable/f159/gone_listener.gd"))
	gone.log = seen
	var stays := func(id: int) -> void: seen.append(["stays", id])
	var leaves := func(id: int) -> void: seen.append(["leaves", id])
	done.connect(once, CONNECT_ONE_SHOT)
	done.connect(gone.on_done)
	done.connect(stays)
	done.connect(leaves)
	gate.hold(done, 1)
	done.emit(1)
	done.emit(2)
	gone.free()
	assert_true(gate.unhook(done, leaves))
	gate.drain()
	assert_eq(seen, [["once", 1], ["stays", 1], ["stays", 2]])
	gate.release()
	assert_eq(done.get_connections().size(), 1, "only the listener that is still wanted goes back")
	done.emit(3)
	assert_eq(seen.back(), ["stays", 3])
	_unplug()


func test_release_puts_listeners_back_in_their_order() -> void:
	var gate := Gate.new()
	var a := func(id: int) -> void: seen.append(["a", id])
	var b := func(id: int) -> void: seen.append(["b", id])
	var late := func(id: int) -> void: seen.append(["late", id])
	done.connect(a)
	done.connect(b)
	gate.hold(done, 1)
	done.connect(late)
	done.emit(1)
	assert_eq(seen, [["late", 1]], "a listener connected behind the gate hears at once until the next drain adopts it")
	gate.drain()
	done.emit(2)
	gate.release()
	assert_eq(seen, [["late", 1], ["a", 1], ["b", 1], ["a", 2], ["b", 2], ["late", 2]])
	seen = []
	done.emit(3)
	assert_eq(seen, [["a", 3], ["b", 3], ["late", 3]])
	_unplug()


## The game's own bus with the listeners a test run has (autoloads): held, burst, drained, released.
func test_the_games_event_bus_survives_a_hold_and_release() -> void:
	var before := {}
	for sig: Signal in [EventBus.hex_cleaned, EventBus.part_found, EventBus.research_completed]:
		before[sig.get_name()] = sig.get_connections().size()
	var gate := Gate.new()
	gate.budget_us = 200
	gate.hold(EventBus.hex_cleaned, 3)
	gate.hold(EventBus.part_found, 2)
	gate.hold(EventBus.research_completed, 1)
	var order: Array = []
	var a := func(hid: int, _p: Vector3, _b: BigNum) -> void: order.append("hex %d" % hid)
	var b := func(t: int, _r: int) -> void: order.append("part %d" % t)
	EventBus.hex_cleaned.connect(a)
	EventBus.part_found.connect(b)
	gate.drain()
	for i: int in 3:
		EventBus.hex_cleaned.emit(1000000 + i, Vector3.ZERO, BigNum.new(0.0))
		EventBus.part_found.emit(i, 0)
	assert_eq(order.size(), 0)
	var frames := 0
	while gate.pending() > 0 and frames < 100:
		gate.drain()
		frames += 1
	assert_eq(order, ["hex 1000000", "part 0", "hex 1000001", "part 1", "hex 1000002", "part 2"])
	gate.unhook(EventBus.hex_cleaned, a)
	gate.unhook(EventBus.part_found, b)
	gate.release()
	for sig: Signal in [EventBus.hex_cleaned, EventBus.part_found, EventBus.research_completed]:
		assert_eq(sig.get_connections().size(), int(before[sig.get_name()]), "%s has its listeners back" % sig.get_name())
