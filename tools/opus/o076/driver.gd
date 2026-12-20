extends Node
## O076 driver (see probe.gd). For each screen in --o076-screens: settle the card on the current
## step, open the screen with real keys (or stand at the bench / Bay and press E), beat the step
## behind it (complete: Objectives.complete(), the same call _refresh makes when the count is met;
## clean: the outlined hex's pieces collected through world.collect_piece, falling back to
## complete() on a step with no hex), keep the screen up --o076-hold seconds, close it with Esc
## and sample the guide for 8 s. `--o076-when=before` beats the step 0.2 s BEFORE the screen opens
## (the DONE flash and the next step's arrival both happen under the screen).

const TAG := "[o076]"
const SAMPLES: Array[float] = [0.1, 0.5, 1.0, 2.0, 3.0, 5.0, 8.0]

var _so: SliceOrbit
var _w: Node
var _ob: Objectives
var _card: Node
var _fails: Array[String] = []
var _wren_lines: Array[String] = []
var _toasts: Array[String] = []


func _ready() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.split("=", true, 1)[1]
	return d


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _run() -> void:
	for k: int in 2400:
		var s := get_tree().current_scene
		if s != null and s.get("orbit") is SliceOrbit and s.get("objectives") != null and not bool(s.get("building")):
			_w = s
			break
		await _secs(0.5)
	if _w == null:
		print("%s FAIL no world" % TAG)
		get_tree().quit(2)
		return
	_so = _w.get("orbit") as SliceOrbit
	WalkHome._bind(_so)
	await WalkHome._wait_world()
	WalkScreens._so = _so
	WalkScreens._w = _w
	WalkScreens._tree = get_tree()
	WalkScreens._p = _w.get("patch") as Patch
	for k: int in 240:
		if WalkScreens._input_on():
			break
		await _secs(0.5)
	WalkHome._base_state()
	YardBuilds._global()[CameraBot.ID] = true
	_ob = _w.get("objectives") as Objectives
	_card = _find_card()
	var wren: Wren = _ob._wren()
	if wren:
		wren.line_started.connect(func(t: String, _s: int) -> void: _wren_lines.append(t))
	await _secs(3.0)
	var screens: PackedStringArray = _arg("o076-screens", "none,bench,bay,open_codex,open_radio,open_globe,pause").split(",")
	var mode := _arg("o076-mode", "complete")
	var hold := float(_arg("o076-hold", "4"))
	var when := _arg("o076-when", "during")
	var reps := int(_arg("o076-reps", "1"))
	for r: int in reps:
		for sc: String in screens:
			if _ob.done():
				print("%s chain done" % TAG)
				break
			await _scenario(sc, mode, hold, when)
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), " | ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _hud_on() -> bool:
	var hud: Variant = _w.get("hud")
	return hud is CanvasLayer and (hud as CanvasLayer).visible


func _find_card() -> Node:
	var stack: Array[Node] = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.get_script() != null and (n.get_script() as Script).resource_path.ends_with("ui/objective_card.gd"):
			return n
		for c: Node in n.get_children():
			stack.append(c)
	return null


func _vstr(v: Variant) -> String:
	return "(%.1f,%.1f,%.1f)" % [v.x, v.y, v.z] if v is Vector3 else "null"


func _same(a: Variant, b: Variant, tol: float = 1.5) -> bool:
	if a is Vector3 and b is Vector3:
		return (a as Vector3).distance_to(b as Vector3) <= tol
	return a == null and b == null


func _cid() -> String:
	return str(_ob.current().get("id", "")) if not _ob.done() else "<done>"


func _card_state() -> String:
	if _card == null:
		return "card=?"
	return "card=%s vis=%s busy=%s a=%.2f" % [str(_card.get("_displayed_step")), str(_card.visible), str(_card.get("_busy")), float(_card.modulate.a)]


func _beat(mode: String) -> void:
	if mode == "clean" and _ob.target_hex >= 0 and str(_ob.current().get("key", "")) == "hexes_cleaned":
		_ob._dev_clean(1.0)
	else:
		_ob.complete()


