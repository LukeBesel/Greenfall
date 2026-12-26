class_name WaterLife
extends Node3D
## [water] life: calm things on the globe's water that tell polluted from clean at a glance, for
## every water cell SphereWater builds in the streamer's near ring (built and freed with it).
## - Polluted cells: up to three pieces of floating junk (a half-sunk drum, a plastic crate, a few
##   bottles, a slick of dirty foam) that bob and wander very slowly. Each piece has its own share
##   of the cell's junk, so a cell being cleaned thins out; a piece whose share is gone sinks and
##   fades over SINK_S. Far pieces drop out first (the shader shrinks them past their range).
## - A cleared bank sprouts reeds along its own waterline, even before the water crew arrives.
##   Clearing the lake grows any remaining reeds, lily pads and flowers over GROW_S.
##   The ocean (a water body of OCEAN_CELLS or more) gets dark rocks with a lighter wet top in its
##   shallows instead (rocks are there clean or not: they are stone, not life).
## - A planet whose water is ice (Rime) has the rocks only.
## Drawn as one MultiMesh per kind (8 draws in all), no shadows. Placement is seeded from the cell
## id, so a cell that leaves the ring and comes back looks the same. Motion lives in the shaders;
## the CPU only writes a piece's presence while it sinks or grows. --no-water-life turns it off.

enum { DRUM, CRATE, BOTTLES, FOAM, REED, PAD, FLOWER, ROCK }
const KIND_COUNT: int = 8
const SINK_S: float = 2.0
const GROW_S: float = 3.0
const BANK_GROW_S: float = 1.55  # a sweep on foot: visible before Lumi walks past
const OCEAN_CELLS: int = SphereWater.SEA_CELLS  # a body this big or more is the ocean (round the start: lakes up to ~5100 cells, the sea by Garden Row ~13700)
const DEBRIS_RANGE: Array[float] = [66.0, 50.0, 36.0]  # metres a cell's 1st, 2nd, 3rd piece shows to
const LIFE_RANGE: float = 64.0
const ROCK_RANGE: float = 72.0
const DEBRIS_R: float = 3.4  # metres round the cell centre junk may float (10 m cells, no overlap with neighbours)
const BANK_CLEAR: float = 2.4  # metres from a land-facing edge where floating things are on visible water
const SHALLOW_M: float = 16.0  # lily pads only where land is this close (the shallows, two cells out, not mid-lake)
const BED: float = 0.35  # the bed lies this far under the surface (SphereTerrain.water_drop - SphereWater.BELOW_LAND)

## One thing on the water.
class Piece:
	var kind: int
	var slot: int = -1
	var xf: Transform3D
	var col: Color = Color.WHITE
	var ph: float = 0.0  # 0..1, its own beat
	var range_m: float = 60.0
	var amp: float = 1.0  # bob (junk) or sway (plants)
	var thr: float = -1.0  # junk: shows while the cell's junk is over this; -1: a plant (shows when clean); -2: always
	var bank: int = -1  # the land cell at the foot of a reed
	var p: float = 0.0  # presence now, 0..1 (past either end: waiting its turn to sink or grow)

var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var water: SphereWater
var _mm: Array[MultiMesh] = []
var _free: Array = []  # per kind: Array of free slots
var _views: Array[MultiMeshInstance3D] = []
var _top := PackedInt32Array()  # per kind: slots handed out so far
var _cell: Dictionary = {}  # cell -> Array of Piece
var _banks: Dictionary = {}  # land cell -> nearby water cells with reeds on that edge
var _river: Dictionary = {}
var _span: Rect2  # deck and piers in river coordinates, including room for swaying leaf tips
var _active: Dictionary = {}  # cell -> true while some piece is sinking or growing
var _done := PackedInt32Array()
var _body: Dictionary = {}  # water cell -> true (ocean) / false (lake)
var _rng := RandomNumberGenerator.new()
var _inr: float = -1.0
var _on: bool = false
var _frozen: bool = false  # the water is a sheet of ice (Rime): nothing floats on it and nothing grows out of it


## Hooks onto SphereWater (after its setup_globe: grid, terrain, cells, its cells built) and the globe's streamer.
func setup(w: SphereWater, g: Node) -> void:
	if DevHooks.has("no-water-life"):  # A/B
		return
	water = w
	grid = w.grid
	terrain = w.terrain
	cells = w.cells
	if g is OrbitPlanet and g.bellford.has("bridge"):
		_river = g.bellford
		var br: Dictionary = _river["bridge"]
		var hw: float = float(BellfordRiver.cfg()["bridge"]["width_m"]) * 0.5
		_span = Rect2(float(br["a"]), -hw, float(br["b"]) - float(br["a"]), hw * 2.0).grow(1.35)
	_frozen = SphereWater.ice() > 0.5
	_build_kit()
	_on = true
	var st: SphereStreamer = g.get("streamer")
	if st:
		st.near_changed.connect(_on_near)
	cells.cell_changed.connect(_on_changed)
	for c: Variant in w.get("_cell"):
		add_cell(int(c))
	if (DevHooks.has("lake-view") or DevHooks.has("water-life-log")) and is_inside_tree():
		_report_later()


## Dev: what is on the water near Lumi, a few times in a --lake-view run ([water-life] lines).
func _report_later() -> void:
	for wait_s: float in [30.0, 60.0, 120.0]:
		await get_tree().create_timer(wait_s, false).timeout
		if not is_inside_tree():
			return
		var pc: PackedInt32Array = piece_counts()
		var oceans: int = 0
		for c: int in _cell:
			oceans += 1 if bool(_body.get(c, false)) else 0
		print("[water-life] %d water cells (%d ocean), %d junk afloat, %d plants, %d rocks, slots %s" % [_cell.size(), oceans, pc[0], pc[1], pc[2], str(_top)])


