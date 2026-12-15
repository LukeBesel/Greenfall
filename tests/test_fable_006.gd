extends GutTest
## F006 payment and delivery regressions. Full frame replay at 5209783f.

var _grid: SphereGrid
var _terrain: SphereTerrain
var _flags: Dictionary
var _cur: Dictionary
var _stats: Dictionary
var _upgrades: Dictionary
var _income: Array[Vector2]


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_terrain = SphereTerrain.new(_grid, 7)


func before_each() -> void:
	_flags = GameState.flags
	_cur = GameState.currencies
	_stats = GameState.stats
	_upgrades = GameState.upgrades
	_income = GameState._income_log
	GameState._income_log = []
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.currencies = {"cubes": BigNum.from_float(0.0), "parts": BigNum.from_float(0.0)}


func after_each() -> void:
	GameState.flags = _flags
	GameState.currencies = _cur
	GameState.stats = _stats
	GameState.upgrades = _upgrades
	GameState._income_log = _income


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_grid.cell_count())
	var surface := SphereSurface.new(_grid.radius_m)
	surface.height_fn = _terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	return crew


## pid "verdance": the local line (120 s, full price, protected reserve). Else the campaign line (30 s).
func _line(pid: String, cap: int = 400) -> BotFabricator:
	var crew := _crew()
	var sites: Array = [{"cell": 100}, {"cell": 3000}]
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = pid
	f.set_process(false)
	var st := BotFabricator.state(pid)
	st["built"] = true
	st["mix"] = {"scoopie": 1}
	if pid == "verdance":
		st["protected"] = true
	f.cap = cap
	f.only_types = ["scoopie"]
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
	return f


func _give(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(parts)


## A listener that ticks the line again from inside a tick must not turn one payment into two robots.
func test_reentrant_tick_cannot_deliver_a_paid_order_twice() -> void:
	_give(1e9, 1e9)
	var f := _line("verdance")
	var build := f.build_seconds()
	var made := [0]
	f.robot_made.connect(func(_t: String) -> void: made[0] += 1)
	var again := func(_model: String, _price: Dictionary) -> void: f.tick(build)
	EventBus.fabricator_order_paid.connect(again)
	var c0 := GameState.get_currency("cubes").to_float()
	f.tick(build)
	EventBus.fabricator_order_paid.disconnect(again)
	var paid := roundi((c0 - GameState.get_currency("cubes").to_float()) / float(BotFabricator.robot_cost("scoopie", "verdance").cubes))
	var open := 1 if str(BotFabricator.state("verdance").cur) != "" else 0
	assert_eq(made[0] + open, paid, "robots delivered plus the one in assembly equal the payments")


## The same guard from the delivery side: a robot_made listener steps the line again.
func test_reentrant_tick_from_a_delivery_listener_stays_one_for_one() -> void:
	_give(1e9, 1e9)
	var f := _line("test_planet")
	var build := f.build_seconds()
	var made := [0]
	f.robot_made.connect(func(_t: String) -> void:
		made[0] += 1
		f.tick(build))
	var c0 := GameState.get_currency("cubes").to_float()
	for i: int in 5:
		f.tick(build)
	var paid := roundi((c0 - GameState.get_currency("cubes").to_float()) / float(BotFabricator.robot_cost("scoopie", "test_planet").cubes))
	var open := 1 if str(BotFabricator.state("test_planet").cur) != "" else 0
	assert_eq(made[0] + open, paid)
	assert_eq(made[0], 5, "one robot per outer step")
	f.tick(build)
	assert_eq(made[0], 6, "the guard is released after each step")
