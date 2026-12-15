extends Intro
## [F099] The opening film's own frame loop under a synthetic frame rhythm, as a trace of events.
## Real, unchanged code from story/intro.gd: _process (the clock, the walk from shot to shot),
## _fire_cues (cues, lines and sounds by time), _run_impact (when the crash happens) and the shot
## timeline from data/intro_shots.json. Stubbed here, because they need the whole game world:
## every picture, camera and sound call, the shots' set-up (_enter keeps only the bookkeeping
## and the two rules that matter: a shot after the fall places the pod if it is not placed yet,
## and the last shot marks the hand-off), and the end (_finish keeps its "only once" guard).
## This is a model of frame timing in the cloud. It is NOT a measurement on a Mac.

var trace: Array[String] = []
var crashes_with_fx: int = 0
var crashes_silent: int = 0
var crash_sounds: int = 0
var handoffs: int = 0
var finishes: int = 0
## true = the proposed fix (docs/fable/F099.md): a frame that jumps over the crash still plays it.
var patched: bool = false


func begin() -> void:
	_table = Intro.load_table()
	_shots = Intro.timeline(_table)
	running = true
	_film = true
	_t = 0.0
	_placed = false
	_handoff_done = false
	_enter(0, 0.0)


## One film frame of `delta` seconds, through the game's own _process.
func frame(delta: float) -> void:
	if patched and running and _film:
		# The fix under test, placed where it would go in _process's shot walk: before leaving
		# the crash shot, the crash is played if the frame jumped over it.
		var t_next := _t + delta
		var i := _si
		while i < _shots.size() and t_next >= float(_shots[i]["t1"]):
			if str(_shots[i]["id"]) == "impact" and not _placed:
				trace.append("fix: crash played before leaving the shot")
				_land(true)
			i += 1
	_process(delta)


func _enter(i: int, lt: float) -> void:
	_si = i
	_lt = lt
	_cue_i = 0
	_line_i = 0
	_sfx_i = 0
	_acc.clear()
	var s: Dictionary = _shots[i]
	for c: Variant in s["cues"]:
		if float(c[0]) < lt - 0.001:
			_cue_i += 1
	for l: Variant in s.get("lines", []):
		if float(l[0]) < lt - 0.001:
			_line_i += 1
	for x: Variant in s.get("sfx", []):
		if float(x[0]) < lt - 0.001:
			_sfx_i += 1
	var id := str(s["id"])
	trace.append("shot " + id)
	if str(s["set"]) == "world" and id not in ["sky", "impact"] and not _placed:
		_land(false)  # Intro._world_state(1 and up): "if not _placed: _land(false)"
	if id == "handoff":
		_handoff_done = true  # Intro._in_handoff
		handoffs += 1
		trace.append("handoff")


func _pose(_delta: float) -> void:
	_fire_cues(_lt)
	if str(_shots[_si]["id"]) == "impact":
		_run_impact(_lt, 0.0, _delta)


func _approach(_lt2: float) -> void:
	pass


func _land(with_fx: bool) -> void:
	_placed = true
	_land_t = _t if with_fx else -100.0
	if with_fx:
		crashes_with_fx += 1
		trace.append("crash")
		_snd("pod_crash", 1.0, -1.0, "impact")
	else:
		crashes_silent += 1
		trace.append("pod placed without the crash")


func _snd(name_: String, _pitch: float = 1.0, _db: float = 0.0, _fallback: String = "blip") -> void:
	if name_ == "pod_crash":
		crash_sounds += 1
	trace.append("sound " + name_)


func _say(key: String) -> void:
	trace.append("line " + key)


func _finish() -> void:
	if not running:
		return
	running = false
	_film = false
	finishes += 1
	trace.append("finish")


func of_kind(kind: String) -> Array[String]:
	var out: Array[String] = []
	for e: String in trace:
		if e.begins_with(kind + " "):
			out.append(e)
	return out


func _cue(n: String) -> void:
	trace.append("cue " + n)


func _cue_title_in() -> void: _cue("title_in")
func _cue_title_out() -> void: _cue("title_out")
func _cue_first_streak() -> void: _cue("first_streak")
func _cue_more_streaks() -> void: _cue("more_streaks")
func _cue_barrage() -> void: _cue("barrage")
func _cue_engine_meteor() -> void: _cue("engine_meteor")
func _cue_engine_hit() -> void: _cue("engine_hit")
func _cue_hit_meteor() -> void: _cue("hit_meteor")
func _cue_dome_hit() -> void: _cue("dome_hit")
func _cue_vault_shake() -> void: _cue("vault_shake")
func _cue_grab_tray() -> void: _cue("grab_tray")
func _cue_seal_pod() -> void: _cue("seal_pod")
func _cue_drop_pod() -> void: _cue("drop_pod")
func _cue_let_go() -> void: _cue("let_go")
func _cue_glim_flare() -> void: _cue("glim_flare")
func _cue_open_hatch() -> void: _cue("open_hatch")
func _cue_eyes_open() -> void: _cue("eyes_open")
func _cue_battery() -> void: _cue("battery")
func _cue_look_left() -> void: _cue("look_left")
func _cue_look_right() -> void: _cue("look_right")
func _cue_look_far() -> void: _cue("look_far")
func _cue_hear() -> void: _cue("hear")
func _cue_look_station() -> void: _cue("look_station")
func _cue_relay_drop() -> void: _cue("relay_drop")
