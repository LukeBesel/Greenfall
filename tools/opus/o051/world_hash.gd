extends SceneTree
## O051: boots the real game (pass the game's own args after --), waits for the loader to finish,
## then prints a hash of everything the start site, the globe junk and the yard hold:
## node paths, classes, global transforms (mm), mesh surface/vertex counts and collision shapes.
## Proves a load-path change (yields, worker synthesis) builds the same world. Quits.
## godot --headless --path . -s res://tools/opus/o051/world_hash.gd -- --fresh --orbit --no-intro --orbit-planet=rime

var _frames: int = 0
var _done_at: int = -1


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))


func _process(_d: float) -> bool:
	_frames += 1
	var ld: Node = root.get_node_or_null("Loader")
	var site: Node = _find(root, "StartSite")
	if _done_at < 0 and site != null and _frames > 60 and not _loader_busy(ld):
		_done_at = _frames
	if _done_at >= 0 and _frames - _done_at > 30:
		_report(site)
		return true
	if _frames > 20000:
		print("[o051h] timeout")
		return true
	return false


func _loader_busy(ld: Node) -> bool:
	if ld == null:
		return false
	for k: String in ["_active", "active", "_shown"]:
		if k in ld:
			var v: Variant = ld.get(k)
			if v is bool:
				return v
	return ld.visible if ld is CanvasLayer else false


func _find(n: Node, nm: String) -> Node:
	if n.name == nm:
		return n
	for c: Node in n.get_children():
		var f: Node = _find(c, nm)
		if f:
			return f
	return null


func _report(site: Node) -> void:
	var lines: PackedStringArray = []
	_walk(site, site, lines)
	lines.sort()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	for l: String in lines:
		ctx.update(l.to_utf8_buffer())
	print("[o051h] start site nodes=%d sha256=%s" % [lines.size(), ctx.finish().hex_encode().left(16)])
	var by_top: Dictionary = {}
	for l: String in lines:
		var top: String = l.get_slice("/", 0) + "/" + l.get_slice("/", 1)
		by_top[top] = int(by_top.get(top, 0)) + 1
	print("[o051h] groups %s" % str(by_top).left(600))
	if OS.get_cmdline_user_args().has("--o051-dump"):
		var f := FileAccess.open("user://o051_site_lines.txt", FileAccess.WRITE)
		f.store_string("\n".join(lines))
		print("[o051h] dumped %s" % ProjectSettings.globalize_path("user://o051_site_lines.txt"))


func _walk(base: Node, n: Node, out: PackedStringArray) -> void:
	var line: String = str(base.get_path_to(n)) + " " + n.get_class()
	if n is Node3D:
		var t: Transform3D = (n as Node3D).global_transform
		var v: Array = [t.origin.x, t.origin.y, t.origin.z, t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z]
		var parts: PackedStringArray = []
		for x: float in v:
			parts.append(str(roundi(x * 1000.0)))
		line += " " + ",".join(parts) + (" vis" if (n as Node3D).visible else " hid")
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var m: Mesh = (n as MeshInstance3D).mesh
		var vc: int = 0
		for s: int in m.get_surface_count():
			vc += (m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if m is ArrayMesh else 0
		line += " mesh%d/%d" % [m.get_surface_count(), vc]
	if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
		line += " mm%d" % (n as MultiMeshInstance3D).multimesh.instance_count
	if n is CollisionShape3D and (n as CollisionShape3D).shape:
		var sh: Shape3D = (n as CollisionShape3D).shape
		line += " " + sh.get_class()
		if sh is ConcavePolygonShape3D:
			line += str((sh as ConcavePolygonShape3D).get_faces().size())
	out.append(line)
	for c: Node in n.get_children():
		_walk(base, c, out)