## Mirrors SphereWater._on_near: a cell is built when it is water and comes into the ring.
func _on_near(added: PackedInt32Array, removed: PackedInt32Array) -> void:
	for c: int in removed:
		remove_cell(c)
	for c: int in added:
		if cells.state[c] == 5:
			add_cell(c)


func count() -> int:
	return _cell.size()


## Pieces showing (for checks): [junk afloat, plants grown, rocks].
func piece_counts() -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0])
	for c: int in _cell:
		for pc: Piece in (_cell[c] as Array):
			if pc.p > 0.5:
				out[0 if pc.thr >= 0.0 else (2 if pc.thr < -1.5 else 1)] += 1
	return out


func remove_cell(c: int) -> void:
	if not _cell.has(c):
		return
	for pc: Piece in (_cell[c] as Array):
		var mm: MultiMesh = _mm[pc.kind]
		mm.set_instance_transform(pc.slot, Transform3D(Basis.from_scale(Vector3.ZERO), pc.xf.origin))
		mm.set_instance_custom_data(pc.slot, Color(0, 0, 0, 0))
		(_free[pc.kind] as Array).append(pc.slot)
		if pc.bank >= 0 and _banks.has(pc.bank):
			_banks[pc.bank].erase(c)
			if _banks[pc.bank].is_empty():
				_banks.erase(pc.bank)
	_cell.erase(c)
	_active.erase(c)


func _on_changed(c: int) -> void:
	if _cell.has(c):
		_active[c] = true
	elif _banks.has(c):
		for lake: int in _banks[c]:
			_active[lake] = true


func _target(pc: Piece, c: int) -> float:
	if pc.thr < -1.5:
		return 1.0
	if pc.bank >= 0 and not cells.is_dirty(pc.bank):
		return 1.0
	if pc.thr < 0.0:
		return 1.0 if SphereCells.clean_left(cells.junk[c]) else 0.0
	return 1.0 if cells.junk[c] > pc.thr else 0.0


func _process(delta: float) -> void:
	if _active.is_empty():
		return
	_done.clear()
	for c: int in _active:
		var moving: bool = false
		for pc: Piece in (_cell[c] as Array):
			var tgt: float = _target(pc, c)
			if pc.p == tgt:
				continue
			# Not all at once: each piece waits a moment of its own (presence past 0..1 is a wait;
			# the shaders clamp it), and the plants wait for the junk to go under first.
			var bank_growth: bool = pc.bank >= 0 and tgt == 1.0 and not cells.is_dirty(pc.bank)
			if pc.p == 0.0 and tgt == 1.0 and pc.thr < 0.0 and not bank_growth:
				pc.p = -(0.35 + 0.45 * pc.ph)
			elif pc.p == 1.0 and tgt == 0.0:
				pc.p = 1.0 + 0.35 * pc.ph
			var duration: float = GROW_S if pc.thr < 0.0 else SINK_S
			var step: float = delta / (BANK_GROW_S if bank_growth else duration)
			pc.p = move_toward(pc.p, tgt, step)
			_mm[pc.kind].set_instance_custom_data(pc.slot, Color(pc.p, pc.ph, pc.range_m / 100.0, pc.amp))
			moving = moving or pc.p != tgt
		if not moving:
			_done.append(c)
	for c: int in _done:
		_active.erase(c)


# --- Slots -------------------------------------------------------------------------------------

func _take(kind: int) -> int:
	var fr: Array = _free[kind]
	if not fr.is_empty():
		return int(fr.pop_back())
	var mm: MultiMesh = _mm[kind]
	if _top[kind] >= mm.instance_count:
		_grow(kind)
	var s: int = _top[kind]
	_top[kind] = s + 1
	mm.visible_instance_count = _top[kind]
	if s == 0:
		_views[kind].visible = true
	return s


## More room: a MultiMesh loses its data when resized, so every live piece of the kind is written again.
func _grow(kind: int) -> void:
	var mm: MultiMesh = _mm[kind]
	mm.instance_count = maxi(64, mm.instance_count * 2)
	mm.visible_instance_count = _top[kind]
	for c: int in _cell:
		for pc: Piece in (_cell[c] as Array):
			if pc.kind == kind and pc.slot >= 0:
				_write(pc)


func _write(pc: Piece) -> void:
	var mm: MultiMesh = _mm[pc.kind]
	mm.set_instance_transform(pc.slot, pc.xf)
	mm.set_instance_color(pc.slot, pc.col)
	mm.set_instance_custom_data(pc.slot, Color(pc.p, pc.ph, pc.range_m / 100.0, pc.amp))


# --- Placement ---------------------------------------------------------------------------------

