extends RefCounted
## C216-C220 (docs/claude2/C216.md): crew logistics lab. One reusable harness for the block.
##
## - LedgerCrew: the production SphereCrew plus an event ledger (bale born / picked / delivered)
##   and, only when `policy` is set, an experimental dispatch rule. With policy "live" every
##   decision is production code (super calls only).
## - run(): steps crew.run_far (the far-record path) and keeps an independent odometer per robot,
##   split into empty and loaded metres.
## - leg(): the production metric of one drive: SphereCrew.route + the far record's waypoints.
## - network(): the time-expanded network of pickup and delivery candidates (C216).
## - Exact: a small exact pickup-and-delivery solver on that network's arc times (C217-C220).
## Loaded at runtime (no class_name): a SceneTree probe can use it once autoloads exist.

const STEP := 0.25


class LedgerCrew extends SphereCrew:
	var born: Dictionary = {}  # bale id -> {t, cell, dir, value, by, hub}
	var picks: Array[Dictionary] = []  # {t, id, unit, hub, wait}
	var drops: Array[Dictionary] = []  # {t, unit, hub, n, ids}
	var aboard: Dictionary = {}  # unit name -> [bale ids]
	## "live" = production. Experiments: "age" (age credit in the empty driver's score),
	## "oldest" (empty driver takes the oldest bale), "assign" (min-cost matching of the empty
	## drivers of a base to its waiting bales), "minimax" (age credit + matching).
	var policy: String = "live"
	var age_m_per_min: float = 0.0
	var age_cap_min: float = 60.0
	var decisions: int = 0

	func stamp(b: Dictionary, by: String, hub: int) -> void:
		born[int(b["id"])] = {"t": _t, "cell": int(b["cell"]), "dir": b["dir"], "value": float(b["value"]), "by": by, "hub": hub}

	func _drop_bale(u: Dictionary) -> void:
		var n := bales.size()
		super(u)
		if bales.size() > n:
			stamp(bales[-1], str(u["name"]), int(u["hub"]))

	## A bale exactly as _drop_bale records one, at a given spot (ledger replay: no cleaner).
	func inject(at: Vector3, value: float, units_in: float = 12.0, hub: int = -1) -> int:
		_bale_seq += 1
		bales.append({"id": _bale_seq, "cell": grid.cell_at(at), "dir": at, "value": value, "units": units_in, "claimed": "",
			"info": SphereBales.bale_info(units_in)})
		stamp(bales[-1], "ledger", hub)
		return _bale_seq

	func _arrive(u: Dictionary) -> void:
		var mode := str(u["mode"])
		var n0: int = (u["carry"] as Array).size()
		var id := int(u["bale"])
		super(u)
		var who := str(u["name"])
		if mode == "to_bale" and (u["carry"] as Array).size() > n0:
			if not aboard.has(who):
				aboard[who] = []
			(aboard[who] as Array).append(id)
			picks.append({"t": _t, "id": id, "unit": who, "hub": int(u["hub"]), "wait": _t - float(born.get(id, {"t": _t})["t"])})
		elif mode == "to_depot" and n0 > 0 and (u["carry"] as Array).is_empty():
			drops.append({"t": _t, "unit": who, "hub": int(u["hub"]), "n": n0, "ids": (aboard.get(who, []) as Array).duplicate()})
			aboard[who] = []

	func _age_credit(bale: Dictionary) -> float:
		var age_min := (_t - float(born.get(int(bale["id"]), {"t": _t})["t"])) / 60.0
		return age_m_per_min * minf(age_min, age_cap_min)

	func _haul_score(u: Dictionary, here: int, bale: Dictionary, n_aboard: int, taken: Array[Vector3]) -> float:
		var s := super(u, here, bale, n_aboard, taken)
		if n_aboard == 0 and policy in ["age", "minimax"]:
			s -= _age_credit(bale)
		return s

	## Experimental dispatch (never production). "oldest": an empty driver takes the oldest bale
	## it may haul. "assign" / "minimax": every decision solves a constrained assignment of the
	## waiting bales to the free fork slots of the drivers that may haul them (one driver per
	## bale, fork limit per driver, haul reach per base) at minimum total drive (minus the age
	## credit for "minimax"); the deciding driver then goes for the nearest bale it was given.
	var cross_base: bool = false  # assignment over the drivers of every base, not just this one
	var max_cols: int = 60

	func _find_haul(u: Dictionary, here: int) -> bool:
		if policy in ["live", "age"]:
			return super(u, here)
		var carry: Array = u["carry"]
		var cap := SphereRobotKinds.bale_limit(str(u["type"]), int(u["tier"]))
		var hub := int(u["hub"])
		var pick := -1
		if carry.size() < cap:
			decisions += 1
			if policy == "oldest":
				if carry.is_empty():
					for i: int in bales.size():
						if str(bales[i]["claimed"]) == "" and can_pick_up_bale(hub, int(bales[i]["cell"])):
							pick = i  # bales are appended in birth order
							break
				else:
					return super(u, here)
			else:
				pick = _assigned(u, cap)
		if pick >= 0:
			bales[pick]["claimed"] = u["name"]
			u["bale"] = int(bales[pick]["id"])
			if _route_pickup(u, here, bales[pick]):
				return true
			bales[pick]["claimed"] = ""
			u["bale"] = -1
			if carry.is_empty():
				return false
		if not carry.is_empty():
			return _deliver_load(u)
		u["idle"] = "no bales"
		return false

	func _assigned(u: Dictionary, cap: int) -> int:
		var r := surface.radius
		# Rows: one per free fork slot of each driver in play.
		var row_unit: Array[Dictionary] = []
		var row_at: Array[Vector3] = []
		for d: Dictionary in units:
			if str(d["role"]) != "haul" or (not cross_base and int(d["hub"]) != int(u["hub"])):
				continue
			var free: int = cap - (d["carry"] as Array).size()
			var at := unit_dir(d)
			if not is_same(d, u):
				if str(d["mode"]) == "to_depot":
					continue
				if str(d["mode"]) == "to_bale":
					var bi := _bale_index(int(d["bale"]))
					if bi >= 0:
						at = bales[bi].get("dir", at)
						free -= 1
			for q: int in maxi(free, 0):
				row_unit.append(d)
				row_at.append(at)
		var cand: Array[int] = []
		for i: int in bales.size():
			if str(bales[i]["claimed"]) == "" and can_pick_up_bale(int(u["hub"]), int(bales[i]["cell"])):
				cand.append(i)
		if cand.is_empty() or row_unit.is_empty():
			return -1
		var me := unit_dir(u)
		if cand.size() > max_cols:  # the nearest to this driver and the oldest
			var near := cand.duplicate()
			near.sort_custom(func(a: int, b: int) -> bool: return me.angle_to(bales[a]["dir"]) < me.angle_to(bales[b]["dir"]))
			var keep := {}
			for i: int in max_cols / 2:
				keep[near[i]] = true
			for i: int in cand:
				if keep.size() >= max_cols:
					break
				keep[i] = true
			cand.assign(keep.keys())
			cand.sort()
		var cost: Array = []
		for q: int in row_unit.size():
			var d: Dictionary = row_unit[q]
			var row := PackedFloat64Array()
			var loaded: bool = not (d["carry"] as Array).is_empty()
			var home := drop_dir(int(d["hub"]))
			for i: int in cand:
				var bd: Vector3 = bales[i]["dir"]
				var c := row_at[q].angle_to(bd) * r
				if loaded:
					c += (bd.angle_to(home) - row_at[q].angle_to(home)) * r
				if not can_haul(int(d["hub"]), int(bales[i]["cell"])):
					c = 1.0e7
				elif policy == "minimax":
					c -= _age_credit(bales[i])
				row.append(c)
			# More fork slots than bales: spare slots take a "no bale" column each.
			for extra: int in maxi(0, row_unit.size() - cand.size()):
				row.append(5.0e6)
			cost.append(row)
		var m: PackedInt32Array = Exact.assign(cost)
		var pick := -1
		var pd := INF
		for q: int in row_unit.size():
			if is_same(row_unit[q], u) and m[q] >= 0 and m[q] < cand.size() and float(cost[q][m[q]]) < 1.0e6:
				var dd := me.angle_to(bales[cand[m[q]]]["dir"])
				if policy == "minimax":
					dd -= _age_credit(bales[cand[m[q]]]) / r
				if dd < pd:
					pd = dd
					pick = cand[m[q]]
		return pick


