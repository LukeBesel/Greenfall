extends RefCounted
## O155: copy of tools/opus/o152/order_fuzz.gd (opus/O152-6762a034). O152: same as tools/opus/o151/order_fuzz.gd (opus/O151-6762a034) without the O151 prototype crews,
## plus explicit "cells" / "erase_cells" ops for the split-and-rejoin scenarios.
## O151: copy of tools/opus/o041/order_fuzz.gd (opus/O041-6762a034 40635e0, by the O041 worker)
## with a "far" stroke kind (only rings FAR_MIN..RINGS-2 from the hub) and a local-progress meter
## (dirty unpainted cells within LOCAL_RINGS of the hub, sampled every LOCAL_EVERY_S).
## O041 probe. A real SphereCrew (far records) on a seeded all-dirty grid.
## A seeded timeline paints disjoint, touching and overlapping strokes,
## erases cells and whole strokes, lets "Lumi" clean painted tiles by hand
## and round-trips the crew through to_dict/from_dict while it works.
##
## An independent ledger (not the crew's own _pending_area) checks after
## every tick:
##   L1 a completion cue (area_finished) belongs to exactly one connected
##      patch of the paint that stood before the tick, whose cells are all
##      clean and were all removed in that tick, with the same size;
##   L2 a removed patch holding a tile that was painted dirty and not
##      erased since gets exactly one cue; a patch painted only over clean
##      ground gets none; no tile is credited twice;
##   L3 a patch whose tiles are all clean leaves the paint within LAG_S
##      (a lost completion stays forever);
##   L4 the crew never removes part of a patch, or a tile that is still dirty.
## It also measures, per stroke, how long the new paint stood with nobody
## sent for it (starvation), and whether ground beside a finished patch was
## swept afterwards (continued local cleanup).

const GRID_LEVEL := 5
const HUB := 100
const STEP_S := 0.25
const RINGS := 10
const LAG_S := 2.0  # prune_zones runs once a second
const FAR_MIN := 6
const LOCAL_RINGS := 3
const LOCAL_EVERY_S := 30.0
var local_curve: Array = []  # [t, dirty unpainted cells within LOCAL_RINGS]
var local_start := -1
var local_done_t := -1.0
var oldest_open := 0.0  # oldest unattended order age seen at any time

var grid: SphereGrid
var crew: SphereCrew
var t := 0.0
var rng := RandomNumberGenerator.new()
var ops: Array = []  # [{t, kind, ...}] sorted by t
var _op_i := 0

# Independent ledger
var painted := {}  # model of zones["clean"] as the player left it (crew removals applied)
var pending := {}  # tiles painted while dirty, not erased, not yet credited
var credited := {}  # tile -> count
var cues: Array[int] = []  # sizes emitted by area_finished, this tick
var cue_total := 0
var completions: Array = []  # {t, size, worked}
var faults: Array[String] = []
var _clean_since := {}  # canonical min cell of an all-clean painted patch -> first t seen

# Starvation
var strokes: Array = []  # {t, cells, attended, done, sweeping_at_paint}
var waits: Array[float] = []
var waits_sweep: Array[float] = []  # strokes painted while a cleaner was sweeping beside a patch
var max_wait := 0.0
var max_starve := 0.0  # longest open, unattended stretch while a cleaner was spare
# Local cleanup after a cue
var locals: Array = []  # {t, area (dirty, unpainted beside), first_clean}

var reloads := 0
var lumi_cleans := 0


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


## The caller adds the crew to the tree and frees it.
func build(p_grid: SphereGrid, run_seed: int, team: Array, haulers: int, limit: int = 0, fixed: bool = false, crew_kind: String = "") -> SphereCrew:
	seed(run_seed)  # the crew's own randf() (idle rescan jitter)
	rng.seed = run_seed
	grid = p_grid
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	for c: int in grid.cell_count():
		cells.junk[c] = rng.randf_range(0.3, 1.0)
	cells.refresh_all()
	var kind := crew_kind
	if kind == "":
		kind = OS.get_environment("O151_CREW") if OS.has_environment("O151_CREW") else ("o041" if fixed else "base")
	match kind:
		"o041":
			crew = load("res://systems/opus/o155/o041_crew.gd").new() as SphereCrew
		_:
			crew = SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.area_finished.connect(func(n: int) -> void: cues.append(n))
	for i: int in team.size():
		var at: int = grid.cells_around(HUB, 1)[i % 7]
		crew.spawn(str(team[i][0]), int(team[i][1]), at, HUB, "", "clean")
	for i: int in haulers:
		crew.spawn("haulbug", 0, HUB, HUB)
	if limit > 0:
		crew.set_zone_count("clean", limit, HUB)
	if OS.has_environment("O041_BOUND") and "sweep_bound_s" in crew:
		crew.set("sweep_bound_s", float(OS.get_environment("O041_BOUND")))
	return crew