func add_cell(c: int) -> void:
	if not _on or _cell.has(c) or cells.state[c] != 5:
		return
	var pcs: Array = []
	_cell[c] = pcs
	if cells.has_flag(c, SphereCells.F_SITE) or cells.has_flag(c, SphereCells.F_HUB):
		return  # a site's own water (under the pad, a pier): nothing floats or grows there
	_rng.seed = hash(c * 7919 + 4471)
	var dir: Vector3 = grid.centers[c]
	var origin: Vector3 = dir * (terrain.R + terrain.height(dir) - SphereWater.BELOW_LAND)
	var xf := Transform3D(SphereGrid.frame(dir), origin)
	var inv: Transform3D = xf.affine_inverse()
	# The water surface as SphereWater builds it: a fan over the corners and edge midpoints.
	var corners: PackedVector3Array = grid.corners(c)
	var rim := PackedVector3Array()
	for k: int in corners.size():
		var a0: Vector3 = corners[k].normalized()
		var b0: Vector3 = corners[(k + 1) % corners.size()].normalized()
		for d: Vector3 in [a0, (a0 + b0).normalized()]:
			rim.append(inv * (d * (terrain.R + terrain.height(d) - SphereWater.BELOW_LAND)))
	# SphereGrid corner k lies between neighbours k and k+1. Pair each
	# land cell with its exact shared edge, including distorted pentagons.
	var banks: Array = []
	for k: int in corners.size():
		var o: int = grid.nbr[c * SphereGrid.MAX_N + k]
		if cells.state[o] == 5:
			continue
		# F_SITE extends into the playable blocks around the west ramp.
		# Only the cleared station yard (F_HUB) must stay bare next to a lake.
		var yard: bool = cells.has_flag(o, SphereCells.F_HUB)
		banks.append([rim[k * 2 - 2], rim[k * 2], -1 if yard else o])
	var ocean: bool = _is_ocean(c)
	var shallow: bool = not banks.is_empty()
	if not shallow:
		for o2: int in grid.cells_within(dir, SHALLOW_M + _inradius(), c):
			if cells.state[o2] != 5 and grid.centers[o2].angle_to(dir) * terrain.R - _inradius() < SHALLOW_M:
				shallow = true
				break
	_place_junk([] if _frozen else pcs, xf, rim, banks)  # (worked out on ice too: the rocks stay where they were)
	if ocean:
		_place_rocks(pcs, xf, rim, banks)
	elif shallow and not _frozen:
		_place_reeds(pcs, xf, rim, banks)
		_place_pads(pcs, xf, rim, banks)
	for pc: Piece in pcs:
		if pc.bank >= 0:
			if not _banks.has(pc.bank):
				_banks[pc.bank] = {}
			_banks[pc.bank][c] = true
		pc.p = _target(pc, c)  # as it is now: only a change later sinks or grows
		pc.slot = _take(pc.kind)
		_write(pc)


func _place_junk(pcs: Array, xf: Transform3D, rim: PackedVector3Array, banks: Array) -> void:
	var r0: float = _rng.randf()
	var n: int = 1 if r0 < 0.35 else (2 if r0 < 0.75 else 3)
	var spots: Array[Vector2] = []
	for i: int in n:
		var at := Vector2.INF
		for tries: int in 8:
			var a: float = _rng.randf() * TAU
			var q := Vector2(cos(a), sin(a)) * sqrt(_rng.randf()) * DEBRIS_R
			if _bank_dist(q, banks) < BANK_CLEAR:
				continue
			if spots.any(func(s: Vector2) -> bool: return s.distance_to(q) < 1.8):
				continue
			at = q
			break
		var r1: float = _rng.randf()
		var kind: int = DRUM if r1 < 0.2 else (CRATE if r1 < 0.45 else (BOTTLES if r1 < 0.75 else FOAM))
		var yaw: float = _rng.randf() * TAU
		var r2: float = _rng.randf()
		var r3: float = _rng.randf()
		var tone: float = _rng.randf()
		if at == Vector2.INF:
			continue  # the cell is mostly bank: fewer pieces
		spots.append(at)
		var pc := Piece.new()
		pc.kind = kind
		pc.ph = r2
		pc.range_m = DEBRIS_RANGE[mini(spots.size() - 1, 2)]
		# The first piece goes when the cell is clean, the others earlier as it is being cleaned.
		pc.thr = SphereCells.CLEAN_LEFT if spots.size() == 1 else (0.25 + 0.25 * r3 if spots.size() == 2 else 0.5 + 0.3 * r3)
		var y: float = _surf_y(rim, at)
		var b := Basis(Vector3.UP, yaw)
		match kind:
			DRUM:  # on its side, one end a little lower, more under than over
				b = b * Basis(Vector3.BACK, deg_to_rad(4.0 + 8.0 * r3))
				y -= 0.07
				pc.col = _pick_col(tone, [Color(0.42, 0.25, 0.15), Color(0.22, 0.3, 0.38), Color(0.31, 0.32, 0.21), Color(0.44, 0.19, 0.14)])
			CRATE:  # tipped, a corner up
				b = b * Basis(Vector3.RIGHT, deg_to_rad(12.0 + 14.0 * r3)) * Basis(Vector3.BACK, deg_to_rad(-6.0 + 12.0 * r2))
				y -= 0.08
				pc.col = _pick_col(tone, [Color(0.22, 0.37, 0.35), Color(0.52, 0.43, 0.2), Color(0.3, 0.35, 0.4), Color(0.48, 0.22, 0.17)])
			BOTTLES:
				y -= 0.015
				pc.col = Color(1, 1, 1).darkened(0.12 * tone)
				pc.amp = 0.8
			FOAM:  # a dirty slick lying on the surface; barely moves
				b = b * Basis.from_scale(Vector3.ONE * (0.8 + 0.5 * r3))
				y += 0.018
				pc.col = Color(1, 1, 1).darkened(0.15 * tone)
				pc.amp = 0.15
		pc.xf = xf * Transform3D(b, Vector3(at.x, y, at.y))
		pcs.append(pc)


func _place_reeds(pcs: Array, xf: Transform3D, rim: PackedVector3Array, banks: Array) -> void:
	for bk: Array in banks:
		var la: Vector3 = bk[0]
		var lb: Vector3 = bk[1]
		var r0: float = _rng.randf()
		var n: int = 0 if r0 < 0.15 else (1 if r0 < 0.6 else 2)
		for i: int in n:
			var t: float = 0.2 + 0.6 * _rng.randf() if n == 1 else (0.15 + 0.3 * _rng.randf() + 0.45 * i)
			var off: float = 0.7 + 1.2 * _rng.randf()
			var e: Vector3 = la.lerp(lb, t)
			var inward := Vector2(-e.x, -e.z).normalized()
			var q := Vector2(e.x, e.z) + inward * off
			var s: float = 1.05 + 0.55 * _rng.randf()
			var yaw: float = _rng.randf() * TAU
			var ph: float = _rng.randf()
			var tone: float = _rng.randf()
			if int(bk[2]) < 0:
				continue  # a yard's edge: keep it clear
			var pc := Piece.new()
			pc.kind = REED
			pc.bank = bk[2]
			pc.ph = ph
			pc.range_m = LIFE_RANGE
			pc.amp = 1.0
			pc.col = Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.93, 0.66), tone * 0.6)  # instance colours stay <= 1 (half floats on some drivers, 8 bit on others)
			# Stems from the bed (or the mud just above the waterline: then the foot is in the ground).
			var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(s * 0.9, s, s * 0.9))
			pc.xf = xf * Transform3D(b, Vector3(q.x, _surf_y(rim, q) - BED + 0.03, q.y))
			if not _river.is_empty():
				var site := BellfordRiver.to_site(_river, pc.xf.origin)
				if _span.has_point(Vector2(site.dot(_river["N"]), site.dot(_river["T"]))):
					continue  # keep the repaired deck clear even while the span is broken
			pcs.append(pc)


