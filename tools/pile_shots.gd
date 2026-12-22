extends Node
## Dev: pictures of the trash piles from the play camera. SphereJunkView adds it with
##   -- --fresh --orbit --no-intro --pile-shots=/abs/folder [--pile-clear]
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
			if p.kind == kind and p.left > 0.9 and f.hex_center(p.cell).distance_to(lumi.global_position) < 90.0 and (best == null or p.shape.w > best.shape.w):
				best = p
		if best == null:
			print("[piles] no %s near" % kind)
			continue
		var at: Vector3 = f.pile_transform(best.cell, best.shape).origin
		var u: Vector3 = at.normalized()
		var way: Vector3 = lumi.global_position - at
		way = (way - u * way.dot(u)).normalized()
		_stand((at + way * (best.shape.z + 2.6)).normalized(), -way)
		await get_tree().create_timer(1.6).timeout
		print("[piles] %s %s radius %.1f height %.1f pieces %d draws %d fps %.0f" % [kind, best.size, best.shape.z, best.shape.w, best.total,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Engine.get_frames_per_second()])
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
	await get_tree().create_timer(0.25).timeout


func _stand(d: Vector3, heading: Vector3) -> void:
	var t: SphereTerrain = _so.globe.field.terrain
	(_so.w.get("patch") as Patch).place_on_sphere(d * (t.R + t.height(d) + 0.6), heading)
	_so.cam.reset_frame(heading)
	_so.cam.snap()


func _shoot(shot: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(DevHooks.get_s("pile-shots", "/tmp").path_join(shot + ".png"))


func _find(n: Node) -> SliceOrbit:
	var w: Node = get_tree().current_scene
	var so: Variant = w.get("orbit") if w else null
	return so as SliceOrbit
