extends Node
## O197 driver (see probe.gd). Checkpoints: each restart-checklist step (repair, scoop at 0 and
## 3/8, dump, upgrade) and each Verdance card step. At each: save (SaveManager.save_game), switch
## the device with a real InputEvent (Input.parse_input_event -> Settings._input -> InputDevice),
## Continue (SaveManager.load_game, reload_in_memory, slice.tscn), then check:
##  - the step (tutorial step + count, objective id + index) is the one saved (not repeated/skipped);
##  - Settings.last_input_pad is still the new device after the reload;
##  - for every {action} on the step: a binding of the new device's own kind exists, and the card
##    as drawn (checklist text / objective card read()) shows that binding's glyph, not the old one.
## Steps are completed with production state changes (fixture-style), not earned play.

const TAG := "[o197]"
const SLICE := "res://scenes/slice.tscn"

var _w: Node
var _fails: Array[String] = []
var _rows: Array[String] = []
var _checks := 0
var _reloads := 0
var _max_chain := 30


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o197-chain="):
			_max_chain = int(a.get_slice("=", 1))
	_run.call_deferred()


func _secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _world_ready(s: Node) -> bool:
	return s != null and s.get("orbit") is SliceOrbit and s.get("objectives") != null and s.get("tutorial") != null \
		and s.get("hud") != null and not bool(s.get("building"))


func _wait_world(old: Node) -> Node:
	for k: int in 1200:
		var s := get_tree().current_scene
		if s != old and is_instance_valid(s) and _world_ready(s):
			return s
		await _secs(0.25)
	return null


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	_w = await _wait_world(null)
	if _w == null:
		print("%s FAIL no world" % TAG)
		get_tree().quit(2)
		return
	print("%s world up in %.1f s" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0])
	await _secs(1.0)
	var tut := _tut()
	print("%s start: tutorial %s (%d), objective %s, revealed %s" % [TAG, tut.step_id(), tut.step, _oid(), str(_ob().revealed)])
	var pad := false
	await _device(pad)
	# --- Restart checklist (compulsory, Tutorial.STEPS) ---
	var guard := 0
	while not _tut().done() and guard < 12:
		guard += 1
		var sid := _tut().step_id()
		# Both directions at every step: keyboard -> pad, then pad -> keyboard.
		for i: int in 2:
			pad = not pad
			await _checkpoint("tutorial", pad)
		if sid == "scoop" and _tut()._count == 0:
			for k: int in 3:
				EventBus.junk_scooped.emit("paper", Vector3.ZERO)
			await _frames(2)
			for i: int in 2:  # mid-step count survives too
				pad = not pad
				await _checkpoint("tutorial", pad)
		await _do_tutorial_step(sid)
		if _tut().step_id() == sid:
			_check(false, "could not complete tutorial step %s" % sid)
			break
	if "--o197-seed" in OS.get_cmdline_user_args():
		await _seed_card(pad)
		return
	# --- Story card chain (Verdance) ---
	GameState.flags["onboard_brief"] = true
	if not _ob().revealed:
		_ob()._reveal()
	await _secs(1.5)
	var seen := {}
	guard = 0
	while not _ob().done() and guard < _max_chain:
		guard += 1
		var id := _oid()
		if seen.has(id):
			_ob().complete()
			await _secs(0.5)
			continue
		seen[id] = true
		pad = not pad
		await _checkpoint("card", pad)
		if _needs_both(id):
			pad = not pad
			await _checkpoint("card", pad)
		_ob().complete()
		await _secs(0.6)
	print("%s rows (%d):" % [TAG, _rows.size()])
	for r: String in _rows:
		print("%s   %s" % [TAG, r])
	print("%s reloads %d, checks %d, %.0f s" % [TAG, _reloads, _checks, (Time.get_ticks_msec() - t0) / 1000.0])
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), " | ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)


