class_name AnvilOutskirtsField
extends Node3D
## [anvil-land] Anvil's foundry land on the real globe: the pieces of AnvilOutskirts laid along the
## ways between neighbouring bases. Made by AnvilOutskirts.hook() (core/planet_hooks.gd "outskirts",
## called once by OrbitSites when the globe is ready).
##
## Where: every base is joined to its two nearest (AnvilOutskirts.links). Each way gets
## AnvilOutskirts.plan() from a seed made of the map seed and the two base indices, so the land
## hangs on the bases alone and moves with them when the map changes. Each planned piece is then
## tried on the ground under it: it is dropped on water or a shore, on any base's reserved ground,
## where the ground is too rough for it, and where a piece of an earlier way already stands (ways
## meet near a shared base). Line pieces (rail, main, road) tilt with the ground; the rest stand
## nearly upright on footings.
##
## [anvil-ways] Round every base lies more of it (AnvilOutskirts.round_plan): tall works and wild rock in
## every direction, out to ROUND_M. A round is a Link too, `around` its base (ia = ib), after all the
## ways in the list; what it wants yields to every way's pieces.
##
## Ground that belongs to a story chapter (ctx "free": [[frame, half size], ..], night_shift.gd) gets no
## piece but the lines themselves (AnvilOutskirts.LINE), which ran there before.
##
## When: the ways out of the base Lumi is at are worked out while the planet loads. The rest of
## the globe follows a little each frame (15% of the frame, at least PLAN_US), the nearest first:
## about ten seconds of play. A way is also finished at once when the junk field is about to lay a
## cell near it (ensure_decided), so every footprint is in the junk keep-out before any junk lies
## there, and before a base's outposts look for open ground. A cell's junk that was made
## earlier is moved off by OrbitSites (keep_out_late).
##
## Drawing: one MultiMesh per look in view (piece, band, near or far, variant), so a hundred rail
## lengths are a handful of draws. Full detail within NEAR_M, the far copy to VIEW_M (small things
## to SMALL_VIEW_M). A look's mesh is built once, one a frame, when it first comes into view; a
## piece shows as soon as its mesh is there. Box colliders only within COLLIDE_M of Lumi.
##
## Recovery: a piece's band (derelict, mended, restored) follows the cleaned share of the land
## cells within REST_R_M of it, read a few pieces a frame; a band change only moves the piece to
## another MultiMesh.
##
## Dev (after `--`): --anvil-land-report[=S] prints the cost near Lumi every S s (default 20);
## --anvil-land-total plans the whole globe at once and prints the piece count;
## --anvil-land-clean=F shows every piece as if F of its land was clean;
## --anvil-land-goto=ALONG[,SIDE[,LINK]] stands Lumi on a way (metres from its first base);
## --anvil-land-shots=DIR renders the tour of AnvilOutskirtsShots (pictures).

signal keep_out_late(cells: PackedInt32Array)
signal rebuilt

const VIEW_M: float = 520.0
const NEAR_M: float = 170.0
const SMALL_VIEW_M: float = 300.0  # pieces under SMALL_M across are not drawn past this
const SMALL_M: float = 8.0
const COLLIDE_M: float = 70.0
const TALL_VIEW_M: float = 900.0   # what stands over the bend of the ground (AnvilLandmarks.TALL)
const REBUILD_M: float = 40.0
const CORRIDOR_M: float = 95.0     # how far from its straight way a plan reaches
const ROUND_GAP_M: float = 14.0    # a round's pieces stand well apart
const PLAN_US: int = 1500
const REST_R_M: float = 40.0
const REST_PER_FRAME: int = 6
const LATE_KEEP_M: float = 140.0
const MAX_TILT_LINE: float = 0.16  # rail, main and road follow the ground up to 9 degrees
const MAX_TILT: float = 0.045      # buildings lean with it only a little
const GROUND_OVER_M: float = 0.2   # the ground may stand this far above a piece's floor
const PILE_CLEAR_M: float = 3.0    # no junk mound on a hex whose centre is this near a footprint
const MAX_LAMPS: int = 3
const BAND_REST: Array[float] = [0.0, 0.5, 1.0]


class Piece:
	extends RefCounted
	var piece: String
	var xf: Transform3D
	var seed_v: int = 0
	var size: Vector2
	var reach: float = 0.0  # half diagonal
	var band: int = 0
	var around := PackedInt32Array()  # the land cells its recovery reads
	var around_set: bool = false
	var link: int = 0
	var slot: int = -1  # a round's: only one piece for each slot


