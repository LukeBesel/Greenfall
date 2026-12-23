class_name LowMerge
extends Node3D
## Low only: many small batches that share a few materials, drawn as one mesh a material. A town's
## facades are 70 batches of 23 materials, and every batch and surface was a draw call of its own.
## Same triangles and materials in the same places, so it looks the same. The batches stay, hidden,
## for the other presets and as the truth when a block is repaired (refresh()).

const META: StringName = &"inst_xf"  # where a batch keeps its places on the processor's side

## Above 0: a mesh for each square of this many metres, for small things all over a town. A square out
## of view or far off is then not drawn, or drawn simpler, at the price of a few more draw calls.
## Not for batches whose places change (refresh()).
var cell_m: float = 0.0

var _parts: Array[Dictionary] = []    # {node, arrays, mat, shadow, far, margin}
var _nodes: Array[GeometryInstance3D] = []
var _made: Array[MeshInstance3D] = []
var _task: int = -1
var _again: bool = false
var _ready_groups: Array = []


static func wanted() -> bool:
	return Settings.quality == Settings.Quality.LOW


## Call while the town is being built (the meshes are still at hand then). `g` must not move.
func add(g: GeometryInstance3D) -> void:
	var batch := g as MultiMeshInstance3D
	var mesh: Mesh = batch.multimesh.mesh if batch else (g as MeshInstance3D).mesh
	if mesh == null or (batch and not g.has_meta(META)):
		return
	_nodes.append(g)
	for s: int in MeshData.count(mesh):
		var mat: Material = g.material_override if g.material_override else mesh.surface_get_material(s)
		_parts.append({"node": g, "arrays": MeshData.arrays(mesh, s), "mat": mat,
			"shadow": g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			"far": g.visibility_range_end, "margin": g.visibility_range_end_margin})


## The first time, behind the loading screen.
func build() -> void:
	if not _parts.is_empty():
		_show(_merge(_jobs()))
		Settings.changed.connect(_switch)
		_switch()


## The places changed (a block was repaired): made again on a worker, shown when it is done.
func refresh() -> void:
	if _parts.is_empty():
		return
	if _task >= 0:
		_again = true
		return
	var jobs: Array = _jobs()
	_task = WorkerThreadPool.add_task(func() -> void: _ready_groups = _merge(jobs), false, "town merge")
	set_process(true)


func _ready() -> void:
	set_process(_task >= 0)


func _process(_delta: float) -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	set_process(false)
	_show(_ready_groups)
	_ready_groups = []
	_switch()
	if _again:
		_again = false
		refresh()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _jobs() -> Array:
	var groups: Dictionary = {}
	for p: Dictionary in _parts:
		var g: GeometryInstance3D = p.node
		var squares: Dictionary = {}
		for at: Transform3D in (g.get_meta(META) as Array if g is MultiMeshInstance3D else [Transform3D.IDENTITY]):
			var spot: Vector3 = (g.transform * at).origin / cell_m if cell_m > 0.0 else Vector3.ZERO
			(squares.get_or_add(Vector2i(floori(spot.x), floori(spot.z)), []) as Array).append(at)
		if squares.is_empty():
			squares[Vector2i.ZERO] = []
		for square: Vector2i in squares:
			var key: Array = [p.mat, p.shadow, p.far, square]
			if not groups.has(key):
				groups[key] = {"mat": p.mat, "shadow": p.shadow, "far": p.far, "margin": p.margin, "parts": []}
			groups[key].parts.append([p.arrays, g.transform, squares[square]])
	return groups.values()


static func _merge(jobs: Array) -> Array:
	for job: Dictionary in jobs:
		var st := SurfaceTool.new()
		var any: bool = false
		for part: Array in job.parts:
			var src: Mesh = MeshData.of(part[0])
			for xf: Transform3D in part[2]:
				st.append_from(src, 0, (part[1] as Transform3D) * xf)
				any = true
		job.arrays = st.commit_to_arrays() if any else []
	return jobs


func _show(jobs: Array) -> void:
	for i: int in jobs.size():
		var job: Dictionary = jobs[i]
		if i >= _made.size():
			var mi := MeshInstance3D.new()
			mi.material_override = job.mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if job.shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = job.far
			mi.visibility_range_end_margin = job.margin
			mi.set_meta("no_collide", true)
			add_child(mi)
			_made.append(mi)
		var mesh := ArrayMesh.new()
		if not (job.arrays as Array).is_empty():
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, job.arrays)
			AutoLod.later(mesh, [job.arrays])
		_made[i].mesh = mesh


## Another preset draws the batches themselves, as before.
func _switch() -> void:
	visible = wanted()
	for g: GeometryInstance3D in _nodes:
		if is_instance_valid(g):
			g.visible = not visible
