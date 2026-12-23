extends Node3D
## The furnace of the casting yard (home_light.gd). W and S open and close the air; the needle on the
## big gauge follows with the weight of a ton of metal. While it stands in the marked band the metal
## melts, outside it nothing happens: what is melted stays melted. Flame and melt show the heat too.
##   setup(yard, seat, props), begin(job), tick(delta), bot(delta), view(), to_state(), from_state(d)
##   as cast_crane.gd. It stands at AT unless the controller moves it.
##   job   {"low", "high": the band on a gauge of 0..1, "drift": how far the fire wanders by itself,
##          "hold_s": seconds in the band until it is melted, "parts": [..]}
##          parts: the melt in stages; each a dict {"low", "high", "hold_s", "drift", "say"?} over the
##          job's own values. The band moves to the next stage's place. Empty: one stage.

signal finished
signal stage_done(index: int)

const Crane := preload("res://planet/planets/anvil/cast_crane.gd")
const AT := Vector3(-3.0, 0.0, -4.0)
const STEP: float = 1.0 / 60.0
const REST_S: float = 30.0
const VALVE_RATE: float = 0.42      # of its way per second, keys held
const VALVE_ACCEL: float = 1.8
const WARM_W: float = 0.95          # rad/s: how soon the needle follows the air (settled in about 4 s)
const CALM: float = 0.8             # the drift that is left while the needle stands in the band
const BAND_MOVE_S: float = 2.2
const NARROWEST: float = 0.09
const REST: float = 0.12            # the pilot flame
const VIEW_M: float = 7.6

var yard: Node3D
var seat: Node
var job: Dictionary = {}
var active: bool = false
var valve: float = 0.0
var temp: float = REST
var low: float = 0.4                # the band as it is drawn and counted now
var high: float = 0.6
var stage: int = 0
var melted: float = 0.0             # seconds in the band, of this stage

var _stages: Array[Dictionary] = []
var _valve_v: float = 0.0
var _temp_v: float = 0.0
var _clock: float = 0.0
var _in: bool = false
var _goal: float = REST             # where the air and the draught are taking the needle
var _idle: int = 99
var _rest_s: float = 0.0            # s since anything happened here: after REST_S it costs nothing
var _shown: float = -1.0            # what the gauge's needle shows, a hair behind the heat
var _model: Node3D
var _valve: Node3D
var _valve0 := Basis()
var _eye: Node3D
var _props: GDScript


func setup(p_yard: Node3D, p_seat: Node, props: GDScript) -> void:
	yard = p_yard
	seat = p_seat
	_props = props
	if get_parent() == null:
		yard.add_child(self)
		position = AT
	_model = props.call("furnace")
	add_child(_model)
	_valve = _model.get_node("Valve")
	_valve0 = _valve.basis
	_eye = Node3D.new()
	_eye.name = "Eye"
	add_child(_eye)
	_eye.position = _eye_goal()
	_show(0.0)


func begin(p_job: Dictionary) -> void:
	job = p_job
	_stages.clear()
	var parts: Array = job.get("parts", [])
	var base: Dictionary = {"low": float(job.get("low", 0.45)), "high": float(job.get("high", 0.65)),
			"hold_s": float(job.get("hold_s", 30.0)), "drift": float(job.get("drift", 0.04)), "say": ""}
	for p: Variant in parts:
		var s: Dictionary = base.duplicate()
		s["hold_s"] = float(base["hold_s"]) / parts.size()
		if p is Dictionary:
			s.merge(p as Dictionary, true)
		_stages.append(s)
	if _stages.is_empty():
		_stages.append(base)
	for s: Dictionary in _stages:  # a band the needle can really stand in
		var mid: float = clampf((float(s["low"]) + float(s["high"])) * 0.5, 0.15, 0.93)
		var half: float = maxf(NARROWEST, absf(float(s["high"]) - float(s["low"]))) * 0.5
		s["low"] = mid - half
		s["high"] = mid + half
		s["hold_s"] = maxf(1.0, float(s["hold_s"]))
	stage = 0
	melted = 0.0
	low = float(_stages[0]["low"])
	high = float(_stages[0]["high"])
	valve = 0.0
	_in = false
	active = true
	_rest_s = 0.0
	if job.has("metal"):
		_props.call("set_metal", _model, str(job["metal"]))
	_show(0.0)


func progress() -> float:
	var all: float = 0.0
	var got: float = 0.0
	for i: int in _stages.size():
		all += float(_stages[i]["hold_s"])
		got += float(_stages[i]["hold_s"]) if i < stage else (melted if i == stage else 0.0)
	return clampf(got / all, 0.0, 1.0) if all > 0.0 else 0.0


func mark() -> Vector3:
	return _world(_gauge_at())


func in_band() -> bool:
	return _in


func view() -> Dictionary:
	return {"at": _model.get_node("Seat"), "look": _eye, "distance": VIEW_M, "pitch": -0.16, "fwd": -global_basis.z, "keys": _keys()}


func _gauge_at() -> Vector3:
	return Crane.within(self, _model.get_node("Gauge")).origin


func _world(p: Vector3) -> Vector3:
	return global_transform * p if is_inside_tree() else p


# --- The play ----------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	_idle = 0
	_rest_s = 0.0
	_run(delta, (seat.call("axis") as Vector2).y, true)
	seat.call("set_keys", _keys() + [["drop", tr("Step off")]])
	seat.call("say", _line())


## With nobody there the air falls back to a low fire, and nothing melts meanwhile.
func _process(delta: float) -> void:
	_idle += 1
	_rest_s += delta
	if _idle == 12:
		Audio.loop("an_light_furnace", 0.0)
	if _idle > 12 and _model != null and _rest_s < REST_S:
		_run(delta, -0.5, false)


