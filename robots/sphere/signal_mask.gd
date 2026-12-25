extends RefCounted
## Juno's signal as a mask on the round planet: which hexes the Command view may show. Domain
## code only: no camera, no drawing, no input, no save keys. Used by SphereCommand; where the
## sources come from is in signal_network.gd.
##
## The mask is a union of spherical caps. Each source is a unit direction and a reach in metres
## along the ground (great circle). A cell is in signal when its centre lies inside a cap, so the
## answer is per cell: everything standing in one hex is seen or hidden together, and a preview of
## a hex and the things in it can never disagree.
##
## Zoom is not an input. frame() takes what the camera wants to look at and can only return less
## than the mask, never more.
##
## Reach grows by level. The ladder below is a proposal for review (metres, 10 m hexes); pass
## another to SignalMask.new(). Nothing reads it from a shared data table yet.

const PROPOSED_LADDER_M: Array[float] = [60.0, 110.0, 190.0, 320.0, 520.0]

var grid: SphereGrid
var ladder_m: Array[float] = []
## Changes whenever the set of cells in signal may have changed (for callers that cache).
var revision: int = 0

var _dirs := PackedVector3Array()
var _cos := PackedFloat64Array()
var _reach := PackedFloat64Array()
var _hints := PackedInt32Array()
var _cells := PackedInt32Array()
var _in := PackedByteArray()
var _built: bool = false
var _frame_rev: int = -1
var _frame_focus := Vector3.ZERO
var _frame_m: float = -1.0
var _frame_out := PackedInt32Array()


func _init(p_grid: SphereGrid, p_ladder_m: Array[float] = PROPOSED_LADDER_M) -> void:
	grid = p_grid
	ladder_m = clean_ladder(p_ladder_m)


## A ladder never shrinks with a level: an earned level cannot take ground away. Negative and
## non-finite steps count as the step before them.
static func clean_ladder(raw: Array[float]) -> Array[float]:
	var out: Array[float] = []
	var top: float = 0.0
	for v: float in raw:
		if is_finite(v) and v > top:
			top = v
		out.append(top)
	if out.is_empty():
		out.append(0.0)
	return out


## Reach in metres at an earned level. Levels below 0 read as 0, levels past the ladder as its top.
func reach_m(level: int) -> float:
	return ladder_m[clampi(level, 0, ladder_m.size() - 1)]


func max_level() -> int:
	return ladder_m.size() - 1


## Half the planet's circumference: a reach this long covers every cell.
func whole_planet_m() -> float:
	return PI * grid.radius_m


func clear() -> void:
	_dirs.clear()
	_cos.clear()
	_reach.clear()
	_hints.clear()
	_dirty()


## One source: where it stands (any length, not zero) and how far it reaches. A source with no
## reach still sees its own hex: Juno is never blind where Lumi stands.
func add_source(dir: Vector3, reach_meters: float, hint_cell: int = -1) -> void:
	if dir.length_squared() < 1e-12 or not is_finite(reach_meters):
		return
	var r: float = clampf(reach_meters, 0.0, whole_planet_m())
	_dirs.append(dir.normalized())
	_reach.append(r)
	_cos.append(cos(r / grid.radius_m))
	_hints.append(hint_cell)
	_dirty()


func add_level_source(dir: Vector3, level: int, hint_cell: int = -1) -> void:
	add_source(dir, reach_m(level), hint_cell)


func source_count() -> int:
	return _dirs.size()


func _dirty() -> void:
	_built = false
	revision += 1


func _build() -> void:
	if _built:
		return
	_built = true
	var n: int = grid.cell_count()
	_in = PackedByteArray()
	_in.resize(n)
	_in.fill(0)
	for s: int in _dirs.size():
		if _reach[s] >= whole_planet_m() - 0.001:
			_in.fill(1)
			break
		for c: int in grid.cells_within(_dirs[s], _reach[s], _hints[s]):
			# cells_within always returns the cell stood in; every other cell is tested here with
			# the same comparison the brute-force reference uses.
			_in[c] = 1
	_cells = PackedInt32Array()
	for c: int in n:
		if _in[c] == 1:
			_cells.append(c)


