extends RefCounted
## C281-C285 (docs/claude2/C281.md): crew salvage backlog bench. One compact harness for the block.
## Derived from O027's haul bench (opus/O027-6762a034 @ 22ce3227, tools/opus/o027/haul_bench.gd):
## a fresh production SphereCrew on a given grid / cells copy / surface, advanced with
## SphereCrew.run_far (the far-record path every robot away from Lumi uses). Additions here:
##   - a schedule: {"t": s, "add": type_id, "n": k, "tier": t} spawns robots mid-run (a second
##     collector activated after a backlog formed, C283; an intervention, C285)
##   - per-sample series with the production hint (CrewTalk thresholds), made / hauled in the
##     sample window, the oldest waiting bale, and the backlog
##   - a per-bale ledger (birth t, value, pickup t) and the value each delivery paid (C284)
## Nothing here changes production code. Loaded at runtime (no class_name).

const PILE_NO_HAULER := 6  # CrewTalk.PILE_NO_HAULER at 6762a034
const PILE_PER_HAULER := 14  # CrewTalk.PILE_PER_HAULER at 6762a034

var grid: SphereGrid
var src_cells: SphereCells
var surface: SphereSurface
var planet: String = "verdance"
var hubs: PackedInt32Array = PackedInt32Array()
var depots: Dictionary = {}
var depot_points: Dictionary = {}
var blocked: Dictionary = {}
var rings: int = -1
var crossing: Variant = null
var home_hub: int = -1


