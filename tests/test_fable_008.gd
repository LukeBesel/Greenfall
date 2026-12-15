extends GutTest
## F008: an expensive request at the head of the Fabricator queue hides affordable
## automatic work. Real BotFabricator, wallet, reserve and deliveries. Report: docs/fable/F008.md.

const Backfill := preload("res://systems/fable/f008/backfill.gd")

const STEP := 0.5
const HEAD := "multibot"

var _grid: SphereGrid
var _terrain: SphereTerrain
var _keep: Array


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_terrain = SphereTerrain.new(_grid, 7)


func before_each() -> void:
	_keep = [GameState.flags, GameState.currencies, GameState.stats, GameState._income_log, GameState.upgrades]
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState._income_log = []
	GameState.currencies = {"cubes": BigNum.from_float(0.0), "parts": BigNum.from_float(0.0)}


func after_each() -> void:
	GameState.flags = _keep[0]
	GameState.currencies = _keep[1]
	GameState.stats = _keep[2]
	GameState._income_log = _keep[3]
	GameState.upgrades = _keep[4]


## A Verdance line with protected funds, two Scoopies already made by the mix, and a Multibot requested.
func _line(extra_cubes: float, extra_parts: float) -> BotFabricator:
	GameState.flags = {}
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
	var sites: Array = [{"cell": 100}]
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = "verdance"
	f.set_process(false)
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["protected"] = true
	st["mix"] = {"scoopie": 2, "haulbug": 1}
	st["made"] = {"scoopie": 2}
	f.cap = 40
	f.only_types = ["scoopie", "haulbug", "multibot"]
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
	for i: int in 2:
		crew.spawn("scoopie", 0, 100, 100)
	var keep := f.reserve()
	GameState.currencies["cubes"] = BigNum.from_float(float(keep.cubes) + extra_cubes)
	GameState.currencies["parts"] = BigNum.from_float(float(keep.parts) + extra_parts)
	assert_true(f.prioritize(HEAD), "the request is accepted")
	return f


## income.call(clock, made: {type: n}) -> [cubes, parts] earned per second right now.
func _play(f: BotFabricator, governed: bool, total_s: float, income: Callable, stall_after: float = Backfill.STALL_S) -> Dictionary:
	var gov := Backfill.new()
	gov.stall_after = stall_after
	var st := BotFabricator.state("verdance")
	var keep := f.reserve()
	var out := {"paid_at": -1.0, "delivered_at": -1.0, "built": [] as Array[String], "bypass": 0, "faults": [] as Array[String],
		"earned": 0.0, "earned_at_pay": 0.0}
	var made := {}
	f.robot_made.connect(func(t: String) -> void:
		made[t] = int(made.get(t, 0)) + 1
		(out.built as Array).append(t)
		if t == HEAD and float(out.delivered_at) < 0.0:
			out.delivered_at = -2.0)
	var clock := 0.0
	while clock < total_s:
		clock += STEP
		var gain: Array = income.call(clock, made)
		if float(gain[0]) > 0.0:
			GameState.add_currency("cubes", BigNum.from_float(float(gain[0]) * STEP))
			out.earned += float(gain[0]) * STEP
		if float(gain[1]) > 0.0:
			GameState.add_currency("parts", BigNum.from_float(float(gain[1]) * STEP))
		var cubes0 := GameState.get_currency("cubes").to_float()
		var waiting: bool = float(out.paid_at) < 0.0
		if governed:
			gov.step(f, STEP)
		else:
			f.tick(STEP)
		var q: Array = st.get("queue", [])
		if waiting:
			if str(st.get("cur", "")) == HEAD:
				out.paid_at = clock
				out.earned_at_pay = out.earned
				if st.get("paid_request", "") != HEAD:
					(out.faults as Array).append("%.1f the request was built without its mark" % clock)
			elif q.is_empty() or str(q[0]) != HEAD:
				(out.faults as Array).append("%.1f the request left the head of the queue" % clock)
			elif st.get("requested", "") != HEAD:
				(out.faults as Array).append("%.1f the request lost its mark" % clock)
		if GameState.get_currency("cubes").to_float() < cubes0 - 1e-6:
			for id: String in keep:
				if GameState.get_currency(id).to_float() < float(keep[id]) - 0.5:
					(out.faults as Array).append("%.1f a payment went into the %s reserve" % [clock, id])
		if float(out.delivered_at) == -2.0:
			out.delivered_at = clock
	out.bypass = gov.total_bypassed
	out.log = gov.log
	return out


