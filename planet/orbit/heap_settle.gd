class_name HeapSettle
extends RefCounted
## Sets a trash heap's pieces down on each other by the shapes that are DRAWN (Lucas, 23 Dec 2026:
## "Trash piles look empty and floating trash"; the lead, same day: some pieces of the first real
## stacks still hung in the air). TrashPiles.stack reckons every piece a disc as thick as its model's
## box. What is drawn differs: another mesh (a kit look), flat or lower, tilted, with holes (a tyre,
## an open crate), smaller once bitten. So a piece lay on air where the disc said something was.
##
## Here each piece is the mesh it is drawn with, in the transform it is drawn at:
## - profile(): once per mesh and lying side, the lowest and highest point of the mesh over a
##   small grid of its own footprint (holes stay holes).
## - shape(): once per piece (again when it is bitten smaller), which cells of the heap's height
##   map it covers, and how far under and over its origin it reaches at each.
## - drop(): the piece comes straight down until its underside meets the map, sinks in a little
##   (things lie into each other), and the map rises to its top. Cheap: a few lookups a cell.
## SphereJunkView.settle_pile feeds it and writes the heights back to the field (piece_rest).

const GRID_M: float = 0.1       # a cell of the height map the shapes are set down on
const GRID_MAX: int = 128
const RES: int = 9              # a profile is RES x RES cells over the mesh's footprint
const SAMPLES: int = 5000       # about this many points of a mesh are looked at for a profile
const SINK_M: float = 0.04      # every piece sinks this far into what it lands on,
const SINK_K: float = 0.1       # and this share of its own height more,
const SINK_MAX_M: float = 0.14  # never more than this
const HELD: float = 0.4         # this share of its underside has to lie on something
const SMALL: int = 10           # a shape of fewer cells than this is a small thing
const MIDDLE: int = 30          # and of fewer than this a middling one:
const HELD_MIDDLE: float = 0.6  # that much of its underside has to lie on something
const UNDER_M: float = 0.03     # the most its lowest point goes under the ground

static var _profiles: Dictionary = {}  # mesh id * 3 + axis -> Profile


class Profile:
	var lo := PackedFloat32Array()  # along the axis: lowest point over each cell (INF: nothing there)
	var hi := PackedFloat32Array()
	var from := Vector2.ZERO        # the footprint's corner, along the two other axes
	var cell := Vector2.ONE         # a cell's size


## One piece on the heap's map.
class Shape:
	var cells := PackedInt32Array()   # map cells it covers
	var bot := PackedFloat32Array()   # its underside over its origin at each (m, negative: under)
	var top := PackedFloat32Array()
	var low: float = 0.0              # its lowest point over its origin
	var high: float = 0.0
	var base: float = 0.0             # its drawn origin over the ground when piece_rest is 0
	var x0: int = 0                   # the map cells it lies within
	var x1: int = 0
	var z0: int = 0
	var z1: int = 0


## Lowest and highest point of `mesh` along its local `axis` (0 x, 1 y, 2 z) over a grid of the
## other two (axis + 1, axis + 2).
static func profile(mesh: Mesh, axis: int) -> Profile:
	var key: int = mesh.get_rid().get_id() * 3 + axis
	if _profiles.has(key):
		return _profiles[key]
	var pr := Profile.new()
	pr.lo.resize(RES * RES)
	pr.hi.resize(RES * RES)
	pr.lo.fill(INF)
	pr.hi.fill(-INF)
	var u: int = (axis + 1) % 3
	var v: int = (axis + 2) % 3
	var box: AABB = mesh.get_aabb()
	pr.from = Vector2(box.position[u], box.position[v])
	pr.cell = Vector2(maxf(box.size[u], 0.001), maxf(box.size[v], 0.001)) / RES
	var faces: PackedVector3Array = mesh.get_faces()
	var tris: int = faces.size() / 3
	if tris == 0:  # no mesh to read (a primitive without faces): its box
		pr.lo.fill(box.position[axis])
		pr.hi.fill(box.end[axis])
		_profiles[key] = pr
		return pr
	# Points along every triangle, closer than a cell where the mesh is light enough for that.
	var per: float = float(SAMPLES) / tris
	var most: int = clampi(int(sqrt(per * 2.0)), 1, 12)
	var fine: float = minf(pr.cell.x, pr.cell.y) * 0.6
	for t: int in tris:
		var a: Vector3 = faces[t * 3]
		var ab: Vector3 = faces[t * 3 + 1] - a
		var ac: Vector3 = faces[t * 3 + 2] - a
		var n: int = clampi(int(ceil(maxf(ab.length(), ac.length()) / fine)), 1, most)
		for i: int in n + 1:
			for j: int in n + 1 - i:
				var q: Vector3 = a + ab * (float(i) / n) + ac * (float(j) / n)
				var k: int = clampi(int((q[v] - pr.from.y) / pr.cell.y), 0, RES - 1) * RES + clampi(int((q[u] - pr.from.x) / pr.cell.x), 0, RES - 1)
				var w: float = q[axis]
				if w < pr.lo[k]:
					pr.lo[k] = w
				if w > pr.hi[k]:
					pr.hi[k] = w
	_profiles[key] = pr
	return pr


