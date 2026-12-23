extends PixSplit
## Dev (`--low-split[=DIR]`, rendered, preset Low): what each saving of LowSaves is worth where Lumi
## stands. All the others stay on; the one asked about goes off, on, off, on, as in --pix-split, whose
## `--pix-seg`, `--pix-settle` and `--pix-cases` hold here too. "chip" is the time to look at.
## With DIR it saves the picture with every saving (all.png) and without each (without_NAME.png).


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
	_seg = DevHooks.get_f("pix-seg", 1.5)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp: Viewport = get_viewport()
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	print("[low] window %s, 3D scale %.2f, renderer %s" % [DisplayServer.window_get_size(), vp.scaling_3d_scale, RenderingServer.get_current_rendering_method()])
	var dir: String = DevHooks.get_s("low-split", "1")
	if dir != "1":
		DirAccess.make_dir_recursive_absolute(dir)
		await _shot(dir.path_join("all.png"))
	for name_: String in LowSaves.NAMES:
		_hold_back([name_])
		if dir != "1":
			await _shot(dir.path_join("without_%s.png" % name_))
		await _case("low " + name_, "-", _put.bind([], [name_]))
	_hold_back(LowSaves.NAMES)
	await _case("low all of them", "-", _put.bind([], LowSaves.NAMES))
	_hold_back([])
	# A step further than Low goes, to see whether it is worth the softer ground.
	await _case("further: no anisotropic reads at all", "pixel", _with(vp, &"anisotropic_filtering_level", Viewport.ANISOTROPY_DISABLED))
	print("[low] done")
	tree.quit()


func _shot(path: String) -> void:
	for i: int in 6:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(path)


func _put(now: Array, after: Array) -> Callable:
	_hold_back(now)
	return _hold_back.bind(after)


## Exactly these savings are taken back.
func _hold_back(names: Array) -> void:
	LowSaves.held.clear()
	for name_: String in names:
		LowSaves.held[name_] = true
	LowSaves.apply(get_viewport())
	for view: Node in (get_parent() as LowDetail).world.find_children("*", "SphereJunkView", true, false):
		_near_ring(view as SphereJunkView, JunkLod.near_low(LowSaves.held.has("ring")))


## The junk is sorted anew for a ring this wide. A cell keeps its full shapes a little past the edge; so
## that this does not hide the change, the ring is first drawn in by that much.
func _near_ring(view: SphereJunkView, wide: float) -> void:
	if is_equal_approx(view.near_radius, wide):
		return
	for r: float in [wide - JunkLod.HYSTERESIS, wide]:
		view.near_radius = r
		view._last_cam = Vector3.INF
		view.update_bands(get_viewport().get_camera_3d().global_position)
