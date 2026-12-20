extends Node
## O215 probe driver (see arrive_probe.gd). One trial = one production arrival
## (OrbitSites._arrive -> HubHop.arrive_with) with real InputEvents injected through
## Input.parse_input_event at fixed points: the skip (guard / ready / late), the touchdown
## (same frame as HubHop.hopped, or k physics ticks later), a pause mid-flight, a window focus loss.
## It runs after Patch in each physics tick (process_physics_priority) and reads exactly what Patch
## read that tick: SphereInput._interact_now and the motor's `jumped` signal.

const LOG := "[o215]"

## name: {skip: key|"" , at: guard|ready|late, land: [[ev, k], ...], hold_skip: bool, pause: "esc"|"enter"|"", focus_out: bool, move: bool}
## ev is "space" (jump + ui_accept), "e" (interact), "enter" (ui_accept), "pad_a" (jump + interact + ui_accept),
## "esc" (pause), "pad_b" (ui_cancel + drop). k = physics ticks after the touchdown tick; -1 = inside the hopped signal.
var TRIALS: Array = [
	{"name": "watch_no_input"},
	{"name": "watch_space_at_touchdown", "land": [["space", -1]]},
	{"name": "watch_pad_a_at_touchdown", "land": [["pad_a", -1]]},
	{"name": "skip_e_ready"},
	{"name": "skip_space_ready", "skip": "space"},
	{"name": "skip_enter_ready", "skip": "enter"},
	{"name": "skip_pad_a_ready", "skip": "pad_a"},
	{"name": "skip_e_guard_only", "at": "guard"},
	{"name": "skip_space_late", "skip": "space", "at": "late"},
	{"name": "skip_pad_a_late", "skip": "pad_a", "at": "late"},
	{"name": "skip_space_held_through_touchdown", "skip": "space", "hold_skip": true},
	{"name": "skip_pad_a_held_through_touchdown", "skip": "pad_a", "hold_skip": true},
	{"name": "skip_e_then_space_L-1", "land": [["space", -1]]},
	{"name": "skip_e_then_space_L0", "land": [["space", 0]]},
	{"name": "skip_e_then_space_L1", "land": [["space", 1]]},
	{"name": "skip_e_then_space_L2", "land": [["space", 2]]},
	{"name": "skip_e_then_space_L4", "land": [["space", 4]]},
	{"name": "skip_space_then_e_L-1", "skip": "space", "land": [["e", -1]]},
	{"name": "skip_space_then_e_L2", "skip": "space", "land": [["e", 2]]},
	{"name": "skip_pad_a_then_pad_a_L-1", "skip": "pad_a", "land": [["pad_a", -1]]},
	{"name": "skip_pad_a_then_pad_b_L-1", "skip": "pad_a", "land": [["pad_b", -1]]},
	{"name": "skip_e_then_esc_L-1", "land": [["esc", -1]]},
	{"name": "skip_e_held_move", "move": true},
	{"name": "pause_esc_resume_esc_then_skip", "pause": "esc"},
	{"name": "pause_esc_resume_enter_then_skip", "pause": "enter"},
	{"name": "pause_esc_resume_pad_a_then_skip", "pause": "pad_a"},
	{"name": "focus_out_mid_flight_held_move", "focus_out": true, "move": true},
	{"name": "skip_e_focus_out_at_touchdown", "focus_out_land": true},
	{"name": "mash_pad_a_every_12f", "mash": "pad_a", "every": 12},
	{"name": "mash_pad_a_every_20f", "mash": "pad_a", "every": 20},
	{"name": "mash_e_every_12f", "mash": "e", "every": 12},
	{"name": "mash_space_every_12f", "mash": "space", "every": 12},
	{"name": "mash_enter_every_12f", "mash": "enter", "every": 12},
]

var _i := -1
var _phase := "boot"
var _t := 0.0
var _trial: Dictionary = {}
var _r: Dictionary = {}
var _frames := 0
var _land_pf := -1
var _land_f := -1
var _skip_f := -1
var _pending: Array = []  # [ev, physics frame] to press, [ev, physics frame, "up"] to release
var _results: Array = []
var _motor_hooked: Object = null
var _pause_step := 0
var _pause_f := 0
var _only: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 100
	process_priority = 100
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o215-only="):
			_only = a.trim_prefix("--o215-only=").split(",")


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null or s.get("patch") == null:
		return null
	var o := OrbitSites.of(s)
	return s if o != null and o.sm != null and o.hop != null else null


func _sites() -> OrbitSites:
	return OrbitSites.of(_world())


func _hop() -> HubHop:
	return _sites().hop


func _lumi() -> Patch:
	return _world().get("patch") as Patch


# --- events ------------------------------------------------------------------------------------

func _events(ev: String, down: bool) -> Array:
	var out: Array = []
	match ev:
		"space", "e", "enter", "esc", "w":
			var k := InputEventKey.new()
			var code: Key = {"space": KEY_SPACE, "e": KEY_E, "enter": KEY_ENTER, "esc": KEY_ESCAPE, "w": KEY_W}[ev]
			k.keycode = code
			k.physical_keycode = code
			k.pressed = down
			out.append(k)
		"pad_a", "pad_b":
			var b := InputEventJoypadButton.new()
			b.device = 0
			b.button_index = JOY_BUTTON_A if ev == "pad_a" else JOY_BUTTON_B
			b.pressed = down
			b.pressure = 1.0 if down else 0.0
			out.append(b)
	return out


