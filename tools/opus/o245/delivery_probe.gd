extends RefCounted
## [O245] Does an automatic hire actually reach and work at another base? Real Verdance planet
## (seed 4471, Bellford fixture), the real SphereCrew as far records, the real BotFabricator wired
## the way _wire() wires it on Verdance (delivery_sites, work_fn = crew.can_employ, the crew as the
## survey crew), with six woken bases that each have a Bay and a starting crew like Codex's local
## baseline (8 Scoopies and 8 Haul Bugs across six bases). Optional extra sites: one woken base
## without a Bay and one Bay-less, unwoken base, which must never get a delivery.
##
## Ledger per delivery (robot_made + the crew's new unit): the base dispatch_target chose, where the
## robot appeared, the base it reports to, seconds to its first job or bale, whether that job is in
## its own base's region, robots and dirty tiles at each base when it arrived, and what it did in
## the next 10 minutes (tiles, bales).

const Fixture := preload("res://tools/opus/o245/bank_fixture.gd")
const STEP := 1.0

var fx: Fixture
var crew: SphereCrew
var fab: BotFabricator
var sites: Array = []  # {cell}
var rng := RandomNumberGenerator.new()
var t := 0.0
var deliveries: Array = []  # dictionaries
var _watch: Array = []  # [unit, delivery]
var _flags: Dictionary
var _orbit: Dictionary
var _cur: Dictionary
var _hub_index: Dictionary = {}
var extra_sites := true
var bad_deliveries := 0
var lim := 0.0
var idle_s: Dictionary = {}  # site index -> robot-seconds with no job, bale or load


func build(parent: Node, run_seed: int, bays: int = 6) -> void:
	rng.seed = run_seed
	seed(run_seed)
	_flags = GameState.flags.duplicate(true)
	_orbit = GameState.orbit.duplicate(true)
	_cur = {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}
	GameState.flags = {}
	fx = Fixture.new()
	fx.build(parent)
	var hubs: PackedInt32Array = fx.globe.planet.hubs
	var n := mini(hubs.size(), bays + (2 if extra_sites else 0))
	for i: int in n:
		sites.append({"cell": int(hubs[i])})
		_hub_index[int(hubs[i])] = i
	GameState.orbit["hub_plan"] = {}
	GameState.orbit["bot_bays"] = {}
	for i: int in range(1, n):
		if i < bays:
			GameState.orbit["hub_plan"][str(i)] = {"woken": true}
			GameState.orbit["bot_bays"][str(i)] = true
		elif i == bays:
			GameState.orbit["hub_plan"][str(i)] = {"woken": true}  # woken, no Bay yet
	crew = fx.crew(parent)
	crew.hubs = PackedInt32Array()
	for s: Dictionary in sites:
		crew.hubs.append(int(s.cell))
	crew.rings = 16
	lim = crew.region_m()
	# Optional: one base almost finished (only `O245_LEFT` dirty tiles left in its region).
	if OS.has_environment("O245_CLEAN_SITE"):
		var k := int(OS.get_environment("O245_CLEAN_SITE"))
		var left := int(OS.get_environment("O245_LEFT")) if OS.has_environment("O245_LEFT") else 3
		var hc := int(sites[k].cell)
		var cl: Array = []
		for c: int in crew.grid.cells_around(hc, int(lim / 16.0) + 1):
			if crew.cells.state[c] != 5 and crew.grid.distance_m(c, hc) < lim:
				cl.append(c)
		cl.sort_custom(func(a: int, b: int) -> bool: return crew.grid.distance_m(a, hc) > crew.grid.distance_m(b, hc))
		for i: int in cl.size():
			if i >= left:
				crew.cells.set_junk(cl[i], 0.0)
	# Codex's local baseline: 8 Scoopies and 8 Haul Bugs across the six bases.
	for i: int in 16:
		var h := int(sites[i % bays].cell)
		crew.spawn("scoopie" if i < 8 else "haulbug", 0, h, h, "", "clean" if i < 8 else "")
	fab = BotFabricator.new()
	parent.add_child(fab)
	fab.planet_id = "verdance"
	fab.set_process(false)
	fab.cap = 98
	fab.only_types = ["scoopie", "haulbug"]
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["paused"] = false
	st["protected"] = false
	st["mix"] = {"scoopie": 2, "haulbug": 1}
	fab._survey_crew = crew
	fab.count_fn = func() -> int: return crew.robots().size()
	fab.work_fn = func(type_id: String) -> bool: return crew.can_employ(fab.delivery_sites(sites), type_id)
	fab.route_fn = func(type_id: String) -> int: return fab.route_now(crew, sites, type_id)
	fab.spawn_fn = func(type_id: String, tier: int) -> bool:
		var open := fab.delivery_sites(sites)
		var target := BotFabricator.dispatch_target(crew, open, type_id)
		var before := crew.units.size()
		var ok := BotFabricator.spawn_on_globe(crew, open, type_id, tier, fab._record_delivery.bind(sites))
		if ok and crew.units.size() > before:
			_on_new(crew.units[crew.units.size() - 1], int(target.hub), str(target.role))
		return ok
	GameState.currencies["cubes"] = BigNum.from_float(1e9)
	GameState.currencies["parts"] = BigNum.from_float(1e7)


