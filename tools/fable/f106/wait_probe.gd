extends RefCounted
## F106 probe. A real SphereCrew as far records on a seeded all-dirty grid,
## one painted patch where the cleaners start and painted islands away from
## it. Measures, from the moment the first patch closes, how long each island
## stands with no cleaner, when it is finished, and how far the cleaners
## drive between tiles. The same seed gives the same layout for every policy.
##
## Policies:
##   "head"         the crew code as it is on the base commit
##   "sweep_all"    every cleaner of the group stays beside the patch (the
##                  rule F021 shipped first; re-marked from outside)
##   "orders_first" every cleaner leaves at once while paint is open, and
##                  nobody owes the sweep
##   "bounded"      systems/fable/f106/bounded_service.gd
##   "bounded_share" the same with share_islands on

const Policy := preload("res://systems/fable/f106/bounded_service.gd")
const GRID_LEVEL := 5
const HUB := 100
const STEP_S := 0.25
const RINGS := 10

var grid: SphereGrid
var crew: SphereCrew
var policy_name := "head"
var policy: Policy
var t := 0.0
var close_t := -1.0
var patch: Array[int] = []
var islands: Array = []  # Array of Array[int]
var near_area := {}
var attended: Array[float] = []
var done: Array[float] = []
var near_clean_t := -1.0
var transit_m := 0.0  # driven between tiles, all cleaners, from close_t
var transit_to_orders_m := 0.0  # the same, until the last island is finished
var cells_cleaned := 0
## Longest stretch an island stood open with no cleaner while a cleaner was
## sweeping unpainted ground beside a closed patch: the wait the stay rule adds.
var starve_max_s := 0.0
var max_on_paint := 0  # most cleaners holding painted tiles at once
var _starve: Array[float] = []
var finished: Array[int] = []
var _dir := {}
var _zone_before := {}
var _dirty_start := 0


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


## The caller adds the returned crew to the tree and frees it.
func build(p_grid: SphereGrid, p_policy: String, rng_seed: int) -> SphereCrew:
	seed(rng_seed)
	grid = p_grid
	policy_name = p_policy
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	cells.refresh_all()
	crew = SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.area_finished.connect(func(n: int) -> void: finished.append(n))
	if p_policy in ["bounded", "bounded_share"]:
		policy = Policy.new().attach(crew)
		policy.share_islands = p_policy == "bounded_share"
	return crew


## A layout from one seed: {near, islands: [[ring, size]..], crew: [[type, tier]..], haulers, limit}.
static func random_layout(rng: RandomNumberGenerator, mixed: bool, lone: bool) -> Dictionary:
	var n := 1 if lone else rng.randi_range(2, 6)
	var team: Array = []
	for i: int in n:
		if mixed:
			team.append([["scoopie", "scoopie", "multibot"][rng.randi_range(0, 2)], rng.randi_range(0, 3)])
		else:
			team.append(["scoopie", 0])
	var isl: Array = []
	for i: int in rng.randi_range(1, 3):
		isl.append([rng.randi_range(5, 9), rng.randi_range(1, 6)])
	return {"near": rng.randi_range(1, 6), "islands": isl, "crew": team,
		"haulers": rng.randi_range(0, 2) if mixed else 0, "limit": 0, "junk_seed": rng.randi()}


func _grow(from: int, size: int, rng: RandomNumberGenerator, avoid: Dictionary) -> Array[int]:
	var out: Array[int] = [from]
	var tries := 0
	while out.size() < size and tries < 200:
		tries += 1
		var base: int = out[rng.randi_range(0, out.size() - 1)]
		var nbs := grid.neighbors(base)
		var nb: int = nbs[rng.randi_range(0, nbs.size() - 1)]
		if not out.has(nb) and not avoid.has(nb):
			out.append(nb)
	return out


