class_name TriSplit
extends Node
## Dev (`--tri-split[=DIR]`, rendered): which things the triangles of a frame belong to. From the
## play camera ("yard") and from a street full of trash ("street") it hides one group of the scene
## at a time and reads what the renderer drew without it: triangles and draw calls of the picture
## and of the shadow pass apart, after culling and automatic LODs. A group worth more than
## SPLIT_FROM triangles is broken down into its children. With DIR it saves each view's picture.
## `--tri-views=yard,street,cars` picks views ("cars" looks down the row with the most parked cars);
## `--tri-scale=F` sets the 3D scale (default 0.67); `--tri-base` stops after each view's totals.
## `--tri-census` counts instead of hiding: everything in the view and in its range, by group and by
## distance, in a few seconds a view, each mesh in the simpler version the engine picks for it.

const SETTLE_S: float = 6.0
const VIEW_S: float = 8.0
const FRAMES: int = 2
const SPLIT_FROM: int = 60000
const DEPTH: int = 10
const LIST_FROM: int = 1

var so: SliceOrbit = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _read() -> Array[int]:
	var vp: RID = get_viewport().get_viewport_rid()
	var rs := RenderingServer
	return [
		rs.viewport_get_render_info(vp, rs.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, rs.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		rs.viewport_get_render_info(vp, rs.VIEWPORT_RENDER_INFO_TYPE_SHADOW, rs.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
		rs.viewport_get_render_info(vp, rs.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, rs.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		rs.viewport_get_render_info(vp, rs.VIEWPORT_RENDER_INFO_TYPE_SHADOW, rs.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)]


func _frames() -> void:
	for i: int in FRAMES:
		await get_tree().process_frame


func _run() -> void:
	var w: Node = get_parent()
	var tree: SceneTree = get_tree()
	while bool(w.get("building")) or Loader.busy():
		await tree.process_frame
	await DevHooks.wait_wall_for(DevHooks.get_f("tri-settle", SETTLE_S))
	AutoLod.finish()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var vp: Viewport = get_viewport()
	vp.scaling_3d_scale = DevHooks.get_f("tri-scale", 0.67)
	var dir: String = DevHooks.get_s("tri-split", "1")
	if dir != "1":
		DirAccess.make_dir_recursive_absolute(dir)
	print("[tris] preset %s, 3D scale %.2f, LOD threshold %.1f, window %s" % [QualityDetect.preset_name(Settings.quality), vp.scaling_3d_scale, vp.mesh_lod_threshold, vp.get_visible_rect().size])
	_list_batches(w)
	if DisplayServer.get_name() == "headless":
		tree.quit()
		return
	var cam: Camera3D = null
	for view: String in DevHooks.get_s("tri-views", "yard,street").split(","):
		if view == "street" and so:
			var p: SitePrefab = so.globe.site_manager.prefab(0)
			var frame := Transform3D(p.global_basis.orthonormalized(), p.global_position)
			var eye := Vector3(-30.0, 2.2, 40.0)
			var wp: Vector3 = frame * Vector3(eye.x, 0.0, eye.z)
			eye.y += (frame.affine_inverse() * so.globe.terrain.ground(wp.normalized())).y
			cam = Camera3D.new()
			cam.fov = 55.0
			cam.far = 4000.0
			w.add_child(cam)
			cam.make_current()
			cam.global_transform = frame * Transform3D(Basis.IDENTITY, eye)
			cam.look_at(frame * Vector3(10.0, 1.6, 0.0), frame.basis.y)
		elif view == "cars" and so:
			cam = _car_row(w)
		await DevHooks.wait_wall_for(VIEW_S)
		await _frames()
		var base: Array[int] = _read()
		print("[tris] %s BASE picture %d tris %d draws, shadow %d tris %d draws, all passes %d tris %d draws" % [view, base[0], base[2], base[1], base[3],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		if dir != "1":
			vp.get_texture().get_image().save_png(dir.path_join("%s.png" % view))
		if DevHooks.has("tri-census"):
			_census(w, view)
		if DevHooks.has("tri-base") or DevHooks.has("tri-census"):
			continue
		var was: float = vp.mesh_lod_threshold
		for t: float in [3.0, 4.0]:  # what a coarser automatic LOD would save
			vp.mesh_lod_threshold = t
			await _frames()
			var r: Array[int] = _read()
			print("[tris] %s with LOD threshold %.0f: picture %d, shadow %d" % [view, t, r[0], r[1]])
		vp.mesh_lod_threshold = was
		await _frames()
		var rows: Array[Array] = []
		for c: Node in w.get_children():
			await _measure(c, str(c.name), 0, rows)
		rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[1]) + int(a[2]) > int(b[1]) + int(b[2]))
		var sum_p: int = 0
		var sum_s: int = 0
		for r: Array in rows:
			sum_p += int(r[1])
			sum_s += int(r[2])
			if int(r[1]) + int(r[2]) >= LIST_FROM:
				print("[tris] %s %8d picture %8d shadow  draws %4d + %4d  %s" % [view, r[1], r[2], r[3], r[4], r[0]])
		var again: Array[int] = _read()
		print("[tris] %s SUM of groups: picture %d, shadow %d; base again: picture %d, shadow %d" % [view, sum_p, sum_s, again[0], again[1]])
	print("[tris] done")
	tree.quit()


## A camera behind and above the row of the start town with the most parked cars within 90 m.
func _car_row(w: Node) -> Camera3D:
	var street: Node3D = so.globe.site_manager.prefab(0).find_child("Furniture", true, false)
	var spots: Array[Vector3] = []
	for c: Dictionary in street.get("_parking").cars:
		spots.append((c.upright as Transform3D).origin)
	var best: int = -1
	var from := Vector3.ZERO
	var dir := Vector3.FORWARD
	for at: Vector3 in spots:
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var n: int = 0
			for o: Vector3 in spots:
				var to: Vector3 = o - at
				n += 1 if to.length() < 90.0 and to.normalized().dot(d) > 0.85 else 0
			if n > best:
				best = n
				from = at - d * 7.0 + Vector3.UP * 3.6
				dir = d
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 4000.0
	w.add_child(cam)
	cam.make_current()
	var spot: Transform3D = street.global_transform
	cam.global_position = spot * from
	cam.look_at(spot * (from + dir * 20.0 - Vector3.UP * 3.0), spot.basis.y)
	return cam


const BANDS: Array[float] = [15.0, 40.0, 80.0, 160.0, INF]


## What the camera can see, group by group: triangles by the distance of each copy (or of the middle
## of a mesh), the batches they come in, and what of them stands within reach of the sun's shadows.
func _census(w: Node, view: String) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	var planes: Array[Plane] = cam.get_frustum()
	var eye: Vector3 = cam.global_position
	var groups: Dictionary = {}  # name -> [triangles, shadow triangles, draws, band 0, band 1, ...]
	for n: Node in w.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var mesh: Mesh = null
		var mm: MultiMesh = null
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			mm = (g as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
		if mesh == null:
			continue
		var box: AABB = g.global_transform * g.get_aabb()
		var off: float = eye.distance_to(box.get_center())
		if g.visibility_range_end > 0.0 and off > g.visibility_range_end or off < g.visibility_range_begin:
			continue
		var each: int = _tris_at(mesh, eye, box, cam, g.global_basis.get_scale().x)
		var copies: int = 1
		if mm:
			copies = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if each * copies == 0:
			continue
		var name_: String = _group_name(w, g)
		if not groups.has(name_):
			groups[name_] = [0, 0, 0, 0, 0, 0, 0, 0]
		var row: Array = groups[name_]
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and off - box.size.length() * 0.5 < 40.0:
			row[1] += each * copies
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or _outside(planes, box):
			continue
		row[0] += each * copies
		row[2] += mesh.get_surface_count()
		var places: Array = g.get_meta("inst_xf", [])
		if mm and copies > 1:
			for i: int in copies:
				var at: Transform3D = places[i] if i < places.size() else mm.get_instance_transform(i)
				row[3 + _band_of(eye.distance_to(g.global_transform * at.origin))] += each
		else:
			row[3 + _band_of(off)] += each
	var names: Array = groups.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return int(groups[a][0]) + int(groups[a][1]) > int(groups[b][0]) + int(groups[b][1]))
	print("[census] %s  picture | shadow | draws || to 15 m | 40 m | 80 m | 160 m | past" % view)
	var sum: Array[int] = [0, 0, 0]
	for k: String in names:
		var row: Array = groups[k]
		for i: int in 3:
			sum[i] += int(row[i])
		if int(row[0]) + int(row[1]) >= 1500:
			print("[census] %s %8d %8d %5d || %7d %7d %7d %7d %7d  %s" % [view, row[0], row[1], row[2], row[3], row[4], row[5], row[6], row[7], k])
	print("[census] %s SUM picture %d shadow %d draws %d" % [view, sum[0], sum[1], sum[2]])


var _lods: Dictionary = {}  # mesh -> per surface [triangles, [edge length, triangles], ...]


## Triangles of the version the engine draws: by how far its outline strays, in pixels, at the near
## side of the box (RendererRD::MeshStorage::mesh_surface_get_lod).
func _tris_at(mesh: Mesh, eye: Vector3, box: AABB, cam: Camera3D, grown: float) -> int:
	if not mesh is ArrayMesh:
		return SceneStats._tris(mesh)
	if not _lods.has(mesh):
		var list: Array = []
		for i: int in mesh.get_surface_count():
			var d: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), i)
			var wide: int = 2 if int(d.vertex_count) <= 65536 else 4
			@warning_ignore("integer_division")
			var row: Array = [int(d.get("index_count", 0)) / 3 if int(d.get("index_count", 0)) > 0 else int(d.vertex_count) / 3]
			for l: Dictionary in d.get("lods", []):
				@warning_ignore("integer_division")
				row.append([float(l.edge_length), (l.index_data as PackedByteArray).size() / wide / 3])
			list.append(row)
		_lods[mesh] = list
	var off: float = eye.distance_to(eye.clamp(box.position, box.end))
	var size: Vector2 = get_viewport().get_texture().get_size()
	var wide_m: float = 2.0 * tan(deg_to_rad(cam.fov) * 0.5) * size.x / size.y * maxf(off, 0.001)
	var sum: int = 0
	for row: Array in _lods[mesh]:
		var n: int = row[0]
		for i: int in range(1, row.size()):
			if float(row[i][0]) * grown / wide_m * size.x > get_viewport().mesh_lod_threshold:
				break
			n = row[i][1]
		sum += n
	return sum


func _band_of(d: float) -> int:
	for i: int in BANDS.size():
		if d < BANDS[i]:
			return i
	return BANDS.size() - 1


static func _outside(planes: Array[Plane], box: AABB) -> bool:
	for p: Plane in planes:
		if p.distance_to(box.get_support(-p.normal)) > 0.0:
			return true
	return false


## The node's path with numbers and made-up names taken out, so that like things add up.
func _group_name(w: Node, g: Node) -> String:
	var out := PackedStringArray()
	for part: String in str(w.get_path_to(g)).split("/"):
		if part.begins_with("@"):
			part = part.get_slice("@", 1) + "*"
		out.append(part.rstrip("0123456789_"))
	if out.size() > 1 and out[1] == "Junk":
		var last: String = str(g.name)
		return "Globe/Junk " + ("far" if last.ends_with("_far") else ("near" if last.begins_with("Junk_") else "other (%s)" % out[2]))
	return "/".join(out.slice(0, 9))


## Hides `n`, reads the frame, shows it again. Big groups are measured child by child.
func _measure(n: Node, path: String, depth: int, rows: Array[Array]) -> void:
	if n == self or not (n is Node3D) or not (n as Node3D).visible or n is Camera3D or n is Light3D or n is WorldEnvironment:
		return
	var before: Array[int] = _read()
	(n as Node3D).visible = false
	await _frames()
	var now: Array[int] = _read()
	(n as Node3D).visible = true
	await _frames()
	var d: Array = [path, before[0] - now[0], before[1] - now[1], before[2] - now[2], before[3] - now[3]]
	var kids: int = 0
	for c: Node in n.get_children():
		kids += 1 if c is Node3D else 0
	if int(d[1]) + int(d[2]) < SPLIT_FROM or depth >= DEPTH or kids < 1:
		if int(d[1]) + int(d[2]) > 0:
			rows.append(d)
		return
	var from: int = rows.size()
	for c: Node in n.get_children():
		await _measure(c, "%s/%s" % [path, c.name], depth + 1, rows)
	var got_p: int = 0
	var got_s: int = 0
	for i: int in range(from, rows.size()):
		got_p += int(rows[i][1])
		got_s += int(rows[i][2])
	# What the node draws itself (or what its children only draw together).
	if int(d[1]) - got_p > 0 or int(d[2]) - got_s > 0:
		rows.append([path + " (itself)", int(d[1]) - got_p, int(d[2]) - got_s, 0, 0])


## Every batch of copies with its mesh: copies drawn x triangles a copy (headless works).
func _list_batches(w: Node) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	for n: Node in w.find_children("*", "MultiMeshInstance3D", true, false):
		var g := n as MultiMeshInstance3D
		if not g.is_visible_in_tree() or g.multimesh == null or g.multimesh.mesh == null:
			continue
		var copies: int = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
		var each: int = SceneStats._tris(g.multimesh.mesh)
		if copies * each >= 2000:
			var box: AABB = g.global_transform * g.get_aabb()
			print("[tris] batch %7d = %5d x %5d  shadow %d  far %.0f  box %.0f m, %.0f m off  %s" % [copies * each, copies, each, g.cast_shadow, g.visibility_range_end,
				box.size.length(), cam.global_position.distance_to(box.get_center()) if cam else 0.0, w.get_path_to(g)])
