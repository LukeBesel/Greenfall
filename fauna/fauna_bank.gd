class_name FaunaBank
extends RefCounted
## [wildlife] How far the drawn shore lies under SphereTerrain.ground(). The ground chunks slope down to
## the lake bed near water (SphereChunkJob._vertex), and the height field does not know it, so an animal
## stood on that height hung up to a hand's width over the beach. One per field, on the field's meta.
## It asks the chunk job's own wetness at the corners of the near chunks' triangles, with the same noise as
## SphereStreamer.setup, and goes straight between them as the drawn ground does.

const WATER: int = 5
const WADE: float = 0.03  # a walker goes no deeper than this under the water

var _job := SphereChunkJob.new()
var _drops: Dictionary = {}  # cell -> how far each of its corners is let down: centre, spokes, corners, edges; empty inland (the water never moves)

var _dry: Dictionary = {}  # small cube of directions -> true when the cell there and all round it are inland
var _cubes: float = 0.0  # how many of those cubes lie along the globe's radius


static func of(field: SphereField) -> FaunaBank:
	if not field.has_meta("fauna_bank"):
		var b := FaunaBank.new()
		b.setup(field)
		field.set_meta("fauna_bank", b)
	return field.get_meta("fauna_bank") as FaunaBank


func setup(field: SphereField) -> void:
	var g: SphereGrid = field.grid
	var c0: int = mini(12, g.cell_count() - 1)
	_job.grid = g
	_job.terrain = field.terrain
	_job.state = field.cells.state
	_job._cell_ang = g.centers[c0].angle_to(g.tri_center[g.cell_tri[c0 * SphereGrid.MAX_N]])
	_cubes = 2.5 / _job._cell_ang  # a cube's far corners are nearer together than a cell and its neighbour
	var nz := FastNoiseLite.new()
	nz.seed = field.terrain.seed_value + 300
	nz.frequency = 1.0 / 26.0
	_job.warp = [nz]


## No water in this cell or beside it: the land there is dry and has no slope down to a lake.
func inland(c: int) -> bool:
	if c < 0:
		return false
	if not _drops.has(c):
		_drops[c] = _corners(c)
	return (_drops[c] as PackedFloat32Array).is_empty()


## Metres the drawn ground lies under terrain.ground(d) (0 away from water).
func dip(d: Vector3) -> float:
	var cube := Vector3i((d * _cubes).round())  # most ground is far from water, and to find the cell takes longest
	if _dry.get(cube, false):
		return 0.0
	var g: SphereGrid = _job.grid
	var c: int = g.cell_at(d)
	if not _dry.has(cube):
		_dry[cube] = inland(c) and Array(g.neighbors(c)).all(inland)
	if inland(c):
		return 0.0
	var low: PackedFloat32Array = _drops[c]
	var n: int = g.nbr_count[c]
	var mid: Vector3 = g.centers[c]
	var p: Vector3 = d / d.dot(mid) - mid
	for i: int in n:
		var j: int = (i + 1) % n
		var a: Vector3 = _corner(c, i) - mid
		var b: Vector3 = _corner(c, j) - mid
		var full: float = a.cross(b).dot(mid)
		var wi: float = p.cross(b).dot(mid) / full
		var wj: float = a.cross(p).dot(mid) / full
		if wi < -0.0001 or wj < -0.0001:
			continue  # in another sixth of the hex
		var w0: float = 1.0 - wi - wj
		var si: float = low[1 + i]
		var sj: float = low[1 + j]
		var e: float = low[1 + n + n + i]
		var out: float
		if w0 > 0.5:
			out = (2.0 * w0 - 1.0) * low[0] + 2.0 * wi * si + 2.0 * wj * sj
		elif wi > 0.5:
			out = (2.0 * wi - 1.0) * low[1 + n + i] + 2.0 * w0 * si + 2.0 * wj * e
		elif wj > 0.5:
			out = (2.0 * wj - 1.0) * low[1 + n + j] + 2.0 * w0 * sj + 2.0 * wi * e
		else:
			out = (1.0 - 2.0 * wj) * si + (1.0 - 2.0 * wi) * sj + (1.0 - 2.0 * w0) * e
		return clampf(out, 0.0, SphereWater.BELOW_LAND + WADE)
	return 0.0


func _corner(c: int, i: int) -> Vector3:
	var g: SphereGrid = _job.grid
	var t: Vector3 = g.tri_center[g.cell_tri[c * SphereGrid.MAX_N + i]]
	return t / t.dot(g.centers[c])


func _corners(c: int) -> PackedFloat32Array:
	var g: SphereGrid = _job.grid
	var out := PackedFloat32Array()
	var near: bool = _job.state[c] == WATER
	for k: int in g.neighbors(c):
		near = near or _job.state[k] == WATER
	if not near:
		return out
	var n: int = g.nbr_count[c]
	out.resize(1 + n * 3)
	out[0] = _drop(g.centers[c], c)
	for i: int in n:
		var at: Vector3 = g.tri_center[g.cell_tri[c * SphereGrid.MAX_N + i]]
		var next: Vector3 = g.tri_center[g.cell_tri[c * SphereGrid.MAX_N + (i + 1) % n]]
		out[1 + i] = _drop((g.centers[c] + at).normalized(), c)
		out[1 + n + i] = _drop(at, c)
		out[1 + n + n + i] = _drop((at + next).normalized(), c)
	return out


func _drop(d: Vector3, c: int) -> float:
	return _job.terrain.water_drop * smoothstep(0.55, 0.85, _job._wetness(d, _job.grid.walk(d, c)))