func _send(ev: String, down: bool) -> void:
	for e: InputEvent in _events(ev, down):
		Input.parse_input_event(e)


func _tap(ev: String, hold_ticks: int = 3) -> void:
	_send(ev, true)
	_pending.append([ev, Engine.get_physics_frames() + hold_ticks, "up"])


# --- loop --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_frames += 1
	var w := _world()
	if _phase in ["fly", "after"] and _trial.has("mash") and _frames % int(_trial["every"]) == 0 \
			and (_phase == "fly" or _frames - _land_f <= 80):
		_tap(str(_trial["mash"]), 2)
		_r["mash_n"] = int(_r.get("mash_n", 0)) + 1
	if _phase == "after" and w != null and _land_f >= 0 and _frames - _land_f > 1:
		if _hop().flying or bool(w.get("launching")):
			_r["relaunched_at_frame"] = _r.get("relaunched_at_frame", _frames - _land_f)
	if _phase == "after" and w == null:
		_r["scene_left"] = true
	match _phase:
		"boot":
			if w != null and not _hop().flying and not bool(w.get("launching")) and not Loader.active and _t > 4.0:
				print("%s world up on %s after %.1f s" % [LOG, _sites().so.globe.planet_id, _t])
				_next()
			elif _t > 300.0:
				print("%s FAIL no world" % LOG)
				get_tree().quit(2)
		"fly":
			_during_flight()
		"after":
			_after_landing()
		"rest":
			if _t > 1.5 and w != null and not _hop().flying and not bool(w.get("launching")) and not Loader.active:
				_next()


func _physics_process(_delta: float) -> void:
	var pf := Engine.get_physics_frames()
	for p: Array in _pending.duplicate():
		if pf >= int(p[1]):
			_pending.erase(p)
			if p.size() > 2:
				_send(str(p[0]), false)
			else:
				_send(str(p[0]), true)
				_pending.append([p[0], pf + 3, "up"])
	if _phase != "after" or _land_pf < 0:
		return
	var lumi := _lumi()
	var inp := lumi.input as SphereInput
	if inp and inp._interact_now:
		(_r["interact_ticks"] as Array).append(pf - _land_pf)


func _next() -> void:
	_i += 1
	while _i < TRIALS.size() and not _only.is_empty() and not _only.has(str(TRIALS[_i]["name"])):
		_i += 1
	if _i >= TRIALS.size():
		_finish()
		return
	_trial = TRIALS[_i]
	_r = {"name": _trial["name"], "jump_ticks": [], "interact_ticks": [], "pause_after": false, "picker_after": false}
	_land_pf = -1
	_land_f = -1
	_skip_f = -1
	_pause_step = 0
	_t = 0.0
	var lumi := _lumi()
	if _motor_hooked != lumi.sphere_motor:
		lumi.sphere_motor.jumped.connect(_on_jumped)
		_motor_hooked = lumi.sphere_motor
	_hop().hopped.connect(_on_hopped, CONNECT_ONE_SHOT)
	if bool(_trial.get("move", false)):
		_send("w", true)
	_phase = "fly"
	_frames = 0
	_sites()._arrive()


func _on_jumped() -> void:
	if _land_pf >= 0:
		(_r["jump_ticks"] as Array).append(Engine.get_physics_frames() - _land_pf)
	else:
		_r["jump_in_flight"] = true


func _skip_ev() -> String:
	return str(_trial.get("skip", "e"))


func _during_flight() -> void:
	var hop := _hop()
	if not hop.flying and _land_f >= 0:
		return
	var ready := hop._skip_hint != null and hop._skip_hint.visible and hop._skip_in <= 0.0
	var guard := hop._skip_hint != null and hop._skip_in > 0.0
	var at := str(_trial.get("at", "ready"))
	var no_skip := str(_trial["name"]).begins_with("watch") or str(_trial["name"]).begins_with("focus_out") or _trial.has("mash")
	if _trial.has("mash") and hop._skipped and not _r.has("skip_progress"):
		_r["skip_progress"] = snappedf(hop.progress, 0.001)
		_r["skip_ms"] = Time.get_ticks_msec()
	# Mid-flight pause: Esc opens the pause menu, then Esc / Enter / A closes it, then the skip.
	var pause := str(_trial.get("pause", ""))
	if pause != "" and _pause_step < 3:
		var pm: Variant = _world().get("pause_menu")
		if _pause_step == 0 and ready:
			_tap("esc")
			_pause_step = 1
			_pause_f = _frames
		elif _pause_step == 1 and _frames - _pause_f > 20:
			_r["pause_opened"] = pm != null and bool(pm.get("is_open"))
			_r["focus_in_menu"] = str(get_viewport().gui_get_focus_owner().name) if get_viewport().gui_get_focus_owner() else ""
			_tap(pause, 2)
			_pause_step = 2
			_pause_f = _frames
		elif _pause_step == 2 and _frames - _pause_f > 3:
			_r["pause_closed"] = pm != null and not bool(pm.get("is_open"))
			_r["skipped_by_resume_press"] = hop._skipped
			_pause_step = 3
			_pause_f = _frames
		return
	if pause != "" and _frames - _pause_f < 30:
		return  # let the resume press go stale before the skip
	if bool(_trial.get("focus_out", false)) and not _r.has("focus_out_done") and hop.progress > 0.3:
		_r["focus_out_done"] = true
		InputGuard.instance().focus_lost()
		InputGuard.instance().settle()
		_r["move_pressed_after_focus_loss"] = Input.is_action_pressed("move_forward")
	if no_skip or _skip_f >= 0:
		return
	var fire := (at == "guard" and guard) or (at == "ready" and ready) or (at == "late" and ready and hop.progress >= 0.9)
	if fire:
		_skip_f = _frames
		_r["skip_progress"] = snappedf(hop.progress, 0.001)
		_r["skip_ms"] = Time.get_ticks_msec()
		if bool(_trial.get("hold_skip", false)):
			_send(_skip_ev(), true)
			_r["held"] = true
		else:
			_tap(_skip_ev(), 2)


