class_name ViewBlockers
extends RefCounted
## Dev: what is drawn between the play camera and Lumi at the bases, and the name sign in particular.
## --view-blockers=PREFIX [--vb-runs=0:1,0:3,1:3] (base:level) [--vb-r=22] [--vb-step=2] [--vb-yaws=8]
## Per run: pictures of Lumi on both sides of the name sign with the board always drawn
## ("before") and stepping out of the view ("after", planet/sight_board.gd); a walk past it with the real keys, both ways, with the camera's
## longest step in one frame; then every spot of a grid round the yard where Lumi can stand, at
## each yaw: with the camera at rest, five lines run from Lumi to the eye against the drawn
## meshes (not the colliders). A look where at least four are cut is listed, in 3 m groups, with
## "no collider" when nothing solid stands on the middle line, and the largest groups are
## photographed. Trash piles are only counted: they are meant to be big. Prints [view-blockers] lines. Rendered (pictures) or headless (lists alone).

const HIDDEN_RAYS: int = 4


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await DevHooks.wait_wall_for(6.0)
	while Loader.active or BuildBudget.active() or bool(so.w.get("building")):
		await tree.create_timer(0.5).timeout
	await DevHooks.wait_wall_for(8.0)
	var os_: OrbitSites = OrbitSites.of(so.w)
	var pre: String = DevHooks.get_s("view-blockers", "screenshots/vb")
	if pre == "1" or pre == "":
		pre = "screenshots/vb"
	for run: String in DevHooks.get_s("vb-runs", "0:1,0:3").split(",", false):
		var hub: int = int(run.get_slice(":", 0))
		var level: int = int(run.get_slice(":", 1))
		if hub != maxi(0, os_.sm.nearest) and not await os_.hop_to(hub):
			print("[view-blockers] base %d: hop refused" % hub)
			continue
		while os_.sm.prefab(hub) == null or not os_.sm.prefab(hub).is_built:
			await tree.process_frame
		await DevHooks.wait_wall_for(5.0)
		os_.sm.set_level(hub, level)
		await DevHooks.wait_wall_for(9.0)
		await _run(so, BaseTour._site_of(os_.sm.prefab(hub)).dressing, "%s_b%d_l%d" % [pre, hub, level])
	print("[view-blockers] done")
	tree.quit()


static func _run(so: SliceOrbit, d: StreetDressing, pre: String) -> void:
	var tree: SceneTree = d.get_tree()
	var boards: Array = d.find_children("*", "SightBoard", true, false).filter(func(n: Node) -> bool: return (n as Node3D).is_visible_in_tree())
	var tag: String = pre.get_file()
	print("[view-blockers] %s: %s, level %d, sign boards showing: %d" % [tag, d.district, d.level, boards.size()])
	var sz: float = -(CityLayout.YARD_HALF + 0.35)
	var meshes: Array = _meshes(so, d)
	print("[view-blockers] %s: %d meshes near" % [tag, meshes.size()])
	for on: bool in [false, true]:
		for b: SightBoard in boards:
			b.hide()  # back in view first
			b.refresh()
			b.show()
			b.set_process(on)
		var word: String = "after" if on else "before"
		# Street side with the camera in the yard, then yard side with the camera in the street.
		for side: Array in [["street", -1.0], ["yard", 1.0]]:
			for m: float in [3.5, 5.0, 6.5]:
				var at := Vector3(d._sign_x, 0, sz + float(side[1]) * m)
				_stand(so, d, at, Vector3(0, 0, float(side[1])))
				await DevHooks.wait_wall_for(1.5)
				var c: Dictionary = _cut(so, d, meshes)
				print("[view-blockers] %s sign %s %s %.1f m: %d of 5 lines cut, arm %.2f" % [tag, word, side[0], m, c["n"], c["arm"]])
				await _shot(tree, "%s_%s_%s_%d.png" % [pre, word, side[0], int(m * 10.0)])
		for key: String in ["move_left", "move_right"]:
			var x0: float = d._sign_x + (6.0 if key == "move_left" else -6.0)
			_stand(so, d, Vector3(x0, 0, sz - 4.5), Vector3(0, 0, -1))
			await DevHooks.wait_wall_for(1.0)
			WalkGoals._send(key, true)
			var hid: int = 0
			var n: int = 0
			var step_max: float = 0.0
			var arm_min: float = INF
			var last: Vector3 = so.cam.camera.global_position
			var lumi: Vector3 = _lumi(so).global_position
			var t: float = 0.0
			while t < 4.0 and absf(d.to_local(_lumi(so).global_position).x - x0) < 12.0:
				await tree.process_frame
				t += so.get_process_delta_time()
				var eye: Vector3 = so.cam.camera.global_position
				var c2: Dictionary = _cut(so, d, meshes)
				step_max = maxf(step_max, (eye - last).distance_to(_lumi(so).global_position - lumi))
				arm_min = minf(arm_min, c2["arm"])
				last = eye
				lumi = _lumi(so).global_position
				n += 1
				hid += 1 if int(c2["n"]) >= HIDDEN_RAYS else 0
			WalkGoals._send(key, false)
			print("[view-blockers] %s walk %s %s: hidden %d of %d frames, camera's longest step %.2f m, shortest arm %.2f m, walked %.1f m" % [tag, word, key, hid, n, step_max, arm_min, absf(d.to_local(lumi).x - x0)])
	await _audit(so, d, meshes, pre)