class Link:
	extends RefCounted
	var ia: int = 0
	var ib: int = 0
	var around: bool = false
	var filled: Dictionary = {}  # a round's slots that have their piece
	var a: Vector3
	var b: Vector3
	var axis: Vector3
	var dist: float = 0.0
	var seed_v: int = 0
	var plan: Array[Dictionary] = []
	var planned: bool = false
	var at: int = 0
	var cands: Array[Piece] = []
	var cand_done: bool = false
	var bins: Dictionary = {}  # Vector3i -> Array[Piece]: its candidates, for the ways after it
	var lower := PackedInt32Array()  # earlier ways that come near this one
	var res_at: int = 0
	var done: bool = false
	var pieces: Array[Piece] = []


var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var keep_out: YardKeepOut
var hub_dirs: Array[Vector3] = []
var hub_r: PackedFloat32Array = PackedFloat32Array()
var seed_value: int = 0
var focus: Node3D
var links: Array[Link] = []
var stats: Dictionary = {"links": 0, "links_done": 0, "pieces": 0, "dropped": 0, "plan_ms": 0.0, "plan_max_ms": 0.0,
	"mesh_ms": 0.0, "mesh_max_ms": 0.0, "meshes": 0, "rebuilds": 0, "rebuild_max_ms": 0.0, "near": 0, "far": 0,
	"tris": 0, "draws": 0, "boxes": 0, "band_moves": 0}
## Dev: >= 0 shows every piece as if this share of its land was clean.
var force_rest: float = -1.0

var _free: Array[Piece] = []  # a story chapter's ground, as footprints
var _used: Dictionary = {}  # cell -> true: under or beside a footprint (no junk mounds there)
var _late := PackedInt32Array()
var _mm: Dictionary = {}    # look key -> MultiMeshInstance3D
var _warm: Array = []       # [piece, seed, band, far] looks waiting for their mesh
var _warm_has: Dictionary = {}
var _in_view: Array[Piece] = []
var _rest_at: int = 0
var _last_pos := Vector3.INF
var _dirty: bool = false
var _body: StaticBody3D
var _body_pos := Vector3.INF
var _shapes: Dictionary = {}  # Piece -> [band, Array[CollisionShape3D]]
var _lamps: Array[OmniLight3D] = []
var _report_t: float = 0.0


func setup(ctx: Dictionary) -> void:
	grid = ctx.get("grid")
	terrain = ctx.get("terrain")
	cells = ctx.get("cells")
	keep_out = ctx.get("keep_out")
	seed_value = int(ctx.get("seed", 0))
	focus = ctx.get("focus")
	for h: Vector3 in ctx.get("hubs", []):
		hub_dirs.append(h.normalized())
	for h2: Vector3 in hub_dirs:
		var r: float = 122.0
		for s: Dictionary in terrain.sites:
			if (s["dir"] as Vector3).dot(h2) > 0.9999999:
				r = float(s["flat"]) + float(s["blend"])
		hub_r.append(r)
	for f: Array in ctx.get("free", []):
		var g := Piece.new()
		g.xf = f[0]
		g.size = (f[1] as Vector2) * 2.0
		g.reach = g.size.length() * 0.5
		_free.append(g)
	for pr: Vector2i in AnvilOutskirts.links(hub_dirs, 2, terrain.R):
		var l := Link.new()
		l.ia = pr.x
		l.ib = pr.y
		l.a = hub_dirs[pr.x]
		l.b = hub_dirs[pr.y]
		l.axis = l.a.cross(l.b).normalized()
		l.dist = l.a.angle_to(l.b) * terrain.R
		l.seed_v = int(hash([seed_value, pr.x, pr.y]) & 0x7fffffff)
		links.append(l)
	for h4: int in hub_dirs.size():
		if hub_dirs.size() < 2:
			break
		var nb: int = -1  # its nearest base gives the round its bearings
		for h5: int in hub_dirs.size():
			if h5 != h4 and (nb < 0 or hub_dirs[h5].dot(hub_dirs[h4]) > hub_dirs[nb].dot(hub_dirs[h4])):
				nb = h5
		var o := Link.new()
		o.around = true
		o.ia = h4
		o.ib = h4
		o.a = hub_dirs[h4]
		o.b = hub_dirs[nb]
		o.axis = o.a.cross(o.b).normalized()
		o.seed_v = int(hash([seed_value, "round", h4]) & 0x7fffffff)
		links.append(o)
	for i: int in links.size():
		for j: int in i:
			if _links_near(links[i], links[j]):
				links[i].lower.append(j)
	stats["links"] = links.size()
	_body = StaticBody3D.new()
	_body.name = "Colliders"
	add_child(_body)
	if bool(ctx.get("prewarm", focus != null)) and not DevHooks.has("anvil-land-no-prewarm"):
		prewarm()
		# The ways out of the base Lumi is at, now, while the planet loads: their ground is in the
		# keep-out before that base's junk and outposts are placed (the outposts look for open
		# ground: Outposts._open_cells), the same on every load.
		if focus != null and is_instance_valid(focus) and focus.is_inside_tree():
			var here: int = 0
			for h3: int in hub_dirs.size():
				if hub_dirs[h3].dot(focus.global_position.normalized()) > hub_dirs[here].dot(focus.global_position.normalized()):
					here = h3
			for i3: int in links.size():
				if links[i3].ia == here or links[i3].ib == here:
					_finish(i3)
	if DevHooks.has("anvil-land-clean"):
		force_rest = clampf(DevHooks.get_f("anvil-land-clean", 1.0), 0.0, 1.0)
	if DevHooks.has("anvil-land-total"):
		for i2: int in links.size():
			_finish(i2)
		print("[anvil-land] whole globe: %s" % str(total()))