## cfg: {hub, cleaners, haulers, clean_type, clean_tier, haul_tier, seconds, step, keep, seed,
##       sample_s, schedule: [{t, add, n, tier}], stop_when_clear: bool (stop at backlog <= clear_n
##       after the last scheduled event), clear_n}
func run(cfg: Dictionary) -> Dictionary:
	var sd: int = int(cfg.get("seed", 1))
	seed(sd)  # _drop_bale and rescans use the global RNG
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var hub: int = int(cfg["hub"])
	var cells := SphereCells.new(src_cells.n)
	cells.junk = src_cells.junk.duplicate()
	cells.state = src_cells.state.duplicate()
	cells.flags = src_cells.flags.duplicate()
	cells.biome = src_cells.biome.duplicate()
	cells.level = src_cells.level.duplicate()
	var crew := _new_crew(cells, hub)
	var keep: float = float(cfg.get("keep", 1.0))
	var lim_m: float = crew.region_m() + 60.0
	var dirty0 := 0
	for c: int in grid.cells_around(hub, crew.rings + 6):
		if grid.distance_m(c, hub) < lim_m and cells.is_dirty(c):
			if keep < 1.0 and rng.randf() >= keep:
				cells.set_junk(c, 0.0)
			else:
				dirty0 += 1
	var around: PackedInt32Array = grid.cells_around(hub, 1)
	var spawned := 0
	var spawn := func(type_id: String, tier: int) -> void:
		crew.spawn(type_id, tier, around[spawned % around.size()], hub)
		spawned += 1
	for i: int in int(cfg.get("cleaners", 1)):
		spawn.call(str(cfg.get("clean_type", "scoopie")), int(cfg.get("clean_tier", 0)))
	for i: int in int(cfg.get("haulers", 0)):
		spawn.call("haulbug", int(cfg.get("haul_tier", 0)))
	var schedule: Array = (cfg.get("schedule", []) as Array).duplicate()
	schedule.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["t"]) < float(b["t"]))
	var last_event_t: float = float(schedule.back()["t"]) if not schedule.is_empty() else 0.0
	var seconds: float = float(cfg.get("seconds", 3600.0))
	var step: float = float(cfg.get("step", 0.25))
	var sample_s: float = float(cfg.get("sample_s", 60.0))
	var clear_n: int = int(cfg.get("clear_n", 6))
	var tm: float = Hub.trade_mult()
	var born: Dictionary = {}  # id -> [t, value]
	var picked: Array[float] = []
	var pressed_value := 0.0
	var series: Array = []
	var next_sample := sample_s
	var made_prev := 0.0
	var hauled_prev := 0.0
	var hint_first := -1.0
	var backlog_max := 0
	var events_done: Array = []
	var cleared_at := -1.0
	var sleeps: Array = (cfg.get("sleep_at", []) as Array).duplicate()  # C284: hub sleep / wake times
	sleeps.sort()
	var sleep_log: Array = []
	var t := 0.0
	var wall0 := Time.get_ticks_msec()
	while t < seconds - 1e-6:
		while not schedule.is_empty() and float(schedule[0]["t"]) <= t + 1e-6:
			var ev: Dictionary = schedule.pop_front()
			for k: int in int(ev.get("n", 1)):
				spawn.call(str(ev["add"]), int(ev.get("tier", 0)))
			events_done.append({"t": t, "add": ev["add"], "n": int(ev.get("n", 1)), "backlog": crew.bales.size()})
		crew.run_far(step, step)
		t += step
		if not sleeps.is_empty() and float(sleeps[0]) <= t + 1e-6:
			sleeps.pop_front()
			var rep: Dictionary = _sleep(crew, cells, hub, bool(cfg.get("json", true)), born)
			crew = rep["crew"]
			rep.erase("crew")
			rep["t"] = t
			sleep_log.append(rep)
		var live: Dictionary = {}
		for b: Dictionary in crew.bales:
			var id := int(b["id"])
			live[id] = true
			if not born.has(id):
				born[id] = [t, float(b["value"])]
				pressed_value += float(b["value"])
		for id: int in born.keys():
			if not live.has(id) and (born[id] as Array).size() == 2:
				picked.append(t - float(born[id][0]))
				(born[id] as Array).append(t)
		backlog_max = maxi(backlog_max, crew.bales.size())
		if cleared_at < 0.0 and not events_done.is_empty() and t > last_event_t and crew.bales.size() <= clear_n:
			cleared_at = t
			if bool(cfg.get("stop_when_clear", false)):
				break
		if t >= next_sample - 1e-6:
			next_sample += sample_s
			var made := 0.0
			var hauled := 0.0
			var H := 0
			for u: Dictionary in crew.units:
				made += float(u["log"]["bales"])
				hauled += float(u["log"]["hauled"])
				if str(u["role"]) == "haul" and int(u["hub"]) == hub:
					H += 1
			var waiting := crew.bales_waiting(hub)
			var oldest := 0.0
			for b: Dictionary in crew.bales:
				oldest = maxf(oldest, t - float(born[int(b["id"])][0]))
			var hint := crew.bales.size() >= PILE_NO_HAULER + H * PILE_PER_HAULER and waiting >= PILE_NO_HAULER + H * PILE_PER_HAULER
			if hint and hint_first < 0.0:
				hint_first = t
			series.append({"t": t, "backlog": crew.bales.size(), "waiting": waiting, "made": made - made_prev, "hauled": hauled - hauled_prev,
				"oldest": oldest, "H": H, "hint": hint, "cleaned": crew.cells_cleaned()})
			made_prev = made
			hauled_prev = hauled
	var aboard := 0.0
	var aboard_n := 0
	var bales_made := 0.0
	var hauled_n := 0.0
	for u: Dictionary in crew.units:
		bales_made += float(u["log"]["bales"])
		hauled_n += float(u["log"]["hauled"])
		for v: float in u["carry"]:
			aboard += v
			aboard_n += 1
	var lying := 0.0
	var oldest_end := 0.0
	for b: Dictionary in crew.bales:
		lying += float(b["value"])
		oldest_end = maxf(oldest_end, t - float(born[int(b["id"])][0]))
	var delivered := crew.cashed / tm
	picked.sort()
	var dirty_left := 0
	for c: int in grid.cells_around(hub, crew.rings + 6):
		if grid.distance_m(c, hub) < lim_m and cells.is_dirty(c):
			dirty_left += 1
	var res := {
		"planet": planet, "hub": hub, "C": int(cfg.get("cleaners", 1)), "H": int(cfg.get("haulers", 0)), "keep": keep, "seed": sd,
		"sim_s": t, "dirty0": dirty0, "dirty_left": dirty_left, "bales_made": int(bales_made), "hauled": int(hauled_n),
		"waiting_end": crew.bales.size(), "backlog_max": backlog_max, "aboard_end": aboard_n,
		"wait_med_s": _q(picked, 0.5), "wait_p90_s": _q(picked, 0.9), "wait_max_s": _q(picked, 1.0), "oldest_end_s": oldest_end,
		"pressed_value": pressed_value, "delivered_value": delivered, "aboard_value": aboard, "lying_value": lying,
		"conservation_err": pressed_value - (delivered + aboard + lying),
		"hint_first_s": hint_first, "events": events_done, "cleared_at_s": cleared_at,
		"series": series, "wall_ms": Time.get_ticks_msec() - wall0, "sleeps": sleep_log, "cashed": crew.cashed,
	}
	crew.free()
	return res


