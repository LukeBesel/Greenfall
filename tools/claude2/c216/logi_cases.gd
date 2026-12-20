extends RefCounted
## C216-C220 (docs/claude2/C216.md): the block's cases, on any world. `ctx`:
##   {grid, cells (source: copied per run), surface, world {hubs, home, rings, depots,
##    depot_points, blocked, planet}, hub}
## The GUT test runs them on the level-5 fixture grid; real_probe.gd on a booted planet.
## Every result is a simulated result: production SphereCrew far records, no earned play.

const Lab := preload("res://tools/claude2/c216/logi_lab.gd")


static func crew_of(ctx: Dictionary, policy: String = "live") -> Lab.LedgerCrew:
	var crew: Lab.LedgerCrew = Lab.make_crew(ctx["grid"], Lab.copy_cells(ctx["cells"]), ctx["surface"], ctx["world"])
	crew.policy = policy
	return crew


static func haulers(crew: SphereCrew, hub: int = -1) -> Array:
	var out: Array = []
	for u: Dictionary in crew.units:
		if str(u["role"]) == "haul" and (hub < 0 or int(u["hub"]) == hub):
			out.append(u)
	return out


static func spawn_haulers(crew: SphereCrew, ctx: Dictionary, h: int, tier: int = 0, hub: int = -1) -> void:
	if hub < 0:
		hub = int(ctx["hub"])
	var around: PackedInt32Array = (ctx["grid"] as SphereGrid).cells_around(hub, 1)
	for i: int in h:
		crew.spawn("haulbug", tier, around[(i + 3) % around.size()], hub)


static func spawn_cleaners(crew: SphereCrew, ctx: Dictionary, c: int, hub: int = -1) -> void:
	if hub < 0:
		hub = int(ctx["hub"])
	var around: PackedInt32Array = (ctx["grid"] as SphereGrid).cells_around(hub, 1)
	for i: int in c:
		crew.spawn(str(ctx.get("clean_type", "scoopie")), 0, around[i % around.size()], hub)


## A production run with cleaners: its bale ledger is the "real pickup candidates".
## {crew (freed by the caller), odo, feed}
static func live_run(ctx: Dictionary, c: int, h: int, seconds: float, sd: int, policy: String = "live", props: Dictionary = {}) -> Dictionary:
	seed(sd)
	var crew := crew_of(ctx, policy)
	for k: String in props:
		crew.set(k, props[k])
	if ctx.has("prepare"):
		(ctx["prepare"] as Callable).call(crew)
	spawn_cleaners(crew, ctx, c)
	spawn_haulers(crew, ctx, h, int(ctx.get("haul_tier", 0)))
	var odo := {}
	Lab.run(crew, seconds, odo)
	return {"crew": crew, "odo": odo, "feed": Lab.feed_of(crew)}


## Haulers only, fed a fixed bale ledger (identical for every policy). Runs until every bale is
## delivered or `seconds` pass. {crew, odo, t_end, digest}
static func replay(ctx: Dictionary, feed: Array, h: int, seconds: float, sd: int, policy: String = "live", props: Dictionary = {}, until_empty: bool = true) -> Dictionary:
	seed(sd)
	var crew := crew_of(ctx, policy)
	for k: String in props:
		crew.set(k, props[k])
	spawn_haulers(crew, ctx, h, int(ctx.get("haul_tier", 0)))
	var odo := {}
	var t_end: float = Lab.run(crew, seconds, odo, feed, [0], until_empty)
	return {"crew": crew, "odo": odo, "t_end": t_end, "digest": Lab.digest(crew, odo, t_end)}


## Consecutive windows of `n` bales from a ledger, each re-based to start at t = 0.
static func windows(feed: Array, n: int, max_windows: int) -> Array:
	var out: Array = []
	var i := 0
	while i + n <= feed.size() and out.size() < max_windows:
		var w: Array = []
		var t0: float = float(feed[i]["t"])
		for j: int in n:
			var e: Dictionary = (feed[i + j] as Dictionary).duplicate()
			e["t"] = float(e["t"]) - t0
			w.append(e)
		out.append(w)
		i += n
	return out


# --- C216 ----------------------------------------------------------------------------------------

