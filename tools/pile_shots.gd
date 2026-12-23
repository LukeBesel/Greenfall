extends Node
## Dev: pictures of the trash piles from the play camera. SphereJunkView adds it with
##   -- --fresh --orbit --no-intro --pile-shots=/abs/folder [--pile-clear] [--pile-kinds=a,b] [--pile-cam]
## It walks out of the landing yard, then stands Lumi in front of the biggest heap of each kind.
## --pile-tour instead: for judging the look before and after a change. HEAPS heaps (one of a kind first),
##   always from the same places: near, hand (1.4 m), 12 m, 35 m, half taken, at night, and "far" and
##   "far_near", the same long shot with the far meshes and with the near ones. Prints what each costs.
##   [--pile-tour=HEAPS] [--pile-out=METRES from the landing yard]
## --pile-clear also empties each heap in three steps, with a picture of every step.

var _so: SliceOrbit


func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	while Loader.active:
		await get_tree().create_timer(0.5).timeout
	_so = _find(get_tree().root)
	if _so == null:
		return
	var f: SphereField = _so.globe.field
	var lumi: Patch = _so.w.get("patch")
	var start: Vector3 = lumi.global_position.normalized()
	var frame: Basis = SphereGrid.frame(start)
	await get_tree().create_timer(3.0).timeout
	if DevHooks.has("pile-tour"):
		await _tour(f, start, frame)
		get_tree().quit()
		return
	await _shoot("yard")
	_stand((start + frame.x * (float(DevHooks.get_s("pile-out", "130")) / f.grid.radius_m)).normalized(), frame.x)
	await get_tree().create_timer(5.0).timeout
	for kind: String in (DevHooks.get_s("pile-kinds", "").split(",", false) if DevHooks.has("pile-kinds") else PackedStringArray(TrashPiles.data()["kinds"].keys())):
		var best: TrashPiles.Pile = null
		for p: TrashPiles.Pile in f.all_piles:
			if kind.is_valid_int():  # --pile-kinds=CELL,CELL: the same heaps again (before and after)
				if p.cell == int(kind):
					best = p
			elif p.kind == kind and p.left > 0.9 and f.hex_center(p.cell).distance_to(lumi.global_position) < 90.0 and (best == null or p.total > best.total):
				best = p
		if best == null:
			print("[piles] no %s near" % kind)
			continue
		var at: Vector3 = f.pile_transform(best.cell, best.shape).origin
		var u: Vector3 = at.normalized()
		var way: Vector3 = lumi.global_position - at
		way = (way - u * way.dot(u)).normalized()
		var side: Vector3 = u.cross(way).normalized()
		var reach: float = best.reach if "reach" in best else best.shape.z
		var top: float = best.top if "top" in best else best.shape.w
		if DevHooks.has("pile-cam"):  # own camera: the heap whole, Lumi beside it for size
			_stand((at + side * (reach + 1.0)).normalized(), way)
			var back: float = maxf(reach, best.shape.z * 0.7) + float(DevHooks.get_s("pile-back", "4.5"))
			var g: Vector3 = _ground((at + way * back).normalized())
			_cam().look_at_from_position(g + u * 1.7, _ground(u) + u * 0.5, u)
		else:
			_stand((at + way * (reach + 2.4) + side * 1.3).normalized(), (-way - side * 0.25).normalized())
		await get_tree().create_timer(1.6).timeout
		print("[piles] %s cell %d %s %s radius %.1f height %.1f pieces %d draws %d prims %d objects %d fps %.0f" % [kind, best.cell, best.kind, best.size, reach, top, best.total,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Engine.get_frames_per_second()])
		if "pids" in best:
			var stacked: int = 0
			for pid: int in best.pids:
				stacked += 1 if f.piece_alive[pid] == 1 and f.piece_embed[pid] > 0.0 else 0
			print("[piles] %s stacked %d of %d" % [kind, stacked, best.total])
		await _shoot(kind)
		if DevHooks.has("pile-clear"):
			for step: int in 3:
				await _take(f, best, int(best.total / 3.0) + 1)
				await _shoot("%s_%d" % [kind, step + 1])
	get_tree().quit()


func _take(f: SphereField, p: TrashPiles.Pile, n: int) -> void:
	for pid: int in f.pieces_in(p.cell).duplicate():
		if n > 0 and f.pile_of(pid) == p and f.piece_alive[pid] == 1:
			n -= 1
			_so.collect_piece(pid)
			if n % 4 == 0:
				await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout  # what lay on them has come down