func _new_crew(cells: SphereCells, hub: int) -> SphereCrew:
	var crew := SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, surface, null, null, planet)
	if rings > 0:
		crew.rings = rings
	crew.hub_cell = home_hub if home_hub >= 0 else hub
	crew.depot_cell = int(depots.get(crew.hub_cell, crew.hub_cell))
	crew.hubs = hubs.duplicate() if not hubs.is_empty() else PackedInt32Array([hub])
	crew.depots = depots.duplicate()
	crew.depot_points = depot_points.duplicate()
	crew.blocked = blocked.duplicate()
	if crossing != null and hub == crew.hub_cell:
		crew.crossing = crossing
	return crew


## C284: what a crew holds in value: [cashed, aboard (sum of every carry), lying (loose bales),
## aboard bale count, loads with 2+ bales aboard, carry lists per unit].
static func holdings(crew: SphereCrew) -> Dictionary:
	var aboard := 0.0
	var n := 0
	var multi := 0
	var carries: Array = []
	for u: Dictionary in crew.units:
		var c: Array = u["carry"]
		carries.append(c.duplicate())
		n += c.size()
		if c.size() >= 2:
			multi += 1
		for v: float in c:
			aboard += v
	var lying := 0.0
	var vals: Array = []
	for b: Dictionary in crew.bales:
		lying += float(b["value"])
		vals.append(float(b["value"]))
	return {"cashed": crew.cashed, "aboard": aboard, "lying": lying, "aboard_n": n, "multi_loads": multi, "carries": carries, "bale_values": vals}


## C284: the hub sleeps (crew saved with SphereCrew.to_dict, as OrbitCrews.save_crew does; optionally
## through JSON like a save file) and wakes (a fresh SphereCrew.from_dict, as restore_crew does).
## Bale ids are renumbered on load: the ledger follows them by list order.
func _sleep(old: SphereCrew, cells: SphereCells, hub: int, json: bool, born: Dictionary) -> Dictionary:
	var before := holdings(old)
	var d: Dictionary = old.to_dict()
	if json:
		d = JSON.parse_string(JSON.stringify(d))
	var crew := _new_crew(cells, hub)
	crew._bale_seq = old._bale_seq
	crew.from_dict(d)
	var remap: Dictionary = {}
	for i: int in mini(old.bales.size(), crew.bales.size()):
		remap[int(old.bales[i]["id"])] = int(crew.bales[i]["id"])
	for oid: int in remap:
		if not born.has(oid):
			continue  # pressed in this very step: the ledger registers it under its new id
		born[remap[oid]] = born[oid]
		born.erase(oid)
	var after := holdings(crew)
	for b: Dictionary in crew.bales:  # a bale the wake added or renumbered out of order: start its clock now
		if not born.has(int(b["id"])):
			born[int(b["id"])] = [-1.0, float(b["value"])]
	old.free()
	return {"crew": crew, "before": before, "after": after,
		"same": same_holdings(before, after), "units": [old_units_n(before), crew.units.size()],
		"bales_n": [(before["bale_values"] as Array).size(), crew.bales.size()]}