## The first-seed card (optional Act 3 lesson on the checklist card): shown the way take_tin()
## shows it, then the device switched in play (no reload), then saved, switched and Continued.
func _seed_card(pad: bool) -> void:
	var fs: FirstSeed = _w.get("first_seed") as FirstSeed
	if fs == null:
		_check(false, "no FirstSeed in this world (AutoGrow?)")
	else:
		GameState.flags["seeds_unlocked"] = true
		fs._show_card(fs.plant_card_text())
		await _secs(0.8)
		for i: int in 2:
			pad = not pad
			await _device(pad)
			await _secs(0.8)
			_seed_row("live", pad)
		for i: int in 2:  # Continue: setup() -> _resume_planting rebuilds the card
			pad = not pad
			SaveManager.save_game()
			await _device(pad)
			var old := _w
			SaveManager.load_game()
			GameState.reload_in_memory = true
			get_tree().change_scene_to_file(SLICE)
			_reloads += 1
			_w = await _wait_world(old)
			await _secs(1.5)
			_seed_row("continue", pad)
	print("%s reloads %d, checks %d" % [TAG, _reloads, _checks])
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL (%d): %s" % [_fails.size(), " | ".join(_fails)]])
	get_tree().quit(0 if _fails.is_empty() else 1)


func _seed_row(how: String, pad: bool) -> void:
	var shown := _shown("tutorial")
	var bad: Array[String] = []
	for a: String in ["tool_plant", "scoop"]:
		_checks += 1
		var g := Settings.glyph(a)
		if not shown.contains(g):
			bad.append("lacks %s %s" % [a, g])
		Settings.last_input_pad = not pad
		var og := Settings.glyph(a)
		Settings.last_input_pad = pad
		if shown.contains("]%s[/color]" % og) or shown.contains(" %s " % og):
			bad.append("still shows %s %s" % [a, og])
	var row := "seed %-8s -> %-4s | %s | shown '%s'" % [how, "pad" if pad else "keys", "ok" if bad.is_empty() else "BAD " + "; ".join(bad), shown.left(160)]
	print("%s %s" % [TAG, row])
	_check(bad.is_empty(), row)


## Card steps whose text names a key: switch both ways there.
func _needs_both(_id: String) -> bool:
	return not _actions(_raw_card(_ob().current())).is_empty()


func _do_tutorial_step(sid: String) -> void:
	match sid:
		"repair":
			YardBuilds.state()["bench"] = true
		"scoop":
			for k: int in 8:
				EventBus.junk_scooped.emit("paper", Vector3.ZERO)
		"dump":
			GameState.stats["junk_dumps"] = int(GameState.stats.get("junk_dumps", 0)) + 1
		"upgrade":
			GameState.stats["upgrades_bought"] = int(GameState.stats.get("upgrades_bought", 0)) + 1
	await _secs(0.8)


func _tut() -> Tutorial:
	return _w.get("tutorial") as Tutorial


func _ob() -> Objectives:
	return _w.get("objectives") as Objectives


func _oid() -> String:
	return str(_ob().current().get("id", "")) if not _ob().done() else "<done>"


## A real device input: an unbound pad button (Guide) or an unbound key (F13), press and release.
func _device(pad: bool) -> void:
	var evs: Array[InputEvent] = []
	if pad:
		for down: bool in [true, false]:
			var j := InputEventJoypadButton.new()
			j.device = 0
			j.button_index = JOY_BUTTON_GUIDE
			j.pressed = down
			evs.append(j)
	else:
		for down: bool in [true, false]:
			var k := InputEventKey.new()
			k.physical_keycode = KEY_F13
			k.keycode = KEY_F13
			k.pressed = down
			evs.append(k)
	for e: InputEvent in evs:
		Input.parse_input_event(e)
		await _frames(2)
	_check(Settings.last_input_pad == pad, "the real %s input switched the prompts (last_input_pad=%s)" % ["pad" if pad else "key", str(Settings.last_input_pad)])


func _state() -> Dictionary:
	var t := _tut()
	return {"t_step": t.step, "t_id": t.step_id(), "t_count": t._count, "o_step": _ob().step, "o_id": _oid()}