## Every derelict look is built while the planet loads (about a second), so no mesh is built in
## the first walk out of a base. Mended and restored looks are built as the land earns them, one a
## frame.
func prewarm() -> void:
	var t0: int = Time.get_ticks_msec()
	for piece: Callable in prewarm_pieces():
		piece.call()
	stats["prewarm_ms"] = Time.get_ticks_msec() - t0


## One call for each look: hooks.gd ahead() does them a few a frame, and prewarm() finds them made.
static func prewarm_pieces() -> Array[Callable]:
	var out: Array[Callable] = []
	for piece: String in AnvilOutskirts.PIECES:
		var big: bool = piece in AnvilLandmarks.PIECES
		for v: int in AnvilLandmarks.VARIANTS if big else AnvilOutskirts.VARIANTS:
			out.append(func() -> void: AnvilOutskirts.built(piece, v, 0.0, true))
			if v < 2 or not piece in TWO_VARIANTS:
				out.append(func() -> void: AnvilOutskirts.built(piece, v, 0.0, false))
	return out


## The far copy of most pieces is the same whatever the variant (fewer draws); these differ too
## much in outline to swap.
const FAR_VARIANTS: Array[String] = ["derailed_wagon", "chimney_stump", "cottage_row", "lorry_shell"]


static func far_seed(p: Piece) -> int:
	return p.seed_v if p.piece in FAR_VARIANTS or p.piece in AnvilLandmarks.PIECES else 0


## The lengths of rail, main and road and the pylons repeat most: two full-detail variants of each, not four.
const TWO_VARIANTS: Array[String] = ["ore_rail", "pipeline", "concrete_road", "pylon_row", "leaking_joint"]
## Flat on the ground: their shadows would not show.
const NO_SHADOW: Array[String] = ["ore_rail", "concrete_road"]


static func near_seed(p: Piece) -> int:
	return absi(p.seed_v) % 2 if p.piece in TWO_VARIANTS else p.seed_v


# --- Geometry of a way ----------------------------------------------------------------------

## Metres from a direction to the way of link l (the arc between its two bases). A round's reach is
## counted off, so that CORRIDOR_M from it means the same as beside a way: the last of its pieces.
func link_m(l: Link, d: Vector3) -> float:
	if l.around:
		return maxf(l.a.angle_to(d) * terrain.R - (AnvilOutskirts.ROUND_M - CORRIDOR_M), 0.0)
	var off: float = d.dot(l.axis)
	var p: Vector3 = d - l.axis * off
	var t: float = atan2(l.axis.cross(l.a).dot(p), l.a.dot(p)) * terrain.R
	if t < 0.0:
		return l.a.angle_to(d) * terrain.R
	if t > l.dist:
		return l.b.angle_to(d) * terrain.R
	return absf(asin(clampf(off, -1.0, 1.0))) * terrain.R


## Two ways whose plans can touch: they share a base, or one's ends or middle lies near the other.
func _links_near(p: Link, q: Link) -> bool:
	if p.ia == q.ia or p.ia == q.ib or p.ib == q.ia or p.ib == q.ib:
		return true
	var lim: float = CORRIDOR_M * 2.0 + 20.0
	if p.around and q.around:
		return link_m(p, q.a) < AnvilOutskirts.ROUND_M + 20.0 + CORRIDOR_M
	if p.around or q.around:
		return link_m(q if p.around else p, (p if p.around else q).a) < AnvilOutskirts.ROUND_M + CORRIDOR_M + 20.0
	for pair: Array in [[p, q], [q, p]]:
		var u: Link = pair[0]
		var v: Link = pair[1]
		var n: int = maxi(2, int(u.dist / 60.0))
		for k: int in n + 1:
			if link_m(v, u.a.rotated(u.axis, u.dist * float(k) / float(n) / terrain.R)) < lim:
				return true
	return false


