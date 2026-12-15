extends GutTest
## F027: Plant and Water orders when the tile under an order changes before
## the robot gets there, or the seeds run out. No robot type has these jobs in
## data/robots.json today (planting was removed, tests/test_planting_gone.gd),
## so each case gives a real crew robot the job by hand and runs the real
## SphereCrew code for it.

const HUB := 100

static var _grid: SphereGrid
var crew: SphereCrew
var worked: Array[int] = []
var _money: Dictionary


func before_all() -> void:
	if _grid == null:
		_grid = SphereGrid.new()
		_grid.generate(5)
		_grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_money = GameState.currencies
	GameState.currencies = {"cubes": BigNum.zero()}
	worked = []


func after_each() -> void:
	GameState.currencies = _money


## All ground at `state` (1 bare clean soil, 2 planted, 3 watered).
func _crew(state: int) -> void:
	var cells := SphereCells.new(_grid.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(state)
	cells.refresh_all()
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_grid, cells, null, SphereSurface.new(_grid.radius_m))
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.rings = 6
	crew.spend_seeds = false  # no legacy-currency warnings in the log (see the seeds test)
	crew.cell_worked.connect(func(c: int) -> void: worked.append(c))


func _worker(role: String) -> Dictionary:
	var u: Dictionary = crew.spawn("multibot", 0, HUB)
	u["role"] = role
	return u


func _run(seconds: float, until: Callable = Callable()) -> void:
	var left := seconds
	while left > 0.0:
		crew.tick(0.25)
		left -= 0.25
		if until.is_valid() and until.call():
			return


func _paint(role: String, cells: Array) -> void:
	for c: int in cells:
		crew.set_zone_cell(role, c, true)


## A line of `n` cells leading away from the hub.
func _row(n: int) -> Array:
	var out := []
	for ring: int in range(2, 2 + n):
		out.append(_grid.cells_around(HUB, ring)[-1])
	return out


func test_a_tile_that_changed_twice_on_the_way_is_left_alone(role: String = use_parameters(["plant", "water"])) -> void:
	_crew(1 if role == "plant" else 2)
	var row := _row(4)
	_paint(role, row)
	var u := _worker(role)
	_run(30.0, func() -> bool: return str(u["mode"]) == "go")
	var first := int(u["job"])
	assert_true(row.has(first), "on its way to a painted tile")
	# Two changes between two crew ticks: the ground was treated without the
	# robot (it grew by itself, or Lumi did both steps).
	crew.cells.set_state(first, 2 if role == "plant" else 3)
	crew.cells.set_state(first, 3 if role == "plant" else 4)
	var before := crew.unit_dir(u)
	crew.tick(0.25)
	assert_ne(int(u["job"]), first, "the finished tile is dropped at the next tick, not after the drive and the work")
	assert_false(crew.is_claimed(first))
	assert_true(row.has(int(u["job"])), "and the robot is already on its way to an untreated neighbour")
	assert_lt(before.angle_to(crew.unit_dir(u)) * _grid.radius_m, 2.0)
	_run(600.0, func() -> bool: return not crew.zones.has(role))
	assert_false(worked.has(first), "no work was reported on the tile that needed none")
	assert_eq(worked.size(), 3, "each untreated tile was treated exactly once")
	assert_eq(float(u["log"]["planted" if role == "plant" else "watered"]), 3.0)
	assert_eq(crew.cells.state[first], 3 if role == "plant" else 4, "completed ground was not touched")
	assert_false(crew.zones.has(role), "the order is finished and cleared")


func test_a_tile_changing_under_the_tool_is_not_reworked(role: String = use_parameters(["plant", "water"])) -> void:
	_crew(1 if role == "plant" else 2)
	var row := _row(3)
	_paint(role, row)
	var u := _worker(role)
	_run(120.0, func() -> bool: return str(u["mode"]) == "work")
	var at := int(u["job"])
	crew.cells.set_state(at, 2 if role == "plant" else 3)
	crew.cells.set_state(at, 3 if role == "plant" else 4)
	_run(600.0, func() -> bool: return not crew.zones.has(role))
	assert_false(worked.has(at))
	assert_eq(crew.cells.state[at], 3 if role == "plant" else 4)
	assert_eq(worked.size(), 2)
	assert_eq(float(u["log"]["planted" if role == "plant" else "watered"]), 2.0)


func test_seeds_cannot_run_out_any_more() -> void:
	# "seeds" is a legacy currency name that resolves to cubes at a rate of 0
	# (core/currencies.gd): planting is always affordable and costs nothing.
	# The "out of seeds" stop in SphereCrew._find_job cannot be reached.
	GameState.currencies = {"cubes": BigNum.zero()}
	assert_true(Currencies.is_legacy("seeds") and not Currencies.is_currency("seeds"))
	assert_true(GameState.can_afford("seeds", BigNum.from_float(1.0)), "with nothing in the wallet")
	assert_true(GameState.spend("seeds", BigNum.from_float(1.0)))
	assert_eq(GameState.get_currency("cubes").to_float(), 0.0, "and nothing is charged")
	_crew(1)
	crew.spend_seeds = true
	var row := _row(3)
	_paint("plant", row)
	var u := _worker("plant")
	_run(600.0, func() -> bool: return not crew.zones.has("plant"))
	assert_false(crew.zones.has("plant"), "a planter with an empty wallet finishes its order")
	assert_eq(worked.size(), 3)
	assert_ne(str(u["idle"]), "out of seeds")


func test_two_planters_and_tiles_changing_at_random_treat_every_tile_once() -> void:
	for rng_seed: int in [27, 2027, 9]:
		var rng := RandomNumberGenerator.new()
		rng.seed = rng_seed
		seed(rng_seed)
		_crew(1)
		worked = []
		var area := Array(_grid.cells_around(HUB, 2)).filter(func(c: int) -> bool: return c != HUB)
		_paint("plant", area)
		_paint("water", area)
		_worker("plant")
		_worker("plant")
		_worker("water")
		var by_itself := {}
		for step: int in 12000:
			crew.tick(0.25)
			if step % 120 == 7:
				# A tile jumps one or two stages by itself between two ticks.
				var c: int = area[rng.randi_range(0, area.size() - 1)]
				var jump := rng.randi_range(1, 2)
				for k: int in jump:
					if crew.cells.state[c] < 3:
						crew.cells.set_state(c, crew.cells.state[c] + 1)
						by_itself[c] = int(by_itself.get(c, 0)) + 1
			if not crew.zones.has("plant") and not crew.zones.has("water"):
				break
		var times := {}
		for c: int in worked:
			times[c] = int(times.get(c, 0)) + 1
		var bad := 0
		for c: int in area:
			if crew.cells.state[c] != 3:
				bad += 1
			# Two stages a tile: the robots did what did not happen by itself.
			if int(times.get(c, 0)) + int(by_itself.get(c, 0)) != 2:
				bad += 1
		var by_robots := 0
		for c: int in area:
			by_robots += int(times.get(c, 0))
		gut.p("seed %d: %d tiles, %d stages by themselves, %d by robots, %d tiles wrong" % [rng_seed, area.size(), by_itself.values().reduce(func(a: int, b: int) -> int: return a + b, 0), by_robots, bad])
		assert_eq(bad, 0, "every tile ends watered, each stage done exactly once")
		assert_false(crew.zones.has("plant") or crew.zones.has("water"), "both orders finish")
		for c: int in area:
			assert_false(crew.is_claimed(c), "no finished tile stays claimed")
