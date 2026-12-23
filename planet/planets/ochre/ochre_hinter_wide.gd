class_name OchreHinterWide
extends RefCounted
## [ochre-land] Fills the empty stretches between Ochre's bases, after everything OchreHinter plans
## itself (roads, power lines, stops): so nothing of the old land moves, these only take what is free.
##   arches     on five of the roads the road runs under a span of rock
##   landmarks  every 90-140 m of road, now on one side, now on the other, something tall: a spire, a
##              butte, a headframe, a dragline, an ore bin, a spoil heap; never the same twice running
##   backdrop   further out, families of spires for the horizon (it is only 70 m away on a globe this
##              small: what is lower than a house is gone at 200 m)
##   verge      fallen stone, ledges, dead trees and clumps of dry scrub within a few steps of the road
##   the rest   thin over the whole planet, so a walk off the roads finds something too
## All from the planet seed on the planning thread; no nodes. Big things stand on a corner between
## three hexes, so none of the three is covered.

const LAMP_GAP_M: float = 3.8        # from the road's edge: the lamps (OchreLampLine.SIDE_M) and OH-3 pass
const DECK: Array[String] = ["spire_a", "headframe", "butte", "spire_b", "ore_bin", "spire_c", "spoil", "spire_b", "dragline", "spire_a", "butte", "spoil"]
const WORKS: Array[String] = ["headframe", "ore_bin", "dragline"]
const STEADY: Array[String] = ["spire_a", "spire_b", "spire_c", "butte"]  # rock whose height may vary
const ARCHES: int = 5
const FOSSILS: int = 3

var land: OchreHinter
var clump := FastNoiseLite.new()


static func plan(p_land: OchreHinter) -> void:
	var w := OchreHinterWide.new()
	w.land = p_land
	w.clump.seed = p_land.seed_value + 811
	w.clump.frequency = 1.0 / 34.0
	w._arches()
	w._fossils()
	for r: int in p_land.roads.size():
		w._landmarks(r)
	for r: int in p_land.roads.size():
		w._backdrop(r)
		w._verge(r)
	w._open()


func _h(salt: int, k: int) -> float:
	return land._hash01(salt, k)


## [point, along, side] of road `line` at point i.
func _at(line: PackedVector3Array, i: int) -> Array:
	var along: Vector3 = (line[i + 1] - line[i - 1]).normalized()
	return [line[i], along, line[i].cross(along).normalized()]


## `dir` moved to the nearest corner between three hexes.
func _corner(dir: Vector3) -> Vector3:
	var grid: SphereGrid = land.grid
	var c: int = grid.cell_at(dir)
	var best: Vector3 = dir
	var bd: float = -2.0
	for k: int in grid.nbr_count[c]:
		var t: Vector3 = (grid.tri_center[grid.cell_tri[c * SphereGrid.MAX_N + k]] as Vector3).normalized()
		if t.dot(dir) > bd:
			bd = t.dot(dir)
			best = t
	return best


## Places one big thing near `dir` if it fits, its front along `front`. Rock is stretched a little, so
## no two of a kind are quite alike. Returns the item or -1.
func _put(kind: String, dir: Vector3, front: Vector3, salt: int, tall: float = 1.0) -> int:
	dir = _corner(dir)
	var xf: Transform3D = land._frame(dir, front)
	if not land._fits(kind, xf, LAMP_GAP_M) or (kind in WORKS and not _level(kind, xf)):
		return -1
	var id: int = land._add_item(kind, xf, salt, true)
	if kind in STEADY:
		var s := Vector3(lerpf(0.84, 1.0, _h(salt, 201)), tall * lerpf(0.82, 1.18, _h(salt, 202)), lerpf(0.84, 1.0, _h(salt, 203)))
		land._xr[id] = Transform3D(land._xr[id].basis.scaled_local(s), land._xr[id].origin)
		land._xt[id] = Transform3D(land._xt[id].basis.scaled_local(s), land._xt[id].origin)
	return id


## Works need level ground: no more than a metre of fall under them.
func _level(kind: String, xf: Transform3D) -> bool:
	var half: Vector2 = OchreHinterProps.footprint(kind) * 0.5
	var lo: float = INF
	var hi: float = -INF
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2.ZERO]:
		var h: float = land.terrain.height((xf.origin + xf.basis.x * s.x * half.x + xf.basis.z * s.y * half.y).normalized())
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo < 1.0