## Builds the time-expanded network over a production run's bales and checks that the run's own
## drives are a path in it.
static func c216(ctx: Dictionary, c: int, h: int, seconds: float, sd: int, slot_s: float) -> Dictionary:
	var live := live_run(ctx, c, h, seconds, sd)
	var crew: Lab.LedgerCrew = live["crew"]
	var feed: Array = live["feed"]
	var ids: Array = feed.map(func(e: Dictionary) -> int: return int(e["id"]))
	seed(sd)
	var probe := crew_of(ctx)
	spawn_haulers(probe, ctx, h, int(ctx.get("haul_tier", 0)))
	var w0 := Time.get_ticks_usec()
	var net: Dictionary = Lab.network(probe, haulers(probe), feed, seconds, slot_s)
	var build_ms := (Time.get_ticks_usec() - w0) / 1000.0
	var slots: int = net["slots"]
	var bad := 0
	var af: PackedInt32Array = net["arc_from"]
	var at: PackedInt32Array = net["arc_to"]
	for i: int in af.size():
		if at[i] % slots <= af[i] % slots or at[i] % slots < net["first_slot"][at[i] / slots] or af[i] % slots < net["first_slot"][af[i] / slots]:
			bad += 1
	var legs: Array = Lab.trace_legs(crew, haulers(crew), ids)
	var missing := 0
	var faster := 0
	var exact := 0
	var late: Array = []
	var model_m := 0.0
	for l: Dictionary in legs:
		var tk: int = net["ticks"][int(l["from"])][int(l["to"])]
		if tk < 0:
			missing += 1
			continue
		model_m += float(net["m"][int(l["from"])][int(l["to"])])
		var seen := int(round((float(l["t1"]) - float(l["t0"])) / Lab.STEP))
		if seen < tk:
			faster += 1
		elif seen == tk:
			exact += 1
		else:
			late.append((seen - tk) * Lab.STEP)
	var odo_m := 0.0
	for who: String in live["odo"]:
		if str(live["odo"][who]["role"]) == "haul":
			odo_m += float(live["odo"][who]["empty_m"]) + float(live["odo"][who]["loaded_m"])
	var dists: Array = []
	var hub_dir: Vector3 = crew.drop_dir(int(ctx["hub"]))
	for e: Dictionary in feed:
		dists.append(hub_dir.angle_to(e["dir"]) * crew.surface.radius)
	var res := {"case": "c216", "c": c, "h": h, "seconds": seconds, "seed": sd, "slot_s": slot_s, "bales": feed.size(), "places": net["places"],
		"slots": slots, "nodes": net["nodes"], "wait_arcs": net["wait_arcs"], "drive_arcs": net["drive_arcs"], "legs": net["legs"],
		"unreachable_legs": net["unreachable_legs"], "bad_arcs": bad, "build_ms": build_ms, "trace_legs": legs.size(), "missing": missing,
		"faster": faster, "exact": exact, "slower": late.size(), "slower_s": Lab.summary(late), "model_m": model_m, "odo_m": odo_m,
		"bale_dist_m": Lab.summary(dists), "picked": crew.picks.size(), "lying": crew.bales.size()}
	crew.free()
	probe.free()
	return res


# --- C217 ----------------------------------------------------------------------------------------

## For each window of `n` real bales: the live crew's empty metres against the exact minimum
## over all schedules that finish no later than the live crew did (same drivers, same starts,
## same fork, drivers leave for a bale only once it exists).
static func c217(ctx: Dictionary, feed: Array, h: int, n: int, max_windows: int, sd: int) -> Dictionary:
	var rows: Array = []
	var cap := SphereRobotKinds.bale_limit("haulbug", int(ctx.get("haul_tier", 0)))
	var solve_ms: Array = []
	for w: Array in windows(feed, n, max_windows):
		var rp := replay(ctx, w, h, 3600.0, sd)
		var crew: Lab.LedgerCrew = rp["crew"]
		var d: Dictionary = rp["digest"]
		seed(sd)
		var probe := crew_of(ctx)
		spawn_haulers(probe, ctx, h, int(ctx.get("haul_tier", 0)))
		var net: Dictionary = Lab.network(probe, haulers(probe), w, 60.0, 5.0, false)
		probe.free()
		# The live schedule priced on the network (must equal the odometer: model check).
		var ids: Array = []
		var born_ids: Array = crew.born.keys()
		born_ids.sort()
		ids = born_ids
		var legs: Array = Lab.trace_legs(crew, haulers(crew), ids)
		var model_empty := 0.0
		var model_total := 0.0
		var empty_legs := 0
		for l: Dictionary in legs:
			var m: float = float(net["m"][int(l["from"])][int(l["to"])])
			model_total += m
			if int(l["from"]) < 2 * h:  # from a start or a base: the fork is empty
				model_empty += m
				empty_legs += 1
		var t_max: float = float(d["makespan"])
		var w0 := Time.get_ticks_usec()
		var e_opt: Dictionary = Lab.Exact.solve(net, cap, "empty", true, t_max)
		var t_opt: Dictionary = Lab.Exact.solve(net, cap, "total", true, t_max)
		var e_free: Dictionary = Lab.Exact.solve(net, cap, "empty", true, INF)
		var mk: Dictionary = Lab.Exact.solve(net, cap, "makespan", true, INF)
		solve_ms.append((Time.get_ticks_usec() - w0) / 1000.0)
		rows.append({"n": n, "delivered": d["delivered"], "trips": d["trips"], "min_trips": int(ceil(float(n) / (cap))),
			"live_empty": d["empty_m"], "live_total": float(d["empty_m"]) + float(d["loaded_m"]), "model_empty": model_empty, "model_total": model_total,
			"empty_legs": empty_legs, "makespan": t_max, "opt_empty": e_opt["cost"], "opt_total": t_opt["cost"], "opt_empty_any_time": e_free["cost"],
			"opt_makespan": mk["cost"], "states": e_opt["states"], "labels": e_opt["labels"], "span": float(w[-1]["t"])})
		crew.free()
	return {"case": "c217", "h": h, "n": n, "cap": cap, "windows": rows.size(), "rows": rows, "solve_ms": Lab.summary(solve_ms)}


