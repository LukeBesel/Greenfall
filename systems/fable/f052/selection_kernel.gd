extends RefCounted
## [F052] What one click or one drag in Juno's Command view selects. Domain code only: cell ids
## in, cell ids out. No camera, no input, no drawing, no crew writes. Not wired into the game yet
## (docs/fable/F052.md "Integration").
##
## Rules:
## - A footprint is every cell within N steps of the anchor on the hex graph. N is earned
##   (PROPOSED_RINGS: 1 cell, then 7, then 19). Next to one of the planet's twelve five-sided
##   cells the counts are smaller (6, 16, 18...) and nothing special happens: same rule.
## - The order is fixed: nearer rings first, lower cell id first inside a ring. It does not depend
##   on how the grid stores neighbours.
## - The caller says which cells may be selected (`allow`: land for the role, in signal, on this
##   bank, not base ground...). A cell of the footprint is taken only if it is allowed AND joined
##   to the anchor through allowed cells of the footprint. A wide brush on a shore does not paint
##   the far side of an inlet, and one on a river bank does not paint the other bank.
## - If the anchor itself is not allowed nothing is selected and the reason says so. The stroke
##   is never moved to a nearby cell.
## - A preview is the selection. commit() takes that same Dictionary: it can drop cells that
##   stopped being allowed in between and never adds one.
## - A drag selects along the exact path between two pointer positions, hex by hex, so a slow
##   frame leaves no gaps and the result does not depend on where the frames fell on the path.

const PROPOSED_RINGS: Array[int] = [0, 1, 2]

var grid: SphereGrid
## arc_cells() calls that had to fall back to dense sampling (0 in every test).
var arc_fallbacks: int = 0


func _init(p_grid: SphereGrid) -> void:
	grid = p_grid


static func rings_for(level: int, table: Array[int] = PROPOSED_RINGS) -> int:
	if table.is_empty():
		return 0
	var best: int = 0
	for i: int in mini(maxi(level, 0), table.size() - 1) + 1:
		best = maxi(best, table[i])  # an earned level never shrinks the brush
	return best


func _valid(cell: int) -> bool:
	return cell >= 0 and cell < grid.cell_count()


