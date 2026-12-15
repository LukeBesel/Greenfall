extends SceneTree
## [F099] The real game's opening film under a SYNTHETIC frame cadence. Not a Mac measurement:
## no Mac, no GPU and no display is involved. The engine runs headless at a fixed base step and
## this script changes Engine.time_scale before every frame, so every node in the game (the film,
## tweens, timers, physics) sees the frame times of the chosen profile.
##
##   godot --headless --path . --fixed-fps 120 -s tools/fable/f099/cadence_run.gd -- \
##       --fresh --orbit --intro --save-dir=f099_x --f099-profile=hitchy --f099-out=/tmp/x.json
##   optional: --f099-seed=N  --f099-skip-at=S (Esc at film second S)  --f099-stall=A:B (one frame
##   of B seconds when the film reaches second A)  --f099-hold (W held from the first film frame)
##
## Writes one JSON record: ordered events (shots, sounds, control, crash, finish) with film times.

const Cadence := preload("res://systems/fable/f099/cadence.gd")
const BASE_HZ: float = 120.0


class Recorder extends Node:
	## Stands in for audio/sound_log.gd (Audio.sound_log): every sound the game plays or drops.
	var from_override: String = ""
	var run: Node

	func played(sound: String, _bus: String = "", _db: float = 0.0, _length: float = 0.0, _variant: String = "", _pitch: float = 1.0) -> void:
		run.call("note", "sound", sound)

	func dropped(sound: String) -> void:
		run.call("note", "dropped", sound)

	func _caller() -> String:
		return ""


class Driver extends Node:
	var cad: RefCounted
	var out_path: String = ""
	var skip_at: float = -1.0
	var stall_at: float = -1.0
	var stall_s: float = 0.0
	var hold: bool = false
	var profile: String = ""
	var intro: Node
	var events: Array = []
	var frames: Array = []  # film frame times in ms (what the film's _process received)
	var _was: Dictionary = {}
	var _done_t: float = -1.0
	var _after: float = 0.0
	var _skipped: bool = false
	var _stalled: bool = false
	var _held: bool = false
	var _handoff_pos: Vector3
	var _moved: float = 0.0
	var state_at_control: Dictionary = {}
	var candidate: bool = false
	var _next_dt: float = 1.0 / 30.0
	var _wall0: int = 0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = -100000
		_wall0 = Time.get_ticks_msec()

	func film_t() -> float:
		return float(intro.get("_t")) if intro and is_instance_valid(intro) else -1.0

	func note(kind: String, what: String) -> void:
		if intro == null:
			return
		var shots: Array = intro.get("_shots")
		var si: int = int(intro.get("_si"))
		events.append({"t": snappedf(film_t(), 0.001), "k": kind, "w": what, "run": bool(intro.get("running")),
			"s": str(shots[si]["id"]) if si < shots.size() else "?", "after": snappedf(_after, 0.001)})

	func _key(code: Key, down: bool) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()

	func _watch(name_: String, v: Variant) -> void:
		if _was.get(name_) != v:
			if _was.has(name_):
				note(name_, str(v))
			_was[name_] = v

	## What the film and the game show right now; every change becomes an event.
	func _sample() -> void:
		var world: Node = intro.get("world") as Node
		var patch: Node3D = world.get("patch") as Node3D
		var running: bool = bool(intro.get("running"))
		var shots: Array = intro.get("_shots")
		var si: int = int(intro.get("_si"))
		_watch("shot", str(shots[si]["id"]) if si < shots.size() else "?")
		_watch("running", running)
		_watch("ending", bool(intro.get("ending")))
		_watch("placed", bool(intro.get("_placed")))
		_watch("handoff_done", bool(intro.get("_handoff_done")))
		_watch("intro_done", bool((get_tree().root.get_node("GameState").get("flags") as Dictionary).get("intro_done", false)))
		var inp: Variant = patch.get("input")
		var on: bool = inp != null and bool(inp.get("enabled"))
		_watch("control", on)
		var cam: Variant = world.get("cam")
		if cam != null:
			_watch("camera_input", bool(cam.get("input_enabled")))
		_watch("cine_hold", bool(patch.get("cine_hold")))
		var hud: Variant = world.get("hud")
		if hud != null:
			_watch("hud", bool(hud.get("visible")))
		# Lumi's own travel: before control is back only the film may place it.
		var pos: Vector3 = patch.global_position
		if on:
			if _handoff_pos == Vector3.ZERO:
				_handoff_pos = pos
				state_at_control = intro.call("end_state")
			_moved = maxf(_moved, pos.distance_to(_handoff_pos))

	func _process(delta: float) -> void:
		if Time.get_ticks_msec() - _wall0 > 420000:
			_finish("timeout")
			return
		if intro == null:
			var n: Node = get_tree().root.find_child("Intro", true, false)
			if n == null or not bool(n.get("running")):
				Engine.time_scale = 4.0  # loading: nothing to measure yet
				return
			intro = n
			intro.connect("finished", func() -> void:
				_sample()  # what changed earlier in this same frame is logged first
				note("finished", "")
				_done_t = film_t())
			events.append({"t": 0.0, "k": "start", "w": "", "run": true, "s": "planet", "after": 0.0})
			var cuts: Array = []
			for s: Dictionary in intro.get("_shots"):
				cuts.append(float(s["t1"]))
				if str(s["id"]) == "impact":
					cuts.append(float(s["t0"]) + float((s.get("p", {}) as Dictionary).get("hit_at", 1.0)))
			cad.call("set_cuts", cuts)
		var running: bool = bool(intro.get("running"))
		if running and bool(intro.get("_film")):
			frames.append(snappedf(delta * 1000.0, 0.01))
		else:
			_after += delta
		_sample()
		if hold and not _held:
			_held = true
			_key(KEY_W, true)
			note("key", "W down")
		if skip_at >= 0.0 and not _skipped and film_t() >= skip_at:
			_skipped = true
			note("key", "Esc")
			_key(KEY_ESCAPE, true)
			_key(KEY_ESCAPE, false)
			_key(KEY_ESCAPE, true)  # a second press on the next breath must do nothing more
			_key(KEY_ESCAPE, false)
		# The next frame's length.
		var dt: float = cad.call("next", film_t(), running)
		if stall_at >= 0.0 and not _stalled and running and film_t() + dt >= stall_at:
			_stalled = true
			dt = stall_s
			note("stall", "%.2f s" % stall_s)
		Engine.time_scale = dt * BASE_HZ
		if _done_t >= 0.0 and _after > 6.0:
			_finish("ok")

	func _finish(why: String) -> void:
		if _held:
			_key(KEY_W, false)
		Engine.time_scale = 1.0
		var rec: Dictionary = {
			"synthetic": true,
			"note": "Synthetic frame cadence, headless on Linux. Not a Mac measurement.",
			"profile": profile, "end": why, "events": events,
			"frames": frames.size(),
			"frame_ms_max": frames.max() if not frames.is_empty() else 0.0,
			"frame_ms_min": frames.min() if not frames.is_empty() else 0.0,
			"moved_after_control_m": snappedf(_moved, 0.01),
			"state_at_control": state_at_control, "candidate": candidate,
			"end_state": intro.call("end_state") if intro and is_instance_valid(intro) else {},
			"film_s": snappedf(_done_t, 0.001),
		}
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(rec))
		f.close()
		print("[f099] %s: %s, %d film frames, %d events -> %s" % [profile, why, frames.size(), events.size(), out_path])
		get_tree().quit(0 if why == "ok" else 1)


