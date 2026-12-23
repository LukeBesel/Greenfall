class_name SurveyGlobe
extends RefCounted
## The survey map's globe: one flat polygon for each big hex of the far shell. The shape never
## changes, so the mesh is made once, on a worker before the map is first opened; after that only the
## big hexes whose shares changed since the last look are coloured again, in the same mesh.

const LIFT: float = 1.004

var _coarse: SphereGrid
var _verts := PackedVector3Array()
var _cols := PackedColorArray()   # for making the mesh, then empty
var _stored := PackedInt32Array() # the same colours as the mesh keeps them: four bytes for each vertex
var _first := PackedInt32Array()  # each big hex's first vertex, and one past the last
var _seen := PackedInt32Array()   # each big hex's shares as drawn (the image's four bytes)
var _palette: Array[Color] = []
var _mesh: ArrayMesh
var _task: int = -1


func _init(coarse: SphereGrid) -> void:
	_coarse = coarse


## Starts the work on a worker. mesh() waits for it if the map is opened first.
func prepare(snap: Image) -> void:
	if _task < 0 and _mesh == null:
		_task = WorkerThreadPool.add_task(_make.bind(snap), false, "survey globe")


## Call before letting go of this: a worker may still be busy.
func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## The globe coloured from a snapshot of the shell's shares: always the same mesh. A new one sent the
## whole shape to the graphics card again, 30 to 70 ms on a laptop each time a hex had changed.
func mesh(snap: Image) -> ArrayMesh:
	finish()
	if _mesh == null:
		_make(snap)
	elif _paint(snap):
		_mesh.surface_update_attribute_region(0, 0, colour_bytes())
	return _mesh


## What the mesh's colours are now, as the engine stores them.
func colour_bytes() -> PackedByteArray:
	return _stored.to_byte_array()


func _make(snap: Image) -> void:
	_shape()
	_paint(snap)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _verts
	arrays[Mesh.ARRAY_COLOR] = _cols
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh = made
	_verts.clear()
	_cols.clear()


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
	_stored.resize(o)


## Colours the big hexes that changed. True if any did.
func _paint(snap: Image) -> bool:
	var fresh: bool = _seen.is_empty()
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
		var col4: int = _four_bytes(col)
		var edge4: int = _four_bytes(edge)
		for o: int in range(_first[c], _first[c + 1], 3):
			_stored[o] = col4
			_stored[o + 1] = edge4
			_stored[o + 2] = edge4
			if _mesh == null:
				_cols[o] = col
				_cols[o + 1] = edge
				_cols[o + 2] = edge
	_seen = px
	return changed


## A vertex colour as the engine stores it: red first, and cut off, not rounded (rendering_server.cpp).
static func _four_bytes(c: Color) -> int:
	return int(clampf(c.r * 255.0, 0.0, 255.0)) | int(clampf(c.g * 255.0, 0.0, 255.0)) << 8 \
			| int(clampf(c.b * 255.0, 0.0, 255.0)) << 16 | int(clampf(c.a * 255.0, 0.0, 255.0)) << 24