func _scenario(sc: String, mode: String, hold: float, when: String) -> void:
	await WalkScreens._reset()
	# Let the card and the beam settle on the step before it is beaten.
	for k: int in 40:
		if _card != null and str(_card.get("_displayed_step")) == _cid() and not bool(_card.get("_busy")) and _ob._hold <= 0.0:
			break
		await _secs(0.25)
	await _secs(1.0)
	var id0 := _cid()
	var t0: Variant = _ob.waypoint._target
	var hex0: int = _ob.target_hex
	var said0: Array = (GameState.flags.get("wren_steps", []) as Array).duplicate()
	var name := "%s/%s/%s step %s" % [sc, mode, when, id0]
	if when == "before":
		await _beat(mode)
		await _secs(0.2)
	var opened := true
	if sc != "none":
		opened = await WalkScreens._open_base(sc)
		if sc in ["bench", "bay"]:
			opened = opened or _so.any_screen_open()
	if not opened:
		print("%s SKIP %s: screen did not open (%s)" % [TAG, name, WalkScreens._state()])
		return
	var modal: bool = bool(_w.call("any_modal_open"))
	var screen_state := WalkScreens._state()
	_wren_lines.clear()
	if when != "before":
		await _beat(mode)
	var id_beaten := id0
	var wren_under := 0
	var steps_under: Array[String] = []
	var busy_seen := false
	var card_drawn := false
	var e := 0.0
	while e < hold:
		await _secs(0.25)
		e += 0.25
		if steps_under.is_empty() or steps_under[-1] != _cid():
			steps_under.append(_cid())
		if _card != null:
			busy_seen = busy_seen or bool(_card.get("_busy"))
			card_drawn = card_drawn or ((_card as CanvasItem).is_visible_in_tree() and _card.modulate.a > 0.05 and _hud_on())
	wren_under = _wren_lines.size()
	var under := "under: %s, modal=%s, steps %s, wren lines %d, %s, DONE flash under screen %s, card drawn under screen %s, beam alpha %.2f" % [screen_state, str(modal), str(steps_under), wren_under, _card_state(), str(busy_seen), str(card_drawn), _ob.waypoint.shown_alpha()]
	# Close as a player does: Esc until nothing is open.
	for k: int in 4:
		if WalkScreens._open().is_empty() and not get_tree().paused:
			break
		await WalkScreens._tap("pause")
		await _secs(0.4)
	_wren_lines.clear()
	var closed_ok := WalkScreens._open().is_empty() and not get_tree().paused
	var id1 := _cid()
	var t_prev := 0.0
	var rows: Array[String] = []
	var stale_beam := false
	var stale_hex := false
	var beam_ok_at := -1.0
	var card_ok_at := -1.0
	for ts: float in SAMPLES:
		await _secs(ts - t_prev)
		t_prev = ts
		var want: Variant = _ob.waypoint_target() if not _ob.guide_off() else null
		var tgt: Variant = _ob.waypoint._target
		var shown: Variant = _ob.waypoint.shown_pos()
		var alpha: float = _ob.waypoint.shown_alpha()
		var cid := _cid()
		var card_ok: bool = _card != null and str(_card.get("_displayed_step")) == cid and _card.visible and not bool(_card.get("_busy"))
		if card_ok and card_ok_at < 0.0:
			card_ok_at = ts
		# _target is TargetReach.beacon_point(raw): compare the raw ask, then what is drawn with _target.
		var raw: Variant = _ob.waypoint._raw if _ob.waypoint._raw is Vector3 else tgt
		var near: bool = tgt is Vector3 and OrbitUp.ground_dist((_w.get("patch") as Patch).global_position, tgt as Vector3) <= Waypoint.NEAR_M + 0.5
		var beam_ok: bool = _same(raw, want, 0.5) and (want == null or _same(shown, tgt, 0.5) or (shown == null and near))
		if beam_ok and beam_ok_at < 0.0:
			beam_ok_at = ts
		if ts >= 1.0 and t0 is Vector3 and want is Vector3 and not _same(t0, want, 3.0) and shown is Vector3 and _same(shown, t0) and alpha > 0.05:
			stale_beam = true
		if ts >= 1.0 and hex0 >= 0 and _ob.target_hex == hex0 and id1 != id0 and str(_ob.step_target(_ob.current()).get("to", "")) != "hex":
			stale_hex = true
		rows.append("+%.1fs cur=%s %s want=%s target=%s raw=%s shown=%s a=%.2f hex=%d sit='%s'" % [ts, cid, _card_state(), _vstr(want), _vstr(tgt), _vstr(_ob.waypoint._raw), _vstr(shown), alpha, _ob.target_hex, _ob.situation.left(60)])
	var said1: Array = GameState.flags.get("wren_steps", [])
	var narrated: bool = id1 in said1 and not (id1 in said0)
	print("%s %s -> %s | %s | closed=%s | card ok at %s s, beam ok at %s s | wren after close %d, step line said: %s | old beam %s old hex %d" % [
		TAG, name, id1, under, str(closed_ok), str(card_ok_at), str(beam_ok_at), _wren_lines.size(), str(narrated), _vstr(t0), hex0])
	for r: String in rows:
		print("%s    %s" % [TAG, r])
	_check(closed_ok, "%s: screen closes" % name)
	_check(id1 != id_beaten or _ob.done(), "%s: the beaten step moved on (still %s)" % [name, id1])
	_check(card_ok_at >= 0.0 and card_ok_at <= 3.0, "%s: card shows the new step within 3 s of close (at %s)" % [name, str(card_ok_at)])
	_check(beam_ok_at >= 0.0 and beam_ok_at <= 3.0, "%s: beam on the new step's place within 3 s of close (at %s)" % [name, str(beam_ok_at)])
	_check(not stale_beam, "%s: no stale beam on the old step's place after close" % name)
	_check(not stale_hex, "%s: no stale outline on the old step's hex after close" % name)
	if modal:
		_check(wren_under == 0, "%s: WREN silent under a modal screen (%d lines)" % [name, wren_under])


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("%s FAIL %s" % [TAG, what])
		_fails.append(what)
