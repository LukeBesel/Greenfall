extends GutTest
## Night shift as numbers (planet/planets/anvil/night_cable.gd, night_board.gd, night_words.gd and the
## places in night.json): the cable runs round corners the way he walked, every line and both boards can be
## finished from every state a player can reach, and every text the chapter asks for is there, in plain words.

const Night := preload("res://planet/planets/anvil/night_shift.gd")
const Cable := preload("res://planet/planets/anvil/night_cable.gd")
const Board := preload("res://planet/planets/anvil/night_board.gd")
const Words := preload("res://planet/planets/anvil/night_words.gd")

var cfg: Dictionary
var blocks: Array[PackedVector2Array]


func before_all() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(Night.PATH))
	blocks = Night.blocks_of(cfg, Night.GROW_M)


func _line(id: String) -> Cable:
	return Night.cable_of(cfg, id, blocks)


## One square house of 4 m in the middle of nothing, the drum west of it.
func _yard(metres: float = 60.0, drag: float = 60.0) -> Cable:
	var c := Cable.new()
	c.setup({"start": Vector2(-10, 0), "goal": "z", "metres": metres, "drag": drag, "pylons": {"n": Vector2(0, -8), "s": Vector2(0, 8), "z": Vector2(10, 0)},
		"blocks": [PackedVector2Array([Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)])]})
	return c


func _walk(c: Cable, way: Array[Vector2], step: float = 0.08) -> void:
	for to: Vector2 in way:
		while c.end.distance_to(to) > 0.001:
			c.move(c.end.move_toward(to, step))


func _all_free(c: Cable) -> bool:
	var at: Vector2 = c._anchor()
	for p: Vector2 in c.tail:
		if not c._is_free(at, p):
			return false
		at = p
	return c._is_free(at, c.end)


func test_the_cable_keeps_to_the_side_he_walked() -> void:
	for step: float in [0.08, 1.0, 5.0]:
		var c: Cable = _yard()
		c.take(c.start)
		_walk(c, [Vector2(0, -6), Vector2(10, 0)], step)
		assert_eq(c.tail, PackedVector2Array([Vector2(-2, -2), Vector2(2, -2)]), "north, step %.2f" % step)
		_walk(c, [Vector2(0, -6), Vector2(-10, 0.5)], step)
		assert_eq(c.tail.size(), 0, "back the same way: straight again")
		_walk(c, [Vector2(0, 6), Vector2(10, 0)], step)
		assert_eq(c.tail, PackedVector2Array([Vector2(-2, 2), Vector2(2, 2)]), "south, step %.2f" % step)


func test_once_round_the_house_costs_the_way_round() -> void:
	var c: Cable = _yard()
	c.take(c.start)
	_walk(c, [Vector2(0, -6), Vector2(6, 0), Vector2(0, 6), Vector2(-6, 0.0), Vector2(0, -6)])
	assert_eq(c.tail.size(), 5, "round four corners and the first again: %s" % c.tail)
	assert_gt(c.tail_m(), 24.0)
	assert_true(_all_free(c))


func test_he_can_go_as_far_as_the_drum_or_the_weight_lets_him() -> void:
	var c: Cable = _yard(30.0, 14.0)
	c.take(c.start)
	c.move(Vector2(-10, -13))
	assert_almost_eq(c.room(), 1.0, 0.001, "the weight on the ground")
	assert_false(c.empty())
	c.move(Vector2(0, -8))
	assert_true(c.hang("n"))
	assert_true(c.held, "he keeps the end")
	c.move(Vector2(0, -20))
	assert_almost_eq(c.room(), 14.0 - 12.0, 0.001, "a pylon carries all before it")
	assert_false(c.hang("n"), "not twice")
	assert_eq(c.take_down(), "n")
	assert_almost_eq(c.tail_m(), Vector2(10, -8).length(), 0.001)
	c.reset()
	assert_almost_eq(c.left(), 30.0, 0.001, "wound back: all of it")