# --- Planning -------------------------------------------------------------------------------

## A plan entry tried on the ground: the piece standing there, or null (water, a base, too rough).
func _stand(l: Link, e: Dictionary) -> Piece:
	var piece: String = str(e["piece"])
	var size: Vector2 = AnvilOutskirts.footprint(piece)
	var xf0: Transform3D = AnvilOutskirts.place(l.a, l.b, e, terrain.R)
	var up: Vector3 = xf0.basis.y
	var reach: float = size.length() * 0.5
	for h: int in hub_dirs.size():
		if hub_dirs[h].angle_to(up) * terrain.R < hub_r[h] + 4.0 + reach:
			return null
	var hx: float = size.x * 0.5
	var hz: float = size.y * 0.5
	var nx: int = 2 if size.x > 16.0 else 1
	var nz: int = 2 if size.y > 16.0 else 1
	var hs := PackedFloat32Array()
	var ps := PackedVector2Array()
	var sum: float = 0.0
	var sxx: float = 0.0
	var szz: float = 0.0
	var sxh: float = 0.0
	var szh: float = 0.0
	var c: int = grid.cell_at(up)
	var centre: int = c
	for ix: int in range(-nx, nx + 1):
		for iz: int in range(-nz, nz + 1):
			var q := Vector2(hx * float(ix) / float(nx), hz * float(iz) / float(nz))
			var d: Vector3 = (xf0.origin + xf0.basis.x * q.x + xf0.basis.z * q.y).normalized()
			c = grid.cell_at_from(d, c)
			# (Not F_HUB: a hex wholly under a piece becomes building ground and is saved so; the
			# piece must still stand there after a load.)
			if cells.state[c] == 5 or (cells.flags[c] & SphereCells.F_SITE) != 0:
				return null
			var hgt: float = terrain.height(d)
			hs.append(hgt)
			ps.append(q)
			sum += hgt
			sxx += q.x * q.x
			szz += q.y * q.y
			sxh += q.x * hgt
			szh += q.y * hgt
	for o: int in grid.neighbors(centre):
		if cells.state[o] == 5:
			return null  # a shore
	var lim: float = MAX_TILT_LINE if AnvilOutskirts.LINE.has(piece) else MAX_TILT
	var gx: float = clampf(sxh / sxx, -lim, lim)
	var gz: float = clampf(szh / szz, -lim, lim)
	var h0: float = sum / float(hs.size())
	var lo: float = INF
	var hi: float = -INF
	for k: int in hs.size():
		var r: float = hs[k] - (h0 + gx * ps[k].x + gz * ps[k].y)
		lo = minf(lo, r)
		hi = maxf(hi, r)
	if hi - lo > AnvilOutskirts.MAX_SLOPE_M:
		return null
	var bx: Vector3 = (xf0.basis.x + up * gx).normalized()
	var bz: Vector3 = (xf0.basis.z + up * gz).normalized()
	var by: Vector3 = bz.cross(bx).normalized()
	bz = bx.cross(by).normalized()
	var p := Piece.new()
	p.piece = piece
	p.size = size
	p.reach = reach
	p.seed_v = int(e["seed"])
	if piece in AnvilLandmarks.PIECES:
		p.seed_v %= AnvilLandmarks.VARIANTS
	p.slot = int(e.get("slot", -1))
	p.xf = Transform3D(Basis(bx, by, bz), up * (terrain.R + h0 + maxf(hi - GROUND_OVER_M, 0.0)))
	return null if _on_free_ground(p) else p


## A story chapter needs this ground (_free). The lines run on: they were there before it.
func _on_free_ground(p: Piece) -> bool:
	if AnvilOutskirts.LINE.has(p.piece):
		return false
	for g: Piece in _free:
		if p.xf.origin.distance_to(g.xf.origin) < p.reach + g.reach + AnvilOutskirts.PLAN_GAP_M and gap(p, g) < AnvilOutskirts.PLAN_GAP_M:
			return true
	return false


static func _bin(p: Vector3) -> Vector3i:
	return Vector3i((p / 48.0).floor())