func _on_hopped(_to: int) -> void:
	_land_pf = Engine.get_physics_frames()
	_land_f = _frames
	_r["skipped"] = _hop()._skipped
	_r["skip_to_control_ms"] = Time.get_ticks_msec() - int(_r["skip_ms"]) if _r.has("skip_ms") else -1
	_r["fresh_at_touchdown"] = (_lumi().input as PlayerInput)._fresh()
	for p: Array in _trial.get("land", []):
		if int(p[1]) < 0:
			_send(str(p[0]), true)
			_pending.append([p[0], _land_pf + 3, "up"])
		else:
			_pending.append([p[0], _land_pf + int(p[1])])
	if bool(_trial.get("focus_out_land", false)):
		InputGuard.instance().focus_lost()
	_phase = "after"
	_t = 0.0


func _snap() -> Dictionary:
	var w := _world()
	var lumi := _lumi()
	var inp := lumi.input as SphereInput
	var cam: SphereCam = _sites().so.cam
	var hud := w.get("hud") as CanvasLayer
	var fo := get_viewport().gui_get_focus_owner()
	return {
		"enabled": inp.enabled, "fresh": inp._fresh(), "cam_on_lumi": cam.target == lumi, "cam_input": cam.input_enabled,
		"hud": hud != null and hud.visible, "focus": str(fo.get_path()) if fo else "", "time_scale": Engine.time_scale,
		"paused": get_tree().paused, "film_hold": Subtitles.film_holds_toasts, "hint": _hop()._skip_hint != null,
		"lumi_proc": lumi.can_process(), "visible": lumi.visible, "launching": bool(w.get("launching")),
		"veil": snappedf(_hop()._veil.color.a, 0.01) if is_instance_valid(_hop()._veil) else 0.0,
		"move_z": snappedf(inp.get_world_move(0.0).length(), 0.01),
	}


func _after_landing() -> void:
	var df := _frames - _land_f
	if _world() == null:
		if df > 600:
			_report()
			_finish()
		return
	var pm: Variant = _world().get("pause_menu")
	if pm != null and bool(pm.get("is_open")):
		_r["pause_after"] = true
	var picker := _sites().picker
	if picker and picker.is_open:
		_r["picker_after"] = true
	if df == 1:
		_r["s1"] = _snap()
	elif df == 6:
		_r["s6"] = _snap()
		if bool(_trial.get("hold_skip", false)):
			_send(_skip_ev(), false)
	elif df == 12 and bool(_trial.get("focus_out_land", false)):
		InputGuard.instance().settle()
		_tap("space")  # a fresh press after focus returns must act
	elif df == 70:
		_r["s70"] = _snap()
		# A distinct press long after touchdown must act (control really returned).
		_r["late_press_tick"] = Engine.get_physics_frames() - _land_pf
		_tap("space")
	elif df == 100:
		if bool(_trial.get("move", false)):
			_send("w", false)
		if pm != null and bool(pm.get("is_open")):
			pm.call("close_menu")
		if _sites().picker and _sites().picker.is_open:
			_sites().picker.close()
		_report()
		_phase = "rest"
		_t = 0.0


func _report() -> void:
	var late := int(_r.get("late_press_tick", 0))
	var jt: Array = _r["jump_ticks"]
	var early: Array = jt.filter(func(x: int) -> bool: return x < late)
	_r["late_press_acted"] = jt.any(func(x: int) -> bool: return x >= late and x <= late + 6)
	_r["early_jumps"] = early
	_r["early_interacts"] = (_r["interact_ticks"] as Array).filter(func(x: int) -> bool: return x < late)
	_r.erase("skip_ms")
	_results.append(_r)
	print("%s TRIAL %s" % [LOG, JSON.stringify(_r)])


func _finish() -> void:
	print("%s DONE %d trials" % [LOG, _results.size()])
	get_tree().quit(0)
