extends GutTest
## F115 · A lake with nothing left: what its idle Skimmers cost each second, and what wakes them.
## Real SphereCrew on the level-5 test globe (tests/test_sphere_crew.gd's fixture) with lakes of
## 1 to 91 hexes; counters sit in a subclass so the crew code itself is unchanged.

class CountCrew extends SphereCrew:
	var calls := 0
	var usec := 0
	var rechecks := 0   # the short "still empty" look at cells already known
	var floods := 0     # a full search of the yard that found nothing
	var found := 0      # a search that returned a hex
	var _rechecked := false
	var _depth := 0

	func _free_target(from: int, hub: int, lim: float, role: String, zone: Dictionary = {}, avoid: Dictionary = {}, bank_goal: bool = false, assigning: bool = false) -> int:
		if role != "skim":
			return super(from, hub, lim, role, zone, avoid, bank_goal, assigning)
		_rechecked = false
		var before := floods + rechecks
		var t0 := Time.get_ticks_usec()
		var c := super(from, hub, lim, role, zone, avoid, bank_goal, assigning)
		usec += Time.get_ticks_usec() - t0
		calls += 1
		if c >= 0:
			found += 1
		elif floods + rechecks == before and not zone.is_empty():
			floods += 1  # a zone search never rests: it floods every time
		return c

	func _still_empty(yard: Dictionary, role: String, start: int) -> bool:
		var e := super(yard, role, start)
		_rechecked = e
		return e

	func _rest_search(hub: int, role: String, lim: float) -> void:
		if role == "skim":
			if _rechecked:
				rechecks += 1
			else:
				floods += 1
		super(hub, role, lim)

	func zero() -> void:
		calls = 0
		usec = 0
		rechecks = 0
		floods = 0
		found = 0


const HUB := 100
var _g5: SphereGrid
var _t5: SphereTerrain
var crew: CountCrew
var cells: SphereCells
var lake: PackedInt32Array
var _money: Dictionary
var _flags: Dictionary
var _stats: Dictionary


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_money = GameState.currencies
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	GameState.currencies = _money
	GameState.flags = _flags
	GameState.stats = _stats