func _initialize() -> void:
	var d := Driver.new()
	d.name = "F099Driver"
	var seed_: int = 99
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f099-profile="):
			d.profile = a.get_slice("=", 1)
		elif a.begins_with("--f099-out="):
			d.out_path = a.get_slice("=", 1)
		elif a.begins_with("--f099-seed="):
			seed_ = int(a.get_slice("=", 1))
		elif a.begins_with("--f099-skip-at="):
			d.skip_at = float(a.get_slice("=", 1))
		elif a.begins_with("--f099-stall="):
			var v: String = a.get_slice("=", 1)
			d.stall_at = float(v.get_slice(":", 0))
			d.stall_s = float(v.get_slice(":", 1))
		elif a == "--f099-hold":
			d.hold = true
		elif a == "--f099-candidate":
			d.candidate = true
			node_added.connect(_swap_in_candidate)
	d.cad = Cadence.new(d.profile, seed_)
	root.add_child.call_deferred(d)
	var rec := Recorder.new()
	rec.name = "F099Recorder"
	rec.run = d
	root.add_child.call_deferred(rec)
	(root.get_node("Audio") as Node).set.call_deferred("sound_log", rec)
	change_scene_to_file.call_deferred("res://scenes/boot.tscn")


## --f099-candidate: the film node gets systems/fable/f099/intro_candidate.gd the moment the game
## adds it (before its _ready and before play()), keeping what the game had already set on it.
func _swap_in_candidate(n: Node) -> void:
	var sc: Script = n.get_script() as Script
	if sc == null or sc.resource_path != "res://story/intro.gd":
		return
	var keep: Dictionary = {}
	for p: Dictionary in n.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			keep[p["name"]] = n.get(p["name"])
	n.set_script(load("res://systems/fable/f099/intro_candidate.gd"))
	for k: String in keep:
		n.set(k, keep[k])
	print("[f099] candidate film script swapped in")