func _place_pads(pcs: Array, xf: Transform3D, rim: PackedVector3Array, banks: Array) -> void:
	if _rng.randf() > 0.6:
		return
	var a: float = _rng.randf() * TAU
	var at := Vector2(cos(a), sin(a)) * sqrt(_rng.randf()) * 2.6
	if _bank_dist(at, banks) < BANK_CLEAR:
		at = at * 0.3  # towards the open middle of the cell
	var n: int = 3 + _rng.randi() % 4
	var flowers: int = 0 if _rng.randf() < 0.45 else (1 if _rng.randf() < 0.75 else 2)
	var placed: Array[Vector3] = []  # x, z, radius
	for i: int in n:
		var r: float = 0.22 + 0.2 * _rng.randf()
		var ang: float = _rng.randf() * TAU
		var q: Vector2 = at + Vector2(cos(ang), sin(ang)) * (0.0 if i == 0 else 0.45 + 0.75 * _rng.randf())
		var yaw: float = _rng.randf() * TAU
		var tone: float = _rng.randf()
		var ph: float = _rng.randf()
		if q.length() > DEBRIS_R + 0.4 or _bank_dist(q, banks) < 1.6:
			continue
		if placed.any(func(o: Vector3) -> bool: return Vector2(o.x, o.y).distance_to(q) < (o.z + r) * 0.85):
			continue
		placed.append(Vector3(q.x, q.y, r))
		var y: float = _surf_y(rim, q) + 0.012 + 0.004 * placed.size()  # each its own height: no fighting where two touch
		var pc := Piece.new()
		pc.kind = PAD
		pc.ph = ph
		pc.range_m = LIFE_RANGE - 6.0
		pc.amp = 0.0
		pc.col = Color(1, 1, 1).lerp(Color(1.0, 0.9, 0.6), tone * tone * 0.5)
		pc.xf = xf * Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(r, r, r)), Vector3(q.x, y, q.y))
		pcs.append(pc)
		if flowers > 0 and i > 0:
			flowers -= 1
			var f := Piece.new()
			f.kind = FLOWER
			f.ph = ph
			f.range_m = LIFE_RANGE - 10.0
			f.amp = 0.25
			f.col = Color(1, 1, 1) if tone < 0.6 else Color(1.0, 0.88, 0.9)
			var fq: Vector2 = q + Vector2(cos(yaw), sin(yaw)) * r * 0.25
			f.xf = xf * Transform3D(Basis(Vector3.UP, yaw * 1.7), Vector3(fq.x, y + 0.006, fq.y))
			pcs.append(f)


func _place_rocks(pcs: Array, xf: Transform3D, rim: PackedVector3Array, banks: Array) -> void:
	for bk: Array in banks:
		var la: Vector3 = bk[0]
		var lb: Vector3 = bk[1]
		var r0: float = _rng.randf()
		var n: int = 0 if r0 < 0.45 else (1 if r0 < 0.85 else 2)
		for i: int in n:
			var t: float = 0.15 + 0.7 * _rng.randf()
			var off: float = 0.8 + 2.2 * _rng.randf()
			var sx: float = 0.32 + 0.4 * _rng.randf()
			var sy: float = 0.55 + 0.6 * _rng.randf()
			var yaw: float = _rng.randf() * TAU
			var tone: float = _rng.randf()
			if int(bk[2]) < 0 or cells.has_flag(int(bk[2]), SphereCells.F_SITE):
				continue
			var e: Vector3 = la.lerp(lb, t)
			var q := Vector2(e.x, e.z) + Vector2(-e.x, -e.z).normalized() * off
			var pc := Piece.new()
			pc.kind = ROCK
			pc.thr = -2.0
			pc.range_m = ROCK_RANGE
			pc.amp = 0.0
			pc.col = Color(1, 1, 1).darkened(0.25 * tone)
			var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(sx, sy * sx * 1.4, sx * (0.75 + 0.4 * tone)))
			pc.xf = xf * Transform3D(b, Vector3(q.x, _surf_y(rim, q) - BED + 0.05, q.y))
			pcs.append(pc)


static func _pick_col(t: float, cols: Array) -> Color:
	return cols[mini(int(t * cols.size()), cols.size() - 1)]


## Distance (local metres, on the plane) from q to the nearest land-facing edge; INF without one.
static func _bank_dist(q: Vector2, banks: Array) -> float:
	var best: float = INF
	for bk: Array in banks:
		var a := Vector2((bk[0] as Vector3).x, (bk[0] as Vector3).z)
		var b := Vector2((bk[1] as Vector3).x, (bk[1] as Vector3).z)
		var ab: Vector2 = b - a
		var t: float = clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, q.distance_to(a + ab * t))
	return best