static func c217_summary(r: Dictionary) -> Dictionary:
	var avoid: Array = []
	var avoid_frac: Array = []
	var total_gap: Array = []
	var extra_trips: Array = []
	var mk_gap: Array = []
	var live_e := 0.0
	var opt_e := 0.0
	var live_t := 0.0
	var opt_t := 0.0
	var model_err := 0.0
	var undelivered := 0
	var below := 0
	for row: Dictionary in r["rows"]:
		if int(row["delivered"]) < int(row["n"]):
			undelivered += 1
			continue
		# The live schedule priced on the network's arcs (the solver's own metric); the
		# odometer is the independent check of that pricing.
		var le: float = float(row["model_empty"])
		var lt: float = float(row["model_total"])
		var a: float = le - float(row["opt_empty"])
		avoid.append(a)
		avoid_frac.append(a / maxf(le, 1.0))
		total_gap.append((lt - float(row["opt_total"])) / maxf(lt, 1.0))
		extra_trips.append(int(row["trips"]) - int(row["min_trips"]))
		mk_gap.append(float(row["makespan"]) - float(row["opt_makespan"]))
		live_e += le
		opt_e += float(row["opt_empty"])
		live_t += lt
		opt_t += float(row["opt_total"])
		model_err = maxf(model_err, absf(lt - float(row["live_total"])) / maxf(lt, 1.0))
		if a < -1e-6 or lt - float(row["opt_total"]) < -1e-6 or float(row["makespan"]) - float(row["opt_makespan"]) < -1e-6:
			below += 1
	return {"case": "c217s", "h": r["h"], "n": r["n"], "cap": r["cap"], "windows": r["windows"], "undelivered": undelivered, "live_below_optimum": below,
		"avoidable_empty_m": Lab.summary(avoid), "avoidable_empty_frac": Lab.summary(avoid_frac), "total_gap_frac": Lab.summary(total_gap),
		"extra_trips": Lab.summary(extra_trips), "makespan_gap_s": Lab.summary(mk_gap), "live_empty_m": live_e, "opt_empty_m": opt_e,
		"live_total_m": live_t, "opt_total_m": opt_t, "model_err_frac": model_err, "solve_ms": r["solve_ms"]}


# --- C218 ----------------------------------------------------------------------------------------

## Paints an edge-connected patch of dirty land `out_m` from the base, `n` cells, inside the
## base's haul reach (so this is not O027's D1: every bale can be hauled).
static func paint_patch(crew: SphereCrew, hub: int, out_m: float, n: int, toward: int = 0) -> Array[int]:
	var grid: SphereGrid = crew.grid
	var c: int = hub
	var seen := {hub: true}
	# Walk outward along one bearing.
	var nb0: PackedInt32Array = grid.neighbors(hub)
	var bearing: Vector3 = (grid.centers[nb0[toward % nb0.size()]] - grid.centers[hub]).normalized()
	while grid.distance_m(c, hub) < out_m:
		var best := -1
		var bs := -INF
		for nb: int in grid.neighbors(c):
			if seen.has(nb) or crew.cells.state[nb] == 5 or crew.blocked.has(nb):
				continue
			var sc: float = (grid.centers[nb] - grid.centers[c]).normalized().dot(bearing)
			if sc > bs:
				bs = sc
				best = nb
		if best < 0 or bs < 0.0:
			break
		c = best
		seen[c] = true
	var patch: Array[int] = []
	var front: Array[int] = [c]
	var got := {c: true}
	while not front.is_empty() and patch.size() < n:
		var x: int = front.pop_front()
		if crew.cells.is_dirty(x) and crew.cells.state[x] != 5 and not crew.blocked.has(x) and crew.can_haul(hub, x) and grid.distance_m(x, hub) < crew.region_m():
			patch.append(x)
		for nb: int in grid.neighbors(x):
			if not got.has(nb) and crew.cells.state[nb] != 5:
				got[nb] = true
				front.append(nb)
	for x: int in patch:
		crew.set_zone_cell("clean", x, true)
	return patch