func _run(delta: float, turn: float, manned: bool) -> void:
	var left: float = clampf(delta, 0.0, 4.0)
	while left > 0.0001:
		var h: float = minf(STEP, left)
		left -= h
		_sim(h, turn, manned)
	_show(delta)
	if manned:  # the fire roars with the air it is given
		Audio.loop("an_light_furnace", 0.3 + 0.7 * valve)


func _exit_tree() -> void:
	Audio.loop("an_light_furnace", 0.0)


func _sim(h: float, turn: float, manned: bool) -> void:
	_clock += h
	_valve_v = move_toward(_valve_v, turn * VALVE_RATE, VALVE_ACCEL * h)
	valve += _valve_v * h
	if valve < 0.0 or valve > 1.0:
		valve = clampf(valve, 0.0, 1.0)
		_valve_v = 0.0
	var s: Dictionary = _stages[mini(stage, _stages.size() - 1)] if not _stages.is_empty() else {}
	var goal: float = lerpf(REST, 1.0, valve)
	if active:
		# The fire breathes. In the band it is calmer: the player has found it.
		goal += float(s["drift"]) * (CALM if _in else 1.0) * (0.62 * sin(_clock * 0.37) + 0.38 * sin(_clock * 0.61 + 1.3))
	elif manned and stage >= _stages.size() and not _stages.is_empty():
		goal = (low + high) * 0.5
	_goal = goal
	# Critically damped: it leans into its way, slows down and stands, and never swings past by itself.
	_temp_v += ((goal - temp) * WARM_W * WARM_W - 2.0 * WARM_W * _temp_v) * h
	temp = clampf(temp + _temp_v * h, 0.0, 1.05)
	if s.is_empty():
		return
	low = move_toward(low, float(s["low"]), h * 0.5 / BAND_MOVE_S)
	high = move_toward(high, float(s["high"]), h * 0.5 / BAND_MOVE_S)
	var was: bool = _in
	_in = active and temp >= low and temp <= high
	if _in and not was and manned:
		_sound("tick", 0.8)
	if not (_in and manned):
		return
	melted += h
	if melted < float(s["hold_s"]):
		return
	melted = 0.0
	stage += 1
	stage_done.emit(stage - 1)
	_sound("an_light_furnace_open", 1.0)
	if stage >= _stages.size():
		active = false
		_in = false
		finished.emit()


# --- What is seen ------------------------------------------------------------------------------------

func _show(delta: float) -> void:
	# The needle trembles a little with the draught, more the wider the air is open.
	var tremble: float = (sin(_clock * 23.0) + sin(_clock * 31.7)) * 0.0016 * valve
	_shown = temp if _shown < 0.0 else lerpf(_shown, temp, 1.0 - exp(-14.0 * delta))
	_props.call("set_gauge", _model, _shown + tremble, low, high)
	_valve.basis = _valve0 * Basis(Vector3.BACK, -valve * TAU * 1.5)
	_props.call("set_heat", _model, clampf(temp * 1.08 + 0.03 * sin(_clock * 1.7) * temp, 0.0, 1.1))


## Between the gauge and the open hearth: both are in the picture, and the flame over them.
func _eye_goal() -> Vector3:
	return _gauge_at() * Vector3(0.6, 0.62, 0.6)


# --- The words ---------------------------------------------------------------------------------------

func _keys() -> Array:
	return [["move_forward", tr("More air")], ["move_back", tr("Less air")]]


func _line() -> String:
	if not active:
		return ""
	if _in:
		return tr("~ Just right. Melted: %d of 100") % int(progress() * 100.0)
	# Where the needle is on its way to, not where it is: nobody has to chase it.
	if _goal >= low and _goal <= high:
		return tr("~ Good. The needle is on its way")
	return tr("~ Too cold. Give it more air") if temp < low else tr("~ Too hot. Give it less air")


func _sound(what: String, pitch: float) -> void:
	if is_inside_tree():
		Audio.play_machine(what, self, pitch)


# --- The test player ---------------------------------------------------------------------------------

func bot(_delta: float) -> void:
	var ax := Vector2.ZERO
	if active:
		var want: float = inverse_lerp(REST, 1.0, float(_stages[stage]["low"]) * 0.5 + float(_stages[stage]["high"]) * 0.5)
		want += (float(_stages[stage]["low"]) * 0.5 + float(_stages[stage]["high"]) * 0.5 - _goal) * 0.8 + (valve - want) * 0.8 if absf(want - valve) < 0.2 else 0.0
		if absf(want - valve) > 0.015:
			ax.y = clampf((want - valve) * 6.0 - _valve_v * 1.2, -1.0, 1.0)
	seat.set("bot_axis", ax)


# --- Saves -------------------------------------------------------------------------------------------

func to_state() -> Dictionary:
	return {"valve": valve, "temp": temp, "stage": stage, "melted": melted}


func from_state(d: Dictionary) -> void:
	_rest_s = 0.0
	valve = clampf(float(d.get("valve", 0.0)), 0.0, 1.0)
	temp = clampf(float(d.get("temp", REST)), 0.0, 1.0)
	stage = clampi(int(d.get("stage", 0)), 0, _stages.size())
	melted = maxf(0.0, float(d.get("melted", 0.0)))
	_valve_v = 0.0
	_temp_v = 0.0
	_shown = -1.0
	_in = false
	active = stage < _stages.size()
	var s: Dictionary = _stages[mini(stage, _stages.size() - 1)]
	low = float(s["low"])
	high = float(s["high"])
	_show(0.0)