## Height of SphereWater's drawn surface over local q (the cell's fan, centre at 0): things that float sit on it.
static func _surf_y(rim: PackedVector3Array, q: Vector2) -> float:
	var nr: int = rim.size()
	var near_y: float = 0.0  # outside the fan (never, for what is placed): the nearest edge's height
	var nd: float = INF
	for k: int in nr:
		var a := Vector2(rim[k].x, rim[k].z)
		var b := Vector2(rim[(k + 1) % nr].x, rim[(k + 1) % nr].z)
		var den: float = a.x * b.y - a.y * b.x
		if absf(den) < 1e-6:
			continue
		var u: float = (q.x * b.y - q.y * b.x) / den  # q = u a + v b (+ w centre)
		var v: float = (a.x * q.y - a.y * q.x) / den
		if u >= -1e-4 and v >= -1e-4 and u + v <= 1.0001:
			return u * rim[k].y + v * rim[(k + 1) % nr].y
		var dq: float = q.distance_squared_to((a + b) * 0.5)
		if dq < nd:
			nd = dq
			near_y = (rim[k].y + rim[(k + 1) % nr].y) * 0.5
	return near_y


## The ocean is the one big body of water; a lake is anything smaller. A flood fill over water
## cells, stopped at OCEAN_CELLS; every cell it reached keeps the answer.
func _is_ocean(c: int) -> bool:
	var hit: Variant = _body.get(c)
	if hit != null:
		return hit
	for k: int in grid.nbr_count[c]:  # a water neighbour already known is the same body (the ring grows cell by cell)
		var o0: int = grid.nbr[c * SphereGrid.MAX_N + k]
		if cells.state[o0] == 5 and _body.has(o0):
			_body[c] = _body[o0]
			return _body[o0]
	var seen: Dictionary = {c: true}
	var front: Array[int] = [c]
	var i: int = 0
	while i < front.size() and seen.size() < OCEAN_CELLS:
		var f: int = front[i]
		for k: int in grid.nbr_count[f]:  # the grid's own arrays: no slice per cell
			var o: int = grid.nbr[f * SphereGrid.MAX_N + k]
			if cells.state[o] == 5 and not seen.has(o):
				seen[o] = true
				front.append(o)
		i += 1
	var big: bool = seen.size() >= OCEAN_CELLS
	if _body.size() > 200000:
		_body.clear()
	for k: int in seen:
		_body[k] = big
	return big


func _inradius() -> float:
	if _inr < 0.0:
		var c0: int = mini(1000, grid.cell_count() - 1)  # not one of the 12 pentagons
		var cs: PackedVector3Array = grid.corners(c0)
		_inr = ((cs[0].normalized() + cs[1].normalized()) * 0.5).normalized().angle_to(grid.centers[c0]) * terrain.R
	return _inr


# --- Meshes and materials ----------------------------------------------------------------------

const JUNK_SHADER: String = """shader_type spatial;
render_mode cull_back, diffuse_lambert;
// [water] life: floating junk. INSTANCE_CUSTOM: r presence (1 afloat .. 0 sunk), g its beat,
// b range / 100 m (past it the piece shrinks away), a how much it bobs.
varying float v_p;
void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float p = clamp(cu.r, 0.0, 1.0);
	float ph = cu.g * 6.2832;
	float t = TIME;
	float dist = length(MODEL_MATRIX[3].xyz - INV_VIEW_MATRIX[3].xyz);
	float far_k = 1.0 - smoothstep(cu.b * 100.0 - 12.0, cu.b * 100.0, dist);
	float s = smoothstep(0.0, 0.55, p) * far_k;
	vec3 v = VERTEX;
	// A lazy bob and roll, each piece on its own beat, and a wander of a few decimetres.
	float rx = sin(t * 0.63 + ph * 2.3) * 0.05 * cu.a;
	float rz = sin(t * 0.51 + ph * 3.7) * 0.05 * cu.a;
	vec3 w = v;
	w.y += v.x * rz - v.z * rx;
	w.z += v.y * rx;
	w.x -= v.y * rz;
	w *= s;
	w.xz += vec2(sin(t * 0.041 + ph), sin(t * 0.033 + ph * 1.6)) * 0.3 * cu.a;
	w.y += (sin(t * 0.8 + ph) * 0.02 + sin(t * 0.47 + ph * 1.9) * 0.012) * cu.a;
	w.y -= (1.0 - p) * 0.6;  // cleaned: it sinks
	VERTEX = w;
	v_p = p;
}
void fragment() {
	// Going under, it takes the colour of the murk.
	ALBEDO = mix(COLOR.rgb, vec3(0.15, 0.14, 0.1), (1.0 - v_p) * 0.65);
	ROUGHNESS = 0.72;
	SPECULAR = 0.35;
}
"""

const LIFE_SHADER: String = """shader_type spatial;
render_mode cull_disabled, diffuse_lambert;
// [water] life: reeds, lily pads, flowers, rocks. INSTANCE_CUSTOM: r presence (0 .. 1 grown),
// g its beat, b range / 100 m, a sway (0: a pad or a rock, which open out from the centre).
// COLOR.a: wet gloss (a rock's top).
varying vec3 v_up;
varying float v_soft;
void vertex() {
	vec4 cu = INSTANCE_CUSTOM;
	float ph = cu.g * 6.2832;
	vec3 org = MODEL_MATRIX[3].xyz;
	float dist = length(org - INV_VIEW_MATRIX[3].xyz);
	float far_k = 1.0 - smoothstep(cu.b * 100.0 - 12.0, cu.b * 100.0, dist);
	float g = smoothstep(0.0, 1.0, clamp(cu.r, 0.0, 1.0)) * far_k;
	vec3 v = VERTEX;
	if (cu.a > 0.0) {
		// Stems rise from their foot; the tips lean with a slow breeze.
		v.xz *= smoothstep(0.0, 0.3, g);
		v.y *= g;
		float h = max(v.y, 0.0);
		float b1 = sin(TIME * 1.05 + ph + dot(org, vec3(0.13, 0.11, 0.17)));
		float b2 = sin(TIME * 1.7 + ph * 1.7);
		v.x += h * h * cu.a * (0.05 + 0.035 * b1);
		v.z += h * h * cu.a * 0.025 * b2;
	} else {
		v *= g;
	}
	VERTEX = v;
	v_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	v_soft = cu.a > 0.0 ? 0.5 : 0.0;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	NORMAL = normalize(mix(NORMAL, v_up, v_soft));  // thin blades: soft light, no dark backs
	ROUGHNESS = mix(0.85, 0.3, COLOR.a);
	SPECULAR = mix(0.3, 0.6, COLOR.a);
}
"""


