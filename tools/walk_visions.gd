extends Node
## Tunes in every old TV of a planet on the real globe (story/vision_tvs.gd loads it):
##   godot [--headless] --path . -- --fresh --orbit --no-intro --planet-start=<id> --orbit-planet=<id> --walk-visions --save-dir=walk_visions
## At each base with a TV: it stands on open ground, says so when Lumi is near, E tunes it in, the picture
## comes, Esc leaves it at once without a menu behind it, Lumi can walk, the vision is kept once and the set
## goes dark. The last one is watched to its end. Then it saves. Loaded again without --fresh and with
## --walk-visions=reload, every find and every TV's place is still there. Prints [walk-visions] lines and
## exits 1 on a failure. Rendered with --walk-visions-shots=/abs/dir it saves a picture at each step.

var _w: Node
var _fails: Array[String] = []
var _dir: String


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_w = get_parent()
	_dir = DevHooks.get_s("walk-visions-shots", "")
	_run()


func _run() -> void:
	while Loader.busy() or _w.get("patch") == null or _w.get("objectives") == null or _w.get("codex") == null:
		await get_tree().process_frame
	await _wait(3.0)
	var slots: Array = VisionTvs.slots()
	_check(not slots.is_empty(), "%s has old TVs" % VisionTvs.here())
	if DevHooks.get_s("walk-visions", "") == "reload":
		_reloaded(slots)
		_done()
		return
	_check(VisionTvs.found_ids().is_empty(), "nothing found at the start")
	for i: int in slots.size():
		await _one(int((slots[i] as Dictionary)["site"]), i == slots.size() - 1)
	_check(VisionTvs.found_ids(VisionTvs.here()).size() == slots.size(), "all %d are kept" % slots.size())
	_check(SaveManager.save_game(), "saved")
	_done()


func _one(site: int, to_the_end: bool) -> void:
	var so: SliceOrbit = _w.get("orbit")
	if site != 0:
		_check(await (so.sites as OrbitSites).hop_to(site), "flown to base %d" % site)
	var tvs: Array = [null]
	_check(await _until(func() -> bool:
		tvs[0] = so.hub_frame.node(VisionTvs.HOST_KEY) if so.hub_frame else null
		return tvs[0] is VisionTvs and (tvs[0] as VisionTvs).hub_index == site and is_instance_valid((tvs[0] as VisionTvs).tv), 40.0), "base %d has its TV" % site)
	var v: VisionTvs = tvs[0] as VisionTvs
	if v == null or not is_instance_valid(v.tv):
		return
	var id: String = v.vision_id
	var lumi: Patch = _w.get("patch")
	var up: Vector3 = OrbitUp.up(v.tv.global_position)
	var out: Vector3 = v.tv.global_basis.z.slide(up).normalized()
	var at: Vector3 = (_w.get("field") as SphereField).terrain.ground((v.tv.global_position + out * 1.9).normalized())
	_check((v.tv.global_position - at).length() < 3.0, "%s stands on the ground, %.0f m from the pad" % [id, VisionTvs._flat(v.tv.position)])
	_check(not VisionTvs.kept_free(VisionTvs.slots()[VisionTvs.slot_of(site)], v.tv.position), "%s keeps off the ground the base needs, at %s" % [id, str(v.tv.position.snapped(Vector3.ONE))])
	lumi.place_on_sphere(at + up * 0.3, -out)
	so.cam.reset_frame(-out)
	var items: Interactables = _w.get("interactables")
	_check(await _until(func() -> bool: return items.prompt(lumi.global_position) == tr("E   Tune in the old TV"), 20.0), "%s asks to be tuned in: %s" % [id, items.prompt(lumi.global_position)])
	await _shot(id + "_tv", 3.0)
	await _press("interact")
	if not VisionPlayer.playing():
		_check(false, "E tunes %s in" % id)
		return
	var p: VisionPlayer = VisionPlayer.current
	_check(p.id == id and not (lumi.input as PlayerInput).enabled, "E tunes %s in and Lumi stands still" % id)
	_check(await _until(func() -> bool: return not is_instance_valid(p) or p.phase == VisionPlayer.Phase.PLAY, 60.0) and is_instance_valid(p), "%s: the picture comes" % id)
	if not is_instance_valid(p):
		return
	await _shot(id + "_on", 4.0)
	if to_the_end:
		_check(await _until(func() -> bool: return not VisionPlayer.playing(), 90.0), "%s ends by itself" % id)
	else:
		await _wait(1.0)
		await _press("ui_cancel")
		_check(await _until(func() -> bool: return not VisionPlayer.playing(), 3.0), "Esc leaves %s at once" % id)
	await _wait(0.5)
	_check(not so.any_screen_open() and not get_tree().paused, "no menu opens behind it")
	_check((lumi.input as PlayerInput).enabled, "Lumi can walk on")
	_check(VisionTvs.is_found(id), "%s is kept" % id)
	_check(await _until(func() -> bool: return not v._light.visible, 2.0), "the set goes dark")
	_check(items.prompt(lumi.global_position) == tr("E   Watch it again"), "and can be watched again")


## The second launch, on the first one's save.
func _reloaded(slots: Array) -> void:
	_check(VisionTvs.found_ids(VisionTvs.here()).size() == slots.size(), "after a restart all %d are kept" % slots.size())
	for s: Dictionary in slots:
		var at: Dictionary = VisionTvs.saved_spot(int(s["site"]))
		_check(not at.is_empty() and VisionTvs.is_found(str(at.get("vision", ""))), "base %d's TV has its place" % int(s["site"]))
	(_w.get("orbit") as SliceOrbit).open_codex("codex")
	var cx: CodexScreen = _w.get("codex")
	for s: Dictionary in slots:
		var nm: String = tr(str(VisionTvs.vision(str(VisionTvs.saved_spot(int(s["site"])).get("vision", ""))).get("name", "?")))
		_check(cx.find_children("*", "Button", true, false).any(func(b: Node) -> bool: return (b as Button).text.ends_with(".  " + nm)), "the Codex lists %s" % nm)


func _press(action: String) -> void:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			for down: bool in [true, false]:
				var e: InputEventKey = ev.duplicate()
				e.pressed = down
				Input.parse_input_event(e)
				Input.flush_buffered_events()
				await get_tree().process_frame
			break
	await get_tree().process_frame


func _until(ok: Callable, most_s: float) -> bool:
	var t: float = 0.0
	while t < most_s:
		if ok.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return bool(ok.call())


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _check(ok: bool, what: String) -> void:
	print("[walk-visions] %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


func _shot(id: String, settle_s: float) -> void:
	if _dir == "" or DisplayServer.get_name() == "headless":
		return
	await _wait(settle_s)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_dir)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_dir, id])


func _done() -> void:
	print("[walk-visions] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
	get_tree().quit(0 if _fails.is_empty() else 1)
