class_name InputFeel
extends RefCounted
## [input] How the controls feel in play, as small pieces SphereInput puts together: the stick's
## shape (a radial dead zone with a smooth rescale, a full-speed edge, a response curve), no twitch
## the other way when a stick is let go, and a trigger that counts from one depth and lets go at a
## lower one. The numbers are data/patch.json "input"; tools/input_probe.gd prints what they come to.

const DEFAULTS: Dictionary = {
	"stick_inner": 0.16, "stick_outer": 0.92, "stick_curve": 1.35, "snapback_s": 0.07,
	"trigger_press": 0.3, "trigger_release": 0.15, "interact_buffer_s": 0.15,
	"scoop_tap_s": 0.3, "settle_s": 0.06, "focus_click_s": 0.15,
	"sprint_tap_s": 0.3, "sprint_first_tap_s": 0.22,
	"boost_idle_s": 0.3, "full_hop_s": 0.5, "wheel_rest_s": 0.25, "swipe_min": 3.0,
}

static var _cfg: Dictionary = {}


## data/patch.json "input" over DEFAULTS (read once).
static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var d: Dictionary = DEFAULTS.duplicate()
		var j: Variant = Economy.read_json("res://data/patch.json").get("input", {})
		if j is Dictionary:
			for k: String in DEFAULTS:
				if (j as Dictionary).has(k):
					d[k] = float((j as Dictionary)[k])
		_cfg = d
	return _cfg


static func num(key: String) -> float:
	return float(cfg().get(key, DEFAULTS.get(key, 0.0)))


## A stick's raw vector (each axis -1..1) to what play reads. The length below `inner` is nothing,
## from `inner` to `outer` it rises smoothly from 0 to 1 (shaped by `curve`: 1 straight, above 1
## finer at small pushes), from `outer` on it is 1. Radial: the direction is kept exactly. A dead
## zone per axis snaps a slight diagonal onto the nearest axis and makes the corners faster.
static func shape(raw: Vector2, inner: float, outer: float, curve: float) -> Vector2:
	var l: float = raw.length()
	if l <= inner or l < 1e-6:
		return Vector2.ZERO
	var t: float = clampf((l - inner) / maxf(outer - inner, 0.01), 0.0, 1.0)
	return raw / l * pow(t, curve)


## One stick, sample by sample: shape() plus a short guard against the spring's overshoot. A stick
## let go from a strong push swings back past the centre for a frame or two (up to about a third
## of the travel on a worn pad); read as-is that is a twitch the other way. For `snap_s` after a
## strong push drops, a push against it under half travel reads as nothing; a real flick the other
## way (half travel or more) goes through at once.
class Stick:
	var inner: float = 0.16
	var outer: float = 0.92
	var curve: float = 1.35
	var snap_s: float = 0.07
	var _last := Vector2.ZERO
	var _was := Vector2.ZERO  # the strong push that was let go (unit)
	var _snap: float = 0.0

	func _init(c: Dictionary = {}) -> void:
		inner = float(c.get("stick_inner", inner))
		outer = float(c.get("stick_outer", outer))
		curve = float(c.get("stick_curve", curve))
		snap_s = float(c.get("snapback_s", snap_s))

	func reset() -> void:
		_last = Vector2.ZERO
		_was = Vector2.ZERO
		_snap = 0.0

	func feed(raw: Vector2, dt: float) -> Vector2:
		if raw.length() > 1.0:
			raw = raw.normalized()
		var l: float = raw.length()
		var l0: float = _last.length()
		if l0 >= 0.5 and (l < 0.5 or raw.dot(_last) < 0.0):
			_was = _last / l0
			_snap = snap_s
		elif _snap > 0.0:
			_snap = maxf(0.0, _snap - dt)
		_last = raw
		if _snap > 0.0 and raw.dot(_was) < 0.0:
			if l < 0.5:
				return Vector2.ZERO
			_snap = 0.0  # a real flick the other way
		return InputFeel.shape(raw, inner, outer, curve)


## A trigger as a button: down from `press`, up again only under `release`, so a finger resting
## near the threshold does not flicker it on and off. Keys and mouse buttons (0 or 1) pass as is.
class Trigger:
	var on: bool = false

	func feed(v: float, press: float, release: float) -> bool:
		on = v > release if on else v >= press
		return on