## A random crew from one seed.
static func random_team(r: RandomNumberGenerator) -> Dictionary:
	var team: Array = []
	for i: int in r.randi_range(1, 5):
		team.append([["scoopie", "scoopie", "multibot"][r.randi_range(0, 2)], r.randi_range(0, 3)])
	return {"team": team, "haulers": r.randi_range(0, 2), "limit": [0, 0, 0, 1, 2][r.randi_range(0, 4)]}


## A seeded timeline of `n` operations over `span_s` game seconds.
## mix: weights {disjoint, touching, overlap, erase, erase_stroke, lumi, reload}.
func plan(n: int, span_s: float, mix: Dictionary) -> void:
	var kinds: Array = mix.keys()
	var total := 0.0
	for k: String in kinds:
		total += float(mix[k])
	var times: Array[float] = []
	for i: int in n:
		times.append(rng.randf_range(0.0, span_s))
	times.sort()
	times[0] = 0.0  # the first order is there from the start
	for i: int in n:
		var kind := "disjoint"
		if i > 0:
			var pick := rng.randf() * total
			for k: String in kinds:
				pick -= float(mix[k])
				if pick <= 0.0:
					kind = k
					break
		ops.append({"t": times[i], "kind": kind, "size": rng.randi_range(1, 6), "r": rng.randi()})


func _region_cells(max_ring: int) -> Array[int]:
	var out: Array[int] = []
	for c: int in grid.cells_around(HUB, max_ring):
		if c != HUB:
			out.append(c)
	return out


func _grow(from: int, size: int, r: RandomNumberGenerator, allowed: Callable) -> Array[int]:
	var out: Array[int] = [from]
	var tries := 0
	while out.size() < size and tries < 60:
		tries += 1
		var base: int = out[r.randi_range(0, out.size() - 1)]
		var nbs := grid.neighbors(base)
		var nb: int = nbs[r.randi_range(0, nbs.size() - 1)]
		if not out.has(nb) and allowed.call(nb):
			out.append(nb)
	return out


func _dirty_in_region(c: int) -> bool:
	return grid.distance_m(c, HUB) < (RINGS - 1) * 17.35 and crew.cells.is_dirty(c) and c != HUB


