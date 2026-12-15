extends GutTest
## F148 | Where the straight distance to a goal falls while Lumi walks into a dead end, on the
## real Verdance with the Wend, and a walking-distance field that cannot do that.
## Report: F148_REPORT=1.

const Search := preload("res://tools/fable/f148/dead_end_search.gd")
const Field := preload("res://systems/fable/f148/walk_field.gd")
const AROUND_HOME := 60  # rings of hexes searched for starts

var _s: RefCounted
var _starts: PackedInt32Array
var _goals := {}
var _report := OS.get_environment("F148_REPORT") != ""


func before_all() -> void:
	_s = Search.new()
	_s.build()
	_starts = _s.grid.cells_around(_s.home, AROUND_HOME)
	# Goals a player is sent to from Bellford: the home pad, the nearest other bases, and the
	# middle of the east bank (reached over the bridge).
	var east := Vector3.ZERO
	for c: int in _s.town.east_cells:
		if _s.globe.cells.state[c] != 5:
			east += _s.grid.centers[c]
	_goals = {"home pad": _s.home, "base 3 (1.9 km)": _s.hubs[3], "base 1 (2.1 km)": _s.hubs[1], "east bank": _s.grid.cell_at(east.normalized())}


func after_all() -> void:
	_s.free_all()


func _grown(goal: int) -> RefCounted:
	var f: RefCounted = _s.field(goal, 400000)
	f.grow(400000)
	return f


func test_following_the_number_ends_in_dead_ends_on_the_real_map() -> void:
	var total_misled := 0
	for name: String in _goals:
		for open: bool in ([false, true] if name == "east bank" else [false]):
			_s.bridge_open = open
			var goal: int = _goals[name]
			var f := _grown(goal)
			var r: Dictionary = _s.survey(goal, _starts, f)
			total_misled += int(r["misled"])
			var traps: Dictionary = r["traps"]
			var order := traps.keys()
			order.sort_custom(func(a: int, b: int) -> bool: return int(traps[a]["starts"]) > int(traps[b]["starts"]))
			if _report:
				print("F148 | goal %s%s | %d starts | number leads all the way: %d | into a dead end: %d (%.1f%%) | dead ends: %d | longest walk from a dead end / straight: x%.2f" % [
					name, " (bridge open)" if open else "", r["starts"], r["arrived"], r["misled"], 100.0 * r["misled"] / maxf(1.0, r["starts"]), traps.size(), r["worst_ratio"]])
				for e: int in order.slice(0, 3):
					var t: Dictionary = traps[e]
					print("F148 |   dead end: %d starts drain here | shown %d m | real walk %s | most walked for nothing %d m" % [
						t["starts"], roundi(t["straight_m"]), ("%d m" % roundi(t["walk_m"])) if float(t["walk_m"]) >= 0.0 else "no dry way", roundi(t["wasted_m"])])
			# The field never leads into one: stepping to the neighbour with the shortest walk arrives.
			var stuck := 0
			for e: int in traps:
				if f.metres(e) < 0.0:
					continue
				var at: int = e
				var guard := 0
				while at != goal and guard < 4000:
					var best := at
					for nb: int in _s.grid.neighbors(at):
						if _s.dry(nb) and f.metres(nb) >= 0.0 and f.metres(nb) < f.metres(best):
							best = nb
					if best == at:
						break
					at = best
					guard += 1
				stuck += 0 if at == goal else 1
			assert_eq(stuck, 0, "%s: from every dead end the walking distance leads out and home" % name)
	_s.bridge_open = false
	if total_misled > 0:
		pending("the straight distance leads %d starts into dead ends on the real map (docs/fable/F148.md)" % total_misled)


func test_the_walk_is_never_shorter_than_the_line_and_close_to_it_in_the_open() -> void:
	var goal: int = _goals["home pad"]
	var f := _grown(goal)
	var ratios: Array[float] = []
	var below := 0
	for c: int in _starts:
		if not _s.dry(c) or c == goal or f.metres(c) < 0.0:
			continue
		var line: float = _s.straight(c, goal)
		if f.metres(c) < line - 0.5:
			below += 1
		if _s.follow_number(c, goal)["arrived"]:
			ratios.append(f.metres(c) / maxf(line, 1.0))
	ratios.sort()
	var mid := ratios[ratios.size() / 2]
	var p95 := ratios[int(ratios.size() * 0.95)]
	if _report:
		print("F148 | open ground, %d starts that the number does lead home | walk / straight: median x%.3f, 95th x%.3f, most x%.3f" % [ratios.size(), mid, p95, ratios[-1]])
	assert_eq(below, 0, "a walk is never shorter than the straight line")
	assert_lt(mid, 1.06, "open ground reads within a few percent of today's number")


func test_growing_in_small_slices_gives_the_same_field_at_a_bounded_cost() -> void:
	var goal: int = _goals["home pad"]
	var whole: RefCounted = _s.field(goal, 6000)
	whole.grow(6000)
	var sliced: RefCounted = _s.field(goal, 6000)
	var times: Array[int] = []
	while not sliced.full() and not sliced.closed():
		var t0 := Time.get_ticks_usec()
		var n: int = sliced.grow(32)
		times.append(Time.get_ticks_usec() - t0)
		assert_lte(n, 32)
	var differ := 0
	for c: int in _s.grid.cells_around(goal, 30):
		if absf(whole.metres(c) - sliced.metres(c)) > 0.001:
			differ += 1
	assert_eq(differ, 0, "slices and one long call agree")
	times.sort()
	# How long until a start at a given distance is known, 32 hexes a frame.
	var reach := {}
	for want: float in [250.0, 500.0, 1000.0]:
		var far := -1
		for c: int in _starts:
			if _s.dry(c) and absf(_s.straight(c, goal) - want) < 12.0:
				far = c
				break
		var probe: RefCounted = _s.field(goal, 400000)
		var frames := 0
		while far >= 0 and probe.metres(far) < 0.0 and not probe.closed():
			probe.grow(32, far)
			frames += 1
		reach[int(want)] = frames
	if _report:
		print("F148 | cost of one 32-hex slice here: median %d us, 95th %d us, most %d us (%d slices) | frames at 32 hexes a frame until a start is known, by straight distance in m: %s" % [
			times[times.size() / 2], times[int(times.size() * 0.95)], times[-1], times.size(), reach])
	assert_gt(times.size(), 100)


func test_land_that_cannot_be_reached_is_reported_not_guessed() -> void:
	# A pond with an island: ring 3 round a hex far inland is made water for this field only.
	var centre: int = _goals["base 1 (2.1 km)"]
	var moat := {}
	var inner := {}
	for c: int in _s.grid.cells_around(centre, 2):
		inner[c] = true
	for c: int in _s.grid.cells_around(centre, 4):
		if not inner.has(c):
			moat[c] = true
	var f := Field.new(_s.grid, func(c: int) -> bool: return _s.dry(c) and not moat.has(c))
	f.aim(centre)
	f.grow(100000)
	assert_true(f.closed(), "the island is used up")
	assert_lt(f.settled, 40)
	var outside: int = _s.grid.cells_around(centre, 8)[-1]
	assert_eq(f.metres(outside), -1.0, "no number is invented for land across the water")
	f.aim(outside)
	assert_false(f.closed())
	f.grow(200, outside)
	assert_eq(f.metres(outside), 0.0)