## Cleaners called to a painted patch far from the scale, against `h` drivers, under one
## dispatch policy. Starvation = how long a bale lies before a driver takes it.
static func c218(ctx: Dictionary, c: int, h: int, seconds: float, sd: int, policy: String, props: Dictionary, out_m: float, patch_n: int) -> Dictionary:
	var info := {}
	var ctx2: Dictionary = ctx.duplicate()
	ctx2["prepare"] = func(crew: SphereCrew) -> void:
		info["patch"] = paint_patch(crew, int(ctx["hub"]), out_m, patch_n).size()
	var live := live_run(ctx2, c, h, seconds, sd, policy, props)
	var crew: Lab.LedgerCrew = live["crew"]
	var d: Dictionary = Lab.digest(crew, live["odo"], seconds)
	var in_patch := 0
	var zone: Dictionary = crew.zones.get("clean", {})
	for id: int in crew.born:
		in_patch += 0
	var stranded := 0
	for b: Dictionary in crew.bales:
		if not crew.can_haul(int(ctx["hub"]), int(b["cell"])):
			stranded += 1
	var waited_600 := 0
	for p: Dictionary in crew.picks:
		if float(p["wait"]) > 600.0:
			waited_600 += 1
	for b: Dictionary in crew.bales:
		if seconds - float(crew.born[int(b["id"])]["t"]) > 600.0:
			waited_600 += 1
	d["case"] = "c218"
	d["policy"] = policy
	d["props"] = props
	d["c"] = c
	d["h"] = h
	d["seed"] = sd
	d["patch"] = info.get("patch", 0)
	d["paint_left"] = zone.size()
	d["stranded"] = stranded
	d["starved_600"] = waited_600
	d["worst"] = maxf(float(d["wait_max"]), float(d["oldest_lying"]))
	crew.free()
	return d


# --- C219 ----------------------------------------------------------------------------------------

## One last bale where the drivers of several bases may all haul it, every driver idle at its own
## base. Who takes it, and how much farther than the nearest driver did the winner come?
## `trials` seeds; the bale's spot moves along the line between the bases.
static func c219(ctx: Dictionary, bases: PackedInt32Array, trials: int, sd: int, policy: String = "live", props: Dictionary = {}, per_base: int = 1) -> Dictionary:
	var grid: SphereGrid = ctx["grid"]
	var wins := {}
	var ratio: Array = []
	var extra: Array = []
	var nearest_won := 0
	var done := 0
	var no_spot := 0
	var paid_to_far := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	for t: int in trials:
		seed(sd * 1000 + t)
		var crew := crew_of(ctx, policy)
		for k: String in props:
			crew.set(k, props[k])
		# Roster order rotates with the trial so no base is always first in `units`.
		for i: int in bases.size():
			var hub: int = bases[(i + t) % bases.size()]
			spawn_haulers(crew, ctx, per_base, 0, hub)
		var odo := {}
		Lab.run(crew, 3.0 + rng.randf() * 2.0, odo)  # every driver idle, rescan timers out of phase
		# A spot every base may haul from.
		var spot := -1
		for tries: int in 200:
			var a: int = bases[rng.randi() % bases.size()]
			var b: int = bases[rng.randi() % bases.size()]
			var f := rng.randf()
			var c: int = grid.cell_at(grid.centers[a].slerp(grid.centers[b], f) if a != b else grid.centers[grid.cells_around(a, 4)[rng.randi() % grid.cells_around(a, 4).size()]])
			var ok: bool = crew.cells.state[c] != 5 and not crew.blocked.has(c)
			for hub: int in bases:
				ok = ok and crew.can_haul(hub, c)
			if ok:
				spot = c
				break
		if spot < 0:
			no_spot += 1
			crew.free()
			continue
		crew.inject(grid.centers[spot], 10.0)
		Lab.run(crew, 900.0, odo, [], [0], true)
		if crew.picks.is_empty() or crew.drops.is_empty():
			crew.free()
			continue
		done += 1
		var winner: int = int(crew.picks[0]["hub"])
		wins[winner] = int(wins.get(winner, 0)) + 1
		var best := INF
		var mine := INF
		var best_hub := -1
		for u: Dictionary in haulers(crew):
			var l: Dictionary = Lab.leg(crew, Lab.drop_of(crew, u), grid.centers[spot], 3.6)
			var m: float = float(l["m"])
			if m < best:
				best = m
				best_hub = int(u["hub"])
			if str(u["name"]) == str(crew.picks[0]["unit"]):
				mine = m
		ratio.append(mine / maxf(best, 1.0))
		extra.append(2.0 * (mine - best))
		if mine <= best + 1.0:
			nearest_won += 1
		if winner != best_hub and mine > best + 1.0:
			paid_to_far += 1
		crew.free()
	var shares := {}
	for hub: int in bases:
		shares[str(hub)] = float(wins.get(hub, 0)) / maxf(1.0, done)
	return {"case": "c219", "policy": policy, "bases": bases.size(), "per_base": per_base, "trials": trials, "done": done, "no_spot": no_spot,
		"nearest_won": nearest_won, "paid_to_farther_base": paid_to_far, "shares": shares, "ratio": Lab.summary(ratio), "extra_round_trip_m": Lab.summary(extra)}