func lay_out(layout: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(layout["junk_seed"])
	patch = _grow(HUB, int(layout["near"]), rng, {})
	near_area = {}
	for c: int in patch:
		for n: int in grid.cells_around(c, SphereCrew.STAY_RINGS):
			near_area[n] = true
	# An island keeps clear of the ground beside the patch and of other islands.
	var avoid := {}
	for c: int in patch:
		for n: int in grid.cells_around(c, SphereCrew.STAY_RINGS * 2 + 1):
			avoid[n] = true
	islands = []
	for spec: Array in layout["islands"]:
		var ring := int(spec[0])
		var inner := {}
		for c: int in grid.cells_around(HUB, ring - 1):
			inner[c] = true
		var shell: Array[int] = []
		for c: int in grid.cells_around(HUB, ring):
			if not inner.has(c) and not avoid.has(c):
				shell.append(c)
		if shell.is_empty():
			continue
		var island := _grow(shell[rng.randi_range(0, shell.size() - 1)], int(spec[1]), rng, avoid)
		islands.append(island)
		for c: int in island:
			for n: int in grid.cells_around(c, SphereCrew.STAY_RINGS * 2 + 1):
				avoid[n] = true
	var painted: Array[int] = patch.duplicate()
	for island: Array[int] in islands:
		painted.append_array(island)
	for c: int in painted:
		crew.cells.set_junk(c, rng.randf_range(0.3, 1.0))
		crew.set_zone_cell("clean", c, true)
	var team: Array = layout["crew"]
	for i: int in team.size():
		crew.spawn(str(team[i][0]), int(team[i][1]), patch[i % patch.size()], HUB, "", "clean")
	for i: int in int(layout.get("haulers", 0)):
		crew.spawn("haulbug", 0, HUB, HUB)
	if int(layout.get("limit", 0)) > 0:
		crew.set_zone_count("clean", int(layout["limit"]), HUB)
	attended.resize(islands.size())
	attended.fill(-1.0)
	done.resize(islands.size())
	done.fill(-1.0)
	_starve.resize(islands.size())
	_starve.fill(0.0)
	_dirty_start = _dirty_total()


func _dirty_total() -> int:
	var n := 0
	for c: int in grid.cells_around(HUB, RINGS + 2):
		if crew.cells.is_dirty(c):
			n += 1
	return n


func orders_done() -> bool:
	return not done.has(-1.0)


func all_done() -> bool:
	return orders_done() and near_clean_t >= 0.0


## Run until every island and the ground beside the first patch are clean,
## or `limit_s` after the first patch closed.
func run(limit_s: float, start_limit_s: float = 4000.0) -> void:
	while (close_t < 0.0 and t < start_limit_s) or (close_t >= 0.0 and t - close_t < limit_s and not all_done()):
		tick()
	cells_cleaned = _dirty_start - _dirty_total()


func tick() -> void:
	_zone_before = (crew.zones.get("clean", {}) as Dictionary).duplicate()
	if policy:
		policy.before_tick()
	var n_before := finished.size()
	crew.tick(STEP_S)
	t += STEP_S
	if finished.size() > n_before:
		_patch_closed()
	if policy:
		policy.after_tick(STEP_S)
	elif policy_name == "orders_first":
		for u: Dictionary in crew.units:
			if (u.has("sweep_near") or u.has("stay_at")) and crew._open_paint(crew.zone_for("clean", HUB)):
				crew._leave_patch(u)
	_measure()


func _patch_closed() -> void:
	var z: Dictionary = crew.zones.get("clean", {})
	var first := true
	for c: int in patch:
		if z.has(c):
			first = false
	if close_t < 0.0 and first:
		close_t = t
	if policy_name != "sweep_all":
		return
	# The first F021 rule: nobody is freed while ground beside the patch is left.
	var gone: Array[int] = []
	for c: int in _zone_before:
		if not z.has(c):
			gone.append(c)
	if gone.is_empty():
		return
	var area := crew._cells_beside(gone)
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean":
			continue
		var job := int(u["job"])
		var here: bool = area.has(job) if job >= 0 else area.has(crew.unit_cell(u))
		if u.get("sweep_area", {}).has(gone[0]) or (here and not u.has("sweep_near")):
			u["sweep_near"] = true
			u["sweep_area"] = area
			u.erase("stay_at")
			u.erase("last_local")
			u.erase("return_to_orders")


func _measure() -> void:
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean":
			continue
		var d: Vector3 = crew.unit_dir(u)
		var key := int(u["slot"])
		if close_t >= 0.0 and _dir.has(key) and str(u["mode"]) == "go":
			var m: float = (_dir[key] as Vector3).angle_to(d) * grid.radius_m
			transit_m += m
			if not orders_done():
				transit_to_orders_m += m
		_dir[key] = d
	var sweeper := false
	var on_paint := 0
	var z: Dictionary = crew.zones.get("clean", {})
	for u: Dictionary in crew.units:
		if str(u["role"]) == "clean" and u.has("sweep_near") and not z.has(int(u["job"])):
			sweeper = true
		if str(u["role"]) == "clean" and z.has(int(u["job"])):
			on_paint += 1
	max_on_paint = maxi(max_on_paint, on_paint)
	if close_t < 0.0:
		return
	for i: int in islands.size():
		var open := false
		var held := false
		for c: int in islands[i]:
			if crew.cells.is_dirty(c):
				open = true
			if crew.is_claimed(c):
				held = true
		_starve[i] = _starve[i] + STEP_S if open and not held and sweeper else 0.0
		starve_max_s = maxf(starve_max_s, _starve[i])
		if attended[i] < 0.0 and (held or not open):
			attended[i] = t
		if done[i] < 0.0 and not open:
			done[i] = t
	if near_clean_t < 0.0:
		var left := false
		for c: int in near_area:
			if crew.cells.is_dirty(c):
				left = true
				break
		if not left:
			near_clean_t = t


func row() -> Dictionary:
	var waits: Array[float] = []
	var dones: Array[float] = []
	for i: int in islands.size():
		waits.append((attended[i] - close_t) if attended[i] >= 0.0 else INF)
		dones.append((done[i] - close_t) if done[i] >= 0.0 else INF)
	return {"policy": policy_name, "close_t": close_t, "wait": waits, "done": dones,
		"near_clean": (near_clean_t - close_t) if near_clean_t >= 0.0 else INF,
		"transit_m": transit_m, "transit_to_orders_m": transit_to_orders_m, "cells": cells_cleaned,
		"starve_max": starve_max_s, "end": t - close_t}