# --- Building a crew ----------------------------------------------------------------------------

## A fresh LedgerCrew on a grid / cells / surface. `world` keys: hubs, home, rings, depots,
## depot_points, blocked, crossing, planet (a real planet's, from real_probe.gd), all optional.
static func make_crew(grid: SphereGrid, cells: SphereCells, surface: SphereSurface, world: Dictionary = {}) -> LedgerCrew:
	var crew := LedgerCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, surface, null, null, str(world.get("planet", "verdance")))
	var hubs: PackedInt32Array = world.get("hubs", PackedInt32Array())
	crew.hub_cell = int(world.get("home", hubs[0] if not hubs.is_empty() else 0))
	crew.hubs = hubs.duplicate()
	crew.depots = (world.get("depots", {}) as Dictionary).duplicate()
	crew.depot_cell = int(crew.depots.get(crew.hub_cell, crew.hub_cell))
	crew.depot_points = (world.get("depot_points", {}) as Dictionary).duplicate()
	crew.blocked = (world.get("blocked", {}) as Dictionary).duplicate()
	if int(world.get("rings", -1)) > 0:
		crew.rings = int(world["rings"])
	if world.get("crossing") != null and bool(world.get("use_crossing", false)):
		crew.crossing = world["crossing"]
	return crew


static func copy_cells(src: SphereCells) -> SphereCells:
	var cells := SphereCells.new(src.n)
	cells.junk = src.junk.duplicate()
	cells.state = src.state.duplicate()
	cells.flags = src.flags.duplicate()
	cells.biome = src.biome.duplicate()
	cells.level = src.level.duplicate()
	return cells