## How much ground several bases may haul from at once (the precondition of C219 on a real map).
static func overlap(ctx: Dictionary) -> Dictionary:
	var crew := crew_of(ctx)
	var grid: SphereGrid = ctx["grid"]
	var hubs: PackedInt32Array = crew.hubs
	var lim: float = crew.region_m() + 60.0
	var counts := {}
	var pairs := 0
	var nearest: Array = []
	for i: int in hubs.size():
		var nd := INF
		for j: int in hubs.size():
			if i != j:
				var d: float = grid.distance_m(hubs[i], hubs[j])
				nd = minf(nd, d)
				if j > i and d < 2.0 * lim:
					pairs += 1
		nearest.append(nd)
	var shared := {}
	for h: int in hubs:
		for c: int in grid.cells_around(h, crew.rings + 6):
			if crew.cells.state[c] == 5 or grid.distance_m(c, h) > lim:
				continue
			shared[c] = int(shared.get(c, 0)) + 1
	for c: int in shared:
		counts[int(shared[c])] = int(counts.get(int(shared[c]), 0)) + 1
	var hist := {}
	for k: int in counts:
		hist[str(k)] = counts[k]
	crew.free()
	return {"case": "overlap", "hubs": hubs.size(), "rings": crew.rings, "reach_m": lim, "pairs_within_2_reach": pairs, "nearest_hub_m": Lab.summary(nearest),
		"land_cells_by_bases_in_reach": hist}


# --- C220 ----------------------------------------------------------------------------------------

## One bale ledger, several dispatch policies, the same drivers. [{policy, ...digest}]
static func c220(ctx: Dictionary, feed: Array, h: int, seconds: float, sd: int, policies: Array) -> Array:
	var out: Array = []
	for p: Array in policies:
		var w0 := Time.get_ticks_msec()
		var rp := replay(ctx, feed, h, seconds, sd, str(p[0]), p[1] if p.size() > 1 else {}, false)
		var d: Dictionary = rp["digest"]
		d["case"] = "c220"
		d["policy"] = str(p[0])
		d["props"] = p[1] if p.size() > 1 else {}
		d["h"] = h
		d["feed"] = feed.size()
		d["seconds"] = seconds
		d["worst"] = maxf(float(d["wait_max"]), float(d["oldest_lying"]))
		d["m_per_bale"] = (float(d["empty_m"]) + float(d["loaded_m"])) / maxf(1.0, float(d["delivered"]))
		d["fill"] = float(d["delivered"]) / maxf(1.0, float(d["trips"]))
		var val := 0.0
		for dr: Dictionary in (rp["crew"] as Lab.LedgerCrew).drops:
			for id: int in dr["ids"]:
				val += float((rp["crew"] as Lab.LedgerCrew).born[id]["value"])
		d["value_delivered"] = val
		d["cashed"] = (rp["crew"] as Lab.LedgerCrew).cashed
		d["wall_ms"] = Time.get_ticks_msec() - w0
		(rp["crew"] as Node).free()
		out.append(d)
	return out