func _stand(d: Vector3, heading: Vector3) -> void:
	var t: SphereTerrain = _so.globe.field.terrain
	(_so.w.get("patch") as Patch).place_on_sphere(d * (t.R + t.height(d) + 0.6), heading)
	_so.cam.reset_frame(heading)
	_so.cam.snap()


func _ground(d: Vector3) -> Vector3:
	var t: SphereTerrain = _so.globe.field.terrain
	return d * (t.R + t.height(d))


var _own: Camera3D
func _cam() -> Camera3D:
	if _own == null:
		_own = Camera3D.new()
		_own.fov = 60.0
		_own.far = 3000.0
		get_tree().root.add_child(_own)
	_own.make_current()
	return _own


func _shoot(shot: String) -> void:
	if DisplayServer.get_name() == "headless":  # numbers only
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(DevHooks.get_s("pile-shots", "/tmp").path_join(shot + ".png"))


func _find(n: Node) -> SliceOrbit:
	var w: Node = get_tree().current_scene
	var so: Variant = w.get("orbit") if w else null
	return so as SliceOrbit


func _tour(f: SphereField, start: Vector3, frame: Basis) -> void:
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	_stand((start + frame.x * (float(DevHooks.get_s("pile-out", "130")) / f.grid.radius_m)).normalized(), frame.x)
	await get_tree().create_timer(5.0).timeout
	var here: Vector3 = (_so.w.get("patch") as Patch).global_position
	var heaps: Array[TrashPiles.Pile] = []
	var all: Array[TrashPiles.Pile] = []
	for p: TrashPiles.Pile in f.all_piles:
		if p.left > 0.9 and p.total >= 12 and f.hex_center(p.cell).distance_to(here) < 70.0:
			all.append(p)
	all.sort_custom(func(a: TrashPiles.Pile, b: TrashPiles.Pile) -> bool: return a.total > b.total if a.total != b.total else a.cell < b.cell)
	var want: int = int(DevHooks.get_f("pile-tour", 5.0))
	if want < 2:  # the bare flag
		want = 5
	for again: bool in [false, true]:
		for p: TrashPiles.Pile in all:
			if heaps.size() < want and not heaps.has(p) and (again or not heaps.any(func(q: TrashPiles.Pile) -> bool: return q.kind == p.kind)):
				heaps.append(p)
	_gaps(f, here)
	for i: int in heaps.size():
		var p: TrashPiles.Pile = heaps[i]
		var at: Vector3 = f.pile_transform(p.cell, p.shape).origin
		var u: Vector3 = at.normalized()
		var side: Vector3 = SphereGrid.frame(u).x
		_stand((at + side.rotated(u, 2.2) * (p.reach + 1.2)).normalized(), -side.rotated(u, 2.2))
		await _sun(at, 0.42)
		await get_tree().create_timer(3.0).timeout
		var nm: String = "%d_%s" % [i, p.kind]
		print("[piles] tour %s cell %d %s pieces %d reach %.1f top %.1f" % [nm, p.cell, p.size, p.total, p.reach, p.top])
		await _from(nm + "_near", at, side, p.reach + 2.4, 1.6, p.top * 0.4, 60.0)
		await _from(nm + "_hand", at, side, p.reach + 0.7, 1.4, 0.35, 50.0)
		await _from(nm + "_12m", at, side, 12.0, 2.2, 0.5, 50.0)
		if i < 3:
			await _from(nm + "_far", at, side, 41.0, 3.0, 0.5, 14.0)
			var v: SphereJunkView = get_parent() as SphereJunkView
			var was := Vector2(v.near_radius, v.heavy_radius)
			v.near_radius = 1e9
			v.heavy_radius = 1e9
			v._last_cam = Vector3(INF, INF, INF)
			await _from(nm + "_far_near", at, side, 41.0, 3.0, 0.5, 14.0)
			v.near_radius = was.x
			v.heavy_radius = was.y
			v._last_cam = Vector3(INF, INF, INF)
			await _from(nm + "_35m", at, side, 35.0, 3.0, 0.5, 55.0)
			await _sun(at, 0.0)
			await _from(nm + "_night", at, side, p.reach + 2.4, 1.6, p.top * 0.4, 60.0)
			await _from(nm + "_night12m", at, side, 12.0, 2.2, 0.5, 50.0)
			await _sun(at, 0.42)
		await _take(f, p, int(p.total * 0.5))
		await _from(nm + "_half", at, side, p.reach + 2.4, 1.6, p.top * 0.4, 60.0)