func _apply(op: Dictionary) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(op["r"])
	var kind: String = op["kind"]
	var size := int(op["size"])
	var zone: Dictionary = crew.zones.get("clean", {})
	var stroke: Array[int] = []
	match kind:
		"cells":
			for c: int in op["cells"]:
				if crew.cells.is_dirty(c) or zone.has(c):
					stroke.append(c)
		"lumi_cell":
			if crew.cells.is_dirty(int(op["cell"])):
				crew.cells.set_junk(int(op["cell"]), 0.0)
				lumi_cleans += 1
			return
		"erase_cells":
			for c: int in op["cells"]:
				if crew.zones.get("clean", {}).has(c):
					_erase(c)
			return
		"far":
			var pool: Array[int] = []
			for c: int in _region_cells(RINGS - 2):
				if grid.distance_m(c, HUB) < FAR_MIN * 17.35 or not _dirty_in_region(c) or zone.has(c):
					continue
				var free := true
				for nb: int in grid.cells_around(c, 2):
					if zone.has(nb):
						free = false
						break
				if free:
					pool.append(c)
			if pool.is_empty():
				return
			stroke = _grow(pool[r.randi_range(0, pool.size() - 1)], size, r,
				func(c: int) -> bool: return _dirty_in_region(c) and not zone.has(c) and grid.distance_m(c, HUB) >= (FAR_MIN - 1) * 17.35)
		"disjoint":
			var pool: Array[int] = []
			for c: int in _region_cells(RINGS - 2):
				if not _dirty_in_region(c) or zone.has(c):
					continue
				var free := true
				for nb: int in grid.cells_around(c, 2):
					if zone.has(nb):
						free = false
						break
				if free:
					pool.append(c)
			if pool.is_empty():
				return
			stroke = _grow(pool[r.randi_range(0, pool.size() - 1)], size, r,
				func(c: int) -> bool: return _dirty_in_region(c) and not zone.has(c))
		"touching", "overlap":
			if zone.is_empty():
				_apply({"t": op["t"], "kind": "disjoint", "size": size, "r": op["r"]})
				return
			var keys: Array = zone.keys()
			keys.sort()
			var anchor: int = keys[r.randi_range(0, keys.size() - 1)]
			if kind == "overlap":
				# Re-paint over the patch: start on a painted tile, wander through paint and new ground.
				stroke = _grow(anchor, size + 1, r, func(c: int) -> bool: return _dirty_in_region(c) or zone.has(c))
			else:
				var edge: Array[int] = []
				for nb: int in grid.neighbors(anchor):
					if not zone.has(nb) and _dirty_in_region(nb):
						edge.append(nb)
				if edge.is_empty():
					return
				stroke = _grow(edge[r.randi_range(0, edge.size() - 1)], size, r,
					func(c: int) -> bool: return _dirty_in_region(c) and not zone.has(c))
		"erase":
			if zone.is_empty():
				return
			var keys: Array = zone.keys()
			keys.sort()
			var c: int = keys[r.randi_range(0, keys.size() - 1)]
			_erase(c)
			return
		"erase_stroke":
			if strokes.is_empty():
				return
			var s: Dictionary = strokes[r.randi_range(0, strokes.size() - 1)]
			for c: int in s["cells"]:
				if crew.zones.get("clean", {}).has(c):
					_erase(c)
			return
		"lumi":
			# Lumi clears a painted dirty tile himself (the crew may be on it).
			var dirty: Array[int] = []
			for c: int in zone:
				if crew.cells.is_dirty(c):
					dirty.append(c)
			if dirty.is_empty():
				return
			dirty.sort()
			var c2: int = dirty[r.randi_range(0, dirty.size() - 1)]
			crew.cells.set_junk(c2, 0.0)
			lumi_cleans += 1
			return
		"reload":
			var d := crew.to_dict()
			d = JSON.parse_string(JSON.stringify(d))  # what a save file gives back
			crew.from_dict(d)
			reloads += 1
			return
	if stroke.is_empty():
		return
	var new_cells: Array[int] = []
	var sweeping := _sweeping()  # painting dirty ground releases sweepers: look first
	for c: int in stroke:
		if not crew.zones.get("clean", {}).has(c):
			if crew.cells.is_dirty(c):
				pending[c] = true
				new_cells.append(c)
			painted[c] = true
		crew.set_zone_cell("clean", c, true)
	if not new_cells.is_empty():
		strokes.append({"t": t, "cells": new_cells, "attended": -1.0, "done": -1.0, "sweeping": sweeping, "starve": 0.0})


func _erase(c: int) -> void:
	painted.erase(c)
	pending.erase(c)
	crew.set_zone_cell("clean", c, false)


func _sweeping() -> bool:
	for u: Dictionary in crew.units:
		if str(u["role"]) == "clean" and (u.has("sweep_near") or u.has("stay_at")):
			return true
	return false


func _components(z: Dictionary) -> Array:
	var seen := {}
	var out: Array = []
	var keys: Array = z.keys()
	keys.sort()
	for s: int in keys:
		if seen.has(s):
			continue
		var comp: Array[int] = [s]
		seen[s] = true
		var i := 0
		while i < comp.size():
			for nb: int in grid.neighbors(comp[i]):
				if z.has(nb) and not seen.has(nb):
					seen[nb] = true
					comp.append(nb)
			i += 1
		out.append(comp)
	return out


func _fault(msg: String) -> void:
	if faults.size() < 40:
		faults.append("t=%.2f %s" % [t, msg])