func _build_kit() -> void:
	var junk_mat := ShaderMaterial.new()
	junk_mat.shader = Shader.new()
	junk_mat.shader.code = JUNK_SHADER
	var life_mat := ShaderMaterial.new()
	life_mat.shader = Shader.new()
	life_mat.shader.code = LIFE_SHADER
	var meshes: Array[Mesh] = [_drum_mesh(), _crate_mesh(), _bottles_mesh(), _foam_mesh(), _reed_mesh(), _pad_mesh(), _flower_mesh(), _rock_mesh()]
	_free.clear()
	_top.resize(KIND_COUNT)
	for k: int in KIND_COUNT:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = meshes[k]
		mm.instance_count = 64
		mm.visible_instance_count = 0
		# Pieces lie all over the ring (and robots' rings): a fixed box round the globe, no AABB upkeep.
		var big: float = terrain.R * 1.2
		mm.custom_aabb = AABB(Vector3.ONE * -big, Vector3.ONE * big * 2.0)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = ["Drums", "Crates", "Bottles", "Foam", "Reeds", "Pads", "Flowers", "Rocks"][k]
		mmi.multimesh = mm
		mmi.material_override = junk_mat if k <= FOAM else life_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visible = false  # until its first piece: a batch with no copies still costs its draws
		add_child(mmi)
		_views.append(mmi)
		_mm.append(mm)
		_free.append([])
		_top[k] = 0


## A triangle with a flat normal, wound for Godot's front face (clockwise seen from `out`).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, out: Vector3) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	var fn: Vector3 = n.normalized() if n.dot(out) > 0.0 else -n.normalized()
	var pts: Array = [[a, ca], [c, cc], [b, cb]] if n.dot(out) > 0.0 else [[a, ca], [b, cb], [c, cc]]
	for e: Array in pts:
		st.set_normal(fn)
		st.set_color(e[1])
		st.add_vertex(e[0])


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, out: Vector3) -> void:
	_tri(st, a, b, c, col, col, col, out)
	_tri(st, a, c, d, col, col, col, out)


## Half-sunk drum on its side (axis along x): 8 sides, two caps. 32 triangles.
static func _drum_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r: float = 0.28
	var hl: float = 0.42
	var n: int = 8
	for i: int in n:
		var a0: float = TAU * i / n
		var a1: float = TAU * (i + 1) / n
		var p0 := Vector3(0, cos(a0) * r, sin(a0) * r)
		var p1 := Vector3(0, cos(a1) * r, sin(a1) * r)
		var side := Color(0.86, 0.86, 0.84) if i % 2 == 0 else Color(0.78, 0.78, 0.76)
		_quad(st, p0 + Vector3(-hl, 0, 0), p1 + Vector3(-hl, 0, 0), p1 + Vector3(hl, 0, 0), p0 + Vector3(hl, 0, 0), side, (p0 + p1))
		var cap := Color(0.6, 0.58, 0.55)
		_tri(st, Vector3(hl, 0, 0), p0 + Vector3(hl, 0, 0), p1 + Vector3(hl, 0, 0), cap, cap, cap, Vector3.RIGHT)
		_tri(st, Vector3(-hl, 0, 0), p0 + Vector3(-hl, 0, 0), p1 + Vector3(-hl, 0, 0), cap, cap, cap, Vector3.LEFT)
	return st.commit()


## An open plastic crate: outer walls and floor, inner walls and floor, rim. 28 triangles.
static func _crate_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := Vector3(0.28, 0.15, 0.2)
	var w: float = 0.03
	var o := Color(0.9, 0.9, 0.88)
	var inn := Color(0.55, 0.55, 0.53)
	var cs: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	for k: int in 4:
		var c0: Vector2 = cs[k]
		var c1: Vector2 = cs[(k + 1) % 4]
		var mid := Vector3((c0.x + c1.x) * 0.5, 0, (c0.y + c1.y) * 0.5)
		var ob0 := Vector3(c0.x * h.x, -h.y, c0.y * h.z)
		var ob1 := Vector3(c1.x * h.x, -h.y, c1.y * h.z)
		var ot0 := Vector3(c0.x * h.x, h.y, c0.y * h.z)
		var ot1 := Vector3(c1.x * h.x, h.y, c1.y * h.z)
		_quad(st, ob0, ob1, ot1, ot0, o, mid)
		var ib0 := Vector3(c0.x * (h.x - w), -h.y + w, c0.y * (h.z - w))
		var ib1 := Vector3(c1.x * (h.x - w), -h.y + w, c1.y * (h.z - w))
		var it0 := Vector3(c0.x * (h.x - w), h.y, c0.y * (h.z - w))
		var it1 := Vector3(c1.x * (h.x - w), h.y, c1.y * (h.z - w))
		_quad(st, ib0, ib1, it1, it0, inn, -mid)
		_quad(st, ot0, ot1, it1, it0, o, Vector3.UP)
	_quad(st, Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z), o, Vector3.DOWN)
	var fy: float = -h.y + w
	_quad(st, Vector3(w - h.x, fy, w - h.z), Vector3(h.x - w, fy, w - h.z), Vector3(h.x - w, fy, h.z - w), Vector3(w - h.x, fy, h.z - w), inn.darkened(0.15), Vector3.UP)
	return st.commit()


