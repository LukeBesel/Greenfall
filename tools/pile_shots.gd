extends Node
## Dev: pictures of the trash piles from the play camera. SphereJunkView adds it with
##   -- --fresh --orbit --no-intro --pile-shots=/abs/folder [--pile-clear] [--pile-kinds=a,b] [--pile-cam]
## It walks out of the landing yard, then stands Lumi in front of the biggest heap of each kind.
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
