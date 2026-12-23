class_name TriSplit
extends Node
## Dev (`--tri-split[=DIR]`, rendered): which things the triangles of a frame belong to. From the
## play camera ("yard") and from a street full of trash ("street") it hides one group of the scene
## at a time and reads what the renderer drew without it: triangles and draw calls of the picture
## and of the shadow pass apart, after culling and automatic LODs. A group worth more than
## SPLIT_FROM triangles is broken down into its children. With DIR it saves each view's picture.
## `--tri-views=yard,street` picks views; `--tri-scale=F` sets the 3D scale (default 0.67).

const SETTLE_S: float = 6.0
const VIEW_S: float = 2.5
const FRAMES: int = 3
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
		await DevHooks.wait_wall_for(VIEW_S)
		await _frames()
		var base: Array[int] = _read()
		print("[tris] %s BASE picture %d tris %d draws, shadow %d tris %d draws, all passes %d tris %d draws" % [view, base[0], base[2], base[1], base[3],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		if dir != "1":
			vp.get_texture().get_image().save_png(dir.path_join("%s.png" % view))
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
