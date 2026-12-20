extends GutTest
## [C315] The growth benchmark's false-positive and detection bounds (systems/claude2/c311/bench.gd),
## checked by seeded simulation against the analytic bound 1 / C(m + tail, tail).
## docs/claude2/C311.md section C315.

const B := preload("res://systems/claude2/c311/bench.gd")


func _walk(rng: RandomNumberGenerator, n: int, start: float, drift: float, jitter: float) -> Array:
	var ys: Array = []
	var y := start
	for i: int in n:
		ys.append(y)
		y += drift + rng.randfn(0.0, jitter)
	return ys


func _rate(trials: int, m: int, loops: int, drift: float, jitter: float, seed_: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var hits := 0
	for t: int in trials:
		var ctrl := _walk(rng, m + 1, 1000.0, 0.0, jitter)
		var loop := _walk(rng, loops, 1000.0, drift, jitter)
		if B.verdict(ctrl, loop)["verdict"] == "growth":
			hits += 1
	return float(hits) / trials


func test_bound_formula() -> void:
	assert_almost_eq(B.fp_bound(7), 1.0 / 120.0, 1e-9, "m=7, tail 3: 1/C(10,3)")
	assert_almost_eq(B.fp_bound(15, 3, 9), 9.0 / 816.0, 1e-9, "9 metrics, m=15")
	assert_eq(B.fp_bound(0), 1.0, "no control: no bound")


func test_no_growth_false_positive_rate_within_bound() -> void:
	for m: int in [5, 7, 11]:
		var r := _rate(4000, m, 6, 0.0, 3.0, 315 + m)
		var b := B.fp_bound(m)
		gut.p("C315 FP m=%d: observed %.4f bound %.4f (n=4000, gaussian steps sd 3)" % [m, r, b])
		# 4000 trials: allow 3 binomial sd over the bound
		assert_lte(r, b + 3.0 * sqrt(b * (1.0 - b) / 4000.0), "observed FP within the analytic bound")


func test_heavy_tailed_noise_also_within_bound() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3150
	var hits := 0
	var n := 4000
	for t: int in n:
		var ctrl: Array = [0.0]
		var loop: Array = [0.0]
		for i: int in 7:  # Cauchy-like steps: ratio of normals
			ctrl.append(ctrl[-1] + rng.randfn() / maxf(0.05, absf(rng.randfn())))
		for i: int in 5:
			loop.append(loop[-1] + rng.randfn() / maxf(0.05, absf(rng.randfn())))
		if B.verdict(ctrl, loop)["verdict"] == "growth":
			hits += 1
	var r := float(hits) / n
	var b := B.fp_bound(7)
	gut.p("C315 FP heavy tails m=7: observed %.4f bound %.4f" % [r, b])
	assert_lte(r, b + 3.0 * sqrt(b * (1.0 - b) / n))


func test_leak_above_noise_is_always_flagged() -> void:
	# jitter sd 1 -> control max |step| ~ 2-3; a leak of +8 per loop clears it every time
	var r := _rate(2000, 7, 6, 8.0, 1.0, 99)
	gut.p("C315 detection drift 8 sd 1 m=7: %.4f" % r)
	assert_gt(r, 0.99)


func test_production_shapes() -> void:
	var idle: Array = [305, 305, 305, 305, 305, 305, 305, 305]
	# C313 native: Settings bind_text listeners +4 per film
	assert_eq(B.verdict(idle, [305, 309, 313, 317, 321, 325, 329, 333])["verdict"], "growth")
	# C311 native: junk-view nodes saturating
	var ctrl_nodes: Array = [6294, 6294, 6295, 6294, 6294, 6294]
	assert_eq(B.verdict(ctrl_nodes, [6294, 6635, 6762, 6763, 6803, 6831, 6831, 6832])["verdict"] != "growth", true,
		"a cache that filled is not growth")
	# nodes outside the junk view: +-4 jitter
	assert_ne(B.verdict([5665, 5664, 5663, 5664, 5664, 5668], [5665, 5664, 5663, 5664, 5664, 5668])["verdict"], "growth",
		"the control itself is never growth")
