class_name WalkTreasures
extends RefCounted
## [treasures] Lucas, 8 Dec 2026: "add a few collectibles you store for later", serious ones next to
## the silly curiosities, and "finding cds that unlock ability to play songs whenever".
## A new game played with real keys and mouse clicks (the reloads are tools/walk_home.gd's):
##   1. Landing Yard's treasure (the tin rocket) has a saved spot near the pad, on ground Lumi can
##      reach, under the trash: hidden, and nothing to pick up standing on it;
##   2. its hex comes clean: it shows; walking up with the move keys brings the glint and the
##      "Pick up" prompt; E lifts it in, it is kept, the one line says where (the Codex, whose
##      Collection tab lists it), it is gone from the ground;
##   3. Pause > Keepsakes (clicks) opens on the Treasures tab with its card;
##   4. quit and Continue: still kept, not lying there again, the spot the same;
##   5. Sunbaked by the pad then a hop to Garden Row. Its hidden CD lies under the trash. With E the song is
##      found for good, the line names the radio key, and the radio lists it;
##   6. kill and Continue: the CD stays found and is not lying there again.
## --walk-treasures[=S] (after S s, default 8): [walk-treasures] lines, exit 1 on a failure.
## tools/check_exit.sh runs it.

static var _fails: Array[String] = []
static var _toasts: Array[String] = []
static var _live: bool = false


