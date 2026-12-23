class_name CamSight
extends RefCounted
## Dev: is Lumi in the picture wherever he can stand? --cam-sight (a headless run,
## `-- --fresh --orbit --no-intro --cam-sight [--open-planets --planet-start=X --orbit-planet=X]`):
## builds everything the start yard can hold, stands Lumi beside every machine and every big prop
## within --cam-sight-r metres (90), looks from four sides with the play camera (SphereCam, as it
## runs in play) and shoots rays from the lens to five points of him through the triangles that are
## drawn. Hidden: four of the five are covered, or the camera had to leave him out. Filled: half the
## picture is something nearer than 1.6 m. Then short walks past the same props: frames without him,
## and the camera's largest step in one frame. Prints [cam-sight] lines.
## --cam-sight-max=N places (240), --cam-sight-list prints every bad place with what is in the way,
## --cam-sight-shots=PREFIX also saves the first 24 of them as pictures (a rendered run).

const TAG := "[cam-sight]"
const DT := 1.0 / 60.0
const SETTLE := 100
const POINTS: Array[Vector3] = [Vector3(0, 1.15, 0), Vector3(0, 0.85, 0), Vector3(0, 0.5, 0), Vector3(0.27, 0.8, 0), Vector3(-0.27, 0.8, 0)]
const NEAR_FILL := 1.6

static var _tris: Dictionary = {}
static var _here: Array = []  # those near the place Lumi stands at
static var _shown: Array = []  # [GeometryInstance3D, world box, mesh, inverse, two-sided]


static func run_dev(so: SliceOrbit) -> void:
	_run.call_deferred(so)


static func _run(so: SliceOrbit) -> void:
	var tree: SceneTree = so.get_tree()
	await Loader.wait_done()
	await tree.create_timer(3.0).timeout
	var w: Node = so.w
	var os_: OrbitSites = OrbitSites.of(w)
	for st: int in 6:
		await BaseShots._stage(w, os_, st)
	YardSpots.build_all(w)
	await tree.create_timer(4.0).timeout
	so.reseat_yard()
	for k: int in 240:
		if not bool(w.get("building")) and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(6.0).timeout
	for n: Node in w.get_children():
		if n is MachineReveal or n is BaseReveal:
			n.queue_free()
	var p: Patch = w.get("patch") as Patch
	var cam: SphereCam = so.cam
	cam.set_process(false)
	p.set_physics_process(false)
	await tree.physics_frame
	var mid: Vector3 = os_.sm.pad_xf(0).origin
	var reach: float = DevHooks.get_f("cam-sight-r", 90.0)
	var spots: Array = places(so, p, mid, reach, int(DevHooks.get_f("cam-sight-max", 240.0)))
	_gather(w, p, mid, reach + 30.0)
	var stats := {"cases": 0, "hidden": 0, "half": 0, "filled": 0}
	var blame: Dictionary = {}
	var bad: Array = []
	for s: Array in spots:
		var at: Vector3 = s[0]
		var up: Vector3 = at.normalized()
		var to: Vector3 = ((s[1] as Vector3) - at).slide(up).normalized()
		_stand_at(at)
		for yaw: int in 4:
			var fwd: Vector3 = to.rotated(up, yaw * PI * 0.5)
			p.place_on_sphere(at, fwd)
			cam.reset_frame(fwd)
			for k: int in SETTLE:
				cam.update_camera(DT)
			var r: Array = look(cam, p)
			stats.cases += 1
			var out: bool = r[0] >= 4 or cam.hides_target()
			if out:
				stats.hidden += 1
			elif r[0] == 3:
				stats.half += 1
			if r[1] > 0.5:
				stats.filled += 1
			if out or r[1] > 0.5:
				var why: String = "%s | beside %s" % [r[2] if r[2] != "" else "in his head", s[2]]
				blame[why] = int(blame.get(why, 0)) + 1
				bad.append([at, fwd, why, out])
	print("%s %s: %d places, %d views: hidden %d (%.1f%%), half hidden %d, filled %d" % [TAG, os_.sm.planet_id, spots.size(), stats.cases,
		stats.hidden, 100.0 * stats.hidden / maxf(1.0, stats.cases), stats.half, stats.filled])
	_walks(cam, p, spots, os_.sm.planet_id)
	if DevHooks.has("cam-sight-list"):
		var names: Array = blame.keys()
		names.sort_custom(func(a: String, b: String) -> bool: return blame[a] > blame[b])
		for nm: String in names.slice(0, 40):
			print("%s   %3d  %s" % [TAG, blame[nm], nm])
	if DevHooks.has("cam-sight-shots"):
		var n: int = 0
		var step: int = maxi(1, bad.size() / 24)
		for k: int in range(0, bad.size(), step):
			var b: Array = bad[k]
			p.place_on_sphere(b[0], b[1])
			cam.reset_frame(b[1])
			for q: int in SETTLE:
				cam.update_camera(DT)
			for q: int in 3:
				await RenderingServer.frame_post_draw
			DevHooks.save_viewport("%s_%02d.png" % [DevHooks.get_s("cam-sight-shots", ""), n])
			print("%s shot %02d: %s" % [TAG, n, b[2]])
			n += 1
	SaveManager.finish_write()
	tree.quit()