## The gap (m) between two pieces' footprints, measured on p's own ground.
static func gap(p: Piece, q: Piece) -> float:
	var inv: Transform3D = p.xf.affine_inverse()
	var o: Vector3 = inv * q.xf.origin
	var ax: Vector3 = inv.basis * q.xf.basis.x
	return AnvilOutskirts.rect_gap([Vector2.ZERO, p.size * 0.5, 0.0], [Vector2(o.x, o.z), q.size * 0.5, Vector2(ax.x, ax.z).angle()])


## One slice of work on link i (true when the link is finished). budget_us <= 0: all of it.
func _work(i: int, budget_us: int) -> bool:
	var l: Link = links[i]
	if l.done:
		return true
	var t0: int = Time.get_ticks_usec()
	for j: int in l.lower:
		if not _candidates(j, budget_us, t0):
			return false
	if not _candidates(i, budget_us, t0):
		return false
	while l.res_at < l.cands.size():
		var p: Piece = l.cands[l.res_at]
		l.res_at += 1
		if l.around and l.filled.has(p.slot):
			continue
		if _clear_of_lower(l, p) and (not l.around or _clear_of_own(l, p)):
			p.link = i
			l.filled[p.slot] = true
			l.pieces.append(p)
			_register(p)
		else:
			stats["dropped"] += 1
		if budget_us > 0 and Time.get_ticks_usec() - t0 > budget_us:
			return false
	l.done = true
	stats["links_done"] += 1
	stats["pieces"] += l.pieces.size()
	if _last_pos == Vector3.INF or link_m(l, _last_pos.normalized()) < TALL_VIEW_M + CORRIDOR_M:
		_dirty = true
	return true


## Link j's own pieces on the ground, before the ways are weighed against each other.
func _candidates(j: int, budget_us: int, t0: int) -> bool:
	var l: Link = links[j]
	if l.cand_done:
		return true
	if not l.planned:
		l.plan = AnvilOutskirts.round_plan(l.seed_v, hub_r[l.ia]) if l.around else AnvilOutskirts.plan(l.dist, l.seed_v, hub_r[l.ia], hub_r[l.ib])
		l.planned = true
	while l.at < l.plan.size():
		var p: Piece = _stand(l, l.plan[l.at])
		l.at += 1
		if p != null:
			l.cands.append(p)
			var k: Vector3i = _bin(p.xf.origin)
			if not l.bins.has(k):
				l.bins[k] = []
			(l.bins[k] as Array).append(p)
		else:
			stats["dropped"] += 1
		if budget_us > 0 and Time.get_ticks_usec() - t0 > budget_us:
			return false
	l.cand_done = true
	return true


## A piece yields to any piece an earlier way wants within PLAN_GAP_M of it.
func _clear_of_lower(l: Link, p: Piece) -> bool:
	var d: Vector3 = p.xf.origin.normalized()
	for j: int in l.lower:
		var o: Link = links[j]
		if link_m(o, d) > CORRIDOR_M + p.reach + AnvilOutskirts.PLAN_GAP_M:
			continue
		var k0: Vector3i = _bin(p.xf.origin)
		for dx: int in range(-1, 2):
			for dy: int in range(-1, 2):
				for dz: int in range(-1, 2):
					var lst: Variant = o.bins.get(k0 + Vector3i(dx, dy, dz))
					if lst == null:
						continue
					for q: Piece in lst:
						if p.xf.origin.distance_to(q.xf.origin) < p.reach + q.reach + AnvilOutskirts.PLAN_GAP_M and gap(p, q) < AnvilOutskirts.PLAN_GAP_M:
							return false
	return true


## A round's places are only tried here: a way's plan has kept its own pieces apart already. Two of a
## kind never stand side by side either. (Taken pieces only: `cands` holds every try.)
func _clear_of_own(l: Link, p: Piece) -> bool:
	for q: Piece in l.pieces:
		var d: float = p.xf.origin.distance_to(q.xf.origin)
		if d < p.reach + q.reach + ROUND_GAP_M and gap(p, q) < ROUND_GAP_M:
			return false
		if p.piece == q.piece and d < 90.0:
			return false
	return true


func _finish(i: int) -> void:
	var t0: int = Time.get_ticks_usec()
	_work(i, 0)
	_plan_time(t0)


func _plan_time(t0: int) -> void:
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	stats["plan_ms"] += ms
	stats["plan_max_ms"] = maxf(float(stats["plan_max_ms"]), ms)