static func run_dev(p_so: SliceOrbit) -> void:
	if _live:  # a reload built a new world: the running walk picks it up (WalkHome._reload)
		WalkHome._reborn = p_so
		return
	_live = true
	WalkHome._bind(p_so)
	var tree: SceneTree = WalkHome.tree
	await tree.create_timer(DevHooks.get_f("walk-treasures", 8.0)).timeout
	if not await WalkHome._wait_world():
		print("[walk-treasures] FAIL: no objectives / Lumi")
		tree.quit(1)
		return
	EventBus.toast.connect(func(t: String, _k: String) -> void: _toasts.append(TranslationServer.translate(t)))
	for k: int in 1200:  # WREN's brief reveals the card (the reload compares the card)
		if WalkHome.ob.revealed:
			break
		await tree.create_timer(0.25).timeout
	await tree.create_timer(1.0).timeout

	# 1. The first treasure: planned, saved, under the trash.
	var e: Dictionary = await _entry("tin_rocket")
	_check(not e.is_empty(), "Landing Yard's treasure is placed")
	if e.is_empty():
		return _done()
	var spots: Dictionary = GameState.flags.get("treasure_spots", {})
	_check(spots.has("tin_rocket"), "its spot is saved")
	var spot0: Array = (spots.get("tin_rocket", {}) as Dictionary).get("pos", [])
	var n: Node3D = e["node"]
	var tr_: Treasures = n.get_parent() as Treasures
	var at: Vector3 = n.global_position
	var from_pad: float = Vector2(n.position.x, n.position.z).length()
	_check(from_pad <= 50.0, "it lies near the Landing Yard pad (%.0f m)" % from_pad)
	var reach: TargetReach = TargetReach.for_world(WalkHome.w, true)
	_check(reach != null and reach.escapes(at.normalized()), "it lies on ground Lumi can reach")
	var hid: int = int(e["hex"])
	_check(hid >= 0 and not WalkHome.w.field.is_clean(hid), "its hex starts under the trash")
	_check(not n.visible, "under the trash it is hidden")
	WalkHome._stand(at + _side(at) * 1.0, at)
	await WalkHome._frames(6)
	_check(not _prompt().contains(TranslationServer.translate("Tin Rocket")), "standing on the trash there is nothing to pick up ('%s')" % _prompt())

	# 2. Its hex comes clean; walk up and press E.
	(WalkHome.w.field as SphereField).force_clean(hid)
	EventBus.hex_cleaned.emit(hid, WalkHome.w.field.hex_center(hid), BigNum.new(0.0))
	await WalkHome.tree.create_timer(1.2).timeout
	_check(n.visible, "the hex clean: the tin rocket shows")
	WalkHome._stand(at + _side(at) * 7.0, at)
	await WalkHome._frames(6)
	var glinted: bool = false
	for j: int in int((Treasures.GLINT_PERIOD_S + 1.0) * 10.0):  # 7 m off: within one period it catches the light
		var g0: Node3D = n.get_node_or_null("Glint") as Node3D
		glinted = glinted or (g0 != null and g0.visible)
		if glinted:
			break
		await tree.create_timer(0.1).timeout
	var prompted: bool = false
	var held: Dictionary = {}
	# [merge] The town round the yard changed (Bellford, base looks): from the north a wall can stand
	# between Lumi and the find. Walk up from the north first, then from the other three sides.
	var up_at: Vector3 = at.normalized()
	for side_k: int in 4:
		if prompted:
			break
		if side_k > 0:
			_release(held)
			held = {}
			WalkHome._stand(at + _side(at).rotated(up_at, side_k * PI * 0.5) * 7.0, at)
			await WalkHome._frames(6)
		for j: int in 160:  # the move keys as the camera sees it, until the prompt shows
			var g: Node3D = n.get_node_or_null("Glint") as Node3D
			glinted = glinted or (g != null and g.visible)
			if _prompt().contains(TranslationServer.translate("Tin Rocket")):
				prompted = true
				break
			_steer(at, held)
			await tree.create_timer(0.1).timeout
		if not prompted:
			print("[walk-treasures]   from side %d no prompt (%.1f m off)" % [side_k, WalkHome.p.global_position.distance_to(at)])
	_release(held)
	await WalkHome._frames(4)
	_check(glinted, "walking up, it catches the light")
	_check(prompted, "next to it the prompt says to pick it up ('%s', %.1f m)" % [_prompt(), WalkHome.p.global_position.distance_to(at)])
	_toasts.clear()
	await WalkHome._tap("interact")
	await tree.create_timer(Treasures.LIFT_S + 0.8).timeout
	_check(Treasures.is_found("tin_rocket"), "E keeps it")
	_check(not is_instance_valid(n), "it is gone from the ground")
	# [fold] The integration snapshot announces a find as new for the Collection, in the Codex
	# (story/treasures.gd _kept); the HUD puts the player's Codex key in place of {open_codex}.
	var line: String = TranslationServer.translate("New for your Collection: %s. See it in the Codex ({open_codex}).") % TranslationServer.translate("Tin Rocket")
	_check(line in _toasts and _toasts.size() <= 2, "one line says where it is kept (%s)" % str(_toasts))
	var shown: String = Objectives.glyphs(line)
	_check(not shown.contains("{") and shown.contains("[%s]" % Settings.glyph("open_codex")), "on screen the line names the Codex key ('%s')" % shown)
	# The Codex the line names (its key, then a click on Collection) lists the tin rocket as found.
	var cx: CodexScreen = WalkHome.w.get("codex") as CodexScreen
	await WalkHome._tap("open_codex")
	await WalkHome._pframes(6)
	_check(cx != null and cx.is_open, "the Codex key opens the Codex")
	if cx and cx.is_open:
		await WalkHome._click(cx._tab_buttons.get("collection") as Button)
		await WalkHome._pframes(6)
		var listed: bool = false
		for b: Node in cx.find_children("*", "Button", true, false):
			if b.has_meta("exhibit") and str((b.get_meta("exhibit") as Dictionary).get("id", "")) == "tin_rocket":
				listed = Museum.progress(b.get_meta("exhibit")).x > 0 and (b as Button).is_visible_in_tree()
		_check(listed, "its Collection tab lists the tin rocket as found")
		await WalkHome._tap("open_codex")
		await WalkHome._pframes(6)
		_check(not cx.is_open, "the Codex key closes it again")
	_check(_prompt() == "" or not _prompt().contains(TranslationServer.translate("Tin Rocket")), "no prompt is left")
	_check(tr_.placed.is_empty() or tr_.placed.all(func(x: Dictionary) -> bool: return x["id"] != "tin_rocket"), "the base no longer lists it")

	# 3. Pause > Keepsakes, with clicks.
	await WalkHome._tap("pause")
	await WalkHome._pframes(6)
	var pm: PauseMenu = WalkHome.w.get("pause_menu") as PauseMenu
	var kb: Button = pm.find_child("KeepsakesBtn", true, false) as Button if pm else null
	_check(kb != null and kb.is_visible_in_tree(), "Pause shows Keepsakes once something is kept")
	if kb and kb.is_visible_in_tree():
		await WalkHome._click(kb)
		await WalkHome._pframes(6)
		var ep: ExtrasPanel = WalkHome.w.get_node_or_null("ExtrasPanel") as ExtrasPanel
		_check(ep != null and ep.is_open and ep.tab == "treasures", "Keepsakes opens on Treasures (tab %s)" % (ep.tab if ep else "-"))
		_check(TreasureShelf.selected == "tin_rocket", "the shelf shows the tin rocket")
		if ep:
			ep.close_panel()
	await WalkHome._pframes(4)
	if pm and pm.is_open:
		pm.close_menu()
	await WalkHome._pframes(4)

	# 4. Quit and Continue.
	if not await WalkHome._reload("treasure kept", func() -> Dictionary: return _state()):
		return _done()
	await tree.create_timer(2.0).timeout
	_check(Treasures.is_found("tin_rocket"), "after Continue it is still kept")
	var e2: Dictionary = await _entry("tin_rocket", 6)
	_check(e2.is_empty(), "after Continue it is not lying there again")
	var spots2: Dictionary = GameState.flags.get("treasure_spots", {})
	_check(str((spots2.get("tin_rocket", {}) as Dictionary).get("pos", [])) == str(spot0), "the saved spot is the same")

	# 5. Collect Sunbaked at the pad before looking for Garden Row's hidden CD.
	if not Tunes.first_cd_found():
		var first: Vector3 = await WalkRadio._disc(5)
		_check(first.is_finite(), "Sunbaked lies by the pad")
		if not first.is_finite():
			return _done()
		WalkHome._stand(first, first + _side(first))
		await tree.create_timer(1.5).timeout
	_check(Tunes.first_cd_found() and Tunes.is_found("sunbaked"), "the first CD is Sunbaked")
	var cds: Array[Dictionary] = Treasures.cds("verdance")
	var cd: Dictionary = {}
	for d: Dictionary in cds:
		if int(d["site"]) == 9:
			cd = d
	_check(not cd.is_empty(), "a CD hides at Garden Row")
	if cd.is_empty():
		return _done()
	var song: String = str(cd["cd"])
	var sites: OrbitSites = WalkHome.so.get("sites") as OrbitSites
	var ok: bool = await sites.hop_to(9) if sites else false
	_check(ok, "the rocket hop to Garden Row")
	WalkHome.p = WalkHome.w.get("patch") as Patch
	await tree.create_timer(2.0).timeout
	var c: Dictionary = await _entry(str(cd["id"]))
	_check(not c.is_empty(), "Garden Row's CD is placed")
	if c.is_empty():
		return _done()
	var cn: Node3D = c["node"]
	var cat: Vector3 = cn.global_position
	_check(not cn.visible and not Tunes.is_found(song), "the CD lies under the trash, not found yet")
	_check(Tunes.radio_open(), "the radio opened when Lumi found Sunbaked")
	(WalkHome.w.field as SphereField).force_clean(int(c["hex"]))
	await tree.create_timer(1.2).timeout
	_check(cn.visible, "its hex clean: the CD shows")
	WalkHome._stand(cat + _side(cat) * 1.4, cat)
	await WalkHome._frames(8)
	_check(_prompt() == TranslationServer.translate("E   Pick up the CD"), "the prompt says to pick up the CD ('%s')" % _prompt())
	_toasts.clear()
	await WalkHome._tap("interact")
	await tree.create_timer(Treasures.LIFT_S + 0.8).timeout
	_check(Tunes.is_found(song) and song in Tunes.found(), "E: %s is found for good" % song)
	var key: String = Settings.glyph(TunesPicker.ACTION)
	_check(_toasts.any(func(t: String) -> bool: return key in t and TranslationServer.translate(Tunes.title(song)) in t), "the line names the song and the radio key %s (%s)" % [key, str(_toasts)])
	var pk: TunesPicker = WalkHome.w.find_child("TunesPicker", true, false) as TunesPicker
	if pk:
		await WalkHome._tap(TunesPicker.ACTION)
		await WalkHome._pframes(4)
		_check(pk.is_open and pk.row(song) != null, "the radio lists the new CD")
		if pk.is_open:
			await WalkHome._tap(TunesPicker.ACTION)
			await WalkHome._pframes(4)

	# 6. Kill and Continue.
	if not await WalkHome._reload("CD kept", func() -> Dictionary: return _state()):
		return _done()
	await tree.create_timer(2.0).timeout
	_check(Tunes.is_found(song), "after Continue the CD stays found")
	_check((await _entry(str(cd["id"]), 6)).is_empty(), "after Continue the CD is not lying there again")
	_done()