## Scoopies press bales but nobody carries them: income starts with the first Haul Bug.
func _needs_a_driver(_clock: float, made: Dictionary) -> Array:
	return [6.0, 0.6] if int(made.get("haulbug", 0)) > 0 else [0.0, 0.0]


func test_inversion_today_the_request_starves_while_a_driver_is_affordable() -> void:
	var f := _line(450.0, 45.0)
	assert_eq(f.order_shortfall("haulbug"), "", "a Haul Bug is affordable above the reserve")
	assert_ne(f.order_shortfall(HEAD), "", "the Multibot is not")
	var r := _play(f, false, 3600.0, _needs_a_driver)
	assert_eq(r.faults, [] as Array[String])
	assert_eq(float(r.paid_at), -1.0, "an hour on: never paid")
	assert_eq((r.built as Array).size(), 0, "and the line built nothing at all")


func test_backfill_breaks_the_starvation_and_serves_the_request() -> void:
	var f := _line(450.0, 45.0)
	var r := _play(f, true, 3600.0, _needs_a_driver)
	assert_eq(r.faults, [] as Array[String])
	assert_eq((r.built as Array).slice(0, 2), ["haulbug", HEAD], "one driver ahead, then the request; the mix resumes after it")
	assert_eq(int(r.bypass), 1)
	assert_almost_eq(float(r.log[0].t), Backfill.STALL_S + STEP, 1.0, "the mix steps in only after the stall time")
	assert_between(float(r.paid_at), 300.0, 600.0)
	assert_between(float(r.delivered_at), float(r.paid_at) + 119.0, float(r.paid_at) + 121.0)


func test_steady_income_never_triggers_a_backfill() -> void:
	var steady := func(_clock: float, _made: Dictionary) -> Array: return [2.0, 0.2]
	var base := _play(_line(450.0, 45.0), false, 3600.0, steady)
	var gov := _play(_line(450.0, 45.0), true, 3600.0, steady)
	assert_eq(gov.faults, [] as Array[String])
	assert_eq(int(gov.bypass), 0)
	assert_gt(float(base.paid_at), 0.0)
	assert_eq(float(gov.paid_at), float(base.paid_at), "identical service when the request is making progress")
	assert_eq(gov.built, base.built)


func test_no_backfill_when_nothing_cheaper_is_affordable() -> void:
	var f := _line(100.0, 20.0)  # under a Scoopie's price above the reserve
	var r := _play(f, true, 1200.0, func(_c: float, _m: Dictionary) -> Array: return [0.0, 0.0])
	assert_eq(r.faults, [] as Array[String])
	assert_eq(int(r.bypass), 0)
	assert_eq((r.built as Array).size(), 0)


func test_bypass_is_capped_per_request() -> void:
	var f := _line(5000.0, 0.0)  # plenty of cubes, Parts for cheap robots only, no income
	GameState.currencies["parts"] = BigNum.from_float(float(f.reserve().parts) + 130.0)
	var r := _play(f, true, 3600.0, func(_c: float, _m: Dictionary) -> Array: return [0.0, 0.0])
	assert_eq(r.faults, [] as Array[String])
	assert_eq(int(r.bypass), Backfill.MAX_BYPASS)
	assert_eq((r.built as Array).size(), Backfill.MAX_BYPASS, "then the line waits for the request again")
	assert_eq(float(r.paid_at), -1.0)