func tick() -> void:
	while _op_i < ops.size() and float(ops[_op_i]["t"]) <= t:
		_apply(ops[_op_i])
		_op_i += 1
	var before: Dictionary = (crew.zones.get("clean", {}) as Dictionary).duplicate()
	# The ledger's paint must match the crew's at the start of every tick.
	for c: int in before:
		if not painted.has(c):
			_fault("crew paint has %d the ledger never painted" % c)
	for c: int in painted:
		if not before.has(c):
			_fault("ledger paint %d missing from crew zone before tick" % c)
			painted.erase(c)
	cues.clear()
	crew.tick(STEP_S)
	t += STEP_S
	var after: Dictionary = crew.zones.get("clean", {})
	var removed := {}
	for c: int in before:
		if not after.has(c):
			removed[c] = true
	var expect: Array[int] = []  # cue sizes the ledger expects
	var comps := _components(before)
	for comp: Array in comps:
		var gone := 0
		for c: int in comp:
			if removed.has(c):
				gone += 1
		if gone == 0:
			continue
		if gone != comp.size():
			_fault("L4 partial removal: %d of %d tiles of patch at %d" % [gone, comp.size(), comp[0]])
		var worked := false
		for c: int in comp:
			if crew.cells.is_dirty(c):
				_fault("L4 dirty tile %d removed from paint" % c)
			painted.erase(c)
			if pending.has(c):
				worked = true
				pending.erase(c)
				credited[c] = int(credited.get(c, 0)) + 1
				if int(credited[c]) > 1:
					_fault("L2 tile %d credited twice" % c)
		if worked:
			expect.append(comp.size())
		completions.append({"t": t, "size": comp.size(), "worked": worked, "cells": comp})
		if worked:
			_local_watch(comp)
	var got: Array[int] = cues.duplicate()
	got.sort()
	expect.sort()
	if got != expect:
		_fault("L1/L2 cues %s expected %s" % [str(got), str(expect)])
	cue_total += cues.size()
	_check_claims()
	# L3: a fully clean patch must not stand in the paint.
	var live := {}
	for comp: Array in _components(after):
		var all_clean := true
		for c: int in comp:
			if crew.cells.is_dirty(c):
				all_clean = false
				break
		if all_clean:
			var key: int = comp[0]
			live[key] = true
			if not _clean_since.has(key):
				_clean_since[key] = t
			elif t - float(_clean_since[key]) > LAG_S:
				_fault("L3 clean patch at %d (%d tiles) still painted %.1f s" % [key, comp.size(), t - float(_clean_since[key])])
				_clean_since[key] = t  # one line per stretch
	for k: int in _clean_since.keys():
		if not live.has(k):
			_clean_since.erase(k)
	_measure()


## L5: every claimed tile is the job of the robot that claimed it. An orphan
## claim hides the tile from the whole crew until the next load.
var orphan_seen := {}
var orphans := 0
func _check_claims() -> void:
	var jobs := {}
	for u: Dictionary in crew.units:
		jobs[str(u["name"])] = int(u["job"])
	for c: int in crew._claimed:
		var who := str(crew._claimed[c])
		if int(jobs.get(who, -2)) != c and not orphan_seen.has(c):
			orphan_seen[c] = t
			orphans += 1
			_fault("L5 orphan claim on %d by %s (its job %d) painted %s" % [c, who, int(jobs.get(who, -2)), painted.has(c)])
	for c: int in orphan_seen.keys():
		if not crew._claimed.has(c) or int(jobs.get(str(crew._claimed[c]), -2)) == c:
			orphan_seen.erase(c)


func _local_watch(comp: Array) -> void:
	var area := {}
	for c: int in comp:
		for n: int in grid.cells_around(c, SphereCrew.STAY_RINGS):
			if crew.cells.is_dirty(n) and not crew.zones.get("clean", {}).has(n) and _dirty_in_region(n):
				area[n] = true
	if not area.is_empty():
		locals.append({"t": t, "area": area, "first": -1.0})


## A cleaner that could answer paint: working unpainted ground or idle, while
## the zone's crew limit (if any) is not filled by cleaners already on paint.
func _spare_cleaner() -> bool:
	var on_paint := 0
	var off := 0
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean":
			continue
		# Hauling its own load, saying hello or riding: busy, not spare.
		if not str(u["mode"]) in ["go", "work", "idle"] or not (u["carry"] as Array).is_empty():
			continue
		if painted.has(int(u["job"])):
			on_paint += 1
		else:
			off += 1
	var lim := crew.zone_count("clean", HUB)
	return off > 0 and (lim <= 0 or on_paint < lim)


## Per cleaner: the longest unbroken stretch it spent off paint (on unpainted
## ground or idle, not hauling its own load) while a painted tile stood open
## and unclaimed. The service bound a sweeper owes explicit orders.
var off_paint := {}
var max_off_paint := 0.0
func _unit_service() -> void:
	var open := false
	for c: int in painted:
		if crew.cells.is_dirty(c) and not crew._claimed.has(c):
			open = true
			break
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean":
			continue
		var k := str(u["name"])
		var free := str(u["mode"]) in ["go", "work", "idle"] and (u["carry"] as Array).is_empty() and not painted.has(int(u["job"]))
		if open and free and _spare_cleaner():
			off_paint[k] = float(off_paint.get(k, 0.0)) + STEP_S
			max_off_paint = maxf(max_off_paint, float(off_paint[k]))
		else:
			off_paint[k] = 0.0