## Two bottles and a can lying together. 5-sided bodies; 62 triangles.
static func _bottles_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [pos, yaw deg, radius, body length, neck length, colour]
	var parts: Array = [
		[Vector3(0.0, 0.0, 0.0), 10.0, 0.045, 0.2, 0.09, Color(0.42, 0.5, 0.4)],
		[Vector3(0.05, 0.0, 0.13), -25.0, 0.05, 0.19, 0.08, Color(0.62, 0.62, 0.56)],
		[Vector3(-0.14, 0.0, 0.05), 70.0, 0.04, 0.12, 0.0, Color(0.5, 0.33, 0.22)],
	]
	for pt: Array in parts:
		var b := Basis(Vector3.UP, deg_to_rad(float(pt[1])))
		var p0: Vector3 = pt[0]
		var r: float = pt[2]
		var bl: float = pt[3]
		var nl: float = pt[4]
		var col: Color = pt[5]
		var n: int = 5
		for i: int in n:
			var a0: float = TAU * i / n
			var a1: float = TAU * (i + 1) / n
			var q0 := Vector3(0, cos(a0), sin(a0))
			var q1 := Vector3(0, cos(a1), sin(a1))
			var x0: float = -bl * 0.5
			var x1: float = bl * 0.5
			_quad(st, p0 + b * (q0 * r + Vector3(x0, 0, 0)), p0 + b * (q1 * r + Vector3(x0, 0, 0)), p0 + b * (q1 * r + Vector3(x1, 0, 0)), p0 + b * (q0 * r + Vector3(x1, 0, 0)), col, b * (q0 + q1))
			if nl > 0.0:  # shoulder to a narrow neck
				var rn: float = r * 0.35
				_quad(st, p0 + b * (q0 * r + Vector3(x1, 0, 0)), p0 + b * (q1 * r + Vector3(x1, 0, 0)), p0 + b * (q1 * rn + Vector3(x1 + nl, 0, 0)), p0 + b * (q0 * rn + Vector3(x1 + nl, 0, 0)), col.lightened(0.08), b * (q0 + q1 + Vector3(0.6, 0, 0)))
		# Ends: a fan from one corner (3 triangles a pentagon).
		for e: int in (2 if nl <= 0.0 else 1):
			var ex: float = -bl * 0.5 if e == 0 else bl * 0.5
			var ec: Color = col.darkened(0.2) if e == 0 else col.lightened(0.1)
			var ring: Array[Vector3] = []
			for i: int in n:
				ring.append(p0 + b * (Vector3(0, cos(TAU * i / n), sin(TAU * i / n)) * r + Vector3(ex, 0, 0)))
			for i: int in range(1, n - 1):
				_tri(st, ring[0], ring[i], ring[i + 1], ec, ec, ec, b * (Vector3.LEFT if e == 0 else Vector3.RIGHT))
	return st.commit()


## A slick of dirty foam: a flat lumpy patch with three low clumps on it. 25 triangles.
static func _foam_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Color(0.66, 0.63, 0.53)
	var edge := Color(0.47, 0.45, 0.37)
	var n: int = 10
	var radii: Array[float] = [0.62, 0.5, 0.7, 0.45, 0.58, 0.66, 0.42, 0.55, 0.68, 0.5]
	for i: int in n:
		var a0: float = TAU * i / n
		var a1: float = TAU * (i + 1) / n
		var p0 := Vector3(cos(a0) * radii[i], 0.0, sin(a0) * radii[i] * 0.8)
		var p1 := Vector3(cos(a1) * radii[(i + 1) % n], 0.0, sin(a1) * radii[(i + 1) % n] * 0.8)
		_tri(st, Vector3(0, 0.01, 0), p0, p1, mid, edge, edge, Vector3.UP)
	var clumps: Array = [[Vector3(0.12, 0, -0.08), 0.16], [Vector3(-0.2, 0, 0.1), 0.12], [Vector3(0.05, 0, 0.22), 0.1]]
	for cl: Array in clumps:
		var c0: Vector3 = cl[0]
		var cr: float = cl[1]
		var top: Vector3 = c0 + Vector3(0, cr * 0.45, 0)
		for i: int in 5:
			var a0: float = TAU * i / 5.0
			var a1: float = TAU * (i + 1) / 5.0
			var p0: Vector3 = c0 + Vector3(cos(a0), 0.0, sin(a0)) * cr
			var p1: Vector3 = c0 + Vector3(cos(a1), 0.0, sin(a1)) * cr
			_tri(st, top, p0, p1, Color(0.74, 0.71, 0.61), mid, mid, (p0 + p1) * 0.5 - c0 + Vector3.UP * 0.3)
	return st.commit()


