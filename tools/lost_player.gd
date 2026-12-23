extends RefCounted
## Dev: a player who is lost, at one story step (--lost-player, on a save recorded by --quit-points;
## tools/lost_check.sh plays every recorded step). Real keys and clicks. No money or flag is set; the
## only things staged are the places he is put at (the workbench and the Bot Bay, each said in the log).
##   continue  the save is loaded: what do the first 30 seconds say?
##   idle      he stands still for --lost-idle seconds (300)
##   keys      wrong keys at the workbench and the Bot Bay, lists opened and closed, a row he cannot pay clicked
##   press     a chest filled, the timed press missed, the bale carried the wrong way and dropped
##   away      90 s away from the marker (--lost-away), then 60 s standing there
##   follow    he does what the marker says at last: can it be reached on foot, and what does it offer?
##   again     quit to the title where he stands, Continue, 30 s
## Every phase prints what the card, the marker, the outlined hex, the prompt and the message bar said
## and when ([lost] lines), and one [lost] ROW line of JSON for the table (tools/lost_table.py).
## --lost-phases=idle,away plays only those. --lost-points=REGEX plays the steps recorded in
## user://quit_points one after another in one game, each loaded through the title's Continue.

const Run := preload("res://tools/full_run.gd")
const TAG := "[lost]"
const ROOT := "user://quit_points"
const LOOK_S := 0.5
const KEYS: Array[Key] = [KEY_F, KEY_R, KEY_Q, KEY_C, KEY_X, KEY_G, KEY_B, KEY_T, KEY_1, KEY_2, KEY_ENTER, KEY_SPACE]

static var _row: Dictionary = {}
static var _bar_n: int = 0
static var _bar: Array = []      # [second, speaker, text] of this phase
static var _nudged: Array = []   # second of each calm nudge
static var _t0: float = 0.0
static var _last: String = ""
static var _ob_seen: Objectives


static func run_dev(so: SliceOrbit) -> void:
	if WalkOpening._active:  # the world rebuilt after Continue
		WalkOpening._next_so = so
		return
	WalkOpening._active = true
	WalkOpening._full = true
	WalkOpening._ts = maxf(Engine.time_scale, 1.0)
	WalkOpening._tree = so.w.get_tree()
	EventBus.toast.connect(func(t: String, _k: String) -> void: WalkOpening._toasts.append(t))
	await Loader.wait_done()
	if not await WalkOpening._bind(so):
		print("%s FAIL: no Lumi" % TAG)
		WalkOpening._tree.quit(1)
		return
	DevHooks.args["full-run"] = ""  # a walk that gets stuck is told, it does not end the run
	var points: PackedStringArray = _points()
	if points.is_empty():  # the save that is loaded
		await _step("this save")
	for p: String in points:
		if await _load_point(p):
			await _step(p)
	WalkOpening._release_all()
	WalkOpening._tree.quit(0)


## The recorded steps of --lost-points=REGEX in user://quit_points. --lost-part=1/2 takes every second one.
static func _points() -> PackedStringArray:
	var out: PackedStringArray = []
	if not DevHooks.has("lost-points"):
		return out
	var picked: String = DevHooks.get_s("lost-points", "")
	var want := RegEx.create_from_string(picked if picked.length() > 1 and picked != "true" else "card|list|intro-over")
	var part: PackedStringArray = DevHooks.get_s("lost-part", "0/1").split("/")
	var n: int = 0
	for d: String in DirAccess.get_directories_at(ROOT):
		if want.search(d) != null:
			if n % int(part[1]) == int(part[0]):
				out.append(d)
			n += 1
	return out


