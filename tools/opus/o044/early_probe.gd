extends RefCounted
## [O044] Early play on the real Bellford ground: city-outward selection against today's
## nearest-to-the-robot search ("wandering").
##
## The ground as a new game leaves it: everything dirty except Lift I's 80 m round the pad, the
## bridge broken, the west bank's share measured by Bellford's own _measure_bank every 5 s (so
## the preferred-bank search runs while the share is under west_needed, as in play). Robots are
## hired at seeded times through the first hour. Lumi (optional) cleans the dirty tile nearest to
## her every `lumi_every` seconds, walking out from the pad.
##
## Each cleaner pick is logged with an independent ledger, built by flooding land (no water, no
## blocked cells) from the robot and from the hub over the tiles the home crew may take:
##   hops      land steps from the robot to its pick;
##   near      land steps to the nearest free dirty tile from the robot (any free tile it may take);
##   far       hops - near >= FAR_STEPS: a far pick while nearer work was free;
##   ring      the pick's ring round the hub; inner = innermost ring with free work;
##   behind    ring - inner >= BEHIND_RINGS: a pick far out while the city still has free work.
## Outcomes: when each band of rings round the pad is clean, tiles cleaned at 30 and 60 min,
## driving per tile (cleaners and haulers), dirty tiles left behind the front, west share.

const Fixture := preload("res://tools/opus/o044/bank_fixture.gd")
const STEP := 0.5
const FAR_STEPS := 3
const BEHIND_RINGS := 3
const RING_M := 17.35  # one hex ring, as region_m() counts it


class HeadCrew extends SphereCrew:
	var picks: Array = []

	func _init() -> void:
		if "outward_band" in self:
			set("outward_band", -1)  # today's search, also on a tree with the O044 diff applied

	func claim_dirty(from: int, hub: int, p_rings: int = -1, role: String = "clean", who: String = "", use_zone: bool = true) -> int:
		var r := super(from, hub, p_rings, role, who, use_zone)
		if role == "clean" and who != "":
			picks.append([who, from, r])
		return r


class OutCrew extends O044Crew:
	var picks: Array = []

	func claim_dirty(from: int, hub: int, p_rings: int = -1, role: String = "clean", who: String = "", use_zone: bool = true) -> int:
		var r := super(from, hub, p_rings, role, who, use_zone)
		if role == "clean" and who != "":
			picks.append([who, from, r])
		return r


var fx: Fixture
var crew: SphereCrew
var rng := RandomNumberGenerator.new()
var t := 0.0
var policy := "head"
var hires: Array = []  # [t, type, tier]
var lumi_every := 0.0
var lumi_cell := -1
var _lumi_next := 0.0
var _flags_before: Dictionary
var _shares_before: Dictionary
var allowed: Dictionary = {}  # cells the home crew may take while the bridge is down
var ring_of: Dictionary = {}
var bands: Array = [[5, 6], [5, 8], [5, 10]]  # hex rings round the pad (Lift I clears to ~4.6)
var band_clean_t: Array = [-1.0, -1.0, -1.0]
var _band_cells: Array = []

# ledger
var picks_n := 0
var far_n := 0
var far_extra_steps := 0
var behind_n := 0
var behind_rings_sum := 0
var max_behind := 0
var picks_log: Array[String] = []
var drive_clean_m := 0.0
var drive_haul_m := 0.0
var _last_dir: Dictionary = {}
var cleaned_by_crew := 0
var cleaned_by_lumi := 0
var cleaned_30 := -1
var cleaned_60 := -1
var left_behind_sum := 0.0
var left_behind_n := 0
var idle_clean_s := 0.0
var share_60 := -1.0
var dirty_start := 0
var bank_switches := 0
var _bank: Dictionary = {}
var band_dirty: Array = []