static func _audit(so: SliceOrbit, d: StreetDressing, meshes: Array, pre: String) -> void:
	var tree: SceneTree = d.get_tree()
	var tag: String = pre.get_file()
	var r: float = DevHooks.get_f("vb-r", 22.0)
	var step: float = DevHooks.get_f("vb-step", 2.0)
	var yaws: int = int(DevHooks.get_f("vb-yaws", 8.0))
	var reach: TargetReach = TargetReach.for_world(so.w, true, _lumi(so))
	var n: int = int(r / step)
	var spots: int = 0
	var looks: int = 0
	var junk: int = 0
	var groups: Dictionary = {}
	for iz: int in range(-n, n + 1):
		for ix: int in range(-n, n + 1):
			var at := Vector3(ix * step, 0, iz * step)
			if reach.reach(so.globe.terrain.ground((d.global_transform * at).normalized())) != "":
				continue
			spots += 1
			for yi: int in yaws:
				var fwd: Vector3 = Vector3(0, 0, -1).rotated(Vector3.UP, TAU * yi / yaws)
				_stand(so, d, at, fwd)
				if yi == 0:
					await tree.physics_frame
					await tree.physics_frame
					_stand(so, d, at, fwd)
				for k: int in 40:
					so.cam.update_camera(1.0 / 30.0)
				for b: Node in d.find_children("*", "SightBoard", true, false):
					(b as SightBoard).refresh()
				looks += 1
				var c: Dictionary = _cut(so, d, meshes)
				if int(c["n"]) < HIDDEN_RAYS:
					continue
				if c["who"].begins_with("Fill/") or c["who"].contains("Junk"):
					junk += 1
					continue
				var hit: Vector3 = c["hit"]
				var key: String = "%s @ %s%s" % [c["who"], (hit / 3.0).round() * 3.0, "" if c["solid"] else " no collider"]
				if not groups.has(key):
					groups[key] = {"n": 0, "at": at, "fwd": fwd, "hit": hit, "arm": c["arm"]}
				groups[key]["n"] += 1
	var keys: Array = groups.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return groups[a]["n"] > groups[b]["n"])
	var hidden: int = 0
	for k: String in keys:
		hidden += groups[k]["n"]
	print("[view-blockers] %s audit: %d spots, %d looks, Lumi hidden by trash in %d, by something else in %d (%d groups)" % [tag, spots, looks, junk, hidden, keys.size()])
	for i: int in mini(keys.size(), 40):
		var g: Dictionary = groups[keys[i]]
		print("[view-blockers] %s   %d x %s  e.g. Lumi %s facing %s, hit %s, arm %.1f" % [tag, g["n"], keys[i], g["at"], (g["fwd"] as Vector3).snapped(Vector3.ONE * 0.1), (g["hit"] as Vector3).snapped(Vector3.ONE * 0.1), g["arm"]])
		if i < 10:
			_stand(so, d, g["at"], g["fwd"])
			await DevHooks.wait_wall_for(1.5)
			await _shot(tree, "%s_group%d.png" % [pre, i])


