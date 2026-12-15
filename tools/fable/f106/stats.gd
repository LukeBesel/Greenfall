extends RefCounted
## F106: collects probe rows and prints medians and 95th percentiles.

var waits: Array[float] = []
var dones: Array[float] = []
var nears: Array[float] = []
var transit: Array[float] = []
var transit_orders: Array[float] = []
var per_cell: Array[float] = []
var starve: Array[float] = []
var runs := 0
var unserved := 0
var near_unfinished := 0


func add(r: Dictionary, limit_s: float) -> void:
	runs += 1
	for w: float in r["wait"]:
		waits.append(minf(w, limit_s))
	for d: float in r["done"]:
		dones.append(minf(d, limit_s))
		if d == INF:
			unserved += 1
	if r["near_clean"] == INF:
		near_unfinished += 1
	starve.append(float(r["starve_max"]))
	nears.append(minf(float(r["near_clean"]), limit_s))
	transit.append(float(r["transit_m"]))
	transit_orders.append(float(r["transit_to_orders_m"]))
	per_cell.append(float(r["transit_m"]) / maxf(float(r["cells"]), 1.0))


static func pct(list: Array[float], q: float) -> float:
	if list.is_empty():
		return 0.0
	var s := list.duplicate()
	s.sort()
	return s[clampi(int(ceil(q * s.size())) - 1, 0, s.size() - 1)]


func line() -> String:
	return "runs %d | unattended while a cleaner swept s: p95 %.0f max %.0f | island unattended s: p50 %.0f p95 %.0f max %.0f | island done s: p50 %.0f p95 %.0f max %.0f (never %d) | beside-patch clean s: p50 %.0f p95 %.0f (never %d) | transit m: p50 %.0f p95 %.0f | transit to orders done m: p50 %.0f p95 %.0f | transit m per tile: p50 %.1f p95 %.1f" % [
		runs, pct(starve, 0.95), pct(starve, 1.0), pct(waits, 0.5), pct(waits, 0.95), pct(waits, 1.0), pct(dones, 0.5), pct(dones, 0.95), pct(dones, 1.0), unserved,
		pct(nears, 0.5), pct(nears, 0.95), near_unfinished, pct(transit, 0.5), pct(transit, 0.95),
		pct(transit_orders, 0.5), pct(transit_orders, 0.95), pct(per_cell, 0.5), pct(per_cell, 0.95)]