## The piece's ground goes into the junk keep-out: a line piece softly (junk keeps off, Lumi and
## the robots may cross the rails, the slabs and under the main), the rest as building ground.
func _register(p: Piece) -> void:
	if keep_out != null:
		keep_out.add_world("anvland%d" % p.get_instance_id(), [[p.xf, Rect2(-p.size * 0.5, p.size)]], AnvilOutskirts.LINE.has(p.piece))
	var dir: Vector3 = p.xf.origin.normalized()
	var inv: Transform3D = p.xf.affine_inverse()
	var near_focus: bool = focus != null and is_instance_valid(focus) and focus.is_inside_tree() \
		and focus.global_position.distance_to(p.xf.origin) < LATE_KEEP_M + p.reach
	for c: int in grid.cells_within(dir, p.reach + PILE_CLEAR_M + 6.0):
		var lp: Vector3 = inv * (grid.centers[c] * p.xf.origin.length())
		if absf(lp.x) < p.size.x * 0.5 + PILE_CLEAR_M and absf(lp.z) < p.size.y * 0.5 + PILE_CLEAR_M:
			_used[c] = true
			if near_focus:
				_late.append(c)
	# And every hex the footprint itself lies on (a narrow piece can miss the centres beside it).
	var nx: int = int(ceil(p.size.x / 5.0))
	var nz: int = int(ceil(p.size.y / 5.0))
	var c2: int = grid.cell_at(dir)
	for ix: int in nx + 1:
		for iz: int in nz + 1:
			c2 = grid.cell_at_from((p.xf * Vector3(p.size.x * (float(ix) / nx - 0.5), 0.0, p.size.y * (float(iz) / nz - 0.5))).normalized(), c2)
			if not _used.has(c2):
				_used[c2] = true
				if near_focus:
					_late.append(c2)


# --- What the junk field asks -----------------------------------------------------------------

## SphereField.pile_block: no junk mound on a hex under or right beside a piece.
func is_track_cell(c: int) -> bool:
	return _used.has(c)


## SphereField.before_lay: every way that can reach this cell is worked out before junk is laid.
func ensure_decided(c: int) -> void:
	if grid == null or c < 0 or c >= grid.centers.size():
		return
	var d: Vector3 = grid.centers[c]
	for i: int in links.size():
		if not links[i].done and link_m(links[i], d) < CORRIDOR_M + 30.0:
			_finish(i)


## Pieces standing so far on the whole globe, by kind.
func total() -> Dictionary:
	var out: Dictionary = {"pieces": 0, "links": links.size(), "links_done": 0}
	for l: Link in links:
		if l.done:
			out["links_done"] += 1
		for p: Piece in l.pieces:
			out["pieces"] += 1
			out[p.piece] = int(out.get(p.piece, 0)) + 1
	return out


func all_pieces() -> Array[Piece]:
	var out: Array[Piece] = []
	for l: Link in links:
		out.append_array(l.pieces)
	return out


## Nothing left to plan or build for where Lumi stands.
func is_settled() -> bool:
	return _last_pos != Vector3.INF and not _dirty and _warm.is_empty() and _next_link(_last_pos) < 0


# --- Each frame -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if focus == null or not is_instance_valid(focus) or not focus.is_inside_tree() or links.is_empty():
		return
	var pos: Vector3 = focus.global_position
	if not _late.is_empty():
		var late: PackedInt32Array = _late
		_late = PackedInt32Array()
		keep_out_late.emit(late)
	var h: int = Hitch.t()
	var i: int = _next_link(pos)
	if i >= 0:
		var t0: int = Time.get_ticks_usec()
		# A slice of the frame, so the whole globe is planned about ten seconds into play at any
		# frame rate (before Lumi can fly to another base).
		_work(i, clampi(int(delta / maxf(Engine.time_scale, 0.01) * 150000.0), PLAN_US, PLAN_US * 4))
		_plan_time(t0)
		Hitch.mark("anvil land plan", h)
		h = Hitch.t()
	if not _warm.is_empty():
		_warm_one()
		Hitch.mark("anvil land mesh", h)
	elif _dirty or _last_pos == Vector3.INF or pos.distance_to(_last_pos) > REBUILD_M:
		_rebuild(pos)
		Hitch.mark("anvil land rebuild", h)
	else:
		_recover()
		if _body_pos == Vector3.INF or pos.distance_to(_body_pos) > 10.0:
			_colliders(pos)
		Hitch.mark("anvil land tend", h)
	if DevHooks.has("anvil-land-report"):
		_report_t += delta
		if _report_t >= maxf(DevHooks.get_f("anvil-land-report", 20.0), 1.0) * Engine.time_scale:
			_report_t = 0.0
			print("[anvil-land] %s" % str(stats))
			if DevHooks.has("anvil-land-looks"):
				var rows: Array = []
				for key: String in _mm:
					var mi: MultiMeshInstance3D = _mm[key]
					if mi.visible:
						rows.append("%s x%d s%d" % [key, mi.multimesh.instance_count, mi.multimesh.mesh.get_surface_count()])
				rows.sort()
				print("[anvil-land] looks: %s" % ", ".join(rows))