## To the title as a player quits, the recorded step's files in the save folder, Continue.
static func _load_point(p: String) -> bool:
	print("%s ===== %s" % [TAG, p])
	if is_instance_valid(WalkOpening._w) and WalkOpening._w.is_inside_tree():
		await _free()
		var pm := WalkOpening._w.get("pause_menu") as PauseMenu
		pm.open_menu()
		await Run._real(0.5)
		pm.call("_quit_to_title")
	for a: String in ["fresh", "objective", "orbit"]:
		DevHooks.args.erase(a)
	DevHooks.args["menu"] = "title"
	WalkOpening._next_so = null
	var title := func() -> bool:
		var sc: Node = WalkOpening._tree.current_scene
		return sc != null and sc.get("_continue") is Button and (sc.get("_continue") as Button).is_visible_in_tree() and not Loader.busy()
	await Run._until(title, 120.0)
	if not title.call():
		print("%s FAIL %s: no title screen" % [TAG, p])
		return false
	SaveManager.finish_write()
	QuitPoints._copy("%s/%s/saves" % [ROOT, p], SaveManager.root_dir())
	await Run._real(2.0)
	await WalkOpening._click(WalkOpening._tree.current_scene.get("_continue") as Control)
	DevHooks.args.erase("menu")
	await Run._until(func() -> bool: return WalkOpening._next_so != null, 180.0)
	if WalkOpening._next_so == null:
		print("%s FAIL %s: Continue did not load" % [TAG, p])
		return false
	await WalkOpening._bind(WalkOpening._next_so)
	WalkOpening._next_so = null
	await Loader.wait_done()
	WalkOpening._fails.clear()
	return true


static func _step(point: String) -> void:
	var phases: PackedStringArray = DevHooks.get_s("lost-phases", "continue,idle,keys,press,away,follow,again").split(",", false)
	_row = {"point": point, "card": _card_id(), "min": snappedf(FullRunLog.now_min(), 0.1)}
	print("%s start: %s" % [TAG, FullRunLog.status(WalkOpening._so)])
	for ph: String in phases:
		if ph != "continue":
			await _free()
		_begin()
		var before: String = _card_id()
		match ph:
			"continue":
				await _stand_still(30.0)
			"idle":
				await _stand_still(DevHooks.get_f("lost-idle", 300.0))
			"keys":
				await _wrong_keys()
			"press":
				await _bad_press()
			"away":
				await _wrong_way(DevHooks.get_f("lost-away", 90.0))
				await _stand_still(60.0)
			"follow":
				await _follow()
			"again":
				await Run._quit("lost")
				if not is_instance_valid(WalkOpening._w):
					break
				_begin()
				await _stand_still(30.0)
		_end(ph, before)
	print("%s ROW %s" % [TAG, JSON.stringify(_row)])


# --- What the screen says ----------------------------------------------------------------------

static func _card_id() -> String:
	var tut := WalkOpening._w.get("tutorial") as Tutorial
	if tut and not tut.done():
		return "list:" + tut.step_id()
	return str(WalkOpening._ob.current().get("id", "")) if WalkOpening._ob.revealed else ""


static func _card_node() -> ObjectiveCard:
	var hud: Node = WalkOpening._w.get("hud")
	var gp: Node = hud.get("goals") as Node if hud else null
	return gp.get("objective") as ObjectiveCard if gp else null


## The marker drawn now: the goal's, or the restart list's own. Null without one.
static func _drawn() -> Variant:
	var ob := WalkOpening._ob
	var at: Variant = ob.waypoint.shown_pos() if ob.waypoint else null
	if at is Vector3:
		return at
	for n: Node in WalkOpening._tree.get_nodes_in_group("guide_3d"):
		if n is TutorialMarker and (n as TutorialMarker).shown_alpha() > 0.2:
			return (n as Node3D).global_position
	return null


static func _hex_at() -> Variant:
	var h: int = WalkOpening._ob.target_hex
	return (WalkOpening._w.get("field") as HexField).hex_center(h) if h >= 0 else null


## Where the guide sends him: the marker, else the outlined hex.
static func _marker() -> Variant:
	var at: Variant = _drawn()
	return at if at is Vector3 else _hex_at()


## What a player sees now. beam and hex in metres, -1 without one.
static func look() -> Dictionary:
	var p := WalkOpening._p
	var c := _card_node()
	var out: Dictionary = {"title": "", "why": "", "hint": "", "beam": -1.0, "hex": -1.0}
	if c and c.is_visible_in_tree():
		var r: Array[String] = c.read()
		out["title"] = r[0] + ("  [%s]" % c._key_label.text if c._key_chip.visible else "")
		out["why"] = r[1] if c._why.visible else ""
		out["hint"] = r[2]
	var at: Variant = _drawn()
	if at is Vector3:
		out["beam"] = snappedf(OrbitUp.ground_dist(p.global_position, at), 1.0)
	var hex: Variant = _hex_at()
	if hex is Vector3:
		out["hex"] = snappedf(OrbitUp.ground_dist(p.global_position, hex), 1.0)
	out["prompt"] = WalkOpening._shown_prompt()
	return out