static func flat_surface(grid: SphereGrid) -> SphereSurface:
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	return surface


# --- Running with an independent odometer --------------------------------------------------------

## Steps the crew as far records. `feed`: bale ledger [{t, dir, value, hub}] sorted by t, injected
## when its time comes. `odo`: unit name -> {empty_m, loaded_m, mode_s{}} (kept across calls).
## Stops early when `until_empty` and no bale is lying or aboard and the feed is spent.
static func run(crew: LedgerCrew, seconds: float, odo: Dictionary, feed: Array = [], feed_from: Array = [0], until_empty: bool = false, step: float = STEP) -> float:
	var t_end: float = crew._t + seconds
	var r: float = crew.surface.radius
	while crew._t < t_end - 1e-6:
		while feed_from[0] < feed.size() and float(feed[feed_from[0]]["t"]) <= crew._t + 1e-6:
			var e: Dictionary = feed[feed_from[0]]
			crew.inject(e["dir"], float(e["value"]), 12.0, int(e.get("hub", -1)))
			feed_from[0] += 1
		var before: Array = []
		for u: Dictionary in crew.units:
			before.append([crew.unit_dir(u), (u["carry"] as Array).size(), str(u["mode"])])
		# What SphereCrew._process does around its far step: finished paint drops out once a
		# second and the painted zones call their robots (run_far alone never does either).
		if not crew.zones.is_empty() or crew._assign_dirty:
			if fmod(crew._t, 1.0) < step - 1e-6:
				crew.prune_zones()
			if crew._assign_dirty:
				crew._assign_zones()
		crew.run_far(step, step)
		var busy := false
		for i: int in crew.units.size():
			var u: Dictionary = crew.units[i]
			var who := str(u["name"])
			if not odo.has(who):
				odo[who] = {"empty_m": 0.0, "loaded_m": 0.0, "mode_s": {}, "role": str(u["role"]), "hub": int(u["hub"])}
			var o: Dictionary = odo[who]
			var m: float = (before[i][0] as Vector3).angle_to(crew.unit_dir(u)) * r
			if int(before[i][1]) > 0:
				o["loaded_m"] = float(o["loaded_m"]) + m
			else:
				o["empty_m"] = float(o["empty_m"]) + m
			var ms: Dictionary = o["mode_s"]
			ms[before[i][2]] = float(ms.get(before[i][2], 0.0)) + step
			if str(u["role"]) == "haul" and (str(u["mode"]) != "idle" or not (u["carry"] as Array).is_empty()):
				busy = true
		if until_empty and not busy and crew.bales.is_empty() and feed_from[0] >= feed.size():
			break
	return crew._t


