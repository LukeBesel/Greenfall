extends RefCounted
## [F054] Where a Command order may go, and why not when it may not. Domain code only: facts in,
## verdicts out. No input, no drawing, no crew writes. Not wired in (docs/fable/F054.md).
##
## judge(cell, role) answers {ok, reason, alt}. `alt` is the nearest cell that would be accepted,
## offered as a suggestion: nothing here ever swaps the cell that was asked for. judge_cells()
## splits a stroke into accepted cells (always a subset of what was painted, in order) and
## refusals with their reasons.
##
## Reasons, first match wins:
##   off_grid        not a cell
##   out_of_signal   outside Juno's signal. Checked first so nothing else about a hidden cell
##                   (its ground, its work, its bank) can be read from the answer.
##   water / land    the wrong ground for the role (walkers on a lake hex, a Skimmer on land)
##   no_work         nothing for this role there
##   out_of_range    further than the yard works
##   bridge_broken   on the other bank while the bridge is not repaired
##   cut_off         land not joined to the yard (an island, a walled pocket)
##
## The facts come from make() (plain values, for tests and tools) or from_crew() (a live
## SphereCrew, read-only).

const OK := ""
const R_OFF_GRID := "off_grid"
const R_SIGNAL := "out_of_signal"
const R_WATER := "water"
const R_LAND := "land"
const R_NO_WORK := "no_work"
const R_RANGE := "out_of_range"
const R_BRIDGE := "bridge_broken"
const R_CUT_OFF := "cut_off"

const ALT_RINGS: int = 12

var grid: SphereGrid
var start: int = -1                 # the land cell the yard's workers set out from
var hub: int = -1
var range_m: float = 0.0            # how far from the hub the yard works
var always_local: Dictionary = {}   # cells in range whatever the distance (a survey, the banks)
var is_water: Callable              # (cell) -> bool
var wants: Callable                 # (role, cell) -> bool
var in_signal: Callable = Callable()  # (cell) -> bool; not set = everything is in signal
var is_blocked: Callable = Callable() # (cell) -> bool; cells under buildings (only used to pick a shore)
var near_bank: Dictionary = {}      # the yard's side of the river (empty = no river)
var far_bank: Dictionary = {}
var near_end: int = -1              # bridge end cells
var far_end: int = -1
var bridge_open: bool = true
var flood_m: float = 900.0          # how far from the hub joined land is followed

var _joined: Dictionary = {}
var _joined_for: String = ""


static func make(p_grid: SphereGrid, p_start: int, p_hub: int, p_range_m: float, p_is_water: Callable, p_wants: Callable) -> RefCounted:
	var d: RefCounted = new()
	d.grid = p_grid
	d.start = p_start
	d.hub = p_hub
	d.range_m = p_range_m
	d.is_water = p_is_water
	d.wants = p_wants
	d.flood_m = maxf(p_range_m, 600.0) + 300.0
	return d


## Read a yard's facts from a live crew. `hub` is the yard's hub cell; `signal_fn` is an optional
## (cell) -> bool, e.g. SignalMask.sees_cell from F051.
static func from_crew(crew: SphereCrew, p_hub: int, signal_fn: Callable = Callable()) -> RefCounted:
	var cells: SphereCells = crew.cells
	var d: RefCounted = make(crew.grid, crew.land_cell(crew.depot_of(p_hub)), p_hub, crew.region_m() + 60.0,
		func(c: int) -> bool: return cells.state[c] == 5,
		func(role: String, c: int) -> bool: return crew.wants(role, c))
	d.in_signal = signal_fn
	d.is_blocked = func(c: int) -> bool: return crew.blocked.has(c)
	d.always_local = crew._survey_for(p_hub).duplicate()
	if crew.crossing != null and p_hub == crew.hub_cell:
		var x: Variant = crew.crossing
		d.near_bank = x.west.duplicate()
		for c: int in x._pad:
			d.near_bank[c] = true
		d.far_bank = x.east.duplicate()
		d.near_end = x.west_end
		d.far_end = x.east_end
		d.bridge_open = Bellford.bridge_fixed()
		for c: int in x.west:
			d.always_local[c] = true
		for c: int in x.east:
			d.always_local[c] = true
	return d


func _valid(c: int) -> bool:
	return c >= 0 and c < grid.cell_count()