## Cache just the outer arcs. Overlapping relays have no internal boundary.
func perimeter(steps: int = 96) -> PackedVector3Array:
	var edges := PackedVector3Array()
	for i: int in _dirs.size():
		var up := _dirs[i]
		var axis := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		var start := up.rotated(axis, _reach[i] / grid.radius_m)
		var last := start
		for j: int in range(1, steps + 1):
			var point := start.rotated(up, TAU * j / steps)
			var mid := (point + last).normalized()
			var hidden := false
			for k: int in _dirs.size():
				if i != k and mid.dot(_dirs[k]) >= _cos[k]:
					hidden = true
					break
			if not hidden:
				edges.append(last)
				edges.append(point)
			last = point
	return edges


## Read individual cells without building a planet-sized bitset on a moving camera.
## Runtime sources are snapped to hex centres, so the source hex is always covered.
func covers(cell: int) -> bool:
	if cell < 0 or cell >= grid.cell_count():
		return false
	var point := grid.centers[cell]
	for i: int in _dirs.size():
		if point.dot(_dirs[i]) >= _cos[i] or _hints[i] == cell:
			return true
	return false


## Whether a cell is in signal. Cells off the grid are not.
func sees_cell(cell: int) -> bool:
	_build()
	return cell >= 0 and cell < _in.size() and _in[cell] == 1


## Whether a place is in signal: the answer of the hex it lies in.
func sees_dir(dir: Vector3, hint_cell: int = -1) -> bool:
	if dir.length_squared() < 1e-12:
		return false
	return sees_cell(grid.cell_at_from(dir.normalized(), hint_cell) if hint_cell >= 0 else grid.cell_at(dir.normalized()))


## Every cell in signal, ascending.
func cells() -> PackedInt32Array:
	_build()
	return _cells


func cell_total() -> int:
	_build()
	return _cells.size()


## What a view may show: the cells within `view_m` of where the camera looks, cut to the mask.
## The view is a request only; it never adds a cell and never changes the mask.
func frame(focus: Vector3, view_m: float) -> PackedInt32Array:
	_build()
	var out := PackedInt32Array()
	if focus.length_squared() < 1e-12 or not is_finite(view_m) or view_m < 0.0:
		return out
	var f: Vector3 = focus.normalized()
	if view_m >= whole_planet_m():
		return _cells.duplicate()
	# [O056] One-entry memo: the overlay asks the same question every frame while the view rests.
	if _frame_rev == revision and _frame_focus == f and _frame_m == view_m:
		return _frame_out
	var lim: float = cos(view_m / grid.radius_m)
	# [O056] Only the grid chunks that can reach the view, not every cell in signal: the cost
	# follows the view, not the size of the signal. A view wider than the signal keeps the old walk.
	var chunks := grid.chunks_within(f, view_m)
	var span: int = 0
	for ch: int in chunks:
		span += grid.chunk_start[ch + 1] - grid.chunk_start[ch]
	if span < _cells.size():
		for ch: int in chunks:
			for k: int in range(grid.chunk_start[ch], grid.chunk_start[ch + 1]):
				var c: int = grid.chunk_cells[k]
				if _in[c] == 1 and grid.centers[c].dot(f) >= lim:
					out.append(c)
		out.sort()  # same order as before: ascending, like cells()
	else:
		for c: int in _cells:
			if grid.centers[c].dot(f) >= lim:
				out.append(c)
	_frame_rev = revision
	_frame_focus = f
	_frame_m = view_m
	_frame_out = out
	return out


## The reference the fast path is checked against: every cell centre against every cap.
func cells_brute() -> PackedInt32Array:
	var out := PackedInt32Array()
	var own := PackedInt32Array()
	for s: int in _dirs.size():
		own.append(grid.cell_at(_dirs[s]))
	for c: int in grid.cell_count():
		var p: Vector3 = grid.centers[c]
		for s: int in _dirs.size():
			if p.dot(_dirs[s]) >= _cos[s] or own[s] == c:
				out.append(c)
				break
	return out