# --- Along the roads ---------------------------------------------------------------------------

func _arches() -> void:
	var done: int = 0
	for r: int in land.roads.size():
		var line: PackedVector3Array = land.roads[r]
		if done >= ARCHES or line.size() < 200:
			continue
		var from: int = int(line.size() * lerpf(0.3, 0.6, _h(r, 210)))
		for k: int in 60:
			@warning_ignore("integer_division")
			var i: int = from + (k + 1) / 2 * (1 if k % 2 == 0 else -1) * 3
			if i < 40 or i > line.size() - 40:
				continue
			var p: Array = _at(line, i)
			if (line[i + 5] - line[i]).normalized().dot((line[i] - line[i - 5]).normalized()) < 0.985:
				continue  # not on a bend
			var salt: int = 1300000 + r
			var feet: Array[Transform3D] = []
			for sg: float in [-1.0, 1.0]:
				feet.append(land._frame(land._off(p[0], (p[2] as Vector3) * sg * OchreHinterRocks.ARCH_HALF_M), p[1]))
			if not land._fits("arch_foot", feet[0], 2.2) or not land._fits("arch_foot", feet[1], 2.2):
				continue
			if absf(feet[0].origin.length() - feet[1].origin.length()) > 1.0:
				continue
			for f: int in 2:
				land._add_item("arch_foot", feet[f], salt * 2 + f, true)
			var xf: Transform3D = land._frame(p[0], p[1])
			xf.origin = xf.origin.normalized() * minf(feet[0].origin.length(), feet[1].origin.length())
			land._add_item("arch", xf, salt)
			land._groups.append(["arch", p[0], p[1]])
			done += 1
			break


func _fossils() -> void:
	var done: int = 0
	for r: int in range(land.roads.size() - 1, -1, -1):
		var line: PackedVector3Array = land.roads[r]
		if done >= FOSSILS or line.size() < 120 or r % 2 == 0:
			continue
		for k: int in 40:
			var i: int = 30 + int(_h(r * 100 + k, 220) * (line.size() - 60))
			var p: Array = _at(line, i)
			var side: Vector3 = (p[2] as Vector3) * (1.0 if k % 2 == 0 else -1.0)
			var xf: Transform3D = land._frame(land._off(p[0], side * 12.5), (p[1] as Vector3).rotated(p[0], 0.25))
			if land._fits("fossil", xf, LAMP_GAP_M) and _level("fossil", xf):
				land._add_item("fossil", xf, 1310000 + r, true)
				land._groups.append(["fossil", xf.origin.normalized(), -side])
				done += 1
				break


func _landmarks(r: int) -> void:
	var line: PackedVector3Array = land.roads[r]
	var i: int = 16 + int(_h(r, 230) * 12.0)
	var card: int = int(_h(r, 231) * DECK.size())
	var last: String = ""
	var flip: float = 1.0 if _h(r, 232) < 0.5 else -1.0
	while i < line.size() - 8:
		var salt: int = 1400000 + r * 10000 + i
		var got: int = -1
		for k: int in 14:
			var kind: String = DECK[(card + k) % DECK.size()]
			if kind == last:
				continue
			var at: int = clampi(i + int((_h(salt + k, 233) - 0.5) * 16.0), 2, line.size() - 3)
			var p: Array = _at(line, at)
			var sg: float = flip if k % 3 < 2 else -flip
			var side: Vector3 = (p[2] as Vector3) * sg
			var works: bool = kind in WORKS
			var out: float = lerpf(17.0, 30.0, _h(salt + k, 234)) if works else lerpf(18.0, 46.0, _h(salt + k, 234))
			var front: Vector3 = (-side).rotated(p[0], (_h(salt + k, 235) - 0.5) * (1.1 if works else TAU))
			if kind == "dragline":  # its boom reaches along the road, not over it
				front = (p[1] as Vector3).rotated(p[0], (_h(salt + k, 235) - 0.5) * 0.7 - sg * 0.25)
			got = _put(kind, land._off(p[0], side * out), front, salt + k)
			if got >= 0:
				last = kind
				card = (card + k + 1) % DECK.size()
				land._groups.append([kind, land._xt[got].origin.normalized(), -side])
				if kind in WORKS:
					_yard(got, salt)
				elif kind != "spoil" and _h(salt, 236) < 0.55:
					_family(land._xt[got].origin.normalized(), salt + 40, 1)
				break
		flip = -flip
		i += int(lerpf(88.0, 138.0, _h(salt, 237)) / OchreHinter.SEG_M) if got >= 0 else 9