func test_random_walks_never_pull_it_through_a_wall() -> void:
	seed(5)
	var worst: float = 0.0
	for id: String in Night.LINES:
		var c: Cable = _line(id)
		c.take(c.start)
		for k: int in 400:
			var to: Vector2 = c.end + Vector2.from_angle(randf() * TAU) * randf_range(0.5, 12.0)
			c.move(to)
			assert_true(_all_free(c), "%s step %d: %s to %s by %s, in a wall: %s" % [id, k, c._anchor(), c.end, c.tail, blocks.any(func(b: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(c.end, b))]) if not _all_free(c) else null
			worst = maxf(worst, c.way_m(c._anchor(), c.end) - c.tail_m())
	assert_lt(worst, 0.06, "never shorter than the shortest way round")


func test_a_save_keeps_the_cable() -> void:
	var c: Cable = _line("line2")
	c.take(c.start)
	assert_true(c.hang("b1"))
	c.move(Vector2(-150, 20))
	var d: Cable = _line("line2")
	assert_true(d.from_state(JSON.parse_string(JSON.stringify(c.to_state()))))
	assert_eq(d.hung, c.hung)
	assert_almost_eq(d.left(), c.left(), 0.01)
	c.move(Vector2(-140, 5))
	d.move(Vector2(-140, 5))
	assert_almost_eq(d.tail_m(), c.tail_m(), 0.01, "and goes on alike")
	assert_false(d.from_state({"hung": ["zz"], "spans": [[]]}), "other pylons: refused")
	assert_true(d.hung.is_empty())


## Every order of pylons he can hang: from each there is a way on, or one after taking some down.
func test_every_line_can_be_finished_from_everywhere() -> void:
	for id: String in Night.LINES:
		var c: Cable = _line(id)
		var seen: Array[int] = [0, 0]
		assert_false(c.plan().is_empty(), id)
		_try_all(c, id, seen)
		gut.p("%s: %d states, %d of them too long to finish without taking down; shortest %.1f of %.0f m" % [id, seen[0], seen[1], c.least(), c.metres])
		assert_lt(c.least(), c.metres - 1.5, "%s has a little to spare" % id)
		assert_eq(seen[1] > 0, id in ["line2", "line3"], "%s: a wrong way %s" % [id, "is there" if id in ["line2", "line3"] else "is not there"])


func _try_all(c: Cable, id: String, seen: Array[int]) -> void:
	seen[0] += 1
	if c.done():
		return
	var way: Array[String] = c.plan()
	if way.is_empty():
		seen[1] += 1
	else:
		var hangs: int = 0
		for p: String in way:
			hangs += 1 if _hang(c, p) else 0
		assert_true(c.done(), "%s: %s goes on with %s" % [id, c.hung, way])
		for k: int in hangs:
			c.take_down()
	for p: String in c.pylons:
		if not c.hung.has(p) and c.way_m(c._anchor(), c.pylons[p]) <= minf(c.metres - c.hung_m(), c.drag) and _hang(c, p):
			_try_all(c, id, seen)
			c.take_down()


## On the shortest way to a pylon, and up with it.
func _hang(c: Cable, p: String) -> bool:
	c.end = c._anchor()
	c.tail.clear()
	c._turns.clear()
	c.held = true
	for q: Vector2 in c.way_round(c.end, c.pylons[p]):
		c.move(q)
	return c.hang(p)


func test_he_is_slowed_softly_and_only_outwards() -> void:
	var out := Vector3.RIGHT
	assert_eq(Night.held_back(Vector3(4.6, 0, 0), out, 10.0, 2.4), Vector3(4.6, 0, 0), "far from the end: nothing")
	assert_eq(Night.held_back(Vector3(-4.6, 0, 2), out, -0.1, 2.4), Vector3(-4.6, 0, 2), "back: nothing")
	assert_almost_eq(Night.held_back(Vector3(3, 0, 2), out, 0.0, 2.4).z, 2.0, 0.001, "sideways: free")
	var x: float = 0.0
	var v: float = 4.6
	var most: float = 0.0
	for k: int in 600:  # he pushes on all the time, as sphere_motor.gd does it
		var was: float = v
		v = minf(v + 16.0 / 60.0, 4.6)
		v = Night.held_back(Vector3(v, 0, 0), out, 12.0 - x, 2.4).x
		most = maxf(most, was - v)
		x += v / 60.0
	assert_between(x, 11.8, 12.1, "he stops at the end")
	assert_lt(most * 60.0, 6.0, "never braked harder than a walk stops")


# --- The board ----------------------------------------------------------------------------------------------

func _board(id: String) -> Board:
	var d: Dictionary = cfg["boards"][id]
	var b := Board.new()
	b.setup(d["loads"], float(d["limit"]))
	return b


func _settle(b: Board) -> void:
	for k: int in 80:
		b.step(0.05)


## Every setting of the switches, breaker open or closed: plan() leads to all of them running, and it does so
## when it is really played.
func test_both_boards_can_be_finished_from_every_setting() -> void:
	for id: String in ["street", "share"]:
		var n: int = (cfg["boards"][id]["loads"] as Array).size()
		var longest: int = 0
		for mask: int in 1 << n:
			for shut: bool in [true, false]:
				var b: Board = _board(id)
				if shut and b._sum(mask, "run") > b.limit:
					continue
				for i: int in n:
					b.on[i] = (mask >> i) & 1
				b.breaker = shut
				var way: Array[int] = b.plan()
				longest = maxi(longest, way.size())
				for i: int in way:
					if i < 0:
						b.reset()
					else:
						b.flip(i)
					_settle(b)
				assert_true(b.all_run(), "%s from %d, breaker %s: %s" % [id, mask, shut, way])
		gut.p("%s: at most %d presses" % [id, longest])


func test_the_order_matters() -> void:
	for id: String in ["street", "share"]:
		var n: int = (cfg["boards"][id]["loads"] as Array).size()
		var good: int = 0
		var orders: Array = _orders(range(n))
		for o: Array in orders:
			var b: Board = _board(id)
			var held: bool = true
			for i: int in o:
				b.flip(i)
				_settle(b)
				held = held and b.breaker
			good += 1 if held else 0
		gut.p("%s: %d of %d orders hold" % [id, good, orders.size()])
		assert_between(good, 1, orders.size() / 2, id)


func _orders(of: Array) -> Array:
	if of.size() < 2:
		return [of]
	var out: Array = []
	for x: Variant in of:
		var rest: Array = of.duplicate()
		rest.erase(x)
		for o: Array in _orders(rest):
			out.append([x] + o)
	return out


func test_a_motor_starts_hard_and_eases_and_the_breaker_opens_and_keeps_the_switches() -> void:
	var b: Board = _board("street")
	b.flip(1)
	assert_eq(b.draw(), 8.0)
	assert_false(b.settled())
	_settle(b)
	assert_eq(b.draw(), 3.0)
	b.reset()
	b.flip(1)
	b.flip(0)
	b.flip(2)
	_settle(b)
	b.flip(1)
	var fell: bool = false
	for k: int in 20:
		fell = b.step(0.05) or fell
	assert_true(fell, "3 + 3 + 8 is more than 10")
	assert_eq(Array(b.on), [1, 1, 1])
	assert_eq(b.running(), 0)
	var c: Board = _board("street")
	c.from_state(JSON.parse_string(JSON.stringify(b.to_state())))
	assert_eq([c.on, c.breaker, c.known.keys()], [b.on, false, b.known.keys()])


# --- Places and words ------------------------------------------------------------------------------------------

func test_nothing_stands_in_a_wall_or_on_the_pad() -> void:
	var wide: Array[PackedVector2Array] = Night.blocks_of(cfg, 1.0)
	var at: Dictionary = {"notice": cfg["notice"], "poster": cfg["poster"]}
	for f: Dictionary in cfg["fuses"]:
		at["fuse %d" % int(f["amps"])] = f["at"]
	for id: String in cfg["lines"]:
		at["drum " + id] = cfg["lines"][id]["drum"]
		for p: String in cfg["lines"][id]["pylons"]:
			at[p] = cfg["lines"][id]["pylons"][p]
	for street: String in cfg["lights"]:
		for l: Dictionary in cfg["lights"][street]:
			if l["make"] in ["lamp", "pump"]:
				at["%s %s" % [l["make"], l["at"]]] = l["at"]
	for id: String in at:
		var p: Vector2 = Night._v(at[id])
		assert_between(p.length(), 72.0, 262.0, id)
		for k: PackedVector2Array in wide:
			assert_false(Geometry2D.is_point_in_polygon(p, k), "%s stands in a wall" % id)
		for other: String in at:
			if other != id and at[other] != at[id]:
				assert_gt(p.distance_to(Night._v(at[other])), 1.6, "%s and %s" % [id, other])


func test_every_text_is_there_in_plain_words() -> void:
	var all: Array[String] = []
	for id: String in ["take", "again", "hang", "goal", "join", "down", "wind", "sit", "main", "notice", "poster", "close", "open", "breaker"]:
		all.append(Words.prompt(id))
	for id: String in ["walk", "near", "heavy", "empty", "stretch", "goal1", "goal2", "goal3", "goal4", "starting", "tripped", "ready", "all"]:
		all.append(Words.hint(id))
	for id: String in ["lay", "choose", "leave"]:
		all.append(Words.key(id))
	for b: String in cfg["boards"]:
		for l: Dictionary in cfg["boards"][b]["loads"]:
			all.append(Words.consumer(str(l["id"])))
	for id: String in ["fuses", "line1", "line2", "line3", "line4", "street", "share", "clunk", "end"]:
		all.append(Words.toast(id))
	for id: String in ["found", "fuses", "line1", "board", "street", "too_long", "line2", "share", "shared", "box", "joined"]:
		all.append(Words.wren(id))
	all.append_array(Array(Words.closing()))
	assert_eq(Words.closing().size(), 5)
	for d: Dictionary in Words.letters().values():
		all.append(str(d["title"]))
		all.append(str(d["body"]))
	for t: String in all:
		assert_ne(t, "")
		for bad: String in ["!", "\u2014", "\u2013", " - ", "robot"]:
			assert_false(t.contains(bad), "%s in: %s" % [bad, t])