## The bale ledger of a run, as a replayable feed (birth order).
static func feed_of(crew: LedgerCrew, t0: float = 0.0, t1: float = INF) -> Array:
	var ids: Array = crew.born.keys()
	ids.sort()
	var out: Array = []
	for id: int in ids:
		var b: Dictionary = crew.born[id]
		if float(b["t"]) >= t0 and float(b["t"]) < t1:
			out.append({"t": float(b["t"]) - t0, "dir": b["dir"], "value": float(b["value"]), "hub": int(b["hub"]), "id": id})
	return out


# --- The production metric of one drive ----------------------------------------------------------

## Metres and far-record ticks of one drive from `a` to `b` for a hauler of this crew: the cells
## of SphereCrew.route, then the end point (as _go + _append_goal lay the waypoints).
## {m: INF} when production finds no route.
static func leg(crew: SphereCrew, a: Vector3, b: Vector3, speed: float, step: float = STEP) -> Dictionary:
	var grid: SphereGrid = crew.grid
	var ca := grid.cell_at(a)
	var cb := grid.cell_at(b)
	var path: PackedInt32Array = crew.route(ca, cb, "haul")
	if path.is_empty():
		return {"m": INF, "ticks": 1 << 30, "cells": 0}
	var m := 0.0
	var at := a
	if path.size() == 1:
		m += at.angle_to(grid.centers[path[0]])
		at = grid.centers[path[0]]
	for i: int in range(1, path.size()):
		m += at.angle_to(grid.centers[path[i]])
		at = grid.centers[path[i]]
	m += at.angle_to(b)
	m *= crew.surface.radius
	# One tick to choose (idle -> _find_job), then speed * step metres a tick.
	return {"m": m, "ticks": 1 + maxi(1, ceili(m / (speed * step) - 1e-6)), "cells": path.size()}


## A hauler's own unloading spot at its base (production: _haul_target with no world scale).
static func drop_of(crew: SphereCrew, u: Dictionary) -> Vector3:
	return crew._drop_spot_at(u, crew.drop_dir(int(u["hub"])))


# --- C216: the time-expanded network -------------------------------------------------------------