## Every cell within `rings` steps of the anchor: ring by ring, ascending id inside a ring.
func footprint(anchor: int, rings: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not _valid(anchor):
		return out
	out.append(anchor)
	var seen: Dictionary = {anchor: true}
	var front := PackedInt32Array([anchor])
	for _r: int in maxi(rings, 0):
		var nxt := PackedInt32Array()
		for c: int in front:
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if j >= 0 and not seen.has(j):
					seen[j] = true
					nxt.append(j)
		nxt.sort()
		out.append_array(nxt)
		front = nxt
	return out


## The selection for one anchor. {anchor, rings, ids, blocked, reason}; reason is "" when cells
## were selected, "off_grid" or "anchor_blocked" when none could be. `blocked` lists footprint
## cells left out (not allowed, or allowed but cut off from the anchor), in footprint order.
func select(anchor: int, rings: int, allow: Callable) -> Dictionary:
	var sel: Dictionary = {"anchor": anchor, "rings": maxi(rings, 0), "ids": PackedInt32Array(), "blocked": PackedInt32Array(), "reason": ""}
	if not _valid(anchor):
		sel["reason"] = "off_grid"
		return sel
	var fp: PackedInt32Array = footprint(anchor, rings)
	if not bool(allow.call(anchor)):
		sel["reason"] = "anchor_blocked"
		sel["blocked"] = fp
		return sel
	var inside: Dictionary = {}
	for c: int in fp:
		inside[c] = true
	var joined: Dictionary = {anchor: true}
	var front := PackedInt32Array([anchor])
	while not front.is_empty():
		var nxt := PackedInt32Array()
		for c: int in front:
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if j >= 0 and inside.has(j) and not joined.has(j) and bool(allow.call(j)):
					joined[j] = true
					nxt.append(j)
		front = nxt
	var ids := PackedInt32Array()
	var blocked := PackedInt32Array()
	for c: int in fp:
		if joined.has(c):
			ids.append(c)
		else:
			blocked.append(c)
	sel["ids"] = ids
	sel["blocked"] = blocked
	return sel


## Turn a previewed selection into the cells to act on. Same ids, same order; a cell that is no
## longer allowed is listed in `dropped`. Nothing is ever added.
func commit(sel: Dictionary, allow: Callable) -> Dictionary:
	var ids := PackedInt32Array()
	var dropped := PackedInt32Array()
	for c: int in (sel.get("ids", PackedInt32Array()) as PackedInt32Array):
		if _valid(c) and bool(allow.call(c)):
			ids.append(c)
		else:
			dropped.append(c)
	return {"ids": ids, "dropped": dropped}


## The cells the shortest ground path from `a` to `b` passes through, in order, each joined to
## the next by an edge. Exact: found by where the path leaves each cell, not by sampling.
##
## All in 64-bit, like SphereGrid.cell_at_exact: 32-bit dot products cannot tell two neighbouring
## centres apart within centimetres of their shared edge. The straight line a + s (b - a) lies
## under the ground path point for point, and along it "cell j is nearer than cell c" is linear
## in s, so each crossing is one division.
func arc_cells(a: Vector3, b: Vector3) -> PackedInt32Array:
	var out := PackedInt32Array()
	if a.length_squared() < 1e-12 or b.length_squared() < 1e-12:
		return out
	a = a.normalized()
	b = b.normalized()
	var start: int = grid.cell_at_exact(a)
	var goal: int = grid.cell_at_exact(b)
	out.append(start)
	if start == goal:
		return out
	if a.dot(b) < -0.5:
		arc_fallbacks += 1  # more than a third of the way round the planet: not a drag
		return arc_cells_sampled(a, b, 0.05)
	var ax: float = a.x
	var ay: float = a.y
	var az: float = a.z
	var mx: float = float(b.x) - ax
	var my: float = float(b.y) - ay
	var mz: float = float(b.z) - az
	var c: int = start
	var s: float = 0.0
	var still: int = 0
	var at_end: bool = false
	for _guard: int in grid.cell_count():
		if c == goal:
			return out
		var best_s: float = INF
		var best_j: int = -1
		var here: Vector3 = grid.centers[c]
		for k: int in grid.nbr_count[c]:
			var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
			if j < 0:
				continue
			var cj: Vector3 = grid.centers[j]
			var dx: float = float(cj.x) - float(here.x)
			var dy: float = float(cj.y) - float(here.y)
			var dz: float = float(cj.z) - float(here.z)
			var f0: float = ax * dx + ay * dy + az * dz
			var f1: float = mx * dx + my * dy + mz * dz
			var z: float
			if f0 + s * f1 > 1e-13:
				z = s  # already nearer to j (past rounding: the cell just left sits at exactly 0)
			elif f1 > 0.0:
				z = maxf(s, -f0 / f1)
			else:
				continue  # the path never gets nearer to j than to c
			if z < best_s or (z == best_s and j < best_j):
				best_s = z
				best_j = j
		if best_j < 0 or best_s > 1.0:
			at_end = true
			break
		still = still + 1 if best_s <= s else 0
		if still > 8:
			break  # circling a corner: let the sampled path decide
		c = best_j
		s = best_s
		out.append(c)
	if c == goal:
		return out
	if at_end and grid.neighbors(c).has(goal):
		out.append(goal)  # `b` lies on the shared edge
		return out
	arc_fallbacks += 1
	return arc_cells_sampled(a, b, 0.05)


## Reference and fallback: the same path sampled every `step_m` metres. Misses corners clipped
## for less than a step; consecutive cells may then touch only at a corner.
func arc_cells_sampled(a: Vector3, b: Vector3, step_m: float) -> PackedInt32Array:
	a = a.normalized()
	b = b.normalized()
	var theta: float = a.angle_to(b)
	var tan: Vector3 = b - a * a.dot(b)
	if tan.length_squared() < 1e-18:
		tan = SphereMath.any_perpendicular(a)
	tan = tan.normalized()
	var n: int = maxi(1, int(ceil(theta * grid.radius_m / maxf(step_m, 0.001))))
	var c: int = grid.cell_at_exact(a)
	var out := PackedInt32Array([c])
	for i: int in range(1, n + 1):
		var t: float = theta * float(i) / float(n)
		var j: int = grid.cell_at_exact(b if i == n else a * cos(t) + tan * sin(t))
		if j != c:
			out.append(j)
			c = j
	return out


## A drag through pointer positions. Every cell under the path is an anchor; the result is the
## union of their selections in first-touched order. {anchors, ids, blocked_anchors}.
func stroke(points: Array[Vector3], rings: int, allow: Callable) -> Dictionary:
	var anchors := PackedInt32Array()
	var prev := Vector3.ZERO
	for p: Vector3 in points:
		if p.length_squared() < 1e-12:
			continue
		if prev == Vector3.ZERO:
			anchors.append(grid.cell_at_exact(p.normalized()))
		else:
			for c: int in arc_cells(prev, p):
				if c != anchors[anchors.size() - 1]:
					anchors.append(c)
		prev = p
	var ids := PackedInt32Array()
	var got: Dictionary = {}
	var refused := PackedInt32Array()
	var asked: Dictionary = {}
	for a: int in anchors:
		if asked.has(a):
			continue
		asked[a] = true
		var sel: Dictionary = select(a, rings, allow)
		if str(sel["reason"]) != "":
			refused.append(a)
		for c: int in (sel["ids"] as PackedInt32Array):
			if not got.has(c):
				got[c] = true
				ids.append(c)
	return {"anchors": anchors, "ids": ids, "blocked_anchors": refused}
