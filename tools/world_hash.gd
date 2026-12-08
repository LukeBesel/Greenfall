extends RefCounted
## [perf] --world-hash (headless, `-- --fresh --orbit --no-intro --world-hash`): once the loader is
## done, prints a fingerprint of the built world, one `[worldhash]` line per top-level branch
## (node classes, rounded transforms, meshes' vertex/index data, MultiMesh buffers, collision
## shapes) plus the junk field's pieces, parts and landmarks. Two builds that must make the same
## world (a load-time change) print the same lines. Moving things (Lumi, robots, animals, sky)
## are left out: they run on the game clock.

const SKIP_CLASSES: Array[String] = ["Patch", "PatchModel", "Robot", "RobotVisual", "SphereBot", "Fauna", "FaunaSpace",
	"Vfx", "PickupFx", "GlimBot", "Camera3D", "SphereCam", "GPUParticles3D", "CPUParticles3D", "AudioStreamPlayer3D",
	"DirectionalLight3D", "WorldEnvironment", "Flutter", "CanvasLayer", "Control"]
const SKIP_NAMES: Array[String] = ["Patch", "Fauna", "Sky", "Weather", "Day", "Crews", "HUD", "SphereCam", "Flutter"]

static var _mesh_h: Dictionary = {}


static func dump(root: Node, suffix: String = "") -> void:
	_mesh_h.clear()
	var out_path: String = DevHooks.get_s("world-hash-dump", "")
	if out_path != "" and suffix != "":
		out_path = out_path.get_basename() + suffix + "." + out_path.get_extension()
	var f: FileAccess = FileAccess.open(out_path, FileAccess.WRITE) if out_path != "" else null
	var t0: int = Time.get_ticks_msec()
	var total: Array = []
	for top: Node in root.get_children():
		if _skip(top):
			continue
		var lines: PackedStringArray = PackedStringArray()
		_walk(top, lines)
		lines.sort()
		if f:
			for l: String in lines:
				f.store_line(str(top.name) + " " + l)
		var h: int = hash(lines)
		total.append(h)
		print("[worldhash%s] %-24s nodes=%-6d %d" % [suffix, str(top.name).left(24), lines.size(), h])
		if top.name == "Globe":
			for g: Node in top.get_children():
				if _skip(g):
					continue
				var gl: PackedStringArray = PackedStringArray()
				_walk(g, gl)
				gl.sort()
				print("[worldhash%s]   Globe/%-18s nodes=%-6d %d" % [suffix, str(g.name).left(18), gl.size(), hash(gl)])
	var field: Object = root.get("field")
	if field:
		var parts: Array = []
		for k: String in ["piece_pos", "piece_type", "piece_model", "piece_pose", "piece_vol", "piece_hex", "piece_yaw", "piece_scale", "piece_xf", "part_pos", "landmarks", "materialized", "hex_left"]:
			var v: Variant = field.get(k)
			if v != null and f and (v is PackedVector3Array or v is Array):
				for i: int in (v as Variant).size():
					f.store_line("field.%s %d %s" % [k, i, var_to_str(v[i])])
			if v != null:
				parts.append(hash(var_to_bytes(v)))
				print("[worldhash%s] field.%-18s %d" % [suffix, k, hash(var_to_bytes(v))])
		total.append(hash(parts))
	print("[worldhash%s] TOTAL %d (%d ms)" % [suffix, hash(total), Time.get_ticks_msec() - t0])


static func _skip(n: Node) -> bool:
	if SKIP_NAMES.has(str(n.name)):
		return true
	if SKIP_CLASSES.has(n.get_class()):
		return true
	var s: Script = n.get_script() as Script
	return s != null and SKIP_CLASSES.has(str(s.get_global_name()))


static func _walk(n: Node, out: PackedStringArray) -> void:
	if _skip(n):
		return
	var e: String = n.get_class()
	if n is Node3D and (n as Node3D).is_inside_tree():
		e += " " + _xf((n as Node3D).global_transform)
		e += " v" if (n as Node3D).visible else " h"
	if n is MeshInstance3D:
		e += " m" + str(_mesh((n as MeshInstance3D).mesh))
		var mo: Material = (n as MeshInstance3D).material_override
		e += " mo" + (mo.get_class() if mo else "-")
	elif n is MultiMeshInstance3D:
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm:
			e += " mm%d/%d m%d b%d" % [mm.instance_count, mm.visible_instance_count, _mesh(mm.mesh), hash(_rounded(mm.buffer))]
	elif n is CollisionShape3D:
		var sh: Shape3D = (n as CollisionShape3D).shape
		e += " s" + (sh.get_class() + ("%s" % [_shape(sh)]) if sh else "-")
	elif n is GeometryInstance3D:
		e += " vr%.2f-%.2f" % [(n as GeometryInstance3D).visibility_range_begin, (n as GeometryInstance3D).visibility_range_end]
	out.append(e)
	for c: Node in n.get_children():
		_walk(c, out)


static func _xf(t: Transform3D) -> String:
	return "%.3f,%.3f,%.3f|%.3f,%.3f,%.3f|%.3f,%.3f,%.3f|%.3f,%.3f,%.3f" % [t.origin.x, t.origin.y, t.origin.z,
		t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z]


static func _rounded(a: PackedFloat32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(a.size())
	for i: int in a.size():
		out[i] = roundi(a[i] * 1000.0)
	return out


static func _shape(sh: Shape3D) -> String:
	if sh is BoxShape3D:
		return str((sh as BoxShape3D).size.snapped(Vector3.ONE * 0.001))
	if sh is ConcavePolygonShape3D:
		return str(hash(_rounded_v((sh as ConcavePolygonShape3D).get_faces())))
	if sh is ConvexPolygonShape3D:
		return str(hash(_rounded_v((sh as ConvexPolygonShape3D).points)))
	if sh is HeightMapShape3D:
		return str(hash(_rounded((sh as HeightMapShape3D).map_data)))
	return ""


static func _rounded_v(a: PackedVector3Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(a.size() * 3)
	for i: int in a.size():
		out[i * 3] = roundi(a[i].x * 1000.0)
		out[i * 3 + 1] = roundi(a[i].y * 1000.0)
		out[i * 3 + 2] = roundi(a[i].z * 1000.0)
	return out


## A mesh's content: per surface its vertex positions (1 mm), index list and material class.
static func _mesh(m: Mesh) -> int:
	if m == null:
		return 0
	var key: int = m.get_rid().get_id()
	if _mesh_h.has(key):
		return _mesh_h[key]
	var parts: Array = [m.get_class(), m.get_surface_count()]
	for s: int in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		if a.size() > Mesh.ARRAY_INDEX:
			parts.append(hash(_rounded_v(a[Mesh.ARRAY_VERTEX] if a[Mesh.ARRAY_VERTEX] != null else PackedVector3Array())))
			parts.append(hash(a[Mesh.ARRAY_INDEX]) if a[Mesh.ARRAY_INDEX] != null else 0)
			parts.append(hash(_rounded_v(a[Mesh.ARRAY_NORMAL])) if a[Mesh.ARRAY_NORMAL] != null else 0)
		var mat: Material = m.surface_get_material(s)
		parts.append(mat.get_class() if mat else "-")
	var h: int = hash(parts)
	_mesh_h[key] = h
	return h