static func _guided(l: Dictionary) -> bool:
	return str(l["title"]) != "" and (float(l["beam"]) >= 0.0 or float(l["hex"]) >= 0.0 or str(l["prompt"]) != "" or str(l["why"]) != "" or str(l["hint"]) != "")


static func _begin() -> void:
	_t0 = WalkOpening._gt()
	_bar = []
	_nudged = []
	_last = ""
	_row["_p"] = {"first": -1.0, "blank": 0.0, "place": -1.0}
	var s := Subtitles.current
	_bar_n = s.starts_total if is_instance_valid(s) else 0
	if _ob_seen != WalkOpening._ob:
		_ob_seen = WalkOpening._ob
		_ob_seen.nudged.connect(func() -> void: _nudged.append(snappedf(WalkOpening._gt() - _t0, 0.1)))


static func _end(ph: String, before: String) -> void:
	_watch()
	var p: Dictionary = _row["_p"]
	_row.erase("_p")
	var again: Dictionary = {}
	for b: Array in _bar:
		again[b[2]] = int(again.get(b[2], 0)) + 1
	var nag: Array = []
	for t: String in again:
		if int(again[t]) > 2:
			nag.append("%dx %s" % [int(again[t]), t])
	p.merge({"card": before, "after": _card_id(), "nudges": _nudged, "bar": _bar, "nag": nag, "last": look(), "fails": WalkOpening._fails.duplicate()})
	WalkOpening._fails.clear()
	_row[ph] = p
	print("%s %s: card %s -> %s, first guide at %.1f s, a place at %.1f s, without a guide %.1f s, nudges %s, said %d, nag %s" % [TAG, ph, before, p["after"],
		float(p["first"]), float(p["place"]), float(p["blank"]), str(_nudged), _bar.size(), str(nag)])


## One look: notes what is new.
static func _watch() -> void:
	if not is_instance_valid(WalkOpening._w) or not _row.has("_p"):
		return
	var t: float = snappedf(WalkOpening._gt() - _t0, 0.1)
	var s := Subtitles.current
	if is_instance_valid(s) and s.starts_total != _bar_n:
		_bar_n = s.starts_total
		_bar.append([t, str(s._cur.get("speaker", "")), s.current_text()])
		print("%s   %6.1f s bar (%s): %s" % [TAG, t, s._cur.get("speaker", ""), s.current_text().replace("\n", " ")])
	var l: Dictionary = look()
	var p: Dictionary = _row["_p"]
	if _guided(l):
		if float(p["first"]) < 0.0:
			p["first"] = t
	elif not bool(WalkOpening._w.call("any_modal_open")):
		p["blank"] = float(p["blank"]) + LOOK_S
	if float(p["place"]) < 0.0 and (float(l["beam"]) >= 0.0 or float(l["hex"]) >= 0.0 or str(l["prompt"]) != ""):
		p["place"] = t
	var sig: String = "%s | %s | %s | %s | %s | %s" % [l["title"], l["why"], l["hint"], "beam" if float(l["beam"]) >= 0.0 else "no beam", "hex" if float(l["hex"]) >= 0.0 else "no hex", l["prompt"]]
	if sig != _last:
		_last = sig
		print("%s   %6.1f s sees: %s (beam %.0f m, hex %.0f m)" % [TAG, t, sig.replace("\n", " / "), float(l["beam"]), float(l["hex"])])


static func _stand_still(s: float) -> void:
	WalkOpening._release_all()
	var until: float = WalkOpening._gt() + s
	while WalkOpening._gt() < until:
		await WalkOpening._close_cd_prompt()
		await WalkOpening._secs(LOOK_S)
		_watch()


## Every menu shut and the controls back: a film may run first.
static func _free() -> void:
	WalkOpening._release_all()
	for i: int in 6:
		if WalkOpening._input_on() and not bool(WalkOpening._w.call("any_modal_open")):
			break
		if not StoryScene.busy(WalkOpening._w):
			await WalkOpening._key_tap(KEY_ESCAPE)
		await WalkOpening._secs(0.7)
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on(), 120.0)


# --- What he does ------------------------------------------------------------------------------

