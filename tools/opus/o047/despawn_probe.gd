extends RefCounted
## O047 probe. A real SphereCrew (far records) on a seeded all-dirty grid with
## two hubs. A painted clean zone at HUB requests `want` robots
## (set_zone_count per hub, as SphereCommand.change_count does). Once the
## nearest requested robot is routing to the zone ("go" with a zone job), the
## probe removes or disturbs it through a real production call:
##   transfer     SphereCrew.transfer(u, AWAY)         (rocket carries it away)
##   round_trip   transfer to AWAY, then straight back to HUB
##   reload       to_dict -> JSON -> from_dict on the same crew (Continue)
##   lower        set_zone_count(want - 1, HUB)        (cancel one request)
##   erase_job    set_zone_cell(clean, its job, false) (cancel its target)
##   order_away   SphereCrew.order(u, cell outside zone) (manual redirect)
## Invariants checked after every tick (independent of zone_crew):
##   C1 every _claimed[c] is held by a unit of that name whose job is c
##   C2 no two units share a job
##   C3 robots at HUB whose job is in the zone <= requested count (never
##      exceeded; uncalled robots only take paint when no other work, and the
##      map is all dirty so that never applies here)
##   C4 within SETTLE_S of the action: called(HUB) == min(want', eligible)
##      and coming+working(HUB) == min(want', open zone cells, eligible)
##   C5 a robot moved away holds no claim or job in HUB's zone afterwards
##   C6 a reload keeps zone_n and zones and rebuilds C4 by itself
##   C8 a manual order (SphereCommand dispatch) is not silently dropped
##      while its cell is still dirty
##   C7 no robot works a cell of another hub (a transfer leaves its old yard)
## C3 allows one assignment period (ASSIGN_EVERY_S) after the action: zone
## calls are re-picked on that cadence by design.

const GRID_LEVEL := 5
const HUB := 100
const STEP_S := 0.25
const RINGS := 10
const SETTLE_S := 6.0

var grid: SphereGrid
var crew: SphereCrew
var rng := RandomNumberGenerator.new()
var away := -1
var want := 2
var t := 0.0
var faults: Array[String] = []
var trace: Array[String] = []
var victim: Dictionary = {}
var victim_name := ""
var zone_cells: Array[int] = []
var action_t := -1.0
var c4_ticks := 0  # ticks the zone ran short after the settle window
var c4_last := -1.0  # last such time, seconds after the action
var manual_cell := -1  # order_away: the cell the player sent the robot to


static func new_grid() -> SphereGrid:
	var g := SphereGrid.new()
	g.generate(GRID_LEVEL)
	g.radius_m = SphereGrid.radius_for(GRID_LEVEL, 10.0)
	return g


static func far_cell(g: SphereGrid, from: int, ring: int) -> int:
	var inner := {}
	for c: int in g.cells_around(from, ring - 1):
		inner[c] = true
	for c: int in g.cells_around(from, ring):
		if not inner.has(c):
			return c
	return -1


## The caller adds the crew to the tree and frees it.
func build(p_grid: SphereGrid, run_seed: int, team: int, p_want: int, patch: int, crew_script: Script = null) -> SphereCrew:
	seed(run_seed)
	rng.seed = run_seed
	grid = p_grid
	want = p_want
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(0)
	cells.junk.fill(1.0)
	for c: int in grid.cell_count():
		cells.junk[c] = rng.randf_range(0.3, 1.0)
	cells.refresh_all()
	crew = (crew_script.new() if crew_script else SphereCrew.new()) as SphereCrew
	crew.visuals = false
	crew.setup(grid, cells, null, SphereSurface.new(grid.radius_m))
	crew.rings = RINGS
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	away = far_cell(grid, HUB, 40)
	crew.hubs = PackedInt32Array([HUB, away])
	var near: Array[int] = []
	for c: int in grid.cells_around(HUB, 5):
		near.append(c)
	for i: int in team:
		crew.spawn("scoopie", rng.randi_range(0, 3), near[rng.randi_range(0, near.size() - 1)], HUB, "", "clean")
	crew.spawn("scoopie", 0, away, away, "", "clean")
	# A patch of `patch` touching cells, 6-8 rings out in a seeded direction.
	var ring_cells: Array[int] = []
	var r6 := {}
	for c: int in grid.cells_around(HUB, 5):
		r6[c] = true
	for c: int in grid.cells_around(HUB, 7):
		if not r6.has(c):
			ring_cells.append(c)
	var start: int = ring_cells[rng.randi_range(0, ring_cells.size() - 1)]
	zone_cells = [start]
	var tries := 0
	while zone_cells.size() < patch and tries < 50:
		tries += 1
		var nb: Array = Array(grid.neighbors(zone_cells[rng.randi_range(0, zone_cells.size() - 1)]))
		var c2: int = nb[rng.randi_range(0, nb.size() - 1)]
		if not zone_cells.has(c2) and c2 != HUB:
			zone_cells.append(c2)
	return crew


