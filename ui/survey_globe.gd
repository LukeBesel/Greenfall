class_name SurveyGlobe
extends RefCounted
## The survey map's globe: one flat polygon for each big hex of the far shell. The shape never
## changes, so it is worked out once, on a worker before the map is first opened; after that
## only the big hexes whose shares changed since the last look are coloured again.

const LIFT: float = 1.004

var _coarse: SphereGrid
var _verts := PackedVector3Array()
var _cols := PackedColorArray()
var _first := PackedInt32Array()  # each big hex's first vertex, and one past the last
var _seen := PackedInt32Array()   # each big hex's shares as drawn (the image's four bytes)
var _palette: Array[Color] = []
var _mesh: ArrayMesh
var _task: int = -1


func _init(coarse: SphereGrid) -> void:
	_coarse = coarse


## Starts the work on a worker. mesh() waits for it if the map is opened first.
func prepare(snap: Image) -> void:
	if _task < 0 and _first.is_empty():
		_task = WorkerThreadPool.add_task(_paint.bind(snap), false, "survey globe")


## Call before letting go of this: a worker may still be busy.
func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## The globe coloured from a snapshot of the shell's shares; the same mesh again if nothing changed.
func mesh(snap: Image) -> ArrayMesh:
	finish()
	if not _paint(snap) and _mesh != null:
		return _mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _verts
	arrays[Mesh.ARRAY_COLOR] = _cols
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh


func _shape() -> void:
	var n: int = _coarse.cell_count()
	_verts.resize(n * 18)
	_first.resize(n + 1)
	var o: int = 0
	for c: int in n:
		_first[c] = o
		var ctr: Vector3 = _coarse.centers[c] * LIFT
		var cs: PackedVector3Array = _coarse.corners(c)
		var k: int = cs.size()
		for j: int in k:
			_verts[o] = ctr
			_verts[o + 1] = cs[(j + 1) % k] * LIFT
			_verts[o + 2] = cs[j] * LIFT
			o += 3
	_first[n] = o
	_verts.resize(o)
	_cols.resize(o)


## Colours the big hexes that changed. True if any did.
func _paint(snap: Image) -> bool:
	var fresh: bool = _first.is_empty()
	if fresh:
		_shape()
	# The four pure colours stand for the palette (the colour-blind setting changes it).
	var palette: Array[Color] = []
	for pure: Color in [Color(1, 0, 0, 0), Color(0, 1, 0, 0), Color(0, 0, 1, 0), Color(0, 0, 0, 1)]:
		palette.append(SphereMapMesh.survey_color(pure))
	var all: bool = fresh or palette != _palette
	_palette = palette
	var px: PackedInt32Array = snap.get_data().to_int32_array()
	var known: Dictionary[int, Color] = {}  # most big hexes share a few values
	var changed: bool = false
	for c: int in _coarse.cell_count():
		var v: int = px[c]
		if not all and v == _seen[c]:
			continue
		changed = true
		if not known.has(v):
			known[v] = SphereMapMesh.survey_color(SphereMapMesh.shares(snap, c)).srgb_to_linear()
		var col: Color = known[v]
		var edge := Color(col.r * 0.75, col.g * 0.75, col.b * 0.75, col.a)
		for o: int in range(_first[c], _first[c + 1], 3):
			_cols[o] = col
			_cols[o + 1] = edge
			_cols[o + 2] = edge
	_seen = px
	return changed
