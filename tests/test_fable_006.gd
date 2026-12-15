extends GutTest
## F006: the Bot Fabricator line under fixed step, jitter and long catch-up frames.
## Real BotFabricator, real SphereCrew deliveries, real wallet. Report: docs/fable/F006.md.

const Replay := preload("res://systems/fable/f006/line_replay.gd")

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


func _replay(pid: String, deltas: PackedFloat64Array, start: Vector2, opts: Dictionary = {}, cap: int = 400) -> Replay.Ledger:
	GameState.flags = {}
	_give(start.x, start.y)
	var f := _line(pid, cap)
	var led := Replay.run(f, deltas, opts)
	f.free()
	return led


func test_schedules_sum_to_the_same_elapsed_time() -> void:
	for spec: Array in [["fixed", Replay.FIXED_60], ["jitter", 0.0], ["catchup", 7.0], ["catchup", 1000.0]]:
		var total := 0.0
		for d: float in Replay.schedule(spec[0], 600.0, spec[1], 11):
			total += d
		assert_almost_eq(total, 600.0, 1e-6, str(spec))


## A wallet that affords hundreds of robots: one tick still pays once and delivers once,
## and no frame pattern beats one robot per full build time.
func test_rich_wallet_never_buys_more_than_elapsed_time_allows() -> void:
	for pid: String in ["verdance", "test_planet"]:
		var build := float(BotFabricator.settings(pid).build_s)
		var total := build * 20.0
		var price := BotFabricator.robot_cost("scoopie", pid)
		var runs := {"fixed60": Replay.schedule("fixed", total), "fixed10": Replay.schedule("fixed", total, 0.1),
			"catch 7s": Replay.schedule("catchup", total, 7.0), "catch 0.9 build": Replay.schedule("catchup", total, build * 0.9),
			"catch 1 build": Replay.schedule("catchup", total, build), "catch 3.5 builds": Replay.schedule("catchup", total, build * 3.5),
			"one frame": Replay.schedule("catchup", total, total)}
		for s: int in 6:
			runs["jitter %d" % s] = Replay.schedule("jitter", total, 0.0, 100 + s, 0.02 + 0.05 * s)
		for label: String in runs:
			var led := _replay(pid, runs[label], Vector2(1e9, 1e9))
			var tag := "%s %s" % [pid, label]
			assert_eq(led.faults, [] as Array[String], tag)
			assert_lte(led.max_paid_in_tick, 1, tag)
			assert_lte(led.max_made_in_tick, 1, tag)
			assert_lte(led.made, Replay.ceiling(total, build), tag + ": no more than one robot per build time")
			assert_almost_eq(float(led.spent.cubes), float(led.paid) * float(price.cubes), 0.5, tag + ": every debit is one quoted price")
			assert_almost_eq(float(led.spent.parts), float(led.paid) * float(price.parts), 0.5, tag)
			assert_lte(led.paid - led.made, 1, tag + ": at most one paid order in assembly")


## Income per delivered robot funds the next one. The whole frame's income lands before its
## tick, so a long frame can cross several prices at once.
func test_recursive_income_stays_bounded_in_every_frame_pattern() -> void:
	for pid: String in ["verdance", "test_planet"]:
		var build := float(BotFabricator.settings(pid).build_s)
		var price := BotFabricator.robot_cost("scoopie", pid)
		var total := build * 40.0
		# Each robot earns a full robot price every 2 builds: the fleet could double every 2 builds.
		var opts := {"rate": {"cubes": float(price.cubes) / (2.0 * build), "parts": float(price.parts) / (2.0 * build)}}
		var keep := BotFabricator.reserve_for(null, pid) if pid == "verdance" else {}
		var start := Vector2(float(price.cubes) + float(keep.get("cubes", 0.0)), float(price.parts) + float(keep.get("parts", 0.0)))
		var ref := _replay(pid, Replay.schedule("fixed", total), start, opts)
		assert_gt(ref.made, 10, "%s: the reference line does grow" % pid)
		var runs := {"fixed10": Replay.schedule("fixed", total, 0.1), "catch 0.5 build": Replay.schedule("catchup", total, build * 0.5),
			"catch 5 builds": Replay.schedule("catchup", total, build * 5.0), "one frame": Replay.schedule("catchup", total, total)}
		for s: int in 5:
			runs["jitter %d" % s] = Replay.schedule("jitter", total, 0.0, 300 + s, 0.02 + 0.08 * s)
		for label: String in runs:
			var led := _replay(pid, runs[label], start, opts)
			var tag := "%s %s" % [pid, label]
			assert_eq(led.faults, [] as Array[String], tag)
			assert_lte(led.max_paid_in_tick, 1, tag)
			assert_lte(led.made, ref.made + 1, tag + ": a rougher frame pattern gains at most the fixed step's rounding")
			assert_lte(led.made, Replay.ceiling(total, build), tag)
			if pid == "verdance":
				assert_gte(float(led.min_after_pay.cubes), float(keep.cubes) - 0.5, tag + ": the reserve survives every payment")
				assert_gte(float(led.min_after_pay.parts), float(keep.parts) - 0.5, tag)


## Ordinary play frames (4-50 ms with a few hitches) stay within one robot of the fixed step.
func test_jitter_matches_the_fixed_step_within_one_robot() -> void:
	for pid: String in ["verdance", "test_planet"]:
		var build := float(BotFabricator.settings(pid).build_s)
		var total := build * 30.0
		var ref := _replay(pid, Replay.schedule("fixed", total), Vector2(1e9, 1e9))
		for s: int in 8:
			var led := _replay(pid, Replay.schedule("jitter", total, 0.0, 500 + s, 0.02), Vector2(1e9, 1e9))
			assert_between(led.made, ref.made - 1, ref.made + 1, "%s seed %d" % [pid, s])
			assert_eq(led.same_tick_builds, 0, "%s seed %d: no robot is paid and delivered in one play frame" % [pid, s])


## Several prices arrive in a single frame while the fleet has one slot left.
func test_income_burst_at_the_last_slot_pays_once() -> void:
	var price := BotFabricator.robot_cost("scoopie", "verdance")
	var keep := BotFabricator.reserve_for(null, "verdance")
	var burst := [[50.0, float(keep.cubes) + float(price.cubes) * 9.0, float(keep.parts) + float(price.parts) * 9.0]]
	for step: float in [Replay.FIXED_60, 0.5, 40.0, 500.0]:
		var led := _replay("verdance", Replay.schedule("catchup", 1000.0, step), Vector2.ZERO, {"income": burst}, 1)
		assert_eq(led.faults, [] as Array[String], "step %s" % step)
		assert_eq(led.paid, 1, "step %s" % step)
		assert_eq(led.made, 1, "step %s" % step)
		assert_eq(led.refunds, 0, "step %s" % step)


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


## Long frames are the only way to pay and deliver in one step, and they deliver fewer robots, never more.
func test_long_frames_under_deliver_and_never_over_deliver() -> void:
	for pid: String in ["verdance", "test_planet"]:
		var build := float(BotFabricator.settings(pid).build_s)
		var total := build * 20.0
		var ref := _replay(pid, Replay.schedule("fixed", total), Vector2(1e9, 1e9))
		var last := ref.made + 1
		for k: float in [1.0, 2.0, 5.0, 20.0]:
			var led := _replay(pid, Replay.schedule("catchup", total, build * k), Vector2(1e9, 1e9))
			assert_eq(led.made, int(20.0 / k), "%s frames of %s builds: one robot per frame" % [pid, k])
			assert_lte(led.made, last, "%s: longer frames never add robots" % pid)
			last = led.made