## One picture of a heap from `back` metres on its `side`, turned until nothing solid stands between.
func _from(shot: String, at: Vector3, side: Vector3, back: float, up_m: float, aim_m: float, fov: float) -> void:
	var u: Vector3 = at.normalized()
	var aim: Vector3 = at + u * (aim_m + 0.9)
	var cam: Camera3D = _cam()
	cam.fov = fov
	for k: int in 12:
		var g: Vector3 = _ground((at + side.rotated(u, k * PI / 6.0) * back).normalized())
		cam.look_at_from_position(g + u * up_m, at + u * aim_m, u)
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position.lerp(aim, clampf(1.0 - 4.5 / back, 0.3, 1.0)))
		if get_viewport().find_world_3d().direct_space_state.intersect_ray(q).is_empty():
			break
	await get_tree().create_timer(1.2).timeout
	print("[piles] %s draws %d prims %d" % [shot, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	await _shoot(shot)


func _sun(at: Vector3, t: float) -> void:
	var sky: SkyDirector = _so.w.get("sky_director")
	if sky:
		sky.frozen = true
		sky.time_of_day = t
		sky.spin = sky.phase_for(t, at)
	await get_tree().create_timer(0.3).timeout


## Every loose piece near `here` as drawn, against the ground as drawn (a ray at the chunk's own
## triangles): how far its lowest side hangs, how much of it is under, and how far the drawn ground
## is from the height the field seats pieces by.
func _gaps(f: SphereField, here: Vector3) -> void:
	var v: SphereJunkView = get_parent() as SphereJunkView
	var space: PhysicsDirectSpaceState3D = v.get_world_3d().direct_space_state
	var worst: Array = []
	var off: Array[float] = []
	var n: int = 0
	var deep: int = 0
	var paved: int = 0
	for c: int in f.grid.cells_within(here, 45.0, f.grid.cell_at(here.normalized())):
		if f.hex_water[c] == 1:
			continue
		for pid: int in f.pieces_in(c):
			if f.piece_alive[pid] == 0 or f.piece_embed[pid] > 0.0 or v._where[pid] == 0:
				continue
			var xf: Transform3D = v._xf(pid, true)
			if v._street_lift[pid] > 0.0:  # on the paving, which the rays do not meet: counted apart
				paved += 1
				continue
			var g: int = v._grp[pid]
			var low: float = INF
			var high: float = -INF
			var hang: float = -INF
			var u0: Vector3 = xf.origin.normalized()
			var pts: Array = []
			for q: Vector3 in JunkLooks.feet(f.piece_model[pid], v._g_look[g]):
				var w: Vector3 = xf * q
				var u: Vector3 = w.normalized()
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(w + u * 6.0, w - u * 6.0, PhysLayers.WORLD))
				if hit.is_empty():
					continue
				var over: float = w.length() - (hit.position as Vector3).length()
				low = minf(low, over)
				high = maxf(high, over)
				pts.append([(w - xf.origin).dot(u0), over])
				if pts.size() == 1:
					off.append((hit.position as Vector3).length() - f.terrain.R - f.terrain.height(u))
			if pts.is_empty():
				continue
			n += 1
			var base: float = INF
			for e: Array in pts:
				base = minf(base, e[0])
			for e: Array in pts:  # the side of its base that hangs highest
				if e[0] < base + 0.04:
					hang = maxf(hang, e[1])
			deep += 1 if high < 0.03 else 0
			worst.append([hang, low, high, f.piece_model[pid], v._g_look[g], f.piece_pose[pid]])
	worst.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	off.sort()
	print("[piles] gaps: %d loose pieces, %d wholly under, lowest point over 3 cm up: %d, a side over 10 cm up: %d; ground off by %.3f .. %.3f" % [n, deep,
		worst.filter(func(a: Array) -> bool: return a[1] > 0.03).size(), worst.filter(func(a: Array) -> bool: return a[0] > 0.1).size(), off[0] if off else 0.0, off[-1] if off else 0.0])
	print("[piles] gaps: %d more lie on street paving, not measured" % paved)
	for e: Array in worst.slice(0, 8):
		print("[piles] gap side %.2f low %.2f high %.2f %s look '%s' pose %d" % e)
	var by_high: Array = worst.duplicate()
	by_high.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
	for e: Array in by_high.slice(0, 8):
		print("[piles] gap sunk: side %.2f low %.2f high %.2f %s look '%s' pose %d" % e)
	var by_low: Array = worst.duplicate()
	by_low.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for e: Array in by_low.slice(0, 8):
		print("[piles] gap low: side %.2f low %.2f high %.2f %s look '%s' pose %d" % e)