## Away from the marker with the keys, round what stands in the way, hopping over trash.
static func _wrong_way(s: float) -> void:
	var p := WalkOpening._p
	var from: Vector3 = p.global_position
	var m: Variant = _marker()
	var dir: Vector3 = p.global_basis.x
	if m is Vector3 and WalkOpening._flat(from - (m as Vector3)).length() > 0.5:
		dir = WalkOpening._flat(from - (m as Vector3)).normalized()
	var until: float = WalkOpening._gt() + s
	var was: Vector3 = from
	var still: float = 0.0
	var side: int = 1
	while WalkOpening._gt() < until:
		if not WalkOpening._input_on():
			WalkOpening._release_all()
			await WalkOpening._secs(LOOK_S)
			_watch()
			continue
		var d: Vector3 = WalkOpening._steer(WalkOpening._flat(dir).normalized(), 1.6, side)
		var cam: Node = p.get("sphere_cam")
		var fr: Basis = cam.get("frame") if cam and "frame" in cam else p.global_basis
		var x: float = d.dot(fr.x)
		var z: float = d.dot(fr.z)
		var n: float = maxf(absf(x), absf(z))
		WalkOpening._hold_action("move_right", x > n * 0.4)
		WalkOpening._hold_action("move_left", x < -n * 0.4)
		WalkOpening._hold_action("move_back", z > n * 0.4)
		WalkOpening._hold_action("move_forward", z < -n * 0.4)
		await WalkOpening._secs(LOOK_S)
		_watch()
		if p.global_position.distance_to(was) < 0.5:
			still += LOOK_S
			await WalkOpening._tap("jump")
			if still >= 2.0:
				still = 0.0
				side = -side
				dir = dir.rotated(p.global_position.normalized(), PI * 0.35 * side)
		else:
			still = 0.0
		was = p.global_position
	WalkOpening._release_all()
	print("%s   walked %.0f m from where he was" % [TAG, OrbitUp.ground_dist(from, p.global_position)])


static func _put(at: Vector3, what: String) -> void:
	print("%s   STAGED: put at %s" % [TAG, what])
	WalkOpening._stand(at, at + WalkOpening._p.global_basis.x)
	await WalkOpening._secs(0.6)
	_watch()


static func _wrong_keys() -> void:
	var w := WalkOpening._w
	var cubes: float = GameState.get_currency("cubes").to_float()
	var bench: Variant = w.call("bench_pos")
	if bench is Vector3:
		await _put(bench, "the workbench")
		await _press_all()
		if Camp.bench_ok() and bool(w.call("near_bench")):
			await WalkOpening._tap("interact")
			await WalkOpening._secs(1.0)
			await _dear_row(WalkOpening._ld())
			await _free()
			for i: int in 3:  # in and out without buying
				await WalkOpening._tap("interact")
				await WalkOpening._secs(0.7)
				await _free()
	var site: int = Run._at() if Run._at() > 0 else -1
	var bay := BotBay.of(w, str(site) if site > 0 else BotBay.HOME)
	if bay != null and (site > 0 or BotBay.built()):
		await _put(bay.stand_point(), "the Bot Bay")
		await _press_all()
		if not bay.is_open():
			await WalkOpening._tap("interact")
			await WalkOpening._secs(1.0)
		await _dear_row(WalkOpening._ld(site))
		await _free()
	print("%s   cubes %.0f -> %.0f" % [TAG, cubes, GameState.get_currency("cubes").to_float()])
	await _stand_still(20.0)


static func _press_all() -> void:
	for k: Key in KEYS:
		await WalkOpening._key_tap(k)
		await WalkOpening._secs(0.3)
		_watch()
		var off: bool = not WalkOpening._input_on()
		if off or bool(WalkOpening._w.call("any_modal_open")):
			var from: float = WalkOpening._gt()
			await _free()
			if not WalkOpening._input_on() or WalkOpening._gt() - from > 8.0:
				print("%s   key %s took the controls, back after Esc in %.1f s, now %s" % [TAG, OS.get_keycode_string(k), WalkOpening._gt() - from, WalkOpening._input_on()])