func _hub_units(hub: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: Dictionary in crew.units:
		if int(u.hub) == hub and str(u.role) == "clean":
			out.append(u)
	return out


func _zone() -> Dictionary:
	return crew.zone_for("clean", HUB)


func _tick() -> void:
	crew.tick(STEP_S)
	t += STEP_S


## Paints the zone and waits for the nearest requested robot to be routing.
## Returns false when nobody is routing within `limit_s` (seed skipped).
func arm(limit_s: float = 60.0) -> bool:
	for i: int in 20:
		_tick()  # past the hello
	crew.set_zone_count("clean", want, HUB)
	for c: int in zone_cells:
		crew.set_zone_cell("clean", c, true)
	var until := t + limit_s
	while t < until:
		_tick()
		check()
		var z := _zone()
		var best: Dictionary = {}
		var bd := INF
		for u: Dictionary in _hub_units(HUB):
			if crew.is_called(u) and str(u.mode) == "go" and z.has(int(u.job)):
				var d := crew.zone_dist_m(u, z, false)
				if d < bd:
					bd = d
					best = u
		if not best.is_empty():
			victim = best
			victim_name = str(best.name)
			return true
	return false


## A cleaner sweeping beside a finished one-tile patch near HUB (sweep_near).
func arm_sweeper(limit_s: float = 400.0) -> bool:
	for i: int in 20:
		_tick()
	crew.set_zone_count("clean", want, HUB)
	var c := far_cell(grid, HUB, 2)
	zone_cells = [c]
	crew.set_zone_cell("clean", c, true)
	var until := t + limit_s
	while t < until:
		_tick()
		check()
		for u: Dictionary in _hub_units(HUB):
			if u.has("sweep_near") and int(u.job) >= 0:
				victim = u
				victim_name = str(u.name)
				return true
	return false


func act(kind: String) -> void:
	action_t = t
	trace.append("%.2f act %s on %s job %d mode %s" % [t, kind, victim_name, int(victim.job), str(victim.mode)])
	match kind:
		"transfer", "transfer_sweeper":
			crew.transfer(victim, away)
		"round_trip":
			crew.transfer(victim, away)
			_tick()
			crew.transfer(victim, HUB)
		"reload":
			var before_n: Dictionary = crew.zone_n.duplicate()
			var before_z: Dictionary = _zone().duplicate()
			var d: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
			crew.from_dict(d)
			if crew.zone_n != before_n:
				faults.append("C6 zone_n %s -> %s" % [before_n, crew.zone_n])
			if _zone().keys() != before_z.keys():
				var a := before_z.keys()
				var b := _zone().keys()
				a.sort()
				b.sort()
				if a != b:
					faults.append("C6 zone %s -> %s" % [a, b])
			victim = {}
		"lower":
			want -= 1
			crew.set_zone_count("clean", want, HUB)
		"erase_job":
			crew.set_zone_cell("clean", int(victim.job), false)
		"order_away", "order_away_repaint":
			var z := _zone()
			for c: int in grid.cells_around(crew.unit_cell(victim), 3):
				if not z.has(c) and not crew.is_claimed(c) and crew.cells.is_dirty(c):
					crew.order(victim, c)
					break
			manual_cell = int(victim.job)
			trace.append("%.2f manual order to %d" % [t, manual_cell])
			if kind == "order_away_repaint":
				_tick()
				for nb: int in grid.neighbors(zone_cells[0]):
					if not _zone().has(nb) and nb != HUB:
						crew.set_zone_cell("clean", nb, true)
						trace.append("%.2f painted %d" % [t, nb])
						break


func _open_zone() -> int:
	var n := 0
	for c: int in _zone():
		if crew.cells.is_dirty(c):
			n += 1
	return n


## Post-tick invariants. `strict`: also C4 (after the settle window).
func check(strict: bool = false) -> void:
	var by_name := {}
	for u: Dictionary in crew.units:
		by_name[str(u.name)] = u
	for c: int in crew._claimed:
		var who := str(crew._claimed[c])
		var u: Dictionary = by_name.get(who, {})
		if u.is_empty() or int(u.job) != c:
			_fault("C1 orphan claim %d by %s (job %s)" % [c, who, str(u.get("job", "gone"))])
	var jobs := {}
	for u: Dictionary in crew.units:
		var j := int(u.job)
		if j >= 0 and crew.nearest_hub(grid.centers[j]) != int(u.hub):
			_fault("C7 %s of hub %d works cell %d of hub %d" % [u.name, int(u.hub), j, crew.nearest_hub(grid.centers[j])])
		if j >= 0:
			if jobs.has(j):
				_fault("C2 %s and %s share job %d" % [jobs[j], u.name, j])
			jobs[j] = u.name
	var z := _zone()
	if z.is_empty():
		return
	var in_zone := 0
	var called := 0
	var eligible := 0
	for u: Dictionary in _hub_units(HUB):
		eligible += 1
		if crew.is_called(u):
			called += 1
		if z.has(int(u.job)):
			in_zone += 1
	var n := want if want > 0 else eligible
	if in_zone > n and t - action_t > SphereCrew.ASSIGN_EVERY_S + STEP_S:
		_fault("C3 %d robots on zone jobs, %d requested" % [in_zone, n])
	if not victim.is_empty() and int(victim.hub) != HUB and z.has(int(victim.job)):
		_fault("C5 %s moved away but holds zone job %d" % [victim_name, int(victim.job)])
	if strict:
		var exp_called := mini(n, eligible)
		if called != exp_called:
			_fault("C4 called %d, expected %d" % [called, exp_called])
		var exp_on := mini(exp_called, _open_zone())
		if in_zone != exp_on:
			c4_ticks += 1
			c4_last = t - action_t
			_fault("C4 %d robots on zone jobs, expected %d (open %d)" % [in_zone, exp_on, _open_zone()])


func _fault(s: String) -> void:
	var line := "%.2f %s" % [t, s]
	if faults.size() < 40 and not faults.has(line):
		faults.append(line)


## Runs `after_s` seconds past the action. C4 is checked once the settle
## window has passed, while the zone still has open cells.
func run_after(after_s: float) -> void:
	var until := t + after_s
	while t < until:
		_tick()
		if manual_cell >= 0 and not victim.is_empty() and int(victim.job) != manual_cell and crew.cells.is_dirty(manual_cell):
			_fault("C8 %s dropped the manual order to %d (job now %d, mode %s)" % [victim_name, manual_cell, int(victim.job), str(victim.mode)])
			manual_cell = -1
		check(t - action_t >= SETTLE_S and _open_zone() > 0)


func summary() -> String:
	var called := 0
	var on := 0
	var z := _zone()
	for u: Dictionary in _hub_units(HUB):
		if crew.is_called(u):
			called += 1
		if z.has(int(u.job)):
			on += 1
	return "t=%.1f want=%d called=%d on_zone=%d open=%d faults=%d" % [t, want, called, on, _open_zone(), faults.size()]
