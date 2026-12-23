extends GutTest
## Engine Nine's tracks and driving (planet/planets/anvil/rail_line.gd): the train on curves and joins,
## points, ends, gates, coupling, saving, and the test player's shunting. The yard here is like the one
## at Roundhouse End: the main line faces away, three sidings of 60 m branch off behind the engine.

const Line := preload("res://planet/planets/anvil/rail_line.gd")
const R: float = 1200.0
const DT: float = 1.0 / 30.0
const YARD: Dictionary = {"max": 3.0}


## Metres along -Z and to the side on the globe.
static func _at(z: float, x: float) -> Vector3:
	return Vector3(sin(x / R), cos(x / R) * cos(z / R), -cos(x / R) * sin(z / R)) * (R + 0.32)


## A track from metre `z0`, going back or on, that swings `side` metres over within 32 (10 m: within 44).
static func _branch(z0: float, x0: float, dir: int, side: float, len_m: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var over: float = 32.0 if absf(side) < 8.0 else 44.0
	var s: float = 0.0
	while s <= len_m:
		out.append(_at(z0 + dir * s, x0 + side * smoothstep(0.0, over, s)))
		s += 2.0
	return out


static func _straight(z0: float, z1: float, x: float = 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n: int = ceili(absf(z1 - z0) / 4.0)
	for i: int in n + 1:
		out.append(_at(lerpf(z0, z1, float(i) / n), x))
	return out


## The main line starts at the ladder: A off it at 35, B and C where it begins (`fork`), or C is its own rest.
func _yard(fork: bool = true, stand: bool = true) -> Line:
	var l := Line.new()
	var tracks: Dictionary = {"main": _straight(0.0, 400.0), "A": _branch(35.0, 0.0, -1, 10.0, 84.0), "B": _branch(0.0, 0.0, -1, 5.0, 84.0), "C": _branch(0.0, 0.0, -1, -5.0, 84.0)}
	var joins: Array = [{"id": "a", "from": "main", "at": 35.0, "to": "A", "to_end": 0, "dir": -1, "side": "left"}]
	if fork:
		joins.append({"id": "b", "from": "main", "at": 0.0, "to": "B", "to_end": 0, "dir": -1, "side": "left"})
		joins.append({"id": "c", "from": "main", "at": 0.0, "to": "C", "to_end": 0, "dir": -1, "side": "right"})
	else:
		tracks["main"] = _straight(-90.0, 400.0)
		joins[0]["at"] = 125.0
		joins.append({"id": "b", "from": "main", "at": 90.0, "to": "B", "to_end": 0, "dir": -1, "side": "left"})
		tracks.erase("C")
	l.setup(tracks, joins, R)
	l.add_vehicle("engine", 8.0, "main", l.length("main") - 330.0)
	l.add_gate("gate1", "main", l.length("main") - 200.0)
	if stand:
		for t: String in Line.START:
			if t in tracks:
				l.add_row(Line.START[t], t, 0, l.clear_of("a" if t == "A" else "b") + 4.0)
	return l


## A main line with a loop from 100 to 220.
func _loop() -> Line:
	var l := Line.new()
	var side := PackedVector3Array()
	for i: int in 61:
		var z: float = i * 2.0
		side.append(_at(100.0 + z, 5.0 * smoothstep(0.0, 32.0, minf(z, 120.0 - z))))
	l.setup({"main": _straight(0.0, 500.0), "loop": side}, [
		{"id": "in", "from": "main", "at": 100.0, "to": "loop", "to_end": 0, "dir": 1, "side": "right"},
		{"id": "out", "from": "main", "at": 220.0, "to": "loop", "to_end": 1, "dir": -1, "side": "left"}], R)
	l.add_vehicle("engine", 8.0, "main", 60.0)
	return l


func _drive(l: Line, throttle: float, limits: Dictionary, seconds: float, dt: float = DT) -> Array:
	var events: Array = []
	var t: float = 0.0
	while t < seconds:
		events.append_array(l.step(throttle, limits, dt))
		t += dt
	return events


## Plays moves through play() only. Returns the seconds, -1 when it got stuck. `order`: what to ask for anew.
func _play(l: Line, todo: Array, top: float = 3.0, dt: float = DT, order: Array = [], keys: bool = false) -> float:
	var t: float = 0.0
	var moves: Array = todo.duplicate()
	while not moves.is_empty():
		var move: Dictionary = moves.pop_front()
		var limit: float = t + 60.0 + float(move.get("metres", 0.0)) * 2.0
		while true:
			var now: Dictionary = l.play(move, top)
			if bool(now["done"]):
				break
			if bool(now["again"]) and not order.is_empty() and t < 3000.0:
				moves = l.route_for(order)
				break
			if keys and int(now["turn"]) != 0:  # as with A and D: only the next points, one way at a time
				l.turn_points(int(move["dir"]), int(now["turn"]))
			for id: String in now["points"] if not keys else {}:
				l.set_points(id, now["points"][id])
			if not (now["uncouple"] as Array).is_empty():
				l.uncouple(now["uncouple"][0], now["uncouple"][1])
			l.step(float(now["throttle"]), {"max": top}, dt)
			t += dt
			if t > limit:
				print("stuck: %s  speed %.2f  %s of %s" % [move, l.speed, l.to_state(), moves])
				return -1.0
	return t


## Two wagons as boxes on the ground (2.6 wide, a little short of their couplers): do they overlap?
func _overlap(a: Transform3D, la: float, b: Transform3D, lb: float) -> bool:
	if a.origin.distance_to(b.origin) > 9.0:
		return false
	var off: Vector3 = b.origin - a.origin
	for axis: Vector3 in [a.basis.x, a.basis.z, b.basis.x, b.basis.z]:
		var reach: float = 0.0
		for box: Array in [[a, la], [b, lb]]:
			var f: Transform3D = box[0]
			reach += absf(f.basis.x.dot(axis)) * 1.3 + absf(f.basis.z.dot(axis)) * (float(box[1]) * 0.5 - 0.4)
		if absf(off.dot(axis)) >= reach:
			return false
	return true


func _overlaps(l: Line) -> String:
	for i: int in l.vehicles.size():
		for j: int in range(i + 1, l.vehicles.size()):
			var a: Dictionary = l.vehicles[i]
			var b: Dictionary = l.vehicles[j]
			if _overlap(l.vehicle_xf(a["id"]), a["len"], l.vehicle_xf(b["id"]), b["len"]):
				return "%s and %s: %s" % [a["id"], b["id"], l.to_state()]
	return ""


## Neighbours in one train stand coupler to coupler.
func _loose(l: Line) -> String:
	for v: Dictionary in l.vehicles:
		var tr: Array = l.train_of(v["id"])
		for i: int in range(1, tr.size()):
			var want: float = (float(l.vehicle(tr[i])["len"]) + float(l.vehicle(tr[i - 1])["len"])) * 0.5
			var d: float = l.vehicle_xf(tr[i]).origin.distance_to(l.vehicle_xf(tr[i - 1]).origin)
			if absf(d - want) > 0.25:
				return "%s %s stand %.2f apart, not %.2f" % [tr[i - 1], tr[i], d, want]
	return ""


# --- The rails --------------------------------------------------------------------------------------

func test_frames_look_along_the_track_with_up_away_from_the_planet() -> void:
	var l: Line = _yard()
	var f: Transform3D = l.frame("main", 100.0)
	assert_almost_eq(f.basis.y.dot(f.origin.normalized()), 1.0, 0.001)
	assert_almost_eq((-f.basis.z).dot((l.pos("main", 104.0) - f.origin).normalized()), 1.0, 0.001)
	assert_almost_eq(l.length("main"), 400.0, 0.5)
	assert_almost_eq(f.basis.determinant(), 1.0, 0.001)


func test_a_train_rolls_over_joins_without_a_jump() -> void:
	for way: int in [0, 1]:
		var l: Line = _loop()
		l.add_row(["soil", "water"], "main", 0, 60.0 - 4.0 - 12.8)
		# the row's first stands furthest from the engine
		assert_true(l.couple("engine", "water"))
		l.set_points("in", way)
		var before: Dictionary = {}
		var worst: float = 0.0
		var turn: float = 0.0
		for i: int in 1500:
			var was: float = l.speed
			l.step(1.0, {"max": 11.0}, DT)
			for v: Dictionary in l.vehicles:
				var xf: Transform3D = l.vehicle_xf(v["id"])
				if before.has(v["id"]):
					var moved: float = xf.origin.distance_to((before[v["id"]] as Transform3D).origin)
					worst = maxf(worst, absf(moved - (was + l.speed) * 0.5 * DT))
					turn = maxf(turn, xf.basis.z.angle_to((before[v["id"]] as Transform3D).basis.z))
				before[v["id"]] = xf
			if i % 10 == 0:
				assert_eq(_loose(l), "")
		assert_lt(worst, 0.05, "way %d: no jump" % way)
		assert_lt(turn, 0.1, "way %d: no sudden turn" % way)
		assert_eq(str(l.vehicle("engine")["track"]), "main")
		assert_almost_eq(float(l.vehicle("engine")["m"]), l.length("main") - 4.0, 0.05, "it stands at the end")
		assert_eq(int(l.points["out"]), way, "the train pushed the far points over")


# --- Driving ----------------------------------------------------------------------------------------

func test_it_starts_slowly_and_a_train_slower() -> void:
	var alone: Line = _loop()
	_drive(alone, 1.0, {"max": 13.0}, 3.0)
	var train: Line = _loop()
	train.add_row(["a", "b", "c", "d"], "main", 0, 60.0 - 4.0 - 25.6)
	assert_true(train.couple("engine", "d"))
	_drive(train, 1.0, {"max": 11.0}, 3.0)
	assert_between(alone.speed, 2.5, 5.5)
	assert_between(train.speed, 1.0, alone.speed * 0.7)
	_drive(alone, 1.0, {"max": 13.0}, 15.0)
	assert_between(alone.speed, 12.0, 13.001)
	_drive(alone, 1.0, {"max": 3.0}, 12.0)
	assert_almost_eq(alone.speed, 3.0, 0.05, "a lower limit is taken gently")


func test_it_rolls_out_and_brakes_and_waits_before_it_backs() -> void:
	var l: Line = _loop()
	_drive(l, 1.0, {"max": 6.0}, 6.0)
	var v: float = l.speed
	_drive(l, 0.0, {}, 1.0)
	assert_between(l.speed, v - 1.0, v - 0.2, "it rolls on")
	_drive(l, 0.0, {}, 25.0)
	assert_eq(l.speed, 0.0, "and comes to rest")
	_drive(l, 1.0, {"max": 6.0}, 4.0)
	var t: float = 0.0
	var stood: float = 0.0
	while l.speed >= 0.0 and t < 10.0:
		l.step(-1.0, {"max": 6.0}, DT)
		t += DT
		stood += DT if l.speed == 0.0 else 0.0
	assert_between(t, 1.0, 5.0, "it brakes, then backs")
	assert_gt(stood, 0.2, "with a moment at a stand")


func test_it_stops_at_ends_and_closed_gates_also_with_big_steps() -> void:
	for dt: float in [1.0 / 60.0, 0.05, 0.4, 3.0]:
		var l: Line = _loop()
		l.add_gate("g", "main", 300.0)
		var events: Array = _drive(l, 1.0, {"max": 13.0}, 90.0, dt)
		assert_almost_eq(float(l.vehicle("engine")["m"]), 296.0, 0.01, "at the gate, steps of %.2f" % dt)
		var ends: Array = events.filter(func(e: Dictionary) -> bool: return e["kind"] == "end")
		assert_eq(ends.size(), 1, "one clank, not one each frame")
		assert_eq(str(ends[0]["why"]), "gate")
		assert_lt(float(ends[0]["speed"]), 1.0, "it eased off")
		l.set_gate("g", true)
		_drive(l, 1.0, {"max": 13.0}, 90.0, dt)
		assert_almost_eq(float(l.vehicle("engine")["m"]), l.length("main") - 4.0, 0.01)
		_drive(l, -1.0, {"max": 13.0}, 160.0, dt)
		assert_almost_eq(float(l.vehicle("engine")["m"]), 4.0, 0.01, "and the other end")
	var held: Line = _loop()
	_drive(held, 1.0, {"max": 13.0, "gates": [{"track": "main", "m": 90.0}]}, 30.0)
	assert_almost_eq(float(held.vehicle("engine")["m"]), 86.0, 0.01, "a gate the caller passes")


# --- Points -----------------------------------------------------------------------------------------

func test_points_choose_the_way_and_are_locked_under_a_train() -> void:
	var l: Line = _loop()
	assert_eq(str(l.next_points(1)["id"]), "in")
	assert_almost_eq(float(l.next_points(1)["m_away"]), 36.0, 0.01)
	assert_true(l.next_points(-1).is_empty())
	assert_true(l.turn_points(1, 1))
	assert_eq(str(l.next_points(1)["side"]), "right")
	assert_false(l.turn_points(1, 1), "there is nothing further right")
	while float(l.vehicle("engine")["m"]) < 98.0 and str(l.vehicle("engine")["track"]) == "main":
		l.step(1.0, YARD, DT)
	assert_true(l.points_locked("in"))
	assert_false(l.set_points("in", 0), "not under the engine")
	assert_eq(int(l.points["in"]), 1)
	_drive(l, 1.0, YARD, 8.0)
	assert_eq(str(l.vehicle("engine")["track"]), "loop")
	assert_true(l.set_points("in", false))
	var events: Array = _drive(l, -1.0, YARD, 20.0)
	assert_eq(events.filter(func(e: Dictionary) -> bool: return e["kind"] == "points").size(), 1, "backing out pushes them over")
	assert_eq(int(l.points["in"]), 1)


func test_a_turntable_is_one_chosen_join() -> void:
	for shared: bool in [false, true]:
		var l := Line.new()
		var tracks: Dictionary = {"main": _straight(0.0, 100.0)}
		var joins: Array = []
		for i: int in 5:
			var dir: Vector3 = Vector3(sin((i - 2) * 0.5), 0.0, -cos((i - 2) * 0.5))
			var o: Vector3 = _at(100.0, 0.0)
			tracks["g%d" % i] = PackedVector3Array([o, o + dir * 20.0, o + dir * 40.0])
			joins.append({"id": "table" if shared else "t%d" % i, "from": "main", "at": 100.0, "to": "g%d" % i, "to_end": 0, "dir": 1})
		l.setup(tracks, joins, R)
		l.add_vehicle("engine", 8.0, "main", 50.0)
		assert_eq(int(l.next_points(1)["ways"]), 5)
		assert_true(l.set_points("table" if shared else "t3", 4 if shared else 1))
		assert_true(l.turn_points(1, -1))
		_drive(l, 1.0, YARD, 40.0)
		assert_eq(str(l.vehicle("engine")["track"]), "g2")
		_drive(l, -1.0, YARD, 40.0)
		assert_eq(str(l.vehicle("engine")["track"]), "main")
		assert_gt(l.route_for([], "g4", 30.0).size(), 0)
		assert_gt(_play(l, l.route_for([], "g4", 30.0)), 0.0)
		assert_eq(str(l.vehicle("engine")["track"]), "g4")


# --- Wagons -----------------------------------------------------------------------------------------

func test_a_soft_touch_couples_and_a_fast_one_only_clanks() -> void:
	var l: Line = _loop()
	l.add_vehicle("soil", 6.4, "main", 90.0)
	var events: Array = _drive(l, 1.0, {"max": 13.0}, 12.0)
	var touches: Array = events.filter(func(e: Dictionary) -> bool: return e["kind"] == "touch")
	assert_eq(touches.size(), 1)
	assert_false(bool(touches[0]["coupled"]))
	assert_eq(l.train_of("engine").size(), 1)
	assert_eq(l.speed, 0.0)
	assert_almost_eq(float(l.vehicle("soil")["m"]), 90.0, 0.001, "it wasn't pushed")
	_drive(l, 0.0, YARD, 0.2)
	events = _drive(l, 0.5, YARD, 1.0)
	assert_eq(l.train_of("engine"), ["soil", "engine"], "let go, then softly")
	assert_eq(l.wagons(1), ["soil"])
	assert_true(l.wagons().is_empty())
	assert_false(l.uncouple("soil", "engine"), "not while it rolls")
	_drive(l, 0.0, YARD, 10.0)
	assert_true(l.uncouple("engine", "soil"))
	var m: float = l.vehicle("soil")["m"]
	_drive(l, -1.0, YARD, 5.0)
	assert_eq(float(l.vehicle("soil")["m"]), m, "it stays")
	assert_eq(l.train_of("engine").size(), 1)


func test_the_middle_of_a_row_can_be_let_go() -> void:
	var l: Line = _yard()
	assert_eq(l.train_of("water"), ["water", "soil"])
	assert_true(l.uncouple("water", "soil"))
	assert_true(l.couple("soil", "water"))
	assert_false(l.uncouple("water", "glass"), "they never were together")
	assert_eq(l.made(Line.ORDER), 0)


func test_a_wagon_too_close_to_points_blocks_the_other_way() -> void:
	var l: Line = _yard(true, false)
	assert_between(l.clear_of("a"), 10.0, 30.0)
	l.add_row(["glass"], "A", 0, 6.0)
	l.set_points("a", 0)
	var events: Array = _drive(l, -1.0, YARD, 60.0)
	assert_eq(str(events[0].get("why")), "foul")
	assert_eq(_overlaps(l), "")
	assert_eq(l.train_of("engine").size(), 1)
	assert_gt(_play(l, l.route_for(["glass"])), 0.0)
	assert_eq(l.made(["glass"]), 1)


# --- Saving -----------------------------------------------------------------------------------------

func test_the_state_survives_json_at_any_moment() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var l: Line = _yard()
	for i: int in 30:
		var moves: Array = l.route_for(Line.ORDER)
		assert_true(l.route_ok)
		if moves.is_empty():
			break
		assert_gt(_play(l, [moves[0]], 3.0, DT, Line.ORDER), -0.5)
		_drive(l, rng.randf_range(-0.3, 0.3), YARD, 1.5)
		var other: Line = _yard(true, false)
		assert_true(other.from_state(JSON.parse_string(JSON.stringify(l.to_state()))))
		for v: Dictionary in l.vehicles:
			assert_lt(other.vehicle_xf(v["id"]).origin.distance_to(l.vehicle_xf(v["id"]).origin), 0.02, str(v["id"]))
			assert_eq(other.train_of(v["id"]), l.train_of(v["id"]))
		assert_eq(other.points, l.points)
		assert_eq(other.speed, 0.0)
		assert_gt(_play(other, other.route_for(Line.ORDER), 3.0, DT, Line.ORDER), -0.5, "and it goes on from there")
		assert_eq(other.made(Line.ORDER), 4)
	assert_eq(l.made(Line.ORDER), 4)
	var bad: Line = _yard()
	assert_false(bad.from_state({"trains": [[{"id": "engine", "len": 8.0, "track": "gone", "m": 3.0, "rev": false, "flip": false}]]}))
	assert_eq(bad.vehicles.size(), 5, "a save of other tracks changes nothing")


# --- The test player --------------------------------------------------------------------------------

func test_the_start_is_made_up_in_three_to_five_minutes() -> void:
	for fork: bool in [true, false]:
		var l: Line = _yard(fork)
		var moves: Array = l.route_for(Line.ORDER, "main", l.length("main") - 260.0)
		assert_true(l.route_ok)
		var t: float = _play(l, moves)
		gut.p("fork %s: %d moves, %.0f s" % [fork, moves.size(), t])
		assert_between(t, 150.0, 300.0)
		assert_eq(l.wagons(), Line.ORDER)
		assert_almost_eq(float(l.vehicle("engine")["m"]), l.length("main") - 260.0, 0.4)
		assert_eq(l.route_for(Line.ORDER).size(), 0)
		assert_true(l.route_ok, "nothing left to do")


func test_it_can_be_played_with_the_keys_alone_and_at_eight_times_the_speed() -> void:
	for dt: float in [DT, 8.0 / 60.0, 0.4]:
		var l: Line = _yard()
		assert_gt(_play(l, l.route_for(Line.ORDER), 3.0, dt, Line.ORDER, true), 0.0, "steps of %.2f" % dt)
		assert_eq(l.made(Line.ORDER), 4)
		assert_eq(_overlaps(l), "")


func test_every_order_can_be_made_and_every_wagon_put_away() -> void:
	var l: Line = _yard()
	for order: Array in [["glass", "saplings", "water", "soil"], ["water", "glass"], ["saplings", "soil", "glass"], ["soil", "water", "saplings", "glass"]]:
		assert_gt(_play(l, l.route_for(order), 3.0, DT, order), 0.0)
		assert_eq(l.wagons(), order)
		assert_eq(_overlaps(l), "")
	assert_gt(_play(l, l.route_put({"soil": "C", "water": "A", "saplings": "B", "glass": "A"})), 0.0)
	assert_true(l.wagons().is_empty())
	assert_eq(str(l.vehicle("soil")["track"]), "C")
	assert_eq(str(l.vehicle("saplings")["track"]), "B")


func test_wherever_the_wagons_stand_no_move_is_empty() -> void:
	for i: int in 60:
		var l: Line = _yard(i % 2 == 0, false)
		l.add_row(["water", "soil"], "A", 0, 3.0 + i * 0.37)
		l.add_row(["saplings", "glass"], "B", 0, 1.0 + i * 0.41)
		var moves: Array = l.route_for(Line.ORDER)
		assert_true(l.route_ok, "row %d" % i)
		assert_eq(moves.filter(func(m: Dictionary) -> bool: return m["do"] == "go" and m["touch"] == "" and m["metres"] < 0.01).size(), 0, "row %d" % i)


func test_no_way_is_said_so() -> void:
	var l: Line = _loop()
	l.add_vehicle("soil", 6.4, "main", 90.0)
	assert_eq(l.route_for(["soil"]).size(), 0)
	assert_false(l.route_ok, "a wagon in front of it, nothing to turn round in")
	assert_eq(l.route_for([], "main", 300.0).size(), 0)
	assert_false(l.route_ok, "it stands in the way")


func test_a_wagon_of_the_train_can_be_put_at_a_place() -> void:
	var l: Line = _loop()
	l.add_row(["a", "b"], "main", 0, 60.0 - 4.0 - 12.8)
	l.couple("engine", "b")
	assert_gt(_play(l, l.route_for([], "loop", 60.0, "a"), 11.0), 0.0)
	assert_eq(str(l.vehicle("a")["track"]), "loop")
	assert_almost_eq(float(l.vehicle("a")["m"]), 60.0, 0.4)
	assert_gt(_play(l, l.route_for([], "main", 160.0, "engine"), 11.0), 0.0, "back out and round")
	assert_almost_eq(float(l.vehicle("engine")["m"]), 160.0, 0.4)
	assert_eq(str(l.vehicle("engine")["track"]), "main")


func test_random_driving_never_overlaps_and_can_always_be_put_right() -> void:
	var wrong: String = _soak(0, 8)
	assert_eq(wrong, "")


## Drives about at random from start to end - 1; what went wrong, "" when nothing did.
func _soak(start: int, end: int) -> String:
	for run: int in range(start, end):
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + run
		var l: Line = _yard(run % 2 == 0)
		for part: int in 60:
			var throttle: float = [-1.0, -1.0, -0.5, 0.0, 1.0, 1.0, 0.4][rng.randi() % 7]
			var dt: float = [1.0 / 60.0, 0.05, 0.4][rng.randi() % 3]
			for id: String in l.points:
				if rng.randf() < 0.3:
					l.set_points(id, rng.randi() % 2)
			var t: float = rng.randf_range(1.0, 14.0)
			var look: float = 0.0
			while t > 0.0:
				l.step(throttle, {"max": 3.0 if run % 3 != 0 else 13.0}, dt)
				t -= dt
				look -= dt
				if look > 0.0:
					continue
				look = 0.3
				var bad: String = _overlaps(l) + _loose(l)
				if bad != "":
					return "run %d: %s" % [run, bad]
			if rng.randf() < 0.5:
				l.halt()
				var tr: Array = l.train_of("engine")
				if tr.size() > 1:
					var k: int = rng.randi() % (tr.size() - 1)
					l.uncouple(tr[k], tr[k + 1])
			if part % 5 == 4:
				l.halt()
				l.route_for(Line.ORDER)
				if not l.route_ok:
					return "run %d part %d has no way: %s" % [run, part, l.to_state()]
			if part % 20 == 19:
				if _play(l, l.route_for(Line.ORDER), 3.0, 0.05, Line.ORDER) < 0.0 or l.made(Line.ORDER) != 4:
					return "run %d part %d wasn't put right: %s" % [run, part, l.to_state()]
	return ""