func finish() -> void:
	fab.free()
	crew.free()
	fx.free_all()
	GameState.flags = _flags
	GameState.orbit = _orbit
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))


func _dirty_at(hub: int) -> int:
	var n := 0
	for c: int in crew.grid.cells_around(hub, int(lim / 16.0) + 1):
		if crew.cells.state[c] != 5 and crew.cells.is_dirty(c) and crew.grid.distance_m(c, hub) < lim:
			n += 1
	return n


func _on_new(u: Dictionary, target: int, role: String) -> void:
	var hub := int(u.hub)
	var at := crew.unit_cell(u)
	var d := {"t": t, "type": str(u.type), "role": str(u.role), "target_site": int(_hub_index.get(target, -1)),
		"site": int(_hub_index.get(hub, -1)), "spawn_m": crew.grid.distance_m(at, hub), "first_s": -1.0, "own_region": false,
		"robots_there": crew.hub_robots(hub).size() - 1, "dirty_there": _dirty_at(hub), "tiles10": 0, "bales10": 0,
		"log0": (u.log as Dictionary).duplicate()}
	var best := 1 << 30
	var best_site := -1
	for s: Dictionary in fab.delivery_sites(sites):
		var k := crew.hub_robots(int(s.cell)).size() - (1 if int(s.cell) == hub else 0)
		if k < best:
			best = k
			best_site = int(_hub_index[int(s.cell)])
	d["smallest_site"] = best_site
	if hub != target or not fab.delivery_sites(sites).any(func(s: Dictionary) -> bool: return int(s.cell) == hub):
		bad_deliveries += 1
	deliveries.append(d)
	_watch.append([u, d])


func run(limit_s: float) -> void:
	while t < limit_s:
		fab.tick(STEP)
		crew.tick(STEP)
		t += STEP
		for u: Dictionary in crew.robots():
			if int(u.job) < 0 and int(u.bale) < 0 and (u.carry as Array).is_empty():
				var k := str(_hub_index.get(int(u.hub), -1))
				idle_s[k] = float(idle_s.get(k, 0.0)) + STEP
		for i: int in range(_watch.size() - 1, -1, -1):
			var u: Dictionary = _watch[i][0]
			var d: Dictionary = _watch[i][1]
			if float(d.first_s) < 0.0:
				var job := int(u.job)
				var bale := int(u.bale)
				if job >= 0 or bale >= 0 or not (u.carry as Array).is_empty():
					d["first_s"] = t - float(d.t)
					var c := job if job >= 0 else crew.unit_cell(u)
					d["own_region"] = crew.grid.distance_m(c, int(u.hub)) < lim + 30.0 or (crew.crossing != null and crew.crossing.includes(c))
					d["hub_now"] = int(_hub_index.get(int(u.hub), -1))
			if t - float(d.t) >= 600.0:
				var lg: Dictionary = u.log
				var l0: Dictionary = d.log0
				d["tiles10"] = int(float(lg.get("cells", 0.0)) - float(l0.get("cells", 0.0)))
				d["bales10"] = int(float(lg.get("bales", 0.0)) - float(l0.get("bales", 0.0)) + float(lg.get("hauled", 0.0)) - float(l0.get("hauled", 0.0)))
				d["hub_10"] = int(_hub_index.get(int(u.hub), -1))
				d.erase("log0")
				_watch.remove_at(i)


func row() -> Dictionary:
	for d0: Dictionary in deliveries:
		d0.erase("log0")
	var per_site := {}
	var never := 0
	var off_region := 0
	var firsts: Array = []
	var to_smallest := 0
	var idle10 := 0
	var moved := 0
	var to_nearly_done := 0
	for d: Dictionary in deliveries:
		if int(d.dirty_there) <= 5:
			to_nearly_done += 1
		per_site[str(d.site)] = int(per_site.get(str(d.site), 0)) + 1
		if float(d.first_s) < 0.0:
			never += 1
		else:
			firsts.append(float(d.first_s))
			if not bool(d.own_region):
				off_region += 1
		if int(d.site) == int(d.smallest_site):
			to_smallest += 1
		if d.has("hub_10"):
			if int(d.tiles10) == 0 and int(d.bales10) == 0:
				idle10 += 1
			if int(d.hub_10) != int(d.site):
				moved += 1
	firsts.sort()
	var dirty := {}
	for s: Dictionary in sites:
		dirty[str(_hub_index[int(s.cell)])] = _dirty_at(int(s.cell))
	return {"deliveries": deliveries.size(), "per_site": per_site, "bad": bad_deliveries, "never_worked": never,
		"first_med_s": firsts[firsts.size() / 2] if not firsts.is_empty() else -1.0, "first_max_s": firsts.back() if not firsts.is_empty() else -1.0,
		"off_region": off_region, "to_smallest_crew": to_smallest, "idle_first_10min": idle10, "moved_base": moved,
		"dirty_end": dirty, "to_nearly_done": to_nearly_done, "idle_robot_s": idle_s, "fleet": crew.robots().size()}