static func _lumi(so: SliceOrbit) -> Patch:
	return so.w.get("patch") as Patch


static func _stand(so: SliceOrbit, d: StreetDressing, at: Vector3, fwd: Vector3) -> void:
	var g: Vector3 = so.globe.terrain.ground((d.global_transform * at).normalized())
	var up: Vector3 = g.normalized()
	var f: Vector3 = d.global_basis * fwd
	f = (f - up * f.dot(up)).normalized()
	_lumi(so).place_on_sphere(g, f)
	so.cam.reset_frame(f)


## Drawn meshes within 45 m of the yard: [mesh, world transform, its inverse, world box, name, node].
static func _meshes(so: SliceOrbit, d: StreetDressing) -> Array:
	var out: Array = []
	var lumi: Node = _lumi(so)
	for n: Node in d.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if not gi.is_visible_in_tree() or lumi.is_ancestor_of(gi) or gi.is_in_group("see_through") or gi.visibility_range_begin > 8.0:
			continue
		var nm: String = "%s/%s" % [gi.get_parent().name, gi.name]
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			_add(out, d, (gi as MeshInstance3D).mesh, gi.global_transform, nm, gi)
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh and (gi as MultiMeshInstance3D).multimesh.mesh:
			var mm: MultiMesh = (gi as MultiMeshInstance3D).multimesh
			if mm.transform_format != MultiMesh.TRANSFORM_3D or mm.mesh.get_aabb().get_longest_axis_size() < 0.5:
				continue
			for i: int in (mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count):
				_add(out, d, mm.mesh, gi.global_transform * mm.get_instance_transform(i), nm + "[]", gi)
	return out


static func _add(out: Array, d: StreetDressing, mesh: Mesh, xf: Transform3D, nm: String, gi: GeometryInstance3D) -> void:
	if absf(xf.basis.determinant()) < 1e-6:
		return
	var box: AABB = xf * mesh.get_aabb()
	if box.get_longest_axis_size() < 0.6 or box.get_longest_axis_size() > 150.0 or not box.grow(45.0).has_point(d.global_position):
		return
	out.append([mesh, xf, xf.affine_inverse(), box, nm, gi])


## Five lines from Lumi (chest, head, both shoulders, feet) to the eye against the drawn meshes.
static func _cut(so: SliceOrbit, d: StreetDressing, meshes: Array) -> Dictionary:
	var eye: Vector3 = so.cam.camera.global_position
	var p: Vector3 = _lumi(so).global_position
	var up: Vector3 = p.normalized()
	var side: Vector3 = up.cross(eye - p).normalized()
	var chest: Vector3 = p + up * 0.6
	var line := AABB(chest, Vector3.ZERO).expand(eye).grow(0.6)
	var near: Array = meshes.filter(func(m: Array) -> bool: return (m[3] as AABB).intersects(line) and is_instance_valid(m[5]) and ((m[5] as GeometryInstance3D).layers & so.cam.camera.cull_mask) != 0)
	var n: int = 0
	var who: Dictionary = {}
	var hit: Vector3 = Vector3.ZERO
	for a: Vector3 in [chest, p + up * 1.0, chest + side * 0.3, chest - side * 0.3, p + up * 0.3]:
		for m: Array in near:
			var tm: TriangleMesh = (m[0] as Mesh).generate_triangle_mesh()
			if tm == null:
				continue
			var inv: Transform3D = m[2]
			var h: Dictionary = tm.intersect_segment(inv * a, inv * eye)
			if not h.is_empty():
				n += 1
				who[m[4]] = int(who.get(m[4], 0)) + 1
				hit = d.to_local((m[1] as Transform3D) * (h["position"] as Vector3))
				break
	var best: String = ""
	for w: String in who:
		if best == "" or who[w] > who[best]:
			best = w
	var q := PhysicsRayQueryParameters3D.create(chest, eye, PhysLayers.WORLD | PhysLayers.PROP)
	q.exclude = [_lumi(so).get_rid()]
	var solid: bool = not d.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	return {"n": n, "who": best, "hit": hit, "solid": solid, "arm": eye.distance_to(chest)}


static func _shot(tree: SceneTree, path: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DevHooks.save_viewport(path)
	await tree.process_frame