## Places: S_k (each hauler's start), D_k (each hauler's unloading spot), P_i (each bale).
## Nodes: (place, slot) for slot = 0 .. horizon/slot_s; a pickup place exists from its bale's
## birth slot on. Arcs: wait (place, s) -> (place, s+1); drive (a, s) -> (b, s + ceil(tau_ab/slot_s))
## for S_k->P_i, P_i->P_j, P_i->D_k, D_k->P_i (a driver unloads only at its own base's spot and a
## bale is a candidate only for a base whose drivers may haul it: SphereCrew.can_haul).
## tau is the production leg (route + ticks). Returns counts, the place table, the leg matrices
## and, when `materialize`, the arcs as packed arrays (from node, to node, metres * 10).
static func network(crew: SphereCrew, haulers: Array, feed: Array, horizon_s: float, slot_s: float, materialize: bool = true) -> Dictionary:
	var H := haulers.size()
	var N := feed.size()
	var slots := int(ceil(horizon_s / slot_s)) + 1
	var place_dir: Array[Vector3] = []
	var place_kind: Array[String] = []
	for k: int in H:
		place_dir.append(crew.unit_dir(haulers[k]))
		place_kind.append("S%d" % k)
	for k: int in H:
		place_dir.append(drop_of(crew, haulers[k]))
		place_kind.append("D%d" % k)
	for i: int in N:
		place_dir.append(feed[i]["dir"])
		place_kind.append("P%d" % i)
	var P := place_dir.size()
	var first_slot := PackedInt32Array()
	first_slot.resize(P)
	for i: int in N:
		first_slot[2 * H + i] = int(ceil(float(feed[i]["t"]) / slot_s - 1e-9))
	# Leg matrices (metres, ticks); INF where no arc exists.
	var m := []
	var ticks := []
	for a: int in P:
		var rm := PackedFloat64Array()
		rm.resize(P)
		rm.fill(INF)
		var rt := PackedInt32Array()
		rt.resize(P)
		rt.fill(-1)
		m.append(rm)
		ticks.append(rt)
	var legs := 0
	var unreachable := 0
	var can: Array = []  # can[k][i]: hauler k may haul bale i
	for k: int in H:
		var row := PackedByteArray()
		row.resize(N)
		for i: int in N:
			row[i] = 1 if crew.can_haul(int(haulers[k]["hub"]), crew.grid.cell_at(feed[i]["dir"])) else 0
		can.append(row)
	var speeds := PackedFloat64Array()
	for k: int in H:
		speeds.append(float((haulers[k]["rec"] as Dictionary)["speed"]))
	var v0: float = speeds[0] if H > 0 else 3.6
	for a: int in P:
		for b: int in P:
			if a == b or b < H:
				continue  # nothing drives back to a start
			var a_bale := a >= 2 * H
			var b_bale := b >= 2 * H
			var ok := false
			var v := v0
			if a < H:  # S_k -> P_i
				ok = b_bale and can[a][b - 2 * H] == 1
				v = speeds[a]
			elif a < 2 * H:  # D_k -> P_i
				ok = b_bale and can[a - H][b - 2 * H] == 1
				v = speeds[a - H]
			elif b_bale:  # P_i -> P_j: some hauler may carry both
				for k: int in H:
					if can[k][a - 2 * H] == 1 and can[k][b - 2 * H] == 1:
						ok = true
			else:  # P_i -> D_k
				ok = can[b - H][a - 2 * H] == 1
				v = speeds[b - H]
			if not ok:
				continue
			var l := leg(crew, place_dir[a], place_dir[b], v)
			if is_inf(float(l["m"])):
				unreachable += 1
				continue
			m[a][b] = float(l["m"])
			ticks[a][b] = int(l["ticks"])
			legs += 1
	var nodes := 0
	for p: int in P:
		nodes += maxi(0, slots - first_slot[p])
	var wait_arcs := 0
	var drive_arcs := 0
	var af := PackedInt32Array()
	var at := PackedInt32Array()
	var am := PackedInt32Array()
	for a: int in P:
		wait_arcs += maxi(0, slots - first_slot[a] - 1)
		for b: int in P:
			if int(ticks[a][b]) < 0:
				continue
			var d := int(ceil(int(ticks[a][b]) * STEP / slot_s - 1e-9))
			for s: int in range(first_slot[a], slots):
				var s2 := maxi(s + d, first_slot[b])  # arriving early = waiting for the bale
				if s2 >= slots:
					break
				drive_arcs += 1
				if materialize:
					af.append(a * slots + s)
					at.append(b * slots + s2)
					am.append(int(round(float(m[a][b]) * 10.0)))
	return {"H": H, "N": N, "places": P, "slots": slots, "slot_s": slot_s, "nodes": nodes, "wait_arcs": wait_arcs, "drive_arcs": drive_arcs,
		"legs": legs, "unreachable_legs": unreachable, "kind": place_kind, "dir": place_dir, "first_slot": first_slot, "m": m, "ticks": ticks,
		"can": can, "arc_from": af, "arc_to": at, "arc_dm": am, "release": feed.map(func(e: Dictionary) -> float: return float(e["t"]))}