## Equal to 1e-9 per value (JSON keeps 15–17 significant digits; sums can differ in the last bit).
static func same_holdings(a: Dictionary, b: Dictionary) -> bool:
	for k: String in ["cashed", "aboard", "lying"]:
		if absf(float(a[k]) - float(b[k])) > 1e-9:
			return false
	for k: String in ["aboard_n", "multi_loads"]:
		if int(a[k]) != int(b[k]):
			return false
	if (a["bale_values"] as Array).size() != (b["bale_values"] as Array).size() or (a["carries"] as Array).size() != (b["carries"] as Array).size():
		return false
	for i: int in (a["bale_values"] as Array).size():
		if absf(float(a["bale_values"][i]) - float(b["bale_values"][i])) > 1e-9:
			return false
	for i: int in (a["carries"] as Array).size():
		var ca: Array = a["carries"][i]
		var cb: Array = b["carries"][i]
		if ca.size() != cb.size():
			return false
		for j: int in ca.size():
			if absf(float(ca[j]) - float(cb[j])) > 1e-9:
				return false
	return true


static func old_units_n(h: Dictionary) -> int:
	return (h["carries"] as Array).size()


static func _q(a: Array[float], q: float) -> float:
	if a.is_empty():
		return -1.0
	return a[clampi(int(ceil(q * a.size())) - 1, 0, a.size() - 1)]


## C285 detectors on a finished run's series. Each returns the first sample time it fires (-1: never).
## hint: the production rule (CrewTalk.needs_hauler's thresholds).
## trend(w, k): backlog rose in each of the last k windows of w samples AND made > hauled over them
##   by at least `margin` bales per minute (the "unbounded" signature: production outruns hauling).
## age(s): the oldest waiting bale is older than s seconds.
static func detect(series: Array, kind: String, p: Dictionary = {}) -> float:
	match kind:
		"hint":
			for s: Dictionary in series:
				if bool(s["hint"]):
					return float(s["t"])
		"trend":
			var w: int = int(p.get("w", 5))
			var k: int = int(p.get("k", 2))
			var margin: float = float(p.get("margin", 0.5))
			var floor_n: int = int(p.get("floor", 6))
			for i: int in range(w * k, series.size()):
				var ok := true
				for j: int in k:
					var a: Dictionary = series[i - (j + 1) * w]
					var b: Dictionary = series[i - j * w]
					if int(b["backlog"]) <= int(a["backlog"]):
						ok = false
						break
				if not ok:
					continue
				var made := 0.0
				var hauled := 0.0
				for j: int in range(i - w * k + 1, i + 1):
					made += float(series[j]["made"])
					hauled += float(series[j]["hauled"])
				var minutes: float = (float(series[i]["t"]) - float(series[i - w * k]["t"])) / 60.0
				if (made - hauled) / maxf(minutes, 0.01) >= margin and int(series[i]["backlog"]) >= floor_n:
					return float(series[i]["t"])
		"deficit":
			# C285 proposal: over the last w one-minute samples the crew pressed at least `rate` more
			# bales per minute than it delivered, and at least `floor` bales lie waiting.
			var w: int = int(p.get("w", 20))
			var rate: float = float(p.get("rate", 0.5))
			var floor_n: int = int(p.get("floor", 20))
			var net := 0.0
			for i: int in series.size():
				net += float(series[i]["made"]) - float(series[i]["hauled"])
				if i >= w:
					net -= float(series[i - w]["made"]) - float(series[i - w]["hauled"])
				if i + 1 >= w and net / float(w) >= rate and int(series[i]["backlog"]) >= floor_n:
					return float(series[i]["t"])
		"age":
			var lim: float = float(p.get("s", 600.0))
			for s: Dictionary in series:
				if float(s["oldest"]) > lim:
					return float(s["t"])
	return -1.0