## Bounded income: at least `floor_rate` over every 300 s window, in bursts with droughts longer
## than the stall time, and backfilled robots earn nothing (worst case for the request).
func test_eventual_service_within_a_bound_on_seeded_bursty_traces() -> void:
	var build := 120.0
	var worst_delay := 0.0
	var bypasses := 0
	for sd: int in 12:
		var rng := RandomNumberGenerator.new()
		rng.seed = 800 + sd
		var bursts: Array[Vector2] = []   # (start, cubes per second) for 20 s
		var t := rng.randf_range(10.0, 200.0)
		while t < 7200.0:
			bursts.append(Vector2(t, rng.randf_range(4.0, 14.0)))
			t += rng.randf_range(100.0, 280.0)
		var trace := func(clock: float, _made: Dictionary) -> Array:
			for b: Vector2 in bursts:
				if clock > b.x and clock <= b.x + 20.0:
					return [b.y, b.y * 0.1]
			return [0.0, 0.0]
		var base := _play(_line(450.0, 45.0), false, 7200.0, trace)
		var gov := _play(_line(450.0, 45.0), true, 7200.0, trace)
		assert_eq(gov.faults, [] as Array[String], "seed %d" % sd)
		assert_gt(float(base.paid_at), 0.0, "seed %d: the trace funds the request without help" % sd)
		assert_gt(float(gov.paid_at), 0.0, "seed %d: still served with backfill" % sd)
		assert_lte(int(gov.bypass), Backfill.MAX_BYPASS, "seed %d" % sd)
		# The request is late by no more than the income the cheaper robots took, plus their builds.
		var spent := 0.0
		for row: Dictionary in gov.log:
			spent += float(BotFabricator.robot_cost(str(row.built), "verdance").cubes)
		assert_lte(float(gov.earned_at_pay), float(base.earned_at_pay) + spent + 14.0 * 20.0 + 1.0,
			"seed %d: paid once the trace has earned the bypass spend on top (within one burst)" % sd)
		assert_eq((gov.built as Array).count(HEAD), 1, "seed %d: the request is delivered once" % sd)
		worst_delay = maxf(worst_delay, float(gov.paid_at) - float(base.paid_at))
		bypasses += int(gov.bypass)
	gut.p("worst delay of the request across seeds: %.0f s, backfills: %d" % [worst_delay, bypasses])
	assert_lte(worst_delay, Backfill.MAX_BYPASS * (build + 400.0 / (4.0 * 20.0 / 280.0)) + 300.0)


## The price of the rule when a stall is only a drought: how late the request is, by stall time.
func test_longer_stall_time_trades_rescue_speed_for_fewer_false_backfills() -> void:
	var rows := {}
	for stall: float in [90.0, 180.0, 300.0]:
		var worst := 0.0
		var count := 0
		for sd: int in 6:
			var rng := RandomNumberGenerator.new()
			rng.seed = 800 + sd
			var bursts: Array[Vector2] = []
			var t := rng.randf_range(10.0, 200.0)
			while t < 7200.0:
				bursts.append(Vector2(t, rng.randf_range(4.0, 14.0)))
				t += rng.randf_range(100.0, 280.0)
			var trace := func(clock: float, _made: Dictionary) -> Array:
				for b: Vector2 in bursts:
					if clock > b.x and clock <= b.x + 20.0:
						return [b.y, b.y * 0.1]
				return [0.0, 0.0]
			var base := _play(_line(450.0, 45.0), false, 7200.0, trace)
			var gov := _play(_line(450.0, 45.0), true, 7200.0, trace, stall)
			worst = maxf(worst, float(gov.paid_at) - float(base.paid_at))
			count += int(gov.bypass)
		var rescue := _play(_line(450.0, 45.0), true, 3600.0, _needs_a_driver, stall)
		rows[stall] = [count, worst, float(rescue.paid_at)]
		gut.p("stall %3.0f s: %2d false backfills in 6 drought traces, request late by up to %4.0f s; starved line rescued, request paid at %4.0f s" % [stall, count, worst, float(rescue.paid_at)])
	assert_lte(int(rows[300.0][0]), int(rows[90.0][0]))
	assert_eq(int(rows[300.0][0]), 0, "droughts here are under 300 s: no false backfill")
	assert_gt(float(rows[300.0][2]), float(rows[90.0][2]), "and the rescue comes later")
	assert_gt(float(rows[300.0][2]), 0.0, "but it still comes")
