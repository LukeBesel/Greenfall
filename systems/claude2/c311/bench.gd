extends RefCounted
## [C315] Small repeatable growth benchmark with a distribution-free false-positive bound.
## Input: a CONTROL series (the same samples taken N times with no action between them: idle) and a
## LOOP series (one sample after each identical loop). Per metric:
##   noise  = the largest |step| the control showed (times `margin`, floor `floor_abs`)
##   growth = census.classify(loop, noise, tail) == "linear": every one of the last `tail` loop steps
##            rose by more than noise.
## False-positive bound (no growth, steps exchangeable with the control's): a flag needs the `tail`
## newest steps to be the `tail` largest of m + tail, so P(flag) <= 1 / C(m + tail, tail) per metric,
## and <= K / C(m + tail, tail) for K metrics (union bound). m = control steps. margin >= 1 only
## lowers it. `fp_bound` returns that number so a report can print it next to each verdict.
## True positive: a leak of d per loop is flagged whenever d > noise (each step rises by d +- jitter).

const C := preload("res://systems/claude2/c311/census.gd")

const METRICS: Array[String] = ["objects", "nodes", "nodes_outside_skip", "resources", "orphans",
	"mem_static", "listeners_total", "timers", "tweens"]


static func choose(n: int, k: int) -> float:
	var r := 1.0
	for i: int in k:
		r = r * float(n - i) / float(i + 1)
	return r


static func fp_bound(control_steps: int, tail: int = 3, metrics: int = 1) -> float:
	return minf(1.0, float(metrics) / choose(control_steps + tail, tail))


static func noise_of(ys: Array, margin: float = 1.0, floor_abs: float = 0.0) -> float:
	var m := 0.0
	for i: int in range(1, ys.size()):
		m = maxf(m, absf(float(ys[i]) - float(ys[i - 1])))
	return maxf(m * margin, floor_abs)


## One metric. Returns {verdict, noise, slope, fp}: verdict "growth" | "saturating" | "flat" | "noisy" | "short".
static func verdict(control: Array, loop: Array, tail: int = 3, margin: float = 1.0, floor_abs: float = 0.0) -> Dictionary:
	var noise := noise_of(control, margin, floor_abs)
	var c := C.classify(loop, noise, tail)
	return {"verdict": "growth" if c == "linear" else c, "noise": noise, "slope": C.fit(loop)["slope"],
		"fp": fp_bound(maxi(0, control.size() - 1), tail)}


## Census samples (runner.gd `_take` dictionaries) -> verdict per metric.
static func compare(control: Array, loop: Array, tail: int = 3, margin: float = 1.0) -> Dictionary:
	var out: Dictionary = {}
	for k: String in METRICS:
		var cy: Array = control.map(func(s: Dictionary) -> float: return float(s.get(k, 0)))
		var ly: Array = loop.map(func(s: Dictionary) -> float: return float(s.get(k, 0)))
		out[k] = verdict(cy, ly, tail, margin)
	out["_family_fp"] = fp_bound(maxi(0, control.size() - 1), tail, METRICS.size())
	return out