## A few things round a big work: what its crew left.
func _yard(id: int, salt: int) -> void:
	var xf: Transform3D = land._xt[id]
	var dir: Vector3 = xf.origin.normalized()
	var x: Vector3 = xf.basis.x.normalized()
	var z: Vector3 = xf.basis.z.normalized()
	var half: Vector2 = OchreHinterProps.footprint(land._kinds[land._kt[id]]) * 0.5
	var things: Array[String] = ["stores", "ore_cart", "boiler", "pipe_stack", "bucket", "stores"]
	var first: int = int(_h(salt, 240) * things.size())
	for k: int in 3:
		var kind: String = things[(first + k) % things.size()]
		var sg: float = 1.0 if k % 2 == 0 else -1.0
		var at: Vector3 = land._off(dir, x * sg * (half.x + 5.0 + 2.5 * _h(salt + k, 241)) + z * (_h(salt + k, 242) - 0.3) * half.y * 1.6)
		land._try(kind, land._frame(at, z.rotated(dir, (_h(salt + k, 243) - 0.5) * 1.4)), salt + 60 + k, LAMP_GAP_M)


## Rock keeps company: `n` or two more spires near one at `dir`.
func _family(dir: Vector3, salt: int, n: int, tall: float = 1.0) -> void:
	var f: Basis = SphereGrid.frame(dir)
	for k: int in n + int(_h(salt, 250) * 1.9):
		var a: float = (_h(salt + k, 251) + k * 0.4) * TAU
		var kind: String = STEADY[int(_h(salt + k, 252) * 3.99)]
		_put(kind, land._off(dir, (f.x * cos(a) + f.z * sin(a)) * lerpf(16.0, 27.0, _h(salt + k, 253))), f.x.rotated(dir, _h(salt + k, 254) * TAU), salt + 5 + k, tall * lerpf(0.6, 1.0, _h(salt + k, 255)))


## The horizon: families of rock 80-190 m out on both sides.
func _backdrop(r: int) -> void:
	var line: PackedVector3Array = land.roads[r]
	var i: int = 10
	while i < line.size() - 4:
		for sg: float in [-1.0, 1.0]:
			var salt: int = 1500000 + r * 10000 + i * 2 + (1 if sg > 0.0 else 0)
			if _h(salt, 260) < 0.2:
				continue
			var p: Array = _at(line, clampi(i + int(_h(salt, 261) * 16.0), 2, line.size() - 3))
			var out: float = lerpf(80.0, 190.0, _h(salt, 262))
			var dir: Vector3 = land._off(p[0], (p[2] as Vector3) * sg * out)
			var kind: String = ["spire_b", "spire_a", "butte", "spire_b", "butte"][int(_h(salt, 263) * 4.99)]
			var tall: float = lerpf(1.05, 1.4, _h(salt, 264))  # further off, so taller
			if _put(kind, dir, (p[1] as Vector3).rotated(p[0], _h(salt, 265) * TAU), salt, tall) >= 0 and _h(salt, 266) < 0.7:
				_family(dir, salt + 100, 1, tall)
		i += 34


