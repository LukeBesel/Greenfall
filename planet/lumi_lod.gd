class_name LumiLod
extends Node
## [orbE] Lumi's model at a distance (Command view, 30-400 m up): the rig is 27 meshes / 64
## surfaces, nearly all casting shadows (~190 draws). Past SWITCH_M a proxy takes over: the same
## meshes merged into one surface per material (shared materials, so glow and colours match),
## no shadow. Visibility ranges do the switch on the GPU side; the proxy is rebuilt from the
## current rig (pose, cosmetics) every few seconds while the camera is far, never when near.

const SWITCH_M: float = 30.0
const MARGIN_M: float = 3.0
const REFRESH_S: float = 4.0

var model: Node3D
var cam_fn: Callable  # () -> Vector3 camera position
var proxy: MeshInstance3D
var stats: Dictionary = {"surfaces_in": 0, "surfaces_out": 0}
var _t: float = 0.0
var builds: int = 0  # how often the stand-in was merged (tests/test_lumi_lod.gd)
var _rig: Array[MeshInstance3D] = []


func setup(p_model: Node3D, p_cam_fn: Callable) -> void:
	model = p_model
	cam_fn = p_cam_fn
	rebuild()


## Behind the loading screen, before setup(): the coarse meshes one at a time, so rebuild() finds
## them made. All together they were one frame of 190 ms.
static func prepare(p_model: Node3D) -> void:
	if not BuildBudget.active():
		return
	for n: Node in p_model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.skin != null:
			continue
		for s: int in MeshData.count(mi.mesh):
			_coarse(mi.mesh, s)
			await BuildBudget.check("lumi lod")
			if not is_instance_valid(mi):
				return


## Re-merge the rig's visible meshes into the proxy and set the visibility ranges.
func rebuild() -> void:
	if model == null or not is_instance_valid(model):
		return
	var t0: int = Time.get_ticks_usec()
	builds += 1
	if proxy and is_instance_valid(proxy):
		proxy.get_parent().remove_child(proxy)
		proxy.free()
	proxy = null
	_rig.clear()
	var groups: Dictionary = {}
	var order: Array = []
	var n_in: int = 0
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.skin != null:
			continue
		var xf: Transform3D = _relative(mi)
		for s: int in MeshData.count(mi.mesh):
			var mat: Material = mi.get_active_material(s)
			var key: Array = [mat.get_instance_id() if mat else 0, PropBatch._format(mi.mesh, s)]
			var g: Dictionary = groups.get(key, {})
			if g.is_empty():
				g = {"st": SurfaceTool.new(), "mat": mat}
				groups[key] = g
				order.append(key)
			(g["st"] as SurfaceTool).append_from(MeshData.source(_coarse(mi.mesh, s)), 0, xf)
			n_in += 1
		mi.visibility_range_end = SWITCH_M
		mi.visibility_range_end_margin = MARGIN_M
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		_rig.append(mi)
	if order.is_empty():
		return
	var am := ArrayMesh.new()
	for key: Array in order:
		var g: Dictionary = groups[key]
		(g["st"] as SurfaceTool).commit(am)
		am.surface_set_material(am.get_surface_count() - 1, g["mat"])
	proxy = MeshInstance3D.new()
	proxy.name = "LumiFar"
	proxy.mesh = am
	proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	proxy.visibility_range_begin = SWITCH_M
	proxy.visibility_range_begin_margin = MARGIN_M
	model.add_child(proxy)
	_built_look = _look()
	var tris: int = 0
	for i: int in am.get_surface_count():
		@warning_ignore("integer_division")
		tris += am.surface_get_array_index_len(i) / 3 if am.surface_get_array_index_len(i) > 0 else am.surface_get_array_len(i) / 3
	stats = {"surfaces_in": n_in, "surfaces_out": am.get_surface_count(), "tris": tris, "build_ms": (Time.get_ticks_usec() - t0) / 1000.0}


## [perf] One surface of a rig mesh as a mesh of its own, on the coarsest level of detail its
## import made (the far view is 30 m and more away: Lumi is a few dozen pixels). The proxy merged
## the full meshes before: all 98k triangles of him, rebuilt every few seconds in Command view.
## Kept per mesh and surface: the rig's meshes do not change, only where they are.
static var _coarse_cache: Dictionary = {}
## [O053] key -> WeakRef of the rig mesh. Lumi's rig is loaded again with every planet scene: its
## meshes come back as new objects with new RIDs, so the old keys could never be hit again (4 meshes,
## about 0.25 MB, kept per planet load). Entries whose rig mesh is gone are dropped.
static var _coarse_src: Dictionary = {}


static func _coarse(mesh: Mesh, s: int) -> Mesh:
	var key: String = "%d:%d" % [mesh.get_rid().get_id(), s]
	if _coarse_cache.has(key):
		return _coarse_cache[key]
	var arrays: Array = MeshData.arrays(mesh, s)
	var lods: Array = RenderingServer.mesh_get_surface(mesh.get_rid(), s).get("lods", [])
	if not lods.is_empty() and arrays[Mesh.ARRAY_VERTEX] != null:
		var data: PackedByteArray = (lods[lods.size() - 1] as Dictionary).get("index_data", PackedByteArray())
		var wide: bool = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() > 65535
		@warning_ignore("integer_division")
		var n: int = data.size() / (4 if wide else 2)
		if n >= 3:
			var idx := PackedInt32Array()
			idx.resize(n)
			for i: int in n:
				idx[i] = data.decode_u32(i * 4) if wide else data.decode_u16(i * 2)
			arrays[Mesh.ARRAY_INDEX] = idx
	arrays[Mesh.ARRAY_BONES] = null
	arrays[Mesh.ARRAY_WEIGHTS] = null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	MeshData.note(out, [arrays])
	for k: Variant in _coarse_src.keys():
		if (_coarse_src[k] as WeakRef).get_ref() == null:
			_coarse_src.erase(k)
			_coarse_cache.erase(k)
	_coarse_cache[key] = out
	_coarse_src[key] = weakref(mesh)
	return out


func _process(delta: float) -> void:
	if model == null or not is_instance_valid(model) or not cam_fn.is_valid():
		return
	_t += delta
	if _t < REFRESH_S:
		return
	_t = 0.0
	var far: bool = (cam_fn.call() as Vector3).distance_to(model.global_position) > SWITCH_M - MARGIN_M
	if far and _look() != _built_look:
		rebuild()  # the far view shows the rig as it is now (cosmetics, held items)


## [perf] What the stand-in is made of: which rig meshes show, their meshes and materials. Not
## their pose: beyond 30 m a moved arm is nothing, and re-merging on a clock was a 30 ms frame
## every 4 s in Command view. It is built once and again only when this changes (a Locker
## choice, something picked up or put down).
var _built_look: int = 0


func _look() -> int:
	var h: int = 17
	for n: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi == proxy or mi.mesh == null or not mi.is_visible_in_tree() or mi.skin != null:
			continue
		h = hash([h, mi.get_instance_id(), mi.mesh.get_rid().get_id()])
		for s: int in MeshData.count(mi.mesh):
			var mat: Material = mi.get_active_material(s)
			h = hash([h, mat.get_instance_id() if mat else 0])
	return h


func _relative(n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != model:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
