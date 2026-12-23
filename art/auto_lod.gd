class_name AutoLod
extends RefCounted
## Simpler versions for far away, for meshes the game builds in code. Files get theirs from the
## importer; a street's furniture, a lot's slabs or a ruin had none, so all their bevels were drawn
## a few pixels tall from across the town. The engine picks a version by how far its outline strays
## on screen (Viewport.mesh_lod_threshold: 2 pixels on Low, 1 on High), so nothing changes up close.
##
## later(mesh) right after the mesh is made: the versions are worked out on a worker thread and put
## into the same mesh a little later, a few a frame. Whoever holds the mesh keeps it, with its
## materials. Not for a mesh that is changed again afterwards, bends, or meets its neighbour edge to
## edge (terrain): the simpler edges would gap.

const LEAST: int = 600           # triangles of a surface worth a simpler version
const MERGE_DEG: float = 60.0
const SPLIT_DEG: float = 25.0
const BUDGET_US: int = 1500       # a frame, and at least one mesh
const CUSTOM_BITS: int = 0xFFF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT  # how the custom channels are packed

static var always: bool = false  # tests: also without a picture

static var _todo: Array[Job] = []
static var _pumping: bool = false


class Job:
	var mesh: WeakRef
	var surfaces: Array[Dictionary] = []  # {arrays, flags}
	var task: int = -1


## `surfaces`: the arrays each surface was made from (reading them back from the graphics card stalls).
## `coarse`: how far, in metres, the outline may stray even up close (a shadow's own mesh).
static func later(mesh: ArrayMesh, surfaces: Array, coarse: float = 0.0) -> void:
	if mesh == null or surfaces.size() != mesh.get_surface_count() or not _wanted(surfaces):
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or OS.get_thread_caller_id() != OS.get_main_thread_id():
		return
	var job := Job.new()
	job.mesh = weakref(mesh)
	for i: int in surfaces.size():
		job.surfaces.append({"arrays": surfaces[i], "flags": mesh.surface_get_format(i) & CUSTOM_BITS, "lods": {}, "changed": false})
	job.task = WorkerThreadPool.add_task(_work.bind(job.surfaces, coarse), false, "far versions")
	_todo.append(job)
	if not _pumping:
		_pumping = true
		tree.process_frame.connect(pump)


static func _wanted(surfaces: Array) -> bool:
	if (DisplayServer.get_name() == "headless" and not always) or DevHooks.has("no-auto-lod"):
		return false
	for a: Array in surfaces:
		if triangles(a) >= LEAST:
			return true
	return false


static func triangles(a: Array) -> int:
	if a.size() <= Mesh.ARRAY_INDEX:
		return 0
	@warning_ignore("integer_division")
	return ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3


## On a worker thread.
static func _work(surfaces: Array[Dictionary], coarse: float) -> void:
	for s: Dictionary in surfaces:
		if triangles(s.arrays) < LEAST:
			continue
		if s.arrays[Mesh.ARRAY_INDEX] == null:  # loose triangles: the simplifier needs shared corners
			var st := SurfaceTool.new()
			st.create_from_arrays(s.arrays)
			st.index()
			s.arrays = st.commit_to_arrays()
		s.lods = lods(s.arrays)
		for edge: float in (s.lods as Dictionary).keys():
			if edge <= coarse:
				s.arrays = (s.arrays as Array).duplicate()
				s.arrays[Mesh.ARRAY_INDEX] = s.lods[edge]
				s.lods.erase(edge)
				s.changed = true


## Edge length -> indices, as ArrayMesh.add_surface_from_arrays() takes them.
static func lods(arrays: Array) -> Dictionary:
	var shape: Array = []
	shape.resize(Mesh.ARRAY_MAX)
	for i: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
		shape[i] = arrays[i]
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, shape)
	im.generate_lods(MERGE_DEG, SPLIT_DEG, [])
	var out: Dictionary = {}
	for i: int in im.get_surface_lod_count(0):
		out[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	return out


## Every frame while there is work: puts in what is ready.
static func pump() -> void:
	var t0: int = Time.get_ticks_usec()
	var i: int = 0
	while i < _todo.size() and Time.get_ticks_usec() - t0 < BUDGET_US:
		var job: Job = _todo[i]
		if not WorkerThreadPool.is_task_completed(job.task):
			i += 1
			continue
		_todo.remove_at(i)
		WorkerThreadPool.wait_for_task_completion(job.task)
		_put(job)
	if _todo.is_empty() and _pumping:
		_pumping = false
		(Engine.get_main_loop() as SceneTree).process_frame.disconnect(pump)


## Tests and tools: all of it now.
static func finish() -> void:
	for job: Job in _todo:
		WorkerThreadPool.wait_for_task_completion(job.task)
		_put(job)
	_todo.clear()


## The same surfaces again, now with their simpler versions. No signal meanwhile: a MeshInstance3D
## would see a mesh of one surface and forget the materials it holds for the others.
static func _put(job: Job) -> void:
	var mesh := job.mesh.get_ref() as ArrayMesh
	if mesh == null or mesh.get_surface_count() != job.surfaces.size():
		return
	var any: bool = false
	for s: Dictionary in job.surfaces:
		any = any or s.changed or not (s.lods as Dictionary).is_empty()
	if not any:
		return
	var names: Array[String] = []
	var mats: Array[Material] = []
	for i: int in job.surfaces.size():
		names.append(mesh.surface_get_name(i))
		mats.append(mesh.surface_get_material(i))
	var quiet: bool = mesh.is_blocking_signals()
	mesh.set_block_signals(true)
	mesh.clear_surfaces()
	for i: int in job.surfaces.size():
		var s: Dictionary = job.surfaces[i]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s.arrays, [], s.lods, s.flags)
		mesh.surface_set_name(i, names[i])
		mesh.surface_set_material(i, mats[i])
	mesh.set_block_signals(quiet)