## Within a few steps of the road: something every few metres, in clumps with bare ground between.
func _verge(r: int) -> void:
	var line: PackedVector3Array = land.roads[r]
	for i: int in range(3, line.size() - 3):
		var p: Array = _at(line, i)
		for sg: float in [-1.0, 1.0]:
			var salt: int = 1600000 + r * 20000 + i * 2 + (1 if sg > 0.0 else 0)
			var side: Vector3 = (p[2] as Vector3) * sg
			var thick: float = clump.get_noise_3dv((p[0] as Vector3) * land.terrain.R + side * 40.0)
			var roll: float = _h(salt, 270)
			if roll < 0.045:
				var kind: String = ["rocks_a", "rocks_b", "slabs", "dead_tree", "rocks_b", "dead_tree_b"][int(_h(salt, 271) * 5.99)]
				var dir: Vector3 = land._off(p[0], side * lerpf(9.0, 19.0, _h(salt, 272)))
				if land._try(kind, _sit(dir, _h(salt, 273) * TAU), salt, LAMP_GAP_M) >= 0:
					_skirt(dir, salt, 3)
			elif roll < 0.075:
				_loose("stones", land._off(p[0], side * lerpf(7.0, 15.0, _h(salt, 272))), salt)
			elif roll < 0.11 + maxf(thick, 0.0) * 0.55:
				var dir2: Vector3 = land._off(p[0], side * (4.6 + 11.0 * pow(_h(salt, 272), 1.4)))
				_loose("scrub_a" if _h(salt, 274) < 0.55 else "scrub_b", dir2, salt)
				if _h(salt, 275) < 0.6:
					_skirt(dir2, salt + 7, 2)


## Dry clumps close round a spot.
func _skirt(dir: Vector3, salt: int, n: int) -> void:
	var f: Basis = SphereGrid.frame(dir)
	for k: int in n:
		var a: float = _h(salt + k, 280) * TAU
		_loose("scrub_b" if k % 2 == 0 else "scrub_a", land._off(dir, (f.x * cos(a) + f.z * sin(a)) * lerpf(1.2, 3.6, _h(salt + k, 281))), salt + 11 * k + 1)


## A frame on the ground as it is drawn, turned `yaw`.
func _sit(dir: Vector3, yaw: float) -> Transform3D:
	var xf: Transform3D = land._frame(dir, SphereGrid.frame(dir).x.rotated(dir, yaw))
	xf.origin = land.mesh_ground(dir)
	return xf


## A thing one walks through: off the road, dry, and not inside anything solid.
func _loose(kind: String, dir: Vector3, salt: int) -> void:
	var c: int = land.grid.cell_at(dir)
	if land._is_shore(c) or land._pad_gap(dir) < 6.0:
		return
	var r: float = land.terrain.R
	var room: float = OchreHinter.ROAD_W * 0.5 + (3.0 if kind == "stones" else 0.7)
	var at: Vector3 = dir * r
	for o: int in land.grid.cells_around(c, 1):
		for q: Vector3 in land._pts_by_cell.get(o, PackedVector3Array()):
			if (q * r).distance_to(at) < room:
				return
		for id: int in land._solid_by_cell.get(o, PackedInt32Array()):
			var t: Transform3D = land._xt[id]
			var half: Vector2 = land._size(id) * 0.5
			var w: Vector3 = at - t.origin
			if absf(w.dot(t.basis.x.normalized())) < half.x and absf(w.dot(t.basis.z.normalized())) < half.y:
				return
	land._add_item(kind, _sit(dir, _h(salt, 290) * TAU), salt)


# --- Off the roads -----------------------------------------------------------------------------

## An even spiral over the globe, a point every 230 m: rock alone or in company, a little scrub.
func _open() -> void:
	var n: int = int(4.0 * PI * land.terrain.R * land.terrain.R / (230.0 * 230.0))
	var golden: float = PI * (3.0 - sqrt(5.0))
	for i: int in n:
		var y: float = 1.0 - 2.0 * (i + 0.5) / n
		var rad: float = sqrt(1.0 - y * y)
		var salt: int = 1900000 + i * 20
		var dir := Vector3(cos(golden * i + 1.0) * rad, y, sin(golden * i + 1.0) * rad)
		var f: Basis = SphereGrid.frame(dir)
		dir = land._off(dir, f.x * (_h(salt, 1) - 0.5) * 130.0 + f.z * (_h(salt, 2) - 0.5) * 130.0)
		var roll: float = _h(salt, 3)
		if roll < 0.5:
			if _put(STEADY[int(_h(salt, 4) * 3.99)], dir, f.x.rotated(dir, _h(salt, 5) * TAU), salt, 1.1) >= 0 and roll < 0.3:
				_family(dir, salt + 10, 1, 1.0)
		elif roll < 0.8:
			if land._try(["rocks_a", "slabs", "dead_tree", "rocks_b"][int(_h(salt, 4) * 3.99)], _sit(dir, _h(salt, 5) * TAU), salt, LAMP_GAP_M) >= 0:
				_skirt(dir, salt, 3)