## Where Lumi fits beside each solid thing: [point on the ground, the thing's middle, its name].
static func places(so: SliceOrbit, p: Patch, mid: Vector3, reach: float, most: int) -> Array:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var body := SphereShape3D.new()
	body.radius = 0.42
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = PhysLayers.SOLID
	q.exclude = [p.get_rid()]
	var out: Array = []
	var taken: Dictionary = {}
	for n: Node in so.w.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		var co := cs.get_parent() as StaticBody3D
		if co == null or cs.disabled or cs.shape == null or co.collision_layer & PhysLayers.SOLID == 0 or not cs.is_visible_in_tree() \
				or cs.shape is ConcavePolygonShape3D or cs.shape is HeightMapShape3D or cs.global_position.distance_to(mid) > reach:
			continue
		var box: AABB = cs.shape.get_debug_mesh().get_aabb()
		var c: Vector3 = cs.global_transform * box.get_center()
		var up: Vector3 = c.normalized()
		var fr: Basis = SphereGrid.frame(up)
		var lb: AABB = Transform3D(fr, c).affine_inverse() * cs.global_transform * box
		if lb.size.y < 0.9 or maxf(lb.size.x, lb.size.z) < 0.35 or maxf(lb.size.x, lb.size.z) > 40.0:
			continue
		var nm: String = str(so.w.get_path_to(co)).right(48)
		for side: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			var at: Vector3 = c + fr.x * side.x * (lb.size.x * 0.5 + 0.65) + fr.z * side.y * (lb.size.z * 0.5 + 0.65)
			at = so.globe.terrain.ground(at.normalized())
			var key := Vector3i((at / 1.4).round())
			if taken.has(key):
				continue
			q.transform = Transform3D(Basis(), at + at.normalized() * 0.75)
			if not space.intersect_shape(q, 1).is_empty():
				continue
			taken[key] = true
			out.append([at, c, nm])
	# The yard first, then an even share of the rest.
	out.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).distance_squared_to(mid) < (b[0] as Vector3).distance_squared_to(mid))
	if out.size() <= most:
		return out
	var near: Array = out.slice(0, most / 2)
	var rest: int = out.size() - near.size()
	for k: int in most - near.size():
		near.append(out[near.size() - k + int(float(k) * rest / (most - most / 2))])
	return near


static func _stand_at(at: Vector3) -> void:
	var box := AABB(at, Vector3.ZERO).grow(16.0)
	_here = _shown.filter(func(e: Array) -> bool: return (e[1] as AABB).intersects(box))


## Every opaque thing that is drawn within `reach`, with its triangles.
static func _gather(w: Node, p: Patch, mid: Vector3, reach: float) -> void:
	_shown.clear()
	var skipped: int = 0
	for n: Node in w.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree() or p.is_ancestor_of(g) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			_add(g, (g as MeshInstance3D).mesh, g.global_transform, mid, reach, (g as MeshInstance3D).get_active_material(0) if (g as MeshInstance3D).mesh.get_surface_count() > 0 else null)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
			var ab: AABB = mm.mesh.get_aabb()
			var many: int = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			var mat: Material = g.material_override if g.material_override else mm.mesh.surface_get_material(0) if mm.mesh.get_surface_count() > 0 else null
			for k: int in many:
				var xf: Transform3D = g.global_transform * mm.get_instance_transform(k)
				if (xf.basis.get_scale() * ab.size).length() < 0.7:
					skipped += 1
					continue
				_add(g, mm.mesh, xf, mid, reach, mat)
	print("%s %d drawn things, %d small pieces left out" % [TAG, _shown.size(), skipped])


static func _add(g: GeometryInstance3D, mesh: Mesh, xf: Transform3D, mid: Vector3, reach: float, mat: Material) -> void:
	var box: AABB = xf * mesh.get_aabb()
	if not box.grow(reach).has_point(mid) or absf(xf.basis.determinant()) < 1e-9 or see_through(mat):
		return
	var two: bool = mat is BaseMaterial3D and (mat as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED \
		or mat is ShaderMaterial and (mat as ShaderMaterial).shader and (mat as ShaderMaterial).shader.code.contains("cull_disabled")
	_shown.append([g, box, mesh, xf.affine_inverse(), two, xf])


static func see_through(mat: Material) -> bool:
	if mat is BaseMaterial3D:
		return (mat as BaseMaterial3D).transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS] or (mat as BaseMaterial3D).blend_mode != BaseMaterial3D.BLEND_MODE_MIX
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		var code: String = (mat as ShaderMaterial).shader.code
		return code.contains("ALPHA =") and not code.contains("ALPHA_SCISSOR") or code.contains("blend_add")
	return false