static func _done() -> void:
	_fails.append_array(WalkHome._fails)
	print("[walk-treasures] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
	WalkHome.tree.quit(0 if _fails.is_empty() else 1)


static func _state() -> Dictionary:
	return {"treasures": ",".join(Treasures.found_ids()), "cds": ",".join(Tunes.found())}


## The placed entry of a find at the base Lumi is at (waits up to `secs`).
static func _entry(id: String, secs: int = 30) -> Dictionary:
	for k: int in secs * 4:
		var hf: Node = WalkHome.w.find_child("HubFrame", true, false)
		var tr_: Treasures = hf.get_node_or_null("Treasures") as Treasures if hf else null
		if tr_:
			for x: Dictionary in tr_.placed:
				if x["id"] == id and is_instance_valid(x["node"]):
					return x
		await WalkHome.tree.create_timer(0.25).timeout
	return {}


static func _prompt() -> String:
	return str(WalkHome.so.interact_prompt(WalkHome.p))


## A ground direction away from a spot (north, along the surface).
static func _side(at: Vector3) -> Vector3:
	var up: Vector3 = at.normalized()
	var s: Vector3 = WalkHome._north(at)
	return (s - up * s.dot(up)).normalized()


## The move keys toward a spot, as the camera sees it.
static func _steer(to: Vector3, held: Dictionary) -> void:
	var cam: Camera3D = WalkHome.w.get_viewport().get_camera_3d()
	var up: Vector3 = WalkHome.p.global_position.normalized()
	var d: Vector3 = to - WalkHome.p.global_position
	d = (d - up * d.dot(up)).normalized()
	var fwd: Vector3 = -cam.global_transform.basis.z if cam else d
	fwd = (fwd - up * fwd.dot(up)).normalized()
	var right: Vector3 = fwd.cross(up).normalized()
	var z: float = d.dot(fwd)
	var x: float = d.dot(right)
	for pair: Array in [["move_forward", z > 0.35], ["move_back", z < -0.35], ["move_right", x > 0.35], ["move_left", x < -0.35]]:
		var a: String = pair[0]
		var on: bool = pair[1]
		if bool(held.get(a, false)) != on:
			held[a] = on
			WalkHome._send(a, on)


static func _release(held: Dictionary) -> void:
	for a: String in held:
		if bool(held[a]):
			WalkHome._send(a, false)
	held.clear()


static func _check(ok: bool, what: String) -> void:
	print("[walk-treasures] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)