## Each drive of the production trace as (from place, to place, start t, end t): the crew's own
## pick / drop events per hauler, mapped onto the network's places. Bale ids -> feed index by
## birth order (`ids`: bale id of feed[i]).
static func trace_legs(crew: LedgerCrew, haulers: Array, ids: Array, t0: float = 0.0) -> Array:
	var H := haulers.size()
	var index := {}
	for i: int in ids.size():
		index[int(ids[i])] = i
	var out: Array = []
	for k: int in H:
		var who := str(haulers[k]["name"])
		var ev: Array = []
		for p: Dictionary in crew.picks:
			if str(p["unit"]) == who and index.has(int(p["id"])):
				ev.append([float(p["t"]) - t0, 2 * H + int(index[int(p["id"])])])
		for d: Dictionary in crew.drops:
			if str(d["unit"]) == who:
				ev.append([float(d["t"]) - t0, H + k])
		ev.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var at := k
		var t := 0.0
		for e: Array in ev:
			out.append({"k": k, "from": at, "to": int(e[1]), "t0": t, "t1": float(e[0])})
			at = int(e[1])
			t = float(e[0])
	return out


# --- A small exact solver ------------------------------------------------------------------------

class Exact:
	## Min-cost matching of rows (driver slots) to columns (bales), rows <= columns: the column
	## of each row. Exact (Hungarian algorithm with potentials, O(rows^2 * columns)).
	static func assign(cost: Array) -> PackedInt32Array:
		var n := cost.size()
		var m: int = (cost[0] as PackedFloat64Array).size() if n > 0 else 0
		var out := PackedInt32Array()
		out.resize(n)
		out.fill(-1)
		if n == 0 or m == 0:
			return out
		assert(n <= m)
		var u := PackedFloat64Array()
		u.resize(n + 1)
		var v := PackedFloat64Array()
		v.resize(m + 1)
		var p := PackedInt32Array()
		p.resize(m + 1)
		var way := PackedInt32Array()
		way.resize(m + 1)
		for i: int in range(1, n + 1):
			p[0] = i
			var j0 := 0
			var minv := PackedFloat64Array()
			minv.resize(m + 1)
			minv.fill(INF)
			var used := PackedByteArray()
			used.resize(m + 1)
			while true:
				used[j0] = 1
				var i0: int = p[j0]
				var delta := INF
				var j1 := 0
				var row: PackedFloat64Array = cost[i0 - 1]
				for j: int in range(1, m + 1):
					if used[j] == 0:
						var cur: float = row[j - 1] - u[i0] - v[j]
						if cur < minv[j]:
							minv[j] = cur
							way[j] = j0
						if minv[j] < delta:
							delta = minv[j]
							j1 = j
				for j: int in m + 1:
					if used[j] == 1:
						u[p[j]] += delta
						v[j] -= delta
					else:
						minv[j] -= delta
				j0 = j1
				if p[j0] == 0:
					break
			while true:
				var j2: int = way[j0]
				p[j0] = p[j2]
				j0 = j2
				if j0 == 0:
					break
		for j: int in range(1, m + 1):
			if p[j] > 0:
				out[p[j] - 1] = j - 1
		return out

	## Exact single-driver pickup and delivery with release times and a fork limit, on the
	## network's leg times. For every subset of bales: the Pareto front of (finish time, cost)
	## over all schedules that pick exactly that subset and end unloaded at the base.
	##   net: network() result; k: driver; cap: fork limit;
	##   objective: "empty" (metres driven with an empty fork), "total" (all metres),
	##     "maxwait" (longest birth -> pickup wait, s), "flow" (sum of birth -> delivery, s),
	##     "makespan" (time of the last delivery, s);
	##   depart_after_birth: the driver may only set off for a bale that already exists
	##     (non-anticipative); false = clairvoyant (may drive to where a bale will appear).
	##   t_max: schedules finishing later are dropped.
	## Returns {front: Array per mask of [[t, cost], ...], states, labels}.
	static func solve_one(net: Dictionary, k: int, cap: int, objective: String, depart_after_birth: bool, t_max: float, allowed_mask: int = -1) -> Dictionary:
		var H: int = net["H"]
		var N: int = net["N"]
		var rel: Array = net["release"]
		var m: Array = net["m"]
		var tk: Array = net["ticks"]
		var S := k
		var D := H + k
		var full := (1 << N) - 1
		if allowed_mask < 0:
			allowed_mask = full
		# fronts[mask][loc * (cap + 1) + load] -> Array of [t, cost]; loc N = base (load 0).
		var width := (N + 1) * (cap + 1)
		var fronts: Array = []
		fronts.resize(1 << N)
		var labels := 0
		var states := 0
		var out: Array = []
		out.resize(1 << N)
		for mask: int in 1 << N:
			if mask & ~allowed_mask:
				continue
			var row: Array = fronts[mask] if fronts[mask] != null else []
			if row.is_empty():
				row.resize(width)
				fronts[mask] = row
			if mask == 0:
				row[N * (cap + 1)] = [[0.0, 0.0]]
			# Base state of this mask: from each bale state of the same mask.
			var base: Array = row[N * (cap + 1)] if row[N * (cap + 1)] != null else []
			for j: int in N:
				if not (mask >> j) & 1:
					continue
				for load: int in range(1, cap + 1):
					var f: Variant = row[j * (cap + 1) + load]
					if f == null:
						continue
					var lt: int = tk[2 * H + j][D]
					if lt < 0:
						continue
					for lab: Array in f:
						var t2: float = float(lab[0]) + lt * STEP
						if t2 > t_max + 1e-6:
							continue
						var c2: float = float(lab[1])
						if objective == "total":
							c2 += float(m[2 * H + j][D])
						elif objective == "flow":
							c2 += load * t2
						elif objective == "makespan":
							c2 = t2
						_push(base, t2, c2)
			row[N * (cap + 1)] = base
			out[mask] = base
			# Extend to one more bale from every state of this mask.
			for loc: int in N + 1:
				if loc < N and not (mask >> loc) & 1:
					continue
				for load: int in cap + 1:
					if (loc == N) != (load == 0):
						continue
					var f2: Variant = row[loc * (cap + 1) + load]
					if f2 == null or (f2 as Array).is_empty():
						continue
					states += 1
					labels += (f2 as Array).size()
					if load >= cap:
						continue
					var from: int = (S if mask == 0 else D) if loc == N else 2 * H + loc
					for j: int in N:
						if (mask >> j) & 1 or not (allowed_mask >> j) & 1:
							continue
						var lt2: int = tk[from][2 * H + j]
						if lt2 < 0:
							continue
						var nm := mask | (1 << j)
						if fronts[nm] == null:
							var nr: Array = []
							nr.resize(width)
							fronts[nm] = nr
						var slot: int = j * (cap + 1) + load + 1
						var dest: Array = fronts[nm][slot] if fronts[nm][slot] != null else []
						for lab: Array in f2:
							var t3: float
							if depart_after_birth:
								t3 = maxf(float(lab[0]), float(rel[j])) + lt2 * STEP
							else:
								t3 = maxf(float(lab[0]) + lt2 * STEP, float(rel[j]))
							if t3 > t_max + 1e-6:
								continue
							var c3: float = float(lab[1])
							match objective:
								"total":
									c3 += float(m[from][2 * H + j])
								"empty":
									if load == 0:
										c3 += float(m[from][2 * H + j])
								"maxwait":
									c3 = maxf(c3, t3 - float(rel[j]))
								"flow":
									c3 -= float(rel[j])
							_push(dest, t3, c3)
						fronts[nm][slot] = dest
			fronts[mask] = null  # done with this mask
		return {"front": out, "states": states, "labels": labels}

	## Keep `front` a Pareto set of [t, cost] (both smaller is better).
	static func _push(front: Array, t: float, c: float) -> void:
		var i := 0
		while i < front.size():
			var o: Array = front[i]
			if float(o[0]) <= t + 1e-9 and float(o[1]) <= c + 1e-9:
				return
			if t <= float(o[0]) + 1e-9 and c <= float(o[1]) + 1e-9:
				front.remove_at(i)
			else:
				i += 1
		front.append([t, c])

	static func _best(front: Variant) -> float:
		var b := INF
		if front == null:
			return b
		for lab: Array in front:
			b = minf(b, float(lab[1]))
		return b

	## The optimum over all drivers (each bale to exactly one driver; drivers are independent,
	## as far records are). Sum objectives add over drivers, "maxwait" takes the worst.
	## {cost, split (mask per driver), states, labels}
	static func solve(net: Dictionary, cap: int, objective: String, depart_after_birth: bool, t_max: float) -> Dictionary:
		var H: int = net["H"]
		var N: int = net["N"]
		var full := (1 << N) - 1
		var per: Array = []
		var states := 0
		var labels := 0
		for k: int in H:
			var allowed := 0
			for i: int in N:
				if net["can"][k][i] == 1:
					allowed |= 1 << i
			var r: Dictionary = solve_one(net, k, cap, objective, depart_after_birth, t_max, allowed)
			states += int(r["states"])
			labels += int(r["labels"])
			var best := PackedFloat64Array()
			best.resize(1 << N)
			for mask: int in 1 << N:
				best[mask] = _best(r["front"][mask])
			per.append(best)
		# Combine drivers: f[k][mask] = best cost of the first k drivers delivering mask.
		var acc: PackedFloat64Array = per[0]
		var choice: Array = []
		for k: int in range(1, H):
			var nxt := PackedFloat64Array()
			nxt.resize(1 << N)
			nxt.fill(INF)
			var ch := PackedInt32Array()
			ch.resize(1 << N)
			ch.fill(-1)
			for mask: int in 1 << N:
				var sub := mask
				while true:
					var a: float = acc[mask ^ sub]
					var b: float = per[k][sub]
					if not is_inf(a) and not is_inf(b):
						var c: float = maxf(a, b) if objective in ["maxwait", "makespan"] else a + b
						if c < nxt[mask]:
							nxt[mask] = c
							ch[mask] = sub
					if sub == 0:
						break
					sub = (sub - 1) & mask
			acc = nxt
			choice.append(ch)
		var split: Array[int] = []
		split.resize(H)
		var left := full
		for k: int in range(H - 1, 0, -1):
			var sub2: int = choice[k - 1][left] if not is_inf(acc[full]) else 0
			split[k] = sub2
			left ^= sub2
		split[0] = left
		return {"cost": acc[full], "split": split, "states": states, "labels": labels}


