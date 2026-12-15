extends RefCounted
## F020: event-driven pacing. Instead of stepping the game, jump straight to the next goal
## transition: from the wallet at one transition, the next bill and the earning rate per load,
## say how many loads and seconds the player waits. Pure arithmetic, no game state touched.

const KEYS: Array[String] = ["cubes", "parts", "hexes"]


## Mean seconds, cubes, Parts and hexes per load over samples of one phase. A sample is
## {s, cubes, parts, hexes, reward}. Loads that paid a one-off goal reward are left out of the
## cube and Parts rates when other loads exist (a reward is not a rate).
static func rates(samples: Array) -> Dictionary:
	var out := {"s": 0.0, "cubes": 0.0, "parts": 0.0, "hexes": 0.0, "n": samples.size()}
	if samples.is_empty():
		return out
	var plain: Array = samples.filter(func(x: Dictionary) -> bool: return not bool(x.get("reward", false)))
	var money: Array = plain if not plain.is_empty() else samples
	for x: Dictionary in samples:
		out.s += float(x.s) / samples.size()
		out.hexes += float(x.hexes) / samples.size()
	for x: Dictionary in money:
		out.cubes += float(x.cubes) / money.size()
		out.parts += float(x.parts) / money.size()
	return out


## Loads and seconds until `bill` ({cubes, parts, hexes}) is met from `have`, at `rate`.
## binding: the requirement that sets the wait ("" when already met). `prior` gives a rate to use
## where the measured one is still zero. loads is -1 when a needed rate is zero in both (the
## model cannot see an end).
static func wait(have: Dictionary, bill: Dictionary, rate: Dictionary, prior: Dictionary = {}) -> Dictionary:
	var loads := 0
	var binding := ""
	for key: String in KEYS:
		var short: float = float(bill.get(key, 0.0)) - float(have.get(key, 0.0))
		if short <= 0.0:
			continue
		var per: float = float(rate.get(key, 0.0))
		if per <= 0.0:
			per = float(prior.get(key, 0.0))
		if per <= 0.0:
			return {"loads": -1, "seconds": INF, "binding": key}
		var n := ceili(short / per - 0.000001)
		if n > loads:
			loads = n
			binding = key
	return {"loads": loads, "seconds": loads * float(rate.get("s", 0.0)), "binding": binding}


## Error summary over stretches [{actual_s, predicted_s}]: mean absolute error, bias (mean signed
## error), totals, and the share of stretches predicted within `tolerance_s`.
static func score(stretches: Array, tolerance_s: float = 30.0) -> Dictionary:
	var out := {"n": 0, "mae_s": 0.0, "bias_s": 0.0, "actual_s": 0.0, "predicted_s": 0.0, "within": 0.0, "worst_s": 0.0, "worst": ""}
	for x: Dictionary in stretches:
		if is_inf(float(x.predicted_s)):
			continue
		var err: float = float(x.predicted_s) - float(x.actual_s)
		out.n += 1
		out.mae_s += absf(err)
		out.bias_s += err
		out.actual_s += float(x.actual_s)
		out.predicted_s += float(x.predicted_s)
		if absf(err) <= tolerance_s:
			out.within += 1.0
		if absf(err) > absf(float(out.worst_s)):
			out.worst_s = err
			out.worst = str(x.get("label", ""))
	if out.n > 0:
		out.mae_s /= out.n
		out.bias_s /= out.n
		out.within /= out.n
	return out


## The longest stretch by a field ("actual_s" or "predicted_s").
static func longest(stretches: Array, field: String) -> Dictionary:
	var best := {}
	for x: Dictionary in stretches:
		if is_inf(float(x[field])):
			continue
		if best.is_empty() or float(x[field]) > float(best[field]):
			best = x
	return best


## The event-driven estimate. Walks load by load (never frame by frame) and fires the events a
## steady rate misses:
##   - a finished block pays a lump (opts.hex_lump {cubes, parts}) each time whole hexes go up,
##   - the crew finishes blocks on the clock (opts.crew_hex_s hexes per second),
##   - goal rewards arrive as a stream (opts.reward {cubes, parts} per load, measured so far).
## `rate` is the plain per-load rate (loads without a lump). Returns as wait() plus `events`.
static func walk(have: Dictionary, bill: Dictionary, rate: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var cubes: float = float(have.get("cubes", 0.0))
	var parts: float = float(have.get("parts", 0.0))
	var hexes: float = float(have.get("hexes", 0.0))
	var lump: Dictionary = opts.get("hex_lump", {})
	var reward: Dictionary = opts.get("reward", {})
	var per_hex: float = float(rate.get("hexes", 0.0))
	if per_hex <= 0.0:
		per_hex = float(opts.get("hex_prior", 0.0))
	per_hex += float(opts.get("crew_hex_s", 0.0)) * float(rate.get("s", 0.0))
	var progress: float = float(opts.get("hex_fraction", 0.0))
	var events := 0
	var limit: int = int(opts.get("max_loads", 600))
	for n: int in limit + 1:
		var binding := ""
		if cubes < float(bill.get("cubes", 0.0)):
			binding = "cubes"
		elif parts < float(bill.get("parts", 0.0)):
			binding = "parts"
		elif hexes < float(bill.get("hexes", 0.0)):
			binding = "hexes"
		if binding == "":
			return {"loads": n, "seconds": n * float(rate.get("s", 0.0)), "binding": opts.get("_last", ""), "events": events}
		opts["_last"] = binding
		cubes += float(rate.get("cubes", 0.0)) + float(reward.get("cubes", 0.0))
		parts += float(rate.get("parts", 0.0)) + float(reward.get("parts", 0.0))
		progress += per_hex
		while progress >= 1.0:
			progress -= 1.0
			hexes += 1.0
			cubes += float(lump.get("cubes", 0.0))
			parts += float(lump.get("parts", 0.0))
			events += 1
	return {"loads": -1, "seconds": INF, "binding": opts.get("_last", ""), "events": events}
