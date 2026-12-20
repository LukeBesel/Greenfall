extends GutTest
## C283 (docs/claude2/C281.md): clearance time after activating a second collector (Haul Bug).
## Fixture grid (level 5, two hubs, rings 8) with the production SphereCrew driven by run_far,
## through tools/claude2/c281/backlog_bench.gd. Simulated result (far records), not play.

const Bench := preload("res://tools/claude2/c281/backlog_bench.gd")
const HOME := 100
const AWAY := 3000

var grid: SphereGrid
var _saved: Array


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_saved = [GameState.currencies, GameState.stats, GameState.flags, GameState._income_log, SphereCrew.active]
	GameState.currencies = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _saved[0]
	GameState.stats = _saved[1]
	GameState.flags = _saved[2]
	GameState._income_log = _saved[3]
	SphereCrew.active = _saved[4]


static func surface_for(g: SphereGrid) -> SphereSurface:
	var surface := SphereSurface.new(g.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return g.centers[c]
	return surface


static func bench_for(g: SphereGrid) -> RefCounted:
	var b: RefCounted = Bench.new()
	b.grid = g
	b.src_cells = SphereCells.new(g.cell_count())
	b.surface = surface_for(g)
	b.hubs = PackedInt32Array([HOME, AWAY])
	b.rings = 8
	b.home_hub = HOME
	return b


func _line(tag: String, r: Dictionary) -> String:
	var ev: String = str(r.events[0]) if not (r.events as Array).is_empty() else "-"
	return "%s made %d hauled %d end %d max %d cleared_at %.0f hint %.0f p90 %.0f oldest %.0f ev %s" % [tag, r.bales_made, r.hauled,
		r.waiting_end, r.backlog_max, r.cleared_at_s, r.hint_first_s, r.wait_p90_s, r.oldest_end_s, ev]


## 3:1 builds a backlog; a second Mk I collector at 20 min drains it. The same crew without the
## second collector never drains. Nothing is lost on either side.
func test_second_collector_drains_a_three_to_one_backlog() -> void:
	var b := bench_for(grid)
	var base := {"hub": HOME, "cleaners": 3, "haulers": 1, "seconds": 3600.0, "step": 0.25, "seed": 5, "sample_s": 60.0}
	var control: Dictionary = b.run(base)
	var cfg := base.duplicate(true)
	cfg["schedule"] = [{"t": 1800.0, "add": "haulbug", "n": 1}]
	var second: Dictionary = b.run(cfg)
	gut.p(_line("3:1 control", control))
	gut.p(_line("3:1 +1 @1800", second))
	for r: Dictionary in [control, second]:
		assert_almost_eq(float(r.conservation_err), 0.0, 1e-6, "pressed = delivered + aboard + lying")
	var at: int = int((second.events as Array)[0]["backlog"])
	assert_gt(at, 15, "a backlog had formed when the second collector arrived")
	assert_gt(float(second.cleared_at_s), 1800.0, "it drains to the pickup floor")
	assert_lt(int(second.waiting_end), int(control.waiting_end), "fewer bales lying at the hour")
	assert_gt(int(control.waiting_end), at, "without it the backlog keeps growing")
	var drain_s: float = float(second.cleared_at_s) - 1800.0
	gut.p("C283 drain %d bales in %.0f s (%.2f bales/min net)" % [at, drain_s, at / maxf(drain_s / 60.0, 0.01)])


## The steady backlog a crew of C:H keeps when it starts at that ratio: p90 of the second half-hour.
func _steady(b: RefCounted, C: int, H: int) -> Dictionary:
	var r: Dictionary = b.run({"hub": HOME, "cleaners": C, "haulers": H, "seconds": 3600.0, "step": 0.25, "seed": 5})
	var tail: Array[float] = []
	for s: Dictionary in r.series:
		if float(s["t"]) > 1800.0:
			tail.append(float(s["backlog"]))
	tail.sort()
	var growth: float = float((r.series as Array).back()["backlog"]) - float(r.series[29]["backlog"])
	return {"p90": Bench._q(tail, 0.9), "growth_per_30min": growth, "end": r.waiting_end}


## Clearance time against backlog size: a second (or third) collector activated at 10-40 min.
## "Cleared" = the backlog is back at the level the new ratio keeps from a fresh start (p90 of its
## second half-hour, at least 6). A ratio that still grows from a fresh start never clears.
func test_clearance_time_scales_with_backlog() -> void:
	var b := bench_for(grid)
	for pair: Array in [[3, 1, 1], [4, 1, 1], [4, 1, 2], [6, 2, 1]]:
		var C: int = pair[0]
		var H0: int = pair[1]
		var add: int = pair[2]
		var st := _steady(b, C, H0 + add)
		var floor_n := maxi(6, int(ceil(float(st.p90))))
		gut.p("C283 steady %d:%d from start: p90 %.0f, growth in 2nd half-hour %+.0f, end %d" % [C, H0 + add, st.p90, st.growth_per_30min, st.end])
		for t0: float in [600.0, 1200.0, 1800.0, 2400.0]:
			var r: Dictionary = b.run({"hub": HOME, "cleaners": C, "haulers": H0, "seconds": 9000.0, "step": 0.25, "seed": 5,
				"schedule": [{"t": t0, "add": "haulbug", "n": add}], "stop_when_clear": true, "clear_n": floor_n})
			var at: int = int((r.events as Array)[0]["backlog"])
			var drain: float = float(r.cleared_at_s) - t0 if float(r.cleared_at_s) > 0.0 else -1.0
			gut.p("C283 %d:%d -> %d:%d at %4.0f s backlog %3d -> floor %d in %5.0f s (%s)" % [C, H0, C, H0 + add, t0, at, floor_n, drain,
				("already at or under the floor" if at <= floor_n else "%.1f bales/min net" % ((at - floor_n) / maxf(drain / 60.0, 0.01))) if drain >= 0.0 else "never within 9000 s"])
			assert_almost_eq(float(r.conservation_err), 0.0, 1e-6)
			if float(st.growth_per_30min) <= 3.0:
				assert_gt(drain, -0.5, "%d:%d is bounded from a fresh start, so it clears an inherited backlog of %d" % [C, H0 + add, at])