# --- Small statistics ----------------------------------------------------------------------------

static func pct(sorted_vals: Array, q: float) -> float:
	if sorted_vals.is_empty():
		return 0.0
	return float(sorted_vals[clampi(int(ceil(q * sorted_vals.size())) - 1, 0, sorted_vals.size() - 1)])


static func summary(vals: Array) -> Dictionary:
	var v := vals.duplicate()
	v.sort()
	var s := 0.0
	for x: Variant in v:
		s += float(x)
	return {"n": v.size(), "median": pct(v, 0.5), "p95": pct(v, 0.95), "peak": float(v[-1]) if not v.is_empty() else 0.0, "mean": s / maxf(1.0, v.size())}


## What a run did, from the ledger and the odometer (haulers only).
static func digest(crew: LedgerCrew, odo: Dictionary, t_end: float) -> Dictionary:
	var empty := 0.0
	var loaded := 0.0
	for who: String in odo:
		if str(odo[who]["role"]) == "haul":
			empty += float(odo[who]["empty_m"])
			loaded += float(odo[who]["loaded_m"])
	var waits: Array = []
	for p: Dictionary in crew.picks:
		waits.append(float(p["wait"]))
	var delivered := 0
	var last := 0.0
	var flow := 0.0
	for d: Dictionary in crew.drops:
		delivered += int(d["n"])
		last = maxf(last, float(d["t"]))
		for id: int in d["ids"]:
			flow += float(d["t"]) - float(crew.born[id]["t"])
	var oldest := 0.0
	for b: Dictionary in crew.bales:
		oldest = maxf(oldest, t_end - float(crew.born[int(b["id"])]["t"]))
	var w := summary(waits)
	return {"born": crew.born.size(), "picked": crew.picks.size(), "delivered": delivered, "trips": crew.drops.size(), "lying": crew.bales.size(),
		"empty_m": empty, "loaded_m": loaded, "makespan": last, "wait_med": w["median"], "wait_p95": w["p95"], "wait_max": w["peak"],
		"oldest_lying": oldest, "flow_s": flow}