## The unfinished way nearest to pos, or -1 when the whole globe is planned.
func _next_link(pos: Vector3) -> int:
	var d: Vector3 = pos.normalized()
	var best: int = -1
	var bm: float = INF
	for i: int in links.size():
		if links[i].done:
			continue
		var m: float = link_m(links[i], d)
		if m < bm:
			bm = m
			best = i
	return best


static func look_key(piece: String, band: int, far: bool, seed_v: int) -> String:
	return "%s:%d:%d:%d" % [piece, band, 1 if far else 0, absi(seed_v) % AnvilOutskirts.VARIANTS]


func _want(piece: String, seed_v: int, band: int, far: bool) -> void:
	var key: String = look_key(piece, band, far, seed_v)
	if not _warm_has.has(key):
		_warm_has[key] = true
		_warm.append([piece, seed_v, band, far])


func _warm_one() -> void:
	var w: Array = _warm.pop_front()
	var t0: int = Time.get_ticks_usec()
	AnvilOutskirts.built(w[0], w[1], BAND_REST[w[2]], w[3])
	var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	stats["mesh_ms"] += ms
	stats["mesh_max_ms"] = maxf(float(stats["mesh_max_ms"]), ms)
	stats["meshes"] += 1
	_warm_has.erase(look_key(w[0], w[2], w[3], w[1]))
	_dirty = true


func _rebuild(pos: Vector3) -> void:
	var t0: int = Time.get_ticks_usec()
	_last_pos = pos
	_dirty = false
	var d: Vector3 = pos.normalized()
	var lists: Dictionary = {}
	_in_view.clear()
	var n_near: int = 0
	var n_far: int = 0
	var tris: int = 0
	for l: Link in links:
		if l.pieces.is_empty() or link_m(l, d) > TALL_VIEW_M + CORRIDOR_M:
			continue
		for p: Piece in l.pieces:
			var dist: float = p.xf.origin.distance_to(pos)
			if dist > TALL_VIEW_M or (dist > VIEW_M and not p.piece in AnvilLandmarks.TALL) or (dist > SMALL_VIEW_M and p.size.x < SMALL_M):
				continue
			_in_view.append(p)
			var far: bool = dist > NEAR_M
			if not far and not AnvilOutskirts.is_built(p.piece, near_seed(p), BAND_REST[p.band], false):
				_want(p.piece, near_seed(p), p.band, false)
				far = true  # the far copy stands in until the full one is built
			var sd: int = far_seed(p) if far else near_seed(p)
			if far and not AnvilOutskirts.is_built(p.piece, sd, BAND_REST[p.band], true):
				_want(p.piece, sd, p.band, true)
				continue
			var key: String = look_key(p.piece, p.band, far, sd)
			if not lists.has(key):
				lists[key] = [p.piece, sd, p.band, far, []]
			(lists[key][4] as Array).append(p.xf)
			tris += AnvilOutskirts.built(p.piece, sd, BAND_REST[p.band], far).tris
			if far:
				n_far += 1
			else:
				n_near += 1
	var draws: int = 0
	for key: String in _mm:
		if not lists.has(key):
			(_mm[key] as MultiMeshInstance3D).visible = false
	for key2: String in lists:
		var e: Array = lists[key2]
		var mi: MultiMeshInstance3D = _mm.get(key2)
		if mi == null:
			mi = _mmi(key2, AnvilOutskirts.built(e[0], e[1], BAND_REST[e[2]], e[3]).mesh, not bool(e[3]) and not str(e[0]) in NO_SHADOW)
			_mm[key2] = mi
		var xfs: Array = e[4]
		var mm: MultiMesh = mi.multimesh
		mm.instance_count = xfs.size()
		for k: int in xfs.size():
			mm.set_instance_transform(k, xfs[k])
		mi.visible = true
		draws += mm.mesh.get_surface_count()
	stats["near"] = n_near
	stats["far"] = n_far
	stats["tris"] = tris
	stats["draws"] = draws
	stats["rebuilds"] += 1
	stats["rebuild_max_ms"] = maxf(float(stats["rebuild_max_ms"]), float(Time.get_ticks_usec() - t0) / 1000.0)
	_colliders(pos)
	rebuilt.emit()


