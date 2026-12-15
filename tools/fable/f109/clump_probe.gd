extends RefCounted
## [F109] Probe. A real SphereCrew (far records, the F106 fixture) on a clean seeded grid with ONE
## painted block of N tiles: either "compact" (a round blob) or "serpentine" (a winding strip one
## tile wide whose turns never touch). Both shapes get the same tiles' worth of debris: the same
## list of junk amounts, and their centre the same distance from the base. Measures how the
## cleaners bunch up, how far they drive between tiles, and what the haulers pay for it.
##
## Policies: "head" the crew as it is; "spread" systems/fable/f109/work_spread.gd.

const Spread := preload("res://systems/fable/f109/work_spread.gd")
const GRID_LEVEL := 5
const HUB := 100
const STEP_S := 0.25
const RINGS := 12

var grid: SphereGrid
var crew: SphereCrew
var policy_name := "head"
var policy: Spread
var block: Array[int] = []
var t := 0.0
var block_done_t := -1.0
var hauled_done_t := -1.0
var clean_go_m := 0.0  # cleaners, driven between tiles
var haul_m := 0.0  # haulers, driven in all
var clean_idle_s := 0.0
var sum_gap := 0.0  # sum over samples of each working cleaner's steps to the nearest other cleaner's tile
var gap_n := 0
var beside_s := 0.0  # cleaner-seconds with another cleaner's tile touching its own
var busy_s := 0.0  # cleaner-seconds holding a tile
var leapfrogs := 0  # a new tile that does not touch the cleaner's last one
var jobs := 0
var bales_made := 0
var bale_wait: Array[float] = []  # pressed -> picked up
var cashed := 0
var stolen := 0  # a tile a cleaner was working that it lost while the tile was still dirty
var cleaned_twice := 0
var _mode := {}
var _cleaned := {}
var _bale_seen := {}
var _dir := {}
var _last_job := {}
var _prev_job := {}
var _hops_cache := {}


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


static func ring_of(g: SphereGrid, from: int, upto: int) -> Dictionary:
	var dist: Dictionary = {from: 0}
	var front: Array[int] = [from]
	for r: int in upto:
		var nxt: Array[int] = []
		for c: int in front:
			for n: int in g.neighbors(c):
				if not dist.has(n):
					dist[n] = r + 1
					nxt.append(n)
		front = nxt
	return dist


## A winding strip of `n` tiles, one tile wide: every tile touches only the one before and the one
## after it. Kept between rings `lo` and `hi` of the base. Empty when the seed runs into itself.
static func serpentine(g: SphereGrid, rng: RandomNumberGenerator, n: int, lo: int, hi: int) -> Array[int]:
	var ring: Dictionary = ring_of(g, HUB, hi + 1)
	var starts: Array[int] = []
	for c: int in ring:
		if int(ring[c]) >= lo and int(ring[c]) <= hi:
			starts.append(c)
	starts.sort()
	for attempt: int in 60:
		var path: Array[int] = [starts[rng.randi_range(0, starts.size() - 1)]]
		var on: Dictionary = {path[0]: true}
		var straight: int = -1
		while path.size() < n:
			var head: int = path[path.size() - 1]
			var options: Array[int] = []
			for nb: int in g.neighbors(head):
				if on.has(nb) or not ring.has(nb) or int(ring[nb]) < lo or int(ring[nb]) > hi:
					continue
				var touching: int = 0
				for nn: int in g.neighbors(nb):
					if on.has(nn):
						touching += 1
				if touching == 1:
					options.append(nb)
			if options.is_empty():
				break
			var pick: int = options[rng.randi_range(0, options.size() - 1)]
			path.append(pick)
			on[pick] = true
			straight = pick
		if path.size() == n:
			return path
	return []


## A round blob of `n` tiles about `centre` (nearest first).
static func compact(g: SphereGrid, centre: int, n: int) -> Array[int]:
	var dist: Dictionary = ring_of(g, centre, 8)
	var cellsl: Array = dist.keys()
	cellsl.sort_custom(func(a: int, b: int) -> bool:
		var da: float = g.distance_m(a, centre)
		var db: float = g.distance_m(b, centre)
		return da < db or (da == db and a < b))
	var out: Array[int] = []
	for i: int in n:
		out.append(int(cellsl[i]))
	return out


static func mean_dist_m(g: SphereGrid, cellsl: Array) -> float:
	var s: float = 0.0
	for c: int in cellsl:
		s += g.distance_m(c, HUB)
	return s / maxf(1.0, cellsl.size())


