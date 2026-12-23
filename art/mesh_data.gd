class_name MeshData
extends RefCounted
## Mesh surfaces on the processor's side, for code that merges or measures meshes during a build
## (BuildBudget). Mesh.surface_get_arrays() reads back from the graphics chip: the main thread
## hands over what it queued and waits for the chip, 1 to 4 ms each time, and the town, the yard
## and the animals did that thousands of times (over 4 s of a load on an M5).
##   MeshData.arrays(mesh, s)      in place of mesh.surface_get_arrays(s)
##   st.append_from(MeshData.source(mesh), s, xf)   SurfaceTool reads the mesh too
##   MeshData.of(arrays)           a mesh that is only ever merged: it never goes to the chip
## In play only the simple shapes' models are kept, a rounded box carries its own arrays (made), and
## a merged mesh does till the end of the frame (briefly). BuildBudget.end() lets go of everything
## else. Only for meshes that do not change once they are made.

const MADE := &"made_from"  # on a mesh made in play: its surface's arrays

static var _kept: Dictionary = {}     # Mesh -> Array of its surfaces' arrays (null: not read yet)
static var _sources: Dictionary = {}  # Mesh -> Source
static var _shapes: Dictionary = {}   # simple shape -> its arrays
static var _brief: Array[Mesh] = []   # made in this frame: they carry their arrays till it ends


## The caller's own copy.
static func arrays(mesh: Mesh, s: int) -> Array:
	return _shared(mesh, s).duplicate(true)


## The kept arrays themselves: read only.
static func _shared(mesh: Mesh, s: int) -> Array:
	if mesh is Source:
		return (mesh as Source)._surface_get_arrays(s)
	if BuildBudget.current == null:
		# In play too: a robot out of the Bot Bay is merged from dozens of small shapes, and each one
		# read back made its frame half a millisecond longer (get_mesh_arrays() reads back as well).
		if mesh is PrimitiveMesh and _main():
			var known: Array = _shape(mesh)
			if not known.is_empty():
				return known
		return mesh.surface_get_arrays(s)
	if not _main():  # a worker task: AssetLib has copies for those
		return mesh.surface_get_arrays(s)
	if mesh is PrimitiveMesh:
		var own: Array = _shape(mesh)
		if not own.is_empty():
			return own
	var copies: Variant = AssetLib._surf.get(mesh.get_rid().get_id())
	if copies != null and s < (copies as Array).size():
		return copies[s][0]
	var list: Array = _kept.get(mesh, [])
	if s >= list.size():
		list.resize(mesh.get_surface_count())
		_kept[mesh] = list
	if list[s] == null:
		list[s] = mesh.surface_get_arrays(s)
	return list[s]


## A mesh just made from these arrays (one Array per surface), for whoever reads it next.
static func note(mesh: Mesh, surfaces: Array) -> void:
	if BuildBudget.current != null and _main():
		_kept[mesh] = surfaces


## A mesh ProcMesh makes in play (a robot, a machine) carries its arrays itself, for the next merge.
## `box`: a rounded box. The robots hold theirs for the whole game, so one first made during a build is
## merged again in play: it is marked (no arrays yet), and plain() fills it in then.
static func made(mesh: Mesh, surface: Array, box: bool = false) -> void:
	if BuildBudget.current == null:
		mesh.set_meta(MADE, surface)
	elif box:
		mesh.set_meta(MADE, [])


## Like arrays(), for who needs only points, normals, colours and indices: what made() left has no
## tangents, which a mesh read back does.
static func plain(mesh: Mesh, s: int) -> Array:
	if s == 0 and mesh.has_meta(MADE):
		var own: Array = mesh.get_meta(MADE)
		if own.is_empty() and BuildBudget.current == null and _main():
			own = mesh.surface_get_arrays(0)  # once: most boxes of a build are never merged in play
			mesh.set_meta(MADE, own)
		if not own.is_empty():
			return own.duplicate()
	return arrays(mesh, s)


static func _main() -> bool:
	return OS.get_thread_caller_id() == OS.get_main_thread_id()


## How many surfaces, without making the engine build a box or a cylinder for the chip.
static func count(mesh: Mesh) -> int:
	return 1 if mesh is PrimitiveMesh else mesh.get_surface_count()


