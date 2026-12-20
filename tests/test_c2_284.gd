extends GutTest
## C284 (docs/claude2/C281.md): compacted loads (bales aboard a Haul Bug, 2+ per trip at higher
## tiers) and loose bales keep their value across a hub sleep: the crew saved with
## SphereCrew.to_dict (OrbitCrews.save_crew), through JSON like a save file, and woken with a fresh
## SphereCrew.from_dict (OrbitCrews.restore_crew), then run on. Fixture grid (level 5, two hubs,
## rings 8), production SphereCrew via run_far, tools/claude2/c281/backlog_bench.gd.
## Simulated result (far records), not play.

const Bench := preload("res://tools/claude2/c281/backlog_bench.gd")
const T283 := preload("res://tests/test_c2_283.gd")
const HOME := 100
const CREWS: Array = [[3, 1, 0], [4, 2, 2], [6, 3, 4]]  # cleaners, Haul Bugs, Haul Bug tier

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


func _sleeps(every: float, until: float) -> Array:
	var a: Array = []
	var t := every
	while t < until:
		a.append(t)
		t += every
	return a


## One awake run and one run with a hub sleep every 137 s (26 sleeps in the hour) per crew.
func test_sleep_keeps_cash_cargo_and_loose_bales_and_pay_per_bale() -> void:
	var b: RefCounted = T283.bench_for(grid)
	for c: Array in CREWS:
		var cfg := {"hub": HOME, "cleaners": c[0], "haulers": c[1], "haul_tier": c[2], "seconds": 3600.0, "step": 0.25, "seed": 284}
		var awake: Dictionary = b.run(cfg)
		cfg["sleep_at"] = _sleeps(137.0, 3600.0)
		cfg["json"] = true
		var r: Dictionary = b.run(cfg)
		var multi := 0
		var aboard := 0
		var diffs: Array = []
		for s: Dictionary in r.sleeps:
			multi += int(s.before.multi_loads)
			aboard += int(s.before.aboard_n)
			if not bool(s.same):
				diffs.append("t=%.0f bales %s units %s before %s after %s" % [s.t, str(s.bales_n), str(s.units), str(s.before), str(s.after)])
		var pa: float = float(awake.delivered_value) / maxf(1.0, float(awake.hauled))
		var ps: float = float(r.delivered_value) / maxf(1.0, float(r.hauled))
		gut.p("C284 %d:%d tier %d: %d sleeps, %d bales aboard at sleep (%d loads of 2+), %d mismatches | awake made %d hauled %d delivered %.2f (%.4f/bale) | slept made %d hauled %d delivered %.2f (%.4f/bale)" % [
			c[0], c[1], c[2], (r.sleeps as Array).size(), aboard, multi, diffs.size(), awake.bales_made, awake.hauled, awake.delivered_value, pa,
			r.bales_made, r.hauled, r.delivered_value, ps])
		assert_eq(diffs.size(), 0, "cash, every load aboard and every loose bale identical after wake:\n%s" % "\n".join(diffs.slice(0, 3)))
		assert_almost_eq(float(r.conservation_err), 0.0, 1e-6, "pressed = delivered + aboard + lying across all sleeps")
		assert_almost_eq(float(awake.conservation_err), 0.0, 1e-6)
		assert_almost_eq(ps, pa, 1e-6, "a slept crew is paid the same per delivered bale")
		if int(c[2]) >= 2:
			assert_gt(multi, 0, "compacted loads (2+ bales) were aboard at some sleep")
