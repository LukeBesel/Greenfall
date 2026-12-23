extends GutTest
## Where a Skimmer's load comes ashore on the Wend, and what a full boat does when that bank is
## full. Real home yard, far records, half an hour on a river kept dirty.

var _yard: WendYard


func before_all() -> void:
	_yard = WendYard.new()
	_yard.build(self)


func after_all() -> void:
	_yard.free_all()


func _start(bridge: bool, boats: int, drivers: int) -> SphereCrew:
	seed(216)
	var crew := _yard.crew(bridge)
	add_child(crew)
	for c: int in _yard.waters(crew):
		crew.cells.set_junk(c, 1.0)
	for i: int in boats:
		crew.spawn("skimmer", 0, _yard.home, _yard.home)
	for i: int in drivers:
		crew.spawn("haulbug", 0, _yard.home, _yard.home)
	return crew


func _run(crew: SphereCrew, seconds: float) -> void:
	var waters := _yard.waters(crew)
	for k: int in int(seconds / 0.25):
		crew.tick(0.25)
		if k % 40 == 0:
			for c: int in waters:
				if not crew.water_dirty(c):
					crew.cells.set_junk(c, 1.0)


func _done(crew: SphereCrew) -> void:
	remove_child(crew)
	crew.free()


func _hauled(crew: SphereCrew) -> int:
	var n := 0.0
	for u: Dictionary in crew.units:
		if str(u["role"]) == "haul":
			n += float(u["log"]["hauled"])
	return int(n)


func _pressed(crew: SphereCrew) -> int:
	var n := 0.0
	for u: Dictionary in crew.units:
		if str(u["role"]) == "skim":
			n += float(u["log"]["bales"])
	return int(n)


func _shared(crew: SphereCrew) -> int:
	var n := 0
	for i: int in crew.bales.size():
		for j: int in i:
			if (crew.bales[i]["dir"] as Vector3).distance_to(crew.bales[j]["dir"]) * crew.surface.radius < 0.5:
				n += 1
				break
	return n


func test_repairing_the_bridge_does_not_slow_river_hauling() -> void:
	var got := {}
	for bridge: bool in [false, true]:
		for drivers: int in [1, 2]:
			var crew := _start(bridge, 2, drivers)
			_run(crew, 1800.0)
			got["%s %d" % [bridge, drivers]] = _hauled(crew)
			gut.p("bridge %s, %d drivers: pressed %d, delivered %d, waiting %d, paid %.0f" % ["repaired" if bridge else "broken",
				drivers, _pressed(crew), _hauled(crew), crew.bales.size(), crew.cashed])
			_done(crew)
	assert_gte(got["true 1"], int(got["false 1"]) - 2, "one driver delivers as much after the repair")
	assert_gte(got["true 2"], int(got["false 2"]) - 2, "two drivers too")


func test_every_load_lands_dry_on_a_road_to_the_scale() -> void:
	for bridge: bool in [false, true, false]:
		var crew := _start(bridge, 0, 0)
		for c: int in _yard.waters(crew):
			var k := crew.grid.cell_at(crew._shore_slot(c, _yard.home))
			if crew.cells.state[k] == 5 or not crew.can_haul(_yard.home, k):
				fail_test("water hex %d lands on %d with the bridge %s" % [c, k, bridge])
				_done(crew)
				return
			if not bridge and crew.crossing.east.has(k):
				fail_test("water hex %d lands across the broken bridge" % c)
		_done(crew)
	pass_test("all water hexes")