func _checkpoint(phase: String, pad: bool) -> void:
	var before := _state()
	var saved := SaveManager.save_game()
	_check(saved, "save_game at %s" % str(before))
	await _device(pad)
	var old := _w
	var loaded := SaveManager.load_game()
	_check(loaded, "load_game at %s" % str(before))
	GameState.reload_in_memory = true
	get_tree().change_scene_to_file(SLICE)
	_reloads += 1
	_w = await _wait_world(old)
	if _w == null:
		_check(false, "no world after Continue at %s" % str(before))
		print("%s FAIL" % TAG)
		get_tree().quit(1)
		return
	await _secs(1.2)
	var after := _state()
	_check(Settings.last_input_pad == pad, "device survives the Continue (%s)" % ("pad" if pad else "keys"))
	if str(before.o_id) == "":  # the card was not revealed yet (WREN's brief): the index must match
		after.erase("o_id")
		before.erase("o_id")
	var same := before.hash() == after.hash()
	_check(same, "%s step resumes where saved: before %s after %s" % [phase, str(before), str(after)])
	var shown := _shown(phase)
	var acts: Array[String] = _actions(_raw_tut() if phase == "tutorial" else _raw_card(_ob().current()))
	var bad: Array[String] = []
	for a: String in acts:
		_checks += 1
		var native := Settings.binding(a, pad)
		var g := Settings.bale_prompt() if a == "cube" else Settings.glyph(a)
		var other_pad := not pad
		Settings.last_input_pad = other_pad
		var og := Settings.bale_prompt() if a == "cube" else Settings.glyph(a)
		Settings.last_input_pad = pad
		if native == null or Settings.is_pad_event(native) != pad:
			bad.append("%s: no %s binding (glyph %s)" % [a, "pad" if pad else "key", g])
		if not shown.contains(g):
			bad.append("%s: card lacks %s" % [a, g])
		if og != g and (shown.contains("[%s]" % og) or shown.contains("]%s[/color]" % og) or shown.ends_with(og)):
			bad.append("%s: card still shows old-device %s" % [a, og])
	var row := "%-8s %-12s -> %-4s %s | actions %s | %s | shown '%s'" % [phase, str(after.t_id if phase == "tutorial" else after.get("o_id", "")),
		"pad" if pad else "keys", "same" if same else "MOVED", str(acts), "ok" if bad.is_empty() else "BAD " + "; ".join(bad),
		shown.replace("\n", " / ").left(140)]
	_rows.append(row)
	print("%s %s" % [TAG, row])
	_check(bad.is_empty(), "%s %s on %s: %s" % [phase, str(after.t_id if phase == "tutorial" else after.get("o_id", "")), "pad" if pad else "keys", "; ".join(bad)])


## The tutorial step's raw template (what Tutorial.current_text expands).
func _raw_tut() -> String:
	var t := _tut()
	if t.done():
		return ""
	if t._walk_to_bench():
		return "{move_forward}"
	if t.step_id() == "scoop" and not Settings.hold_to_scoop:
		return "{scoop}"
	if t.suggests_chest():
		return ""
	return str(Tutorial.STEPS[t.step]["text"])


func _raw_card(def: Dictionary) -> String:
	var why := Objectives.step_why(def)
	var wf: String = str(def.get("wait_flag", ""))
	if (wf != "" and not GameState.flags.get(wf, false) and def.has("hint")) or (Objectives.bench_short(def) and def.has("hint")):
		why = str(def["hint"])
	return str(def.get("text", "")) + " " + why


static func _actions(raw: String) -> Array[String]:
	var out: Array[String] = []
	var i := raw.find("{")
	while i >= 0:
		var j := raw.find("}", i)
		if j < 0:
			break
		var a := raw.substr(i + 1, j - i - 1)
		if InputMap.has_action(a) and not (a in out):
			out.append(a)
		i = raw.find("{", j)
	return out


## What the HUD shows: the checklist card / card substep and the objective card's read().
func _shown(phase: String) -> String:
	var parts: Array[String] = []
	var hud: Node = _w.get("hud")
	var gp: Node = hud.get("goals") if hud else null
	if gp:
		var cl: Node = gp.get("checklist")
		if cl and str(cl.get("_current")) != "":
			parts.append(str(cl.get("_current")))
		var oc: Node = gp.get("objective")
		if oc and oc.has_method("read"):
			parts.append(" | ".join(oc.call("read")))
			if str(oc.get("substep")) != "":
				parts.append(str(oc.get("substep")))
	if phase == "tutorial" and parts.is_empty():
		parts.append(_tut().current_text())
	return " || ".join(parts)


func _check(ok: bool, what: String) -> void:
	if not ok:
		print("%s FAIL %s" % [TAG, what])
		_fails.append(what)