## A piece on a map of n x n cells over [-half, half]. xf: where it is drawn, in the heap's frame
## (x east, y up, z south from the heap's middle on the ground); its height is left out (the
## result is measured from its origin). Every filled cell of the mesh's profile is carried to
## where it is drawn, its lowest and highest point alike, so a tilted piece keeps its true shape.
static func shape(n: int, half: float, xf: Transform3D, mesh: Mesh) -> Shape:
	var s := Shape.new()
	var b: Basis = xf.basis
	var axis: int = 0  # the side it lies on: its local axis that points most up or down
	for k: int in range(1, 3):
		if absf(b[k].y) > absf(b[axis].y):
			axis = k
	var pr: Profile = profile(mesh, axis)
	var bu: Vector3 = b[(axis + 1) % 3]
	var bv: Vector3 = b[(axis + 2) % 3]
	var ba: Vector3 = b[axis]
	var step: float = half * 2.0 / n
	var ox: float = xf.origin.x + half
	var oz: float = xf.origin.z + half
	# The map cells its box can reach.
	var box: AABB = mesh.get_aabb()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	s.low = INF
	s.high = -INF
	for c: int in 8:
		var e: Vector3 = b * box.get_endpoint(c)
		lo = lo.min(Vector2(e.x, e.z))
		hi = hi.max(Vector2(e.x, e.z))
		s.low = minf(s.low, e.y)
		s.high = maxf(s.high, e.y)
	var x0: int = clampi(int((ox + lo.x) / step), 0, n - 1)
	var x1: int = clampi(int((ox + hi.x) / step), 0, n - 1)
	var z0: int = clampi(int((oz + lo.y) / step), 0, n - 1)
	var z1: int = clampi(int((oz + hi.y) / step), 0, n - 1)
	var w: int = x1 - x0 + 1
	var d: int = z1 - z0 + 1
	var under := PackedFloat32Array()
	var over := PackedFloat32Array()
	under.resize(w * d)
	over.resize(w * d)
	under.fill(INF)
	over.fill(-INF)
	# Points of a profile cell: as many as it takes to leave no map cell under it out.
	var nu: int = clampi(int(ceil(pr.cell.x * Vector2(bu.x, bu.z).length() / (step * 0.8))), 1, 4)
	var nv: int = clampi(int(ceil(pr.cell.y * Vector2(bv.x, bv.z).length() / (step * 0.8))), 1, 4)
	for cv: int in RES:
		for cu: int in RES:
			var k: int = cv * RES + cu
			var l: float = pr.lo[k]
			if l == INF:
				continue
			var h: float = pr.hi[k]
			for iv: int in nv:
				var fv: float = pr.from.y + (cv + (iv + 0.5) / nv) * pr.cell.y
				for iu: int in nu:
					var fu: float = pr.from.x + (cu + (iu + 0.5) / nu) * pr.cell.x
					var gx: float = ox + bu.x * fu + bv.x * fv
					var gy: float = bu.y * fu + bv.y * fv
					var gz: float = oz + bu.z * fu + bv.z * fv
					for end: int in 2:
						var a: float = l if end == 0 else h
						var x: int = int((gx + ba.x * a) / step) - x0
						var z: int = int((gz + ba.z * a) / step) - z0
						if x < 0 or z < 0 or x >= w or z >= d:
							continue
						var y: float = gy + ba.y * a
						var m: int = z * w + x
						if y < under[m]:
							under[m] = y
						if y > over[m]:
							over[m] = y
	s.x0 = x0
	s.x1 = x1
	s.z0 = z0
	s.z1 = z1
	for z: int in d:
		for x: int in w:
			var m: int = z * w + x
			if under[m] != INF:
				s.cells.append((z + z0) * n + x + x0)
				s.bot.append(under[m])
				s.top.append(over[m])
	if not s.cells.is_empty():  # its own lowest and highest point: a tilted box's corners reach past the mesh
		s.low = INF
		s.high = -INF
		for k: int in s.cells.size():
			s.low = minf(s.low, s.bot[k])
			s.high = maxf(s.high, s.top[k])
	else:  # off the map's edge: the cell nearest its middle, as its box
		s.cells.append(clampi(int(oz / step), 0, n - 1) * n + clampi(int(ox / step), 0, n - 1))
		s.bot.append(s.low)
		s.top.append(s.high)
	return s


## The size of the map heap `p`'s shapes are laid on: fixed once, the shapes name its cells.
static func size(p: TrashPiles.Pile) -> void:
	p.ex_half = p.reach + 0.8
	p.ex_n = clampi(int(ceil(p.ex_half * 2.0 / GRID_M)), 4, GRID_MAX)