func test_the_banks_follow_the_bridge_and_new_buildings() -> void:
	var crew := _start(false, 0, 0)
	var waters := _yard.waters(crew)
	crew.haul_land(_yard.home)
	var t0 := Time.get_ticks_usec()
	crew._shore_slot(waters[0], _yard.home)
	gut.p("first load after a road change: %.1f ms" % ((Time.get_ticks_usec() - t0) * 0.001))
	for c: int in waters:
		crew._shore_slot(c, _yard.home)
	_yard.set_bridge(true)
	var fresh := _start(true, 0, 0)
	var differ := 0
	for c: int in waters:
		if not crew._shore_slot(c, _yard.home).is_equal_approx(fresh._shore_slot(c, _yard.home)):
			differ += 1
	assert_eq(differ, 0, "after the repair the running crew answers like a new one")
	_done(fresh)
	var bank := crew.grid.cell_at(crew._shore_slot(waters[0], _yard.home))
	t0 = Time.get_ticks_usec()
	crew.set_obstacles("hut", [[crew.grid.centers[bank], 9.0]])
	gut.p("a new building: %.1f ms" % ((Time.get_ticks_usec() - t0) * 0.001))
	assert_true(crew.blocked.has(bank))
	assert_ne(crew.grid.cell_at(crew._shore_slot(waters[0], _yard.home)), bank, "no load lands in a new building")
	_done(crew)


## Until the boat works on the river.
func _afloat(crew: SphereCrew, boat: Dictionary) -> void:
	for k: int in 1200:
		if str(boat["mode"]) == "work" and crew.cells.state[crew.unit_cell(boat)] == 5:
			return
		crew.tick(0.25)


## Fill the bank of `source` until the crew has no free spot left there.
func _fill(crew: SphereCrew, source: int) -> int:
	var n := 0
	while n < 400:
		var at := crew._free_shore_slot(crew._shore_anchor(source, _yard.home), _yard.home)
		if at == Vector3.ZERO:
			return n
		n += 1
		crew.bales.append({"id": 9000 + n, "cell": crew.grid.cell_at(at), "dir": at, "value": 1.0, "units": 1.0, "claimed": "", "info": {}})
	return n


func test_a_full_boat_waits_for_a_free_spot_and_then_lands_its_load() -> void:
	var crew := _start(true, 1, 0)
	var boat: Dictionary = crew.units[0]
	_afloat(crew, boat)
	var here := crew.unit_cell(boat)
	assert_eq(crew.cells.state[here], 5, "the boat is on the water")
	var room := _fill(crew, here)
	gut.p("%d loads fit on that bank" % room)
	assert_gt(room, 10)
	var before := crew.bales.size()
	crew._drop_job(boat)
	boat["hopper"] = crew._capacity(boat)
	boat["rescan"] = 0.0
	_run(crew, 30.0)
	assert_eq(crew.bales.size(), before, "nothing is stacked on a full bank")
	assert_eq(_shared(crew), 0)
	assert_eq(str(boat["idle"]), "bank full")
	assert_eq(float(boat["hopper"]), crew._capacity(boat), "the boat keeps its load")
	assert_ne(CrewTalk.line(crew, boat), "Looking for work.", "and says why it waits")
	assert_eq(CrewTalk.state(crew, boat), CrewTalk.HELP)
	crew.bales.pop_back()
	_run(crew, 5.0)
	assert_eq(_shared(crew), 0)
	assert_lt(float(boat["hopper"]), crew._capacity(boat), "a freed spot takes the load")
	assert_ne(str(boat["idle"]), "bank full")
	_done(crew)


## The last, half full load of a clean river waits for a spot too.
func test_a_part_load_waits_when_the_river_is_clean() -> void:
	var crew := _start(true, 1, 0)
	var boat: Dictionary = crew.units[0]
	_afloat(crew, boat)
	_fill(crew, crew.unit_cell(boat))
	crew._drop_job(boat)
	for c: int in _yard.waters(crew):
		crew.cells.set_junk(c, 0.0)
	boat["hopper"] = 1.0
	boat["rescan"] = 0.0
	for k: int in 40:
		crew.tick(0.25)
	assert_eq(_shared(crew), 0)
	assert_eq(float(boat["hopper"]), 1.0)
	assert_eq(str(boat["idle"]), "bank full")
	_done(crew)