## The two shapes of one seed: {serpentine, compact, junk}. The blob's centre is the tile whose
## blob lies, on average, as far from the base as the strip does (same side of the base).
static func shapes(g: SphereGrid, shape_seed: int, n: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var s: Array[int] = serpentine(g, rng, n, 3, 10)
	if s.is_empty():
		return {}
	var want: float = mean_dist_m(g, s)
	var mid := Vector3.ZERO
	for c: int in s:
		mid += g.centers[c]
	mid = mid.normalized()
	var best: Array[int] = []
	var best_err: float = INF
	var ring: Dictionary = ring_of(g, HUB, 11)
	var cand: Array = ring.keys()
	cand.sort()
	for c: int in cand:
		if int(ring[c]) < 3 or g.centers[c].angle_to(mid) * g.radius_m > 60.0:
			continue
		var b: Array[int] = compact(g, c, n)
		if b.has(HUB):
			continue
		var err: float = absf(mean_dist_m(g, b) - want)
		if err < best_err:
			best_err = err
			best = b
	var junk: Array[float] = []
	for i: int in n:
		junk.append(snappedf(rng.randf_range(0.3, 1.0), 0.01))
	return {"serpentine": s, "compact": best, "junk": junk}


## `stretch_gate` false spreads every painted group (what the sweep measured); true keeps the
## prototype's own gate, which leaves round blobs to the crew's rule.
func build(p_grid: SphereGrid, p_policy: String, rng_seed: int, stretch_gate: bool = false) -> SphereCrew:
	seed(rng_seed)
	grid = p_grid
	policy_name = p_policy
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(0.0)
	cells.refresh_all()
	crew = SphereCrew.new()
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	crew.hubs = PackedInt32Array([HUB])
	crew.bale_cashed.connect(func(_v: float) -> void: cashed += 1)
	crew.cell_cleaned.connect(func(c: int) -> void:
		if _cleaned.has(c):
			cleaned_twice += 1
		_cleaned[c] = true)
	if p_policy == "spread":
		policy = Spread.new().attach(crew) as Spread
		if not stretch_gate:
			policy.min_stretch = 0.0
	return crew


## Paint the block and put the crew at the base. junk[i] goes on the i-th tile nearest the base, so
## both shapes carry the same debris at the same rank of distance.
func lay_out(p_block: Array[int], junk: Array, cleaners: int, haulers: int, tier: int = 0) -> void:
	block = p_block.duplicate()
	var order: Array = block.duplicate()
	order.sort_custom(func(a: int, b: int) -> bool:
		var da: float = grid.distance_m(a, HUB)
		var db: float = grid.distance_m(b, HUB)
		return da < db or (da == db and a < b))
	for i: int in order.size():
		crew.cells.set_junk(int(order[i]), float(junk[i]))
		crew.set_zone_cell("clean", int(order[i]), true)
	for i: int in cleaners:
		crew.spawn("scoopie", tier, HUB, HUB, "", "clean")
	for i: int in haulers:
		crew.spawn("haulbug", tier, HUB, HUB)


func _hops(a: int, b: int) -> int:
	if not _hops_cache.has(a):
		_hops_cache[a] = ring_of(grid, a, 40)
	return int((_hops_cache[a] as Dictionary).get(b, 99))


func run(limit_s: float) -> void:
	while t < limit_s and hauled_done_t < 0.0:
		tick()


func tick() -> void:
	crew.tick(STEP_S)
	t += STEP_S
	if policy:
		policy.after_tick()
	_measure()


func _measure() -> void:
	var holding: Array = []
	for u: Dictionary in crew.units:
		var slot: int = int(u["slot"])
		var d: Vector3 = crew.unit_dir(u)
		var moved: float = (_dir[slot] as Vector3).angle_to(d) * grid.radius_m if _dir.has(slot) else 0.0
		_dir[slot] = d
		if str(u["role"]) == "haul":
			haul_m += moved
			continue
		if str(u["role"]) != "clean":
			continue
		var job: int = int(u["job"])
		if str(_mode.get(slot, "")) == "work" and int(_last_job.get(slot, -1)) != job \
				and int(_last_job.get(slot, -1)) >= 0 and crew.cells.is_dirty(int(_last_job[slot])):
			stolen += 1
		_mode[slot] = str(u["mode"])
		if block_done_t < 0.0:
			if str(u["mode"]) == "go":
				clean_go_m += moved
			elif job < 0:
				clean_idle_s += STEP_S
		if job >= 0:
			holding.append(job)
			if int(_last_job.get(slot, -1)) != job:
				jobs += 1
				var prev: int = int(_prev_job.get(slot, -1))
				if prev >= 0 and _hops(prev, job) > 1:
					leapfrogs += 1
				_prev_job[slot] = job
		_last_job[slot] = job
	for i: int in holding.size():
		busy_s += STEP_S
		if holding.size() < 2:
			continue
		var near: int = 99
		for j: int in holding.size():
			if j != i:
				near = mini(near, _hops(int(holding[i]), int(holding[j])))
		sum_gap += near
		gap_n += 1
		if near <= 1:
			beside_s += STEP_S
	var live := {}
	for b: Dictionary in crew.bales:
		var id: int = int(b["id"])
		live[id] = true
		if not _bale_seen.has(id):
			_bale_seen[id] = t
			bales_made += 1
	for id: int in _bale_seen.keys():
		if not live.has(id) and float(_bale_seen[id]) >= 0.0:
			bale_wait.append(t - float(_bale_seen[id]))
			_bale_seen[id] = -1.0
	if block_done_t < 0.0:
		var left := false
		for c: int in block:
			if crew.cells.is_dirty(c):
				left = true
				break
		if not left:
			block_done_t = t
	elif hauled_done_t < 0.0 and crew.bales.is_empty():
		var carrying := false
		for u: Dictionary in crew.units:
			if not (u["carry"] as Array).is_empty() or float(u["hopper"]) > 0.0:
				carrying = true
		if not carrying:
			hauled_done_t = t


func row() -> Dictionary:
	var w: Array = bale_wait.duplicate()
	w.sort()
	return {"policy": policy_name, "block_s": block_done_t, "hauled_s": hauled_done_t,
		"clean_go_m": clean_go_m, "haul_m": haul_m, "idle_s": clean_idle_s,
		"gap": sum_gap / maxf(1.0, gap_n), "beside": beside_s / maxf(STEP_S, busy_s),
		"leapfrog": float(leapfrogs) / maxf(1.0, jobs), "jobs": jobs, "bales": bales_made, "cashed": cashed,
		"bale_wait_mean": (w.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / w.size()) if not w.is_empty() else 0.0,
		"bale_wait_max": float(w[-1]) if not w.is_empty() else 0.0,
		"stolen": stolen, "cleaned_twice": cleaned_twice, "cleaned": _cleaned.size(),
		"redirects": policy.redirects if policy else 0, "splits": policy.splits if policy else 0}