## A clean yard round HUB with a lake of `lake_rings` rings three hexes off; `boats` Skimmers.
func _yard(lake_rings: int, boats: int, dirty: bool = false) -> Array:
	cells = SphereCells.new(_g5.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.refresh_all()
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	crew = CountCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.rings = 10  # reach 182 m on this globe's 10 m hexes: about 1,000 hexes, a home yard's count
	var mid: int = _g5.cells_around(HUB, lake_rings + 2)[-1]
	lake = _g5.cells_around(mid, lake_rings)
	for c: int in lake:
		cells.set_state(c, 5)
		if dirty:
			cells.set_junk(c, 1.0)
	var out: Array = []
	for i: int in boats:
		out.append(crew.spawn("skimmer", 0, HUB, HUB))
	return out


func _idle(seconds: float, card: bool = false) -> void:
	var t := 0.0
	while t < seconds:
		crew.tick(0.25)
		if card:
			crew.can_employ_at(HUB, "skim")  # the objective card may ask every frame
		t += 0.25


func _all_idle(boats: Array) -> bool:
	for u: Dictionary in boats:
		if str(u["mode"]) != "idle" or int(u["job"]) >= 0:
			return false
	return true


func test_idle_cost_does_not_grow_with_the_lake() -> void:
	var rows: Array = []
	for rings: int in [0, 1, 2, 3, 4, 5]:
		for boats_n: int in [1, 4]:
			var boats := _yard(rings, boats_n)
			_idle(20.0)  # settle: first search, first rest
			assert_true(_all_idle(boats), "nothing to skim: every boat idle")
			crew.zero()
			var t0 := Time.get_ticks_usec()
			_idle(600.0, true)
			var wall := Time.get_ticks_usec() - t0
			rows.append([lake.size(), boats_n, crew.calls, crew.floods, crew.rechecks, crew.found, crew.usec, wall])
			print("[f115] lake %3d hexes, %d boats, 10 min idle: %5d asks, %d full searches, %3d short rechecks, %d jobs | search %.2f ms a minute, whole crew tick %.2f ms a minute" % [
				lake.size(), boats_n, crew.calls, crew.floods, crew.rechecks, crew.found, crew.usec / 1000.0 / 10.0, wall / 1000.0 / 10.0])
			assert_eq(crew.floods, 0, "lake %d, %d boats: no full search while the lake stays clean" % [lake.size(), boats_n])
			assert_eq(crew.found, 0)
			assert_true(_all_idle(boats), "still idle, no job taken")
			assert_eq(crew._claimed.size(), 0, "and nothing claimed")
			assert_lte(crew.rechecks, 320, "one short recheck about every 2 s for the yard, not per boat")
			crew.queue_free()
	# The short recheck walks the yard, not the lake: its cost must not follow the lake's size.
	var small: float = float(rows[0][6])
	var big: float = float(rows[rows.size() - 2][6])
	print("[f115] search time, no lake against a 91 hex lake (1 boat): %.2f ms against %.2f ms in 10 min" % [small / 1000.0, big / 1000.0])
	assert_lt(big, maxf(small, 1000.0) * 4.0, "the idle cost is the yard's, not the lake's")


func test_new_floating_junk_wakes_a_boat_within_seconds() -> void:
	var worst := 0.0
	for k: int in 48:
		var boats := _yard(3, 2)
		_idle(20.0 + 0.25 * float(k % 12) + float(k / 12))  # land the new junk at different points of the 2 s rest
		crew.zero()
		cells.set_junk(lake[(k * 5) % lake.size()], 1.0)  # nothing tells the crew: it has to notice
		var t := 0.0
		while t < 30.0 and _all_idle(boats):
			crew.tick(0.25)
			t += 0.25
		worst = maxf(worst, t)
		assert_lt(t, 30.0, "case %d: a boat took the new junk" % k)
		assert_eq(crew.found, 1, "case %d: one boat, one job" % k)
		crew.queue_free()
	print("[f115] new junk on a clean lake, no order: slowest wake %.2f s over 48 cases" % worst)
	assert_lte(worst, 4.0, "noticed within two rests")


func test_out_of_reach_junk_wakes_nobody() -> void:
	var boats := _yard(2, 3)
	_idle(20.0)
	crew.zero()
	var far: int = HUB
	for c: int in _g5.cells_around(HUB, 40):
		if _g5.distance_m(c, HUB) > crew.region_m() + 120.0:
			far = c
			break
	cells.set_state(far, 5)
	cells.set_junk(far, 1.0)
	_idle(300.0)
	print("[f115] junk %.0f m off (reach %.0f m), 5 min: %d asks, %d full searches, %d rechecks, %d jobs" % [_g5.distance_m(far, HUB), crew.region_m(), crew.calls, crew.floods, crew.rechecks, crew.found])
	assert_true(_all_idle(boats), "junk outside the yard's reach wakes nobody")
	assert_eq(crew.floods, 0, "and costs no full search")
	assert_eq(crew.found, 0)


func test_a_changed_order_wakes_at_once_and_an_empty_one_goes_quiet() -> void:
	var boats := _yard(3, 2)
	_idle(20.0)
	# An order on clean water: nothing to do. It may cost searches only until the paint is pruned.
	crew.zero()
	for c: int in lake.slice(0, 5):
		crew.set_zone_cell("skim", c, true)
	_idle(1.5)
	var burst := crew.floods
	assert_false(crew.zones.has("skim"), "paint on clean water is gone at the next zone check")
	crew.zero()
	_idle(120.0)
	print("[f115] empty order: %d full searches before the paint cleared, then %d in 2 min" % [burst, crew.floods])
	assert_lte(burst, 2 * boats.size(), "at most a search or two per boat while the paint lived")
	assert_eq(crew.floods, 0, "then quiet again")
	assert_true(_all_idle(boats))
	# An order on dirty water: taken without waiting out the rest.
	var slow := 0.0
	for k: int in 8:
		_idle(0.25 * float(k) + 4.0)
		for u: Dictionary in boats:
			assert_eq(str(u["mode"]), "idle")
		var c: int = lake[10 + k]
		cells.set_junk(c, 1.0)
		crew.set_zone_cell("skim", c, true)
		var t := 0.0
		while t < 10.0 and _all_idle(boats):
			crew.tick(0.25)
			t += 0.25
		slow = maxf(slow, t)
		var guard := 0.0
		while crew.water_dirty(c) and guard < 300.0:
			crew.tick(0.25)
			guard += 0.25
		assert_false(crew.water_dirty(c), "order %d done" % k)
		_idle(3.0)
	print("[f115] order on dirty water: slowest answer %.2f s over 8 orders" % slow)
	assert_lte(slow, 1.5, "an order is answered within a zone check, not a rest")


func test_exhausting_a_lake_ends_in_rest() -> void:
	var boats := _yard(2, 3, true)
	for c: int in lake:
		assert_lt(_g5.distance_m(c, HUB), crew.region_m(), "the whole lake is in reach")
	var t := 0.0
	var dirty := lake.size()
	while t < 3000.0 and dirty > 0:
		crew.tick(0.25)
		t += 0.25
		dirty = 0
		for c: int in lake:
			dirty += 1 if crew.water_dirty(c) else 0
	assert_eq(dirty, 0, "the lake came clean (%.0f s)" % t)
	_idle(10.0)
	assert_true(_all_idle(boats), "all three boats idle")
	for u: Dictionary in boats:
		assert_eq(float(u["hopper"]), 0.0, "last partial load pressed")
		assert_eq(str(u["idle"]), "no lake junk")
	assert_eq(crew._claimed.size(), 0)
	crew.zero()
	_idle(300.0)
	print("[f115] after the last hex (%.0f s): 5 min idle = %d asks, %d full searches, %d rechecks" % [t, crew.calls, crew.floods, crew.rechecks])
	assert_eq(crew.floods, 0, "an exhausted lake asks for no new search")
	assert_false(crew.can_employ_at(HUB, "skim"), "and the yard no longer offers a Skimmer job")