func _mmi(key: String, mesh: Mesh, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.name = key.replace(":", "_")
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)
	add_child(mi)
	return mi


# --- Recovery -----------------------------------------------------------------------------------

## The cleaned share (0..1) of the land round a piece.
func restoration(p: Piece) -> float:
	if force_rest >= 0.0:
		return force_rest
	if not p.around_set:
		p.around_set = true
		p.around = grid.cells_within(p.xf.origin.normalized(), REST_R_M + p.reach * 0.5)
	var n: int = 0
	var sum: float = 0.0
	for c: int in p.around:
		if cells.state[c] == 5 or (cells.flags[c] & SphereCells.F_HUB) != 0:
			continue
		n += 1
		sum += 1.0 - clampf(cells.junk[c], 0.0, 1.0)
	return sum / float(n) if n > 0 else 0.0


## A few pieces in view a frame: has the land round them changed their look?
func _recover() -> void:
	if _in_view.is_empty():
		return
	for k: int in mini(REST_PER_FRAME, _in_view.size()):
		_rest_at = (_rest_at + 1) % _in_view.size()
		var p: Piece = _in_view[_rest_at]
		var b: int = AnvilOutskirts.band(restoration(p))
		if b != p.band:
			p.band = b
			stats["band_moves"] += 1
			_dirty = true


# --- Colliders and lamps near Lumi -------------------------------------------------------------

func _colliders(pos: Vector3) -> void:
	_body_pos = pos
	var keep: Dictionary = {}
	var lamps: Array = []
	for p: Piece in _in_view:
		var dist: float = p.xf.origin.distance_to(pos)
		if dist > COLLIDE_M + p.reach:
			continue
		if not AnvilOutskirts.is_built(p.piece, p.seed_v, BAND_REST[p.band], true):
			_want(p.piece, p.seed_v, p.band, true)
			_body_pos = Vector3.INF  # again next frame, when its boxes are known
			continue
		keep[p] = true
		if p.band == AnvilOutskirts.RESTORED and AnvilOutskirts.is_built(p.piece, p.seed_v, 1.0, false):
			var lamp: Dictionary = AnvilOutskirts.lamp(p.piece, p.seed_v, 1.0)
			if not lamp.is_empty():
				lamps.append([dist, p.xf * (lamp["pos"] as Vector3), lamp])
		var have: Variant = _shapes.get(p)
		if have != null and int(have[0]) == p.band:
			continue
		if have != null:
			for cs: CollisionShape3D in have[1]:
				cs.free()
		var made: Array = []
		for bx: Dictionary in AnvilOutskirts.colliders(p.piece, p.seed_v, BAND_REST[p.band]):
			var cs2 := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = bx["size"]
			cs2.shape = shape
			cs2.transform = p.xf * Transform3D(Basis(Vector3.UP, float(bx["yaw"])), bx["pos"])
			_body.add_child(cs2)
			made.append(cs2)
		_shapes[p] = [p.band, made]
	for p2: Variant in _shapes.keys():
		if not keep.has(p2):
			for cs3: CollisionShape3D in _shapes[p2][1]:
				cs3.free()
			_shapes.erase(p2)
	stats["boxes"] = _body.get_child_count()
	lamps.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for k: int in MAX_LAMPS:
		if k >= lamps.size():
			if k < _lamps.size():
				_lamps[k].visible = false
			continue
		if k >= _lamps.size():
			var o := OmniLight3D.new()
			YardArt.night_light(o, 0.0)  # follows the sun with the yard's lamps, no shadow
			o.distance_fade_begin = 50.0
			o.distance_fade_length = 20.0
			add_child(o)
			_lamps.append(o)
		var l: Dictionary = lamps[k][2]
		_lamps[k].position = lamps[k][1]
		_lamps[k].light_color = l.get("color", Color(1.0, 0.8, 0.55))
		_lamps[k].omni_range = float(l.get("range", 7.0))
		_lamps[k].set_meta("night_e", float(l.get("energy", 1.1)))
		_lamps[k].visible = true
		YardArt._drive_night_light(_lamps[k], YardArt._to_sun)  # at once: it may have come from another piece


## Dev: where a spot on way `link` is, `along` metres from its first base and `side` to the right.
func way_point(link: int, along: float, side: float = 0.0) -> Transform3D:
	var l: Link = links[clampi(link, 0, links.size() - 1)]
	var xf: Transform3D = AnvilOutskirts.place(l.a, l.b, {"along": along, "side": side, "yaw": 0.0}, terrain.R)
	var up: Vector3 = xf.basis.y
	return Transform3D(xf.basis, up * (terrain.R + terrain.height(up)))
