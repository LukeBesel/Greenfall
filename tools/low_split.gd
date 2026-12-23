extends PixSplit
## Dev (`--low-split[=DIR]`, rendered, preset Low): what each saving of LowSaves is worth on the graphics
## chip. All the others stay on; the one asked about is switched off, on, on, off, and so on, so that a
## slow drift of the machine cancels out. Each pair is printed: the pairs of "nothing (noise)", first and
## last at each place, show how much a pair differs by itself.
##   --low-views=yard,street  where to measure: where Lumi stands (the default) and a street with much
##                            wall in view (the one of --tri-split)
##   --low-pairs=N            pairs a case (default 4)
##   --pix-seg, --pix-settle, --pix-cases  as in --pix-split
## With DIR it saves the picture with every saving (PLACE_all.png) and without each (PLACE_without_NAME.png).

const RINGS: Array[float] = [23.0, 20.0]  # widths of the ring of full junk, each against the old one

var _worst: float = 0.0  # the most a pair of "nothing" differed by


func _run() -> void:
	var tree: SceneTree = get_tree()
	var w: Node = (get_parent() as LowDetail).world
	while bool(w.get("building")) or Loader.busy():
		await tree.process_frame
	await DevHooks.wait_wall_for(DevHooks.get_f("pix-settle", SETTLE_S))
	if Settings.quality != Settings.Quality.LOW:
		print("[low] these savings are for the preset Low (--quality=0)")
		tree.quit()
		return
	_seg = DevHooks.get_f("pix-seg", 1.2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp: Viewport = get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	print("[low] window %s, 3D scale %.2f, renderer %s, the game's ring %.0f m" % [DisplayServer.window_get_size(), vp.scaling_3d_scale, RenderingServer.get_current_rendering_method(), JunkLod.near_low()])
	for place: String in DevHooks.get_s("low-views", "yard").split(","):
		if place == "street":
			if not _go_to_street(w):
				print("[low] the start town is not built, no street to look at")
				continue
			await DevHooks.wait_wall_for(3.0)
		await _place(place)
	print("[low] done")
	tree.quit()


func _place(place: String) -> void:
	var dir: String = DevHooks.get_s("low-split", "1")
	var shots: String = "" if dir == "1" else dir.path_join(place + "_")
	if shots != "":
		DirAccess.make_dir_recursive_absolute(dir)
		await _shot(shots + "all.png")
	var nothing := func() -> Callable: return func() -> void: pass
	_worst = 0.0
	await _case(place + " nothing (noise)", "", nothing)
	for name_: String in LowSaves.NAMES:
		_hold_back([name_])
		if shots != "":
			await _shot(shots + "without_%s.png" % name_)
		if name_ != "ring":
			await _case("%s %s" % [place, name_], "", _put.bind([], [name_]))
			continue
		for wide: float in RINGS:
			if shots != "":
				_hold_back([], wide)
				await _shot(shots + "ring_%.0f.png" % wide)
				_hold_back([name_])
			await _case("%s ring %.0f -> %.0f m" % [place, JunkLod.near_low(true), wide], "", _put.bind([], [name_], wide))
	_hold_back(LowSaves.NAMES)
	await _case(place + " all of them", "", _put.bind([], LowSaves.NAMES))
	_hold_back([])
	# A step further than Low goes, to see whether it is worth the softer ground.
	await _case(place + " further: aniso off", "", _with(get_viewport(), &"anisotropic_filtering_level", Viewport.ANISOTROPY_DISABLED))
	await _case(place + " nothing (noise) again", "", nothing)
	print("[low] %s: with nothing switched a pair differed by up to %.2f ms" % [place, _worst])


## In place of PixSplit's: that one prints pairs of whole frames, which the processor holds up here.
func _case(label: String, _kind: String, apply: Callable, _hide: bool = false) -> void:
	var noise: bool = label.contains("noise")
	var only: String = DevHooks.get_s("pix-cases", "")
	if only != "" and not noise and not Array(only.to_lower().split(",")).any(func(word: String) -> bool: return label.to_lower().contains(word)):
		return
	var sum: Array[float] = [0.0, 0.0, 0.0, 0.0]  # off: frame, chip, triangles, draws
	var sum_on: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var pairs := PackedStringArray()
	var n: int = maxi(1, int(DevHooks.get_f("low-pairs", 4.0)))
	var undo := Callable()
	for i: int in n:
		var off: Array[float]
		var on: Array[float]
		if i % 2 == 0:
			off = await _hold()
			undo = apply.call()
			on = await _hold()
		else:
			on = await _hold()
			undo.call()
			undo = Callable()
			off = await _hold()
		pairs.append("%.2f" % (off[1] - on[1]))
		if noise:
			_worst = maxf(_worst, absf(off[1] - on[1]))
		for k: int in 4:
			sum[k] += off[k] / n
			sum_on[k] += on[k] / n
	if undo.is_valid():
		undo.call()
	print("[low] %-28s chip %6.2f -> %6.2f ms, saves %5.2f (pairs %s)  frame saves %5.2f  tris %5dk -> %5dk  draws %4d -> %4d" % [
		label, sum[1], sum_on[1], sum[1] - sum_on[1], ", ".join(pairs), sum[0] - sum_on[0],
		int(sum[2] / 1000.0), int(sum_on[2] / 1000.0), int(sum[3]), int(sum_on[3])])


## The street of --tri-split and --pix-split: 2.2 m up, along a row of houses in the start town.
func _go_to_street(w: Node) -> bool:
	var sites: SiteManager = (get_parent() as LowDetail).sites
	var p: SitePrefab = sites.prefab(0)
	if p == null:
		return false
	var frame := Transform3D(p.global_basis.orthonormalized(), p.global_position)
	var eye := Vector3(-30.0, 2.2, 40.0)
	var wp: Vector3 = frame * Vector3(eye.x, 0.0, eye.z)
	eye.y += (frame.affine_inverse() * sites.terrain.ground(wp.normalized())).y
	var cam := Camera3D.new()
	cam.fov = 55.0
	cam.far = 4000.0
	w.add_child(cam)
	cam.make_current()
	cam.global_transform = frame * Transform3D(Basis.IDENTITY, eye)
	cam.look_at(frame * Vector3(10.0, 1.6, 0.0), frame.basis.y)
	return true


func _shot(path: String) -> void:
	for i: int in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)


func _put(now: Array, after: Array, ring: float = 0.0) -> Callable:
	_hold_back(now, ring)
	return _hold_back.bind(after)


## Exactly these savings are taken back. `ring`: another width than the game's for the full junk.
func _hold_back(names: Array, ring: float = 0.0) -> void:
	LowSaves.held.clear()
	for name_: String in names:
		LowSaves.held[name_] = true
	LowSaves.apply(get_viewport())
	var wide: float = ring if ring > 0.0 else JunkLod.near_low(LowSaves.held.has("ring"))
	for view: Node in (get_parent() as LowDetail).world.find_children("*", "SphereJunkView", true, false):
		_near_ring(view as SphereJunkView, wide)


## The junk is sorted anew for a ring this wide. A cell keeps its full shapes a little past the edge; so
## that this does not hide the change, the ring is first drawn in by that much.
func _near_ring(view: SphereJunkView, wide: float) -> void:
	if is_equal_approx(view.near_radius, wide):
		return
	for r: float in [wide - JunkLod.HYSTERESIS, wide]:
		view.near_radius = r
		view._last_cam = Vector3.INF
		view.update_bands(get_viewport().get_camera_3d().global_position)
