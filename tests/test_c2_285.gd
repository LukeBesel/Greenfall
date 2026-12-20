extends GutTest
## C285 (docs/claude2/C281.md): earliest safe intervention when the backlog grows without bound.
## Fixture grid (level 5, two hubs, rings 8), production SphereCrew via run_far, through
## tools/claude2/c281/backlog_bench.gd. Simulated result (far records), not play.
##
## Ground truth per crew: run 7200 s; "unbounded" when the crew delivers under 92% of what it presses
## over the 2 h and more than 20 bales lie waiting at the end (a haul deficit, independent of the
## finite junk that flattens 8:1's curve). Detectors (Bench.detect) are scored on the whole 2 h:
##   - hint: production CrewTalk.needs_hauler thresholds (6 + 14 per Haul Bug waiting)
##   - trend: backlog rose over k consecutive windows of w minutes and made-hauled >= margin/min
##   - age: oldest waiting bale older than s seconds
##   - deficit: over the last w minutes pressed - delivered >= rate/min, with >= floor bales waiting
## "Safe" = never fires on a bounded crew. "Earliest" = smallest first-fire time on unbounded ones.

const Bench := preload("res://tools/claude2/c281/backlog_bench.gd")
const T283 := preload("res://tests/test_c2_283.gd")
const HOME := 100
const PICK := "deficit w30 r0.6 f20"
const CREWS: Array = [[1, 1], [2, 1], [3, 2], [4, 3], [5, 3], [3, 1], [4, 1], [4, 2], [6, 1], [6, 2], [8, 1]]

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


func _first_hour(series: Array) -> Array:
	return series.filter(func(s: Dictionary) -> bool: return float(s["t"]) <= 3600.0)


func _backlog_at(series: Array, t: float) -> int:
	for s: Dictionary in series:
		if float(s["t"]) >= t:
			return int(s["backlog"])
	return -1


func test_detectors_against_bounded_and_unbounded_crews() -> void:
	var b: RefCounted = T283.bench_for(grid)
	var detectors := {
		"hint": ["hint", {}],
		"trend w3 k2 m0.5": ["trend", {"w": 3, "k": 2, "margin": 0.5, "floor": 6}],
		"trend w5 k2 m0.5": ["trend", {"w": 5, "k": 2, "margin": 0.5, "floor": 6}],
		"trend w5 k3 m0.5": ["trend", {"w": 5, "k": 3, "margin": 0.5, "floor": 10}],
		"age 300": ["age", {"s": 300.0}],
		"age 600": ["age", {"s": 600.0}],
		"deficit w20 r0.5 f20": ["deficit", {"w": 20, "rate": 0.5, "floor": 20}],
		"deficit w20 r0.4 f20": ["deficit", {"w": 20, "rate": 0.4, "floor": 20}],
		"deficit w15 r0.5 f20": ["deficit", {"w": 15, "rate": 0.5, "floor": 20}],
		"deficit w30 r0.4 f20": ["deficit", {"w": 30, "rate": 0.4, "floor": 20}],
		"deficit w20 r0.5 f30": ["deficit", {"w": 20, "rate": 0.5, "floor": 30}],
		"deficit w40 r0.5 f20": ["deficit", {"w": 40, "rate": 0.5, "floor": 20}],
		"deficit w60 r0.4 f20": ["deficit", {"w": 60, "rate": 0.4, "floor": 20}],
		"deficit w30 r0.6 f20": ["deficit", {"w": 30, "rate": 0.6, "floor": 20}],
	}
	var verdict: Dictionary = {}  # detector -> {fp: [...], first: [...], missed: [...]}
	for name: String in detectors:
		verdict[name] = {"fp": [], "first": [], "missed": []}
	for pair: Array in CREWS:
		var r: Dictionary = b.run({"hub": HOME, "cleaners": pair[0], "haulers": pair[1], "seconds": 7200.0, "step": 0.25, "seed": 5})
		assert_almost_eq(float(r.conservation_err), 0.0, 1e-6)
		var at1: int = int(r.series[59]["backlog"])
		var at2: int = int(r.waiting_end)
		var unbounded := at2 > 20 and float(r.hauled) < 0.92 * float(r.bales_made)
		var fires: Array[String] = []
		for name: String in detectors:
			var d: Array = detectors[name]
			var t: float = Bench.detect(r.series, d[0], d[1])
			fires.append("%s=%s" % [name, "-" if t < 0.0 else "%.0f(b%d)" % [t, _backlog_at(r.series, t)]])
			if unbounded:
				if t < 0.0:
					verdict[name]["missed"].append("%d:%d" % pair)
				else:
					verdict[name]["first"].append(t)
			elif t >= 0.0:
				verdict[name]["fp"].append("%d:%d@%.0f" % [pair[0], pair[1], t])
		gut.p("C285 %d:%d backlog 1h %d 2h %d made/h %d hauled/h %d -> %s | %s" % [pair[0], pair[1], at1, at2, r.bales_made / 2, r.hauled / 2,
			"UNBOUNDED" if unbounded else "bounded", ", ".join(fires)])
	for name: String in detectors:
		var v: Dictionary = verdict[name]
		var first: Array = v.first
		first.sort()
		gut.p("C285 detector %-18s false positives %s, missed %s, first fire median %s max %s" % [name, str(v.fp), str(v.missed),
			"%.0f" % first[first.size() / 2] if not first.is_empty() else "-", "%.0f" % first.back() if not first.is_empty() else "-"])
	# Measured at 6762a034 seed 5 (docs/claude2/C281.md C285). No detector here is both early and
	# never-firing on a bounded crew: 5:3 is bounded over 2 h (98% delivered, 20 lying at the end) but
	# surges to ~50 lying bales near 73 min, and every detector fires on that surge.
	for name: String in verdict:
		assert_eq((verdict[name]["missed"] as Array).size(), 0, "%s catches every unbounded crew within 2 h" % name)
		assert_true(str(verdict[name]["fp"]).contains("5:3@"), "%s also fires on 5:3's surge" % name)
	assert_eq(str(verdict["hint"]["fp"]), str(["5:3@4380"]), "the production hint's only extra fire is 5:3 at ~50 lying bales")
	assert_eq(str(verdict[PICK]["fp"]), str(["5:3@3360"]), "the proposed deficit detector's only extra fire is the same surge")
	assert_gte((verdict["trend w5 k2 m0.5"]["fp"] as Array).size(), 3, "a short rising-trend detector fires on most bounded crews")