## Clicks the dearest row he cannot pay and tells what the game answered.
static func _dear_row(ld: ListDetail) -> void:
	if ld == null:
		return
	var rows: Dictionary = ld.get("_rows")
	var pick: String = ""
	var most: float = -1.0
	for id: String in rows:
		var price: float = -1.0
		if Economy.upgrade_defs.has(id) and GameState.level_of(id) < Economy.upgrade_max(id):
			price = Economy.upgrade_cost(id).to_float()
		elif id.begins_with("build_") and Economy.robots.has(id.trim_prefix("build_")):
			price = Run._fleet().build_cost(id.trim_prefix("build_")).to_float()
		if price > GameState.get_currency("cubes").to_float() and price > most:
			most = price
			pick = id
	if pick == "":
		return
	WalkOpening._toasts.clear()
	await WalkOpening._click(rows[pick] as Control)
	await WalkOpening._secs(0.8)
	var texts: PackedStringArray = []
	for l: Node in (ld as Node).find_children("*", "Label", true, false):
		if (l as Label).is_visible_in_tree() and "need" in (l as Label).text.to_lower():
			texts.append((l as Label).text)
	print("%s   clicked %s (%.0f cubes, he has %.0f): toasts %s, on the list: %s" % [TAG, pick, most, GameState.get_currency("cubes").to_float(), str(WalkOpening._toasts), str(texts)])


static func _bad_press() -> void:
	var p := WalkOpening._p
	if not Pace.baler_unlocked():
		print("%s   no Baler yet" % TAG)
		return
	if p.carried.is_empty() and p.compartment.fill < p.capacity() * 0.95:
		await WalkOpening._scoop_load(1.0, 60.0)
	await _stand_still(12.0)  # the prompt comes and goes unanswered
	var made: int = int(GameState.stats.get("cubes_made", 0))
	if p.carried.is_empty():
		await WalkOpening._tap("cube")
		await WalkOpening._wait(func() -> bool: return int(GameState.stats.get("cubes_made", 0)) > made, 6.0)
		await WalkOpening._secs(1.5)
		_watch()
		await WalkOpening._tap("interact")
		await WalkOpening._secs(1.0)
	print("%s   bales made %d, in hand %d" % [TAG, int(GameState.stats.get("cubes_made", 0)) - made, p.carried.size()])
	await _wrong_way(20.0)
	await _stand_still(15.0)
	for i: int in p.carried.size():
		await WalkOpening._tap("drop")
	await WalkOpening._secs(1.0)
	print("%s   dropped, in hand %d" % [TAG, p.carried.size()])
	await _stand_still(30.0)


## He gives in and goes where the marker says.
static func _follow() -> void:
	var p := WalkOpening._p
	var m: Variant = _marker()
	if not m is Vector3:
		print("%s   nothing to follow" % TAG)
		return
	var from: float = OrbitUp.ground_dist(p.global_position, m)
	var near: float = 3.0 if _drawn() is Vector3 else 6.0
	var there := func() -> bool:
		var now: Variant = _marker()
		return not now is Vector3 or OrbitUp.ground_dist(p.global_position, now) < near
	var to := func() -> Vector3:
		var now: Variant = _marker()
		return now if now is Vector3 else p.global_position
	await WalkOpening._walk_to(to, there, "the marker", 0.0, clampf(from / 3.0, 40.0, 240.0))
	await _stand_still(5.0)
	var end: Variant = _marker()
	var left: float = OrbitUp.ground_dist(p.global_position, end) if end is Vector3 else -1.0
	var h: int = WalkOpening._ob.target_hex
	var lift: bool = h >= 0 and WalkOpening._liftable(WalkOpening._w.get("field") as HexField, h) >= 0
	var prompt: String = WalkOpening._shown_prompt()
	print("%s   followed the marker from %.0f m: %.0f m left, prompt '%s', a piece he can lift there: %s" % [TAG, from, left, prompt, str(lift)])
	var bench: Variant = WalkOpening._w.call("bench_pos")
	print("%s   he stands at %s, the workbench is %.1f m away; marker: %s" % [TAG, WalkOpening._yard(p.global_position), OrbitUp.ground_dist(p.global_position, bench) if bench is Vector3 else -1.0, WalkOpening._ob.waypoint.state_text()])
	_row["reach"] = {"from": snappedf(from, 1.0), "left": snappedf(left, 1.0), "prompt": prompt, "lift": lift, "hex": h >= 0}