func build(parent: Node, run_seed: int, p_policy: String, band: int = 2) -> void:
	rng.seed = run_seed
	seed(run_seed)
	policy = p_policy
	_flags_before = GameState.flags
	GameState.flags = {}
	if OS.get_environment("O044_LOCAL") == "1":
		GameState.flags["wend_local_route"] = true  # a new landing: finish the home side first
	fx = Fixture.new()
	fx.build(parent)
	if OS.get_environment("O044_REPAIRED") == "1":
		GameState.flags[Bellford.FLAG_FIXED] = true  # the bridge already repaired: both banks open
		fx.town.bridge.set_fixed(true, false)
	_shares_before = fx.town.shares.duplicate()
	crew = fx.crew(parent, OutCrew if policy == "outward" else HeadCrew)
	if policy == "outward":
		(crew as O044Crew).band = band
	crew.cell_cleaned.connect(func(_c: int) -> void: cleaned_by_crew += 1)
	var home := fx.home
	for c: int in crew.grid.cells_around(home, 6):
		if crew.grid.distance_m(c, home) <= 80.0:
			crew.cells.set_junk(c, 0.0)  # Lift I
	# The tiles the home crew may take while the bridge is down (its search region), by ring.
	var lim := crew.region_m()
	var seen := {home: true}
	var front: Array[int] = [home]
	while not front.is_empty():
		var nxt: Array[int] = []
		for c: int in front:
			if crew.cells.state[c] != 5:
				allowed[c] = true
				ring_of[c] = roundi(crew.grid.distance_m(c, home) / RING_M)
			for nb: int in crew.grid.neighbors(c):
				if seen.has(nb):
					continue
				seen[nb] = true
				if crew.crossing.east.has(nb) and not Bellford.bridge_fixed():
					continue
				if crew.grid.distance_m(nb, home) < lim or crew.crossing.includes(nb):
					nxt.append(nb)
		front = nxt
	for b: Array in bands:
		var list: Array[int] = []
		for c: int in allowed:
			if int(ring_of[c]) >= int(b[0]) and int(ring_of[c]) <= int(b[1]) and not crew.cells.has_flag(c, SphereCells.F_HUB):
				list.append(c)
		_band_cells.append(list)
	for c: int in allowed:
		if crew.cells.is_dirty(c) and not crew.cells.has_flag(c, SphereCells.F_HUB):
			dirty_start += 1
	for i: int in bands.size():
		var n := 0
		for c: int in _band_cells[i]:
			if crew.cells.is_dirty(c):
				n += 1
		band_dirty.append(n)
	_measure_share()
	# Seeded first hour: a Scoopie at the start (the first hire), a Haul Bug, more Scoopies.
	hires = [[0.0, "scoopie", 0], [rng.randf_range(200.0, 500.0), "haulbug", 0],
		[rng.randf_range(700.0, 1300.0), "scoopie", 0], [rng.randf_range(1600.0, 2600.0), "scoopie", rng.randi_range(0, 1)]]
	if rng.randf() < 0.5:
		hires.append([rng.randf_range(2600.0, 3300.0), "scoopie", 1])
	lumi_every = 0.0 if rng.randf() < 0.3 else rng.randf_range(25.0, 60.0)
	lumi_cell = home


func finish() -> void:
	crew.free()
	fx.town.shares = _shares_before
	fx.free_all()
	GameState.flags = _flags_before


func _measure_share() -> void:
	fx.town._measure_bank("west", fx.town.west_cells)


func run(limit_s: float) -> void:
	var hi := 0
	while t < limit_s:
		while hi < hires.size() and float(hires[hi][0]) <= t:
			var h: Array = hires[hi]
			if str(h[1]) == "scoopie":
				crew.spawn("scoopie", int(h[2]), fx.home, fx.home, "", "clean")
			else:
				crew.spawn("haulbug", int(h[2]), fx.home, fx.home)
			hi += 1
		if lumi_every > 0.0 and t >= _lumi_next:
			_lumi_next = t + lumi_every
			_lumi_clean()
		if fmod(t, 5.0) < STEP:
			_measure_share()
		var n0: int = (crew.get("picks") as Array).size()
		crew.tick(STEP)
		t += STEP
		var picks: Array = crew.get("picks")
		for i: int in range(n0, picks.size()):
			_judge(picks[i])
		_watch()
		if cleaned_30 < 0 and t >= 1800.0:
			cleaned_30 = cleaned_by_crew
		if cleaned_60 < 0 and t >= 3600.0:
			cleaned_60 = cleaned_by_crew
			share_60 = float(fx.town.shares["west"])


func _lumi_clean() -> void:
	# Nearest dirty land tile to Lumi on the reachable west bank (claimed or not: she does not ask).
	var best := -1
	var bd := INF
	for c: int in crew.grid.cells_around(lumi_cell, 4):
		if allowed.has(c) and crew.cells.is_dirty(c) and not crew.cells.has_flag(c, SphereCells.F_HUB):
			var d := crew.grid.distance_m(c, lumi_cell) + 0.3 * crew.grid.distance_m(c, fx.home)
			if d < bd:
				bd = d
				best = c
	if best < 0:
		for c: int in allowed:
			if crew.cells.is_dirty(c) and not crew.cells.has_flag(c, SphereCells.F_HUB):
				var d2 := crew.grid.distance_m(c, fx.home)
				if d2 < bd:
					bd = d2
					best = c
	if best >= 0:
		crew.cells.set_junk(best, 0.0)
		cleaned_by_lumi += 1
		lumi_cell = best