## Land joined to the yard: over land from `start`, across the bridge only when it is open, and
## never onto the far bank while it is not.
func joined() -> Dictionary:
	var key: String = "%d:%s:%d" % [start, str(bridge_open), int(flood_m)]
	if key == _joined_for:
		return _joined
	_joined_for = key
	_joined = {}
	if not _valid(start) or bool(is_water.call(start)):
		return _joined
	var lim: float = cos(minf(flood_m / grid.radius_m, PI))
	var o: Vector3 = grid.centers[hub if _valid(hub) else start]
	_joined[start] = true
	var q := PackedInt32Array([start])
	var i: int = 0
	while i < q.size():
		var c: int = q[i]
		i += 1
		if bridge_open and near_end >= 0 and far_end >= 0:
			var other: int = far_end if c == near_end else (near_end if c == far_end else -1)
			if other >= 0 and not _joined.has(other):
				_joined[other] = true
				q.append(other)
		for k: int in grid.nbr_count[c]:
			var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
			if j < 0 or _joined.has(j) or bool(is_water.call(j)) or grid.centers[j].dot(o) < lim:
				continue
			if not bridge_open and far_bank.has(j):
				continue
			_joined[j] = true
			q.append(j)
	return _joined


func _reason(cell: int, role: String) -> String:
	if not _valid(cell):
		return R_OFF_GRID
	if in_signal.is_valid() and not bool(in_signal.call(cell)):
		return R_SIGNAL
	var wet: bool = bool(is_water.call(cell))
	if role == "skim":
		if not wet:
			return R_LAND
	elif wet:
		return R_WATER
	if not bool(wants.call(role, cell)):
		return R_NO_WORK
	if not always_local.has(cell) and grid.great_circle_m(grid.centers[cell], grid.centers[hub]) >= range_m:
		return R_RANGE
	if not bridge_open and far_bank.has(cell):
		return R_BRIDGE
	if role == "skim":
		# A Skimmer floats anywhere; its bale is landed on the nearest shore, and a hauler has
		# to be able to drive there (SphereCrew.land_cell and can_haul).
		var shore: int = shore_of(cell)
		return OK if shore >= 0 and joined().has(shore) else R_CUT_OFF
	if not joined().has(cell):
		return R_CUT_OFF
	return OK


## Rings searched for a shore, as SphereCrew.SHORE_RINGS.
const SHORE_RINGS: int = 12


func _no_land_way(c: int) -> bool:
	if bool(is_water.call(c)):
		return true
	for k: int in grid.nbr_count[c]:
		var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
		if j >= 0 and not bool(is_water.call(j)):
			return false
	return true


## The land cell a lake hex is served from: the first cell outward with a land neighbour, in
## the grid's own ring order (the crew's rule). -1 when there is none within SHORE_RINGS.
func shore_of(cell: int) -> int:
	if not _no_land_way(cell):
		return cell
	for k: int in grid.cells_around(cell, SHORE_RINGS):
		if not (is_blocked.is_valid() and bool(is_blocked.call(k))) and not _no_land_way(k):
			return k
	return -1


## {ok, reason, alt}. alt is -1 when the cell is accepted, when it is out of signal or off the
## grid (no hints about what cannot be seen), or when nothing acceptable is within ALT_RINGS.
func judge(cell: int, role: String) -> Dictionary:
	var why: String = _reason(cell, role)
	var alt: int = -1
	if why != OK and why != R_OFF_GRID and why != R_SIGNAL:
		alt = nearest_ok(cell, role)
	return {"ok": why == OK, "reason": why, "alt": alt}


## The nearest accepted cell to `cell` (ground distance, lower id on a tie), -1 if none within
## ALT_RINGS steps.
func nearest_ok(cell: int, role: String, max_rings: int = ALT_RINGS) -> int:
	if not _valid(cell):
		return -1
	var seen: Dictionary = {cell: true}
	var front := PackedInt32Array([cell])
	var from: Vector3 = grid.centers[cell]
	var best: int = -1
	var best_d: float = INF
	var slack: int = -1  # once something is found, look two more rings: rings are not circles
	for _r: int in max_rings:
		var nxt := PackedInt32Array()
		for c: int in front:
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if j < 0 or seen.has(j):
					continue
				seen[j] = true
				nxt.append(j)
				if _reason(j, role) == OK:
					var d: float = grid.great_circle_m(from, grid.centers[j])
					if d < best_d - 1e-6 or (absf(d - best_d) <= 1e-6 and j < best):
						best_d = d
						best = j
		if best >= 0:
			slack += 1
			if slack >= 2:
				break
		front = nxt
		if front.is_empty():
			break
	return best


## A painted stroke split in two. {ok: cells accepted, in the order given; refused: one
## {cell, reason, alt} per refused cell; reasons: {reason: count}}.
func judge_cells(cells_in: PackedInt32Array, role: String) -> Dictionary:
	var ok := PackedInt32Array()
	var refused: Array[Dictionary] = []
	var counts: Dictionary = {}
	for c: int in cells_in:
		var v: Dictionary = judge(c, role)
		if bool(v["ok"]):
			ok.append(c)
		else:
			refused.append({"cell": c, "reason": v["reason"], "alt": v["alt"]})
			counts[v["reason"]] = int(counts.get(v["reason"], 0)) + 1
	return {"ok": ok, "refused": refused, "reasons": counts}