## An empty map for heap `p`.
static func clear(p: TrashPiles.Pile) -> void:
	p.half = p.ex_half
	p.n = p.ex_n
	p.heights.resize(p.n * p.n)
	p.heights.fill(0.0)
	p.top = 0.0


## How high shape `s` would come to lie on the heap's map as it is, moved `shift` cells sideways
## (dz * n + dx; the caller keeps it on the map).
static func rest(p: TrashPiles.Pile, s: Shape, shift: int = 0) -> float:
	var hs: PackedFloat32Array = p.heights
	var cells: PackedInt32Array = s.cells
	var bot: PackedFloat32Array = s.bot
	# How high it would have to lie to clear the map at each of its cells. It comes down until
	# HELD of its underside is on something: a piece that only catches the rim of a taller one
	# slides past it and leans against its side, it does not balance on a corner.
	var need := PackedFloat32Array()
	need.resize(cells.size())
	for k: int in cells.size():
		need[k] = hs[cells[k] + shift] - bot[k]
	var y: float
	if need.size() < SMALL:
		# A small thing drops into the lowest place at it, the cells beside it too: a can does not
		# stand on the edge of a box, it lies against it.
		y = INF
		var n: int = p.n
		var last: int = hs.size() - 1
		for k: int in cells.size():
			var c: int = cells[k] + shift
			for row: int in [c - n, c, c + n]:
				for q: int in [row - 1, row, row + 1]:
					y = minf(y, hs[clampi(q, 0, last)] - bot[k])
	else:
		need.sort()
		y = need[int((need.size() - 1) * (1.0 - (HELD if need.size() >= MIDDLE else HELD_MIDDLE)))]
	return maxf(y - minf(SINK_M + SINK_K * (s.high - s.low), SINK_MAX_M), -s.low - UNDER_M)


## Shape `s` comes down on the heap's map: returns how high its origin comes to lie over the
## ground, and raises the map to its top.
static func drop(p: TrashPiles.Pile, s: Shape) -> float:
	var y: float = rest(p, s)
	var hs: PackedFloat32Array = p.heights
	p.heights = PackedFloat32Array()  # ours alone while we write (no copy of the map a piece)
	var cells: PackedInt32Array = s.cells
	var top: PackedFloat32Array = s.top
	var most: float = p.top
	for k: int in cells.size():
		var h: float = y + top[k]
		if h > hs[cells[k]]:
			hs[cells[k]] = h
			if h > most:
				most = h
	p.heights = hs
	p.top = most
	return y


## A new heap spreads (the lead, 23 Dec 2026: no single-file towers, "a real pile would never
## stand like that"). Its pieces come down in their order; each one that could lie lower a step
## to the side by more than `repose` (drop per metre) goes there, up to SLIDES steps, never
## further from the middle than `reach` m. Returns for every piece how many cells it moved
## (x, z); the shapes are moved with them. `at`: where each lies from the middle, `foot`: its
## half width. The map is left as stacked. budget_us > 0: stops after that long; it is done when
## p.spread_at has reached the last piece.
static func spread(p: TrashPiles.Pile, on: PackedByteArray, repose: float, reach: float, budget_us: int = 0) -> PackedVector2Array:
	var moved := PackedVector2Array()
	moved.resize(p.pids.size())
	if p.spread_at == 0:
		clear(p)
	var t0: int = Time.get_ticks_usec()
	var n: int = p.n
	var step: float = p.half * 2.0 / n
	for i: int in range(p.spread_at, p.pids.size()):
		if budget_us > 0 and Time.get_ticks_usec() - t0 > budget_us:
			return moved  # goes on from spread_at at the next call
		p.spread_at = i + 1
		var s: Shape = p.shapes[i]
		if on[i] == 0 or s == null:
			continue
		var hop: int = maxi(1, int(round(sqrt(s.cells.size() / PI) * 0.8)))
		var sx: int = 0
		var sz: int = 0
		var y: float = rest(p, s)
		for t: int in SLIDES:
			var best: float = y - hop * step * repose
			var bx: int = 0
			var bz: int = 0
			for k: int in 8:
				var dx: int = sx + [1, 1, 0, -1, -1, -1, 0, 1][k] * hop
				var dz: int = sz + [0, 1, 1, 1, 0, -1, -1, -1][k] * hop
				if s.x0 + dx < 0 or s.x1 + dx >= n or s.z0 + dz < 0 or s.z1 + dz >= n:
					continue
				if (p.at[i] + Vector2(dx, dz) * step).length() + p.foot[i] > reach:
					continue
				var h: float = rest(p, s, dz * n + dx)
				if h < best:
					best = h
					bx = dx
					bz = dz
			if best >= y - hop * step * repose:
				break
			sx = bx
			sz = bz
			y = best
		if sx != 0 or sz != 0:
			var d: int = sz * n + sx
			for k: int in s.cells.size():
				s.cells[k] += d
			s.x0 += sx
			s.x1 += sx
			s.z0 += sz
			s.z1 += sz
			moved[i] = Vector2(sx, sz) * step
		drop(p, s)
	return moved


const SLIDES: int = 8