func _measure() -> void:
	_local_meter()
	var jobs := {}
	for u: Dictionary in crew.units:
		if str(u["role"]) == "clean" and int(u["job"]) >= 0:
			jobs[int(u["job"])] = true
	var spare := _spare_cleaner()
	_unit_service()
	for s: Dictionary in strokes:
		if float(s["attended"]) >= 0.0:
			continue
		var open := false
		var held := false
		for c: int in s["cells"]:
			if not painted.has(c):
				continue  # erased by the player
			if crew.cells.is_dirty(c):
				open = true
				if jobs.has(c):
					held = true
		if open and not held and spare:
			s["starve"] = float(s["starve"]) + STEP_S
			max_starve = maxf(max_starve, float(s["starve"]))
		if held or not open:
			s["attended"] = t
			for o: Dictionary in strokes:  # [O151] older orders still waiting were overtaken by this one
				if float(o["t"]) < float(s["t"]) and float(o["attended"]) < 0.0:
					o["overtaken"] = int(o.get("overtaken", 0)) + 1
			var w: float = t - float(s["t"])
			waits.append(w)
			if bool(s["sweeping"]):
				waits_sweep.append(w)
			max_wait = maxf(max_wait, w)
	for l: Dictionary in locals:
		if float(l["first"]) >= 0.0:
			continue
		for c: int in l["area"]:
			if not crew.cells.is_dirty(c):
				l["first"] = t
				break


## Strokes nobody has been sent for yet, and how long they stood (for a run cut off at the limit).
func local_dirty() -> int:
	var n := 0
	var z: Dictionary = crew.zones.get("clean", {})
	for c: int in grid.cells_around(HUB, LOCAL_RINGS):
		if c != HUB and crew.cells.is_dirty(c) and not z.has(c):
			n += 1
	return n


func _local_meter() -> void:
	if local_curve.is_empty() or t - float(local_curve[-1][0]) >= LOCAL_EVERY_S:
		var n := local_dirty()
		if local_start < 0:
			local_start = n
		local_curve.append([t, n])
		if n == 0 and local_done_t < 0.0:
			local_done_t = t
	for s: Dictionary in strokes:
		if float(s["attended"]) < 0.0:
			oldest_open = maxf(oldest_open, t - float(s["t"]))


func open_waits() -> Array[float]:
	var out: Array[float] = []
	for s: Dictionary in strokes:
		if float(s["attended"]) < 0.0:
			var open := false
			for c: int in s["cells"]:
				if painted.has(c) and crew.cells.is_dirty(c):
					open = true
			if open:
				out.append(t - float(s["t"]))
	return out


func finished() -> bool:
	if _op_i < ops.size():
		return false
	for c: int in painted:
		if crew.cells.is_dirty(c):
			return false
	return painted.is_empty()


## [O151] Run to limit_s whatever is left (a control run with no orders ends at once with run()).
func run_for(limit_s: float) -> void:
	while t < limit_s:
		tick()


func run(limit_s: float) -> void:
	while t < limit_s and not finished():
		tick()
	# Let the last prune land.
	for i: int in int(LAG_S / STEP_S) + 4:
		tick()
	if not painted.is_empty():
		var dirty := 0
		for c: int in painted:
			if crew.cells.is_dirty(c):
				dirty += 1
		_fault("END %d tiles still painted (%d dirty) at %.0f s" % [painted.size(), dirty, t])
	if not pending.is_empty():
		_fault("END %d worked tiles never credited: %s" % [pending.size(), str(pending.keys().slice(0, 8))])


func local_stats() -> Dictionary:
	var n := 0
	var swept := 0
	var worst := 0.0
	for l: Dictionary in locals:
		n += 1
		if float(l["first"]) >= 0.0:
			swept += 1
			worst = maxf(worst, float(l["first"]) - float(l["t"]))
	return {"n": n, "swept": swept, "worst_first_s": worst}


func summary() -> Dictionary:
	var ow := open_waits()
	var worst_open := 0.0
	for w: float in ow:
		worst_open = maxf(worst_open, w)
	return {"t": t, "ops": ops.size(), "strokes": strokes.size(), "completions": completions.size(), "cues": cue_total,
		"reloads": reloads, "lumi": lumi_cleans, "faults": faults.size(), "orphans": orphans, "max_wait": maxf(max_wait, worst_open), "max_starve": max_starve, "max_off_paint": max_off_paint,
		"open": ow.size(), "local": local_stats()}