## Nine splayed leaves and a cattail. 39 triangles per stand (previously 56).
static func _reed_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5113
	# Green inner leaves stand tall, older leaves bow out over the mud.
	# Alpha sets the wet sheen. The feet are damp, the tips papery.
	var foot := Color(0.032, 0.052, 0.027, 0.42)
	for i: int in 9:
		var a: float = TAU * i / 9.0 + rng.randf() * 0.42
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3.UP.cross(out) * rng.randf_range(0.044, 0.066)
		var droop := rng.randf_range(0.74, 1.0) if i % 2 == 0 else rng.randf_range(0.0, 0.48)
		var age := rng.randf_range(0.0, 0.4) + 0.5 * droop
		var midc := Color(0.038, 0.17, 0.075, 0.18).lerp(Color(0.19, 0.24, 0.047, 0.14), age)
		var tip := Color(0.21, 0.41, 0.092, 0.09).lerp(Color(0.52, 0.34, 0.094, 0.04), age)
		var at := out * (0.05 + 0.12 * droop)
		var reach := rng.randf_range(0.14, 0.24) + 0.42 * droop
		var h := rng.randf_range(0.91, 1.11) - 0.32 * droop
		var m := at + out * (reach * 0.33) + Vector3.UP * (0.61 + 0.06 * droop)
		var t := at + out * reach + Vector3.UP * h + side * rng.randf_range(-1.5, 1.5)
		_tri(st, at - side, at + side, m + side * 0.77, foot, foot, midc, out)
		_tri(st, at - side, m + side * 0.77, m - side * 0.77, foot, midc, midc, out)
		_tri(st, m - side * 0.77, m + side * 0.77, t, midc, midc, tip, out)
	# Cross the stem so the seed head stays attached when seen edge-on from the bridge.
	var base := Vector3(0.097, 0.99, 0.125)
	var top := base + Vector3(0.022, 0.205, 0.024)
	var stem := Color(0.24, 0.29, 0.075, 0.12)
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var side := axis * 0.017
		_quad(st, -side, side, base + side, base - side, stem, axis.cross(Vector3.UP))
	var seed := Color(0.15, 0.05, 0.021, 0.04)
	var gold := Color(0.44, 0.22, 0.055, 0.04)
	var ring: Array[Vector3] = []
	for k: int in 3:
		ring.append(Vector3(cos(k * TAU / 3.0), 0.0, sin(k * TAU / 3.0)) * 0.035)
	for k: int in 3:
		var r0 := ring[k]
		var r1 := ring[(k + 1) % 3]
		_tri(st, base + r0, base + r1, top + r1, seed, seed, gold, r0 + r1)
		_tri(st, base + r0, top + r1, top + r0, seed, gold, gold, r0 + r1)
	_tri(st, base + ring[0], base + ring[1], base + ring[2], seed, seed, seed, Vector3.DOWN)
	_tri(st, top + ring[0], top + ring[1], top + ring[2], gold, gold, gold, Vector3.UP)
	return st.commit()


## A lily pad: a flat disc with its notch, the rim a touch raised. Unit radius. 13 triangles.
static func _pad_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ctr := Color(0.065, 0.13, 0.06)  # [water] at noon brighter ones read lime on the clear water
	var rimc := Color(0.11, 0.185, 0.075)
	var n: int = 13
	var notch: float = deg_to_rad(10.0)
	for i: int in n:
		var a0: float = notch + (TAU - 2.0 * notch) * i / n
		var a1: float = notch + (TAU - 2.0 * notch) * (i + 1) / n
		var r0: float = 1.0 - 0.04 * sin(i * 2.1)
		var r1: float = 1.0 - 0.04 * sin((i + 1) * 2.1)
		_tri(st, Vector3(0.0, 0.0, 0.0), Vector3(cos(a0) * r0, 0.025, sin(a0) * r0), Vector3(cos(a1) * r1, 0.025, sin(a1) * r1), ctr, rimc, rimc, Vector3.UP)
	return st.commit()


## A small pale water lily: two rings of cupped petals round a yellow heart. 14 triangles.
static func _flower_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var petal := Color(0.94, 0.9, 0.86)
	var base := Color(0.82, 0.78, 0.7)
	for ring: int in 2:
		var n: int = 6 if ring == 0 else 5
		var len_: float = 0.1 if ring == 0 else 0.07
		var lift: float = 0.035 if ring == 0 else 0.06
		for i: int in n:
			var a: float = TAU * i / n + ring * 0.6
			var dirv := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a)) * len_ * 0.32
			var b0: Vector3 = dirv * 0.012 + Vector3(0, 0.005 + ring * 0.01, 0)
			var tipv: Vector3 = dirv * len_ + Vector3(0, lift, 0)
			_tri(st, b0 - side * 0.3, b0 + side * 0.3, tipv, base, base, petal, Vector3.UP - dirv * 0.4)
	var heart := Color(0.92, 0.75, 0.3)
	for i: int in 3:
		var a: float = TAU * i / 3.0
		_tri(st, Vector3(0, 0.035, 0), Vector3(cos(a), 0, sin(a)) * 0.018 + Vector3(0, 0.02, 0), Vector3(cos(a + TAU / 3.0), 0, sin(a + TAU / 3.0)) * 0.018 + Vector3(0, 0.02, 0), heart, heart, heart, Vector3.UP)
	return st.commit()


## A rounded stone: dark sides, a lighter, glossy wet top (COLOR.a). Unit size, foot at y 0. 35 triangles.
static func _rock_mesh() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741
	var n: int = 7
	var low: Array[Vector3] = []
	var mid: Array[Vector3] = []
	var top: Array[Vector3] = []
	for i: int in n:
		var a: float = TAU * i / n + rng.randf_range(-0.15, 0.15)
		var d := Vector3(cos(a), 0, sin(a))
		low.append(d * rng.randf_range(0.85, 1.0))
		mid.append(d * rng.randf_range(0.78, 0.92) + Vector3(0, rng.randf_range(0.3, 0.4), 0))
		top.append(d * rng.randf_range(0.4, 0.52) + Vector3(0, rng.randf_range(0.58, 0.66), 0))
	var cap := Vector3(0.05, 0.72, -0.03)
	var dark := Color(0.12, 0.12, 0.11, 0.0)
	var damp := Color(0.17, 0.17, 0.15, 0.4)
	var wet := Color(0.3, 0.29, 0.26, 1.0)
	for i: int in n:
		var j: int = (i + 1) % n
		var out: Vector3 = (low[i] + low[j]) * 0.5
		_tri(st, low[i], low[j], mid[j], dark, dark, damp, out)
		_tri(st, low[i], mid[j], mid[i], dark, damp, damp, out)
		_tri(st, mid[i], mid[j], top[j], damp, damp, wet, out + Vector3.UP * 0.5)
		_tri(st, mid[i], top[j], top[i], damp, wet, wet, out + Vector3.UP * 0.5)
		_tri(st, top[i], top[j], cap, wet, wet, wet, Vector3.UP)
	return st.commit()