## Land steps from `from` to every free tile the crew may take (flood over dry, unblocked land).
func _flood(from: int, who: String, pick: int) -> Dictionary:
	var dist := {from: 0}
	var front: Array[int] = [from]
	var d := 0
	var nearest := -1
	var pick_d := -1
	while not front.is_empty() and d < 60:
		var nxt: Array[int] = []
		for c: int in front:
			if nearest < 0 and _free(c, who, pick):
				nearest = d
			if c == pick:
				pick_d = d
			for nb: int in crew.grid.neighbors(c):
				if dist.has(nb) or crew.cells.state[nb] == 5 or crew.blocked.has(nb) or not allowed.has(nb):
					continue
				dist[nb] = d + 1
				nxt.append(nb)
		if nearest >= 0 and pick_d >= 0:
			break
		front = nxt
		d += 1
	return {"near": nearest, "pick": pick_d}


func _free(c: int, who: String, pick: int) -> bool:
	if not allowed.has(c) or not crew.cells.is_dirty(c) or crew.cells.has_flag(c, SphereCells.F_HUB):
		return false
	var owner: String = str(crew._claimed.get(c, ""))
	return owner == "" or owner == who or c == pick


func _judge(p: Array) -> void:
	var who: String = p[0]
	var from: int = p[1]
	var pick: int = p[2]
	if pick < 0:
		return
	picks_n += 1
	var f := _flood(crew.land_cell(from), who, pick)
	var extra := int(f["pick"]) - int(f["near"]) if int(f["pick"]) >= 0 and int(f["near"]) >= 0 else 0
	if extra >= FAR_STEPS:
		far_n += 1
		far_extra_steps += extra
		if picks_log.size() < 40:
			picks_log.append("%.0f far %s from %d pick %d steps %d nearest %d ring %d" % [t, who, from, pick, int(f["pick"]), int(f["near"]), int(ring_of.get(pick, -1))])
	var inner := 999
	for c: int in allowed:
		if int(ring_of[c]) < inner and _free(c, who, pick):
			inner = int(ring_of[c])
	var behind := int(ring_of.get(pick, inner)) - inner
	max_behind = maxi(max_behind, behind)
	if behind >= BEHIND_RINGS:
		behind_n += 1
		behind_rings_sum += behind


func _watch() -> void:
	for u: Dictionary in crew.units:
		var d: Vector3 = crew.unit_dir(u)
		var name := str(u["name"])
		if _last_dir.has(name):
			var m: float = (_last_dir[name] as Vector3).angle_to(d) * crew.surface.radius
			if str(u["role"]) == "clean":
				drive_clean_m += m
			else:
				drive_haul_m += m
		_last_dir[name] = d
		var east := crew.crossing.east.has(crew.grid.cell_at(d))
		if str(u["role"]) == "clean" and _bank.has(name) and bool(_bank[name]) != east and (crew.crossing.east.has(crew.grid.cell_at(d)) or crew.crossing.west.has(crew.grid.cell_at(d))):
			bank_switches += 1
		if crew.crossing.includes(crew.grid.cell_at(d)):
			_bank[name] = east
		if str(u["role"]) == "clean" and int(u["job"]) < 0:
			idle_clean_s += STEP
	for i: int in bands.size():
		if fmod(t, 5.0) < STEP and band_clean_t[i] < 0.0 and (_band_cells[i] as Array).all(func(c: int) -> bool: return not crew.cells.is_dirty(c)):
			band_clean_t[i] = t
	if fmod(t, 30.0) < STEP:
		# Dirty tiles left two or more rings inside the furthest tile cleaned so far.
		var front := 0
		for c: int in allowed:
			if not crew.cells.is_dirty(c) and int(ring_of[c]) > front:
				front = int(ring_of[c])
		var behind := 0
		for c: int in allowed:
			if crew.cells.is_dirty(c) and int(ring_of[c]) <= front - 2 and not crew.cells.has_flag(c, SphereCells.F_HUB):
				behind += 1
		left_behind_sum += behind
		left_behind_n += 1


func row() -> Dictionary:
	var cells := maxf(1.0, float(cleaned_by_crew))
	return {"policy": policy, "lumi_every": lumi_every, "hires": hires.size(), "picks": picks_n,
		"far": far_n, "far_share": float(far_n) / maxf(1.0, float(picks_n)), "far_extra": far_extra_steps,
		"behind": behind_n, "behind_share": float(behind_n) / maxf(1.0, float(picks_n)), "max_behind": max_behind,
		"band_clean": band_clean_t, "cleaned_30": cleaned_30, "cleaned_60": cleaned_60, "lumi": cleaned_by_lumi,
		"drive_clean_per_tile": drive_clean_m / cells, "drive_haul_m": drive_haul_m, "left_behind": left_behind_sum / maxf(1.0, float(left_behind_n)),
		"idle_clean_s": idle_clean_s, "share_60": share_60, "west_needed": fx.town.west_needed(),
		"dirty_start": dirty_start, "nbr_m": crew.grid.distance_m(fx.home, crew.grid.neighbors(fx.home)[0]), "bank_switches": bank_switches, "band_dirty": band_dirty, "moves": int(crew.get("outward_moves")) if policy == "outward" else 0, "sparse_skips": int(crew.get("sparse_skips")) if policy == "outward" else 0}