## A box or a cylinder worked out from one of size 1 (each kind is read once), other simple shapes
## once per set of measures. Empty: not a shape known here.
static func _shape(mesh: PrimitiveMesh) -> Array:
	if mesh.flip_faces or mesh.add_uv2 or mesh.custom_aabb != AABB():
		return []
	var box := mesh as BoxMesh
	if box:
		if box.subdivide_width + box.subdivide_height + box.subdivide_depth > 0:
			return []
		var out: Array = _model("box", func() -> Mesh: return BoxMesh.new()).duplicate()
		var pts: PackedVector3Array = out[Mesh.ARRAY_VERTEX].duplicate()
		for i: int in pts.size():
			pts[i] *= box.size
		out[Mesh.ARRAY_VERTEX] = pts
		return out
	var cyl := mesh as CylinderMesh
	if cyl:
		return _cylinder(cyl)
	var ball := mesh as SphereMesh
	if ball:
		return _model("ball %s %s %d %d %s" % [var_to_str(ball.radius), var_to_str(ball.height), ball.radial_segments, ball.rings, ball.is_hemisphere], func() -> Mesh: return mesh)
	var ring := mesh as TorusMesh
	if ring:
		return _model("ring %s %s %d %d" % [var_to_str(ring.inner_radius), var_to_str(ring.outer_radius), ring.rings, ring.ring_segments], func() -> Mesh: return mesh)
	return []


static func _model(key: String, make: Callable) -> Array:
	if not _shapes.has(key):
		_shapes[key] = (make.call() as Mesh).surface_get_arrays(0)
	return _shapes[key]


## CylinderMesh's own rule: rings of the side from the top down, then the top cap, then the bottom.
static func _cylinder(cyl: CylinderMesh) -> Array:
	var top: bool = cyl.cap_top and cyl.top_radius > 0.0
	var bottom: bool = cyl.cap_bottom and cyl.bottom_radius > 0.0
	var out: Array = _model("cylinder %d %d %s %s" % [cyl.radial_segments, cyl.rings, top, bottom], func() -> Mesh:
		var one := CylinderMesh.new()
		one.top_radius = 1.0
		one.bottom_radius = 1.0
		one.height = 1.0
		one.radial_segments = cyl.radial_segments
		one.rings = cyl.rings
		one.cap_top = top
		one.cap_bottom = bottom
		return one).duplicate()
	var pts: PackedVector3Array = out[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = out[Mesh.ARRAY_NORMAL].duplicate()
	var row: int = cyl.radial_segments + 1
	var side: int = row * (cyl.rings + 2)
	var caps: int = side + (row + 1 if top else 0)
	var lean: float = (cyl.bottom_radius - cyl.top_radius) / cyl.height
	for i: int in pts.size():
		var r: float = cyl.bottom_radius
		if i < side:
			@warning_ignore("integer_division")
			r = lerpf(cyl.top_radius, cyl.bottom_radius, float(i / row) / (cyl.rings + 1))
			if lean != 0.0:
				normals[i] = Vector3(pts[i].x, lean, pts[i].z).normalized()
		elif i < caps:
			r = cyl.top_radius
		pts[i] = Vector3(pts[i].x * r, pts[i].y * cyl.height, pts[i].z * r)
	out[Mesh.ARRAY_VERTEX] = pts
	out[Mesh.ARRAY_NORMAL] = normals
	return out


static func source(mesh: Mesh) -> Mesh:
	if BuildBudget.current == null or mesh is Source:
		return mesh
	if not _sources.has(mesh):
		var src := Source.new()
		src.mesh = mesh
		_sources[mesh] = src
	return _sources[mesh]


static func of(surface: Array) -> Mesh:
	var src := Source.new()
	src.own = surface
	return src


static func clear() -> void:
	_kept.clear()
	_sources.clear()
	_shapes.clear()


## As made(), but only till the end of the frame. A merged mesh is as a rule read once more, by the
## robot's far stand-in (RobotFarProxy.build) right after; kept for good, each would be held twice.
static func briefly(mesh: Mesh, surface: Array) -> void:
	if BuildBudget.current != null or not _main():
		return
	mesh.set_meta(MADE, surface)
	if _brief.is_empty():
		_let_go.call_deferred()
	_brief.append(mesh)


static func _let_go() -> void:
	for mesh: Mesh in _brief:
		mesh.remove_meta(MADE)
	_brief.clear()


## Stands in for a mesh where only its arrays are read.
class Source:
	extends Mesh
	var mesh: Mesh
	var own: Array

	func _get_surface_count() -> int:
		return MeshData.count(mesh) if mesh else 1

	func _surface_get_primitive_type(_index: int) -> int:
		return Mesh.PRIMITIVE_TRIANGLES

	func _surface_get_material(index: int) -> Material:
		return mesh.surface_get_material(index) if mesh else null

	func _surface_get_arrays(index: int) -> Array:
		return MeshData._shared(mesh, index) if mesh else own