## What a sight line meets: the thing, or null.
static func hit(from: Vector3, to: Vector3, near: Array, mask: int) -> GeometryInstance3D:
	for e: Array in near:
		var g: GeometryInstance3D = e[0]
		if g.layers & mask == 0 or g.transparency > 0.5 or not g.visible or not (e[1] as AABB).intersects_segment(from, to):
			continue
		var tm: TriangleMesh = _tris.get(e[2])
		if tm == null:
			tm = (e[2] as Mesh).generate_triangle_mesh()
			_tris[e[2]] = tm
		if tm == null:
			continue
		var a: Vector3 = (e[3] as Transform3D) * from
		var b: Vector3 = (e[3] as Transform3D) * to
		for k: int in 4:
			var h: Dictionary = tm.intersect_segment(a, b)
			if h.is_empty():
				break
			if e[4] or (h["normal"] as Vector3).dot(b - a) < 0.0:
				return g
			a = (h["position"] as Vector3) + (b - a).normalized() * 0.002  # a back face is not drawn
	return null


## [points of Lumi covered (0 to 5), share of the picture something fills nearer than 1.6 m, what].
static func look(cam: SphereCam, p: Patch) -> Array:
	var eye: Vector3 = cam.camera.global_position
	var mask: int = cam.camera.cull_mask
	var up: Vector3 = p.global_position.normalized()
	var side: Vector3 = cam.camera.global_basis.x
	var span := AABB(eye, Vector3.ZERO).expand(p.global_position + up).grow(1.7)
	var near: Array = _here.filter(func(e: Array) -> bool: return (e[1] as AABB).intersects(span))
	var covered: int = 0
	var who: String = ""
	for o: Vector3 in POINTS:
		var g := hit(eye, p.global_position + up * o.y + side * o.x, near, mask)
		if g:
			covered += 1
			who = str(g.get_path()).right(60)
	var filled: int = 0
	var fill_who: String = ""
	var tall: float = tan(deg_to_rad(cam.camera.fov * 0.5))
	for iy: int in 5:
		for ix: int in 7:
			var v := Vector3((ix - 3) / 3.0 * tall * 1.6, (iy - 2) / 2.0 * tall * 0.9, -1.0)
			var g := hit(eye, eye + cam.camera.global_basis * v * NEAR_FILL, near, mask)
			if g:
				filled += 1
				fill_who = str(g.get_path()).right(60)
	return [covered, filled / 35.0, who if covered >= 4 else fill_who]


## Eight metres past each eighth place at a walk, the view sideways to the way: how long he is out of
## sight, and how far the camera moves in one frame beyond Lumi's own step.
static func _walks(cam: SphereCam, p: Patch, spots: Array, planet: String) -> void:
	var frames: int = 0
	var hidden: int = 0
	var worst: float = 0.0
	var pops: int = 0
	var longest: int = 0
	var cost: int = 0
	for s: int in range(0, spots.size(), 8):
		var at: Vector3 = spots[s][0]
		var up: Vector3 = at.normalized()
		var to: Vector3 = ((spots[s][1] as Vector3) - at).slide(up).normalized()
		var way: Vector3 = to.cross(up)
		var run: int = 0
		_stand_at(at)
		for k: int in 96:
			var g: Vector3 = (at + way * (k / 96.0 * 8.0 - 4.0)).normalized() * at.length()
			p.place_on_sphere(g, way)
			if k == 0:
				cam.reset_frame(to if s % 16 == 0 else -to)
			var before: Vector3 = cam.camera.global_position - p.global_position
			cam.update_camera(DT)
			cost += cam.cost_us
			if k < 10:
				continue
			var jump: float = (cam.camera.global_position - p.global_position).distance_to(before)
			worst = maxf(worst, jump)
			if jump > 0.5:
				pops += 1
			frames += 1
			if k % 2 == 0:
				continue
			if look(cam, p)[0] >= 4 or cam.hides_target():
				hidden += 2
				run += 2
				longest = maxi(longest, run)
			else:
				run = 0
	print("%s %s walks: %d frames, hidden %d (%.1f%%), longest %.2f s, camera steps over 0.5 m: %d, largest %.2f m, %.0f us a frame" % [TAG, planet, frames,
		hidden, 100.0 * hidden / maxf(1.0, frames), longest * DT, pops, worst, float(cost) / maxf(1.0, frames)])
