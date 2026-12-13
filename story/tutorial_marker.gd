class_name TutorialMarker
extends Node3D
## Fallback when the main mission guide does not own the current tutorial step.
const Badge := preload("res://story/waypoint_badge.gd")
const HEIGHTS := {"piece": 1.05, "self": 0.75, "bale": 1.0, "pad": 2.3, "bench": Badge.LIFT_M}
var world: Node
var _badge: Badge
var _kind: String = ""
var _goal := Vector3.ZERO
var _pos := Vector3.ZERO
var _has: bool = false
var _alpha: float = 0.0
var _finishing: bool = false
var _arrive: float = 0.0  # [opening-guide] seconds since it came up at its spot (negative: held back)


func _ready() -> void:
	top_level = true
	add_to_group("guide_3d")
	var layer := CanvasLayer.new()
	layer.layer = 4
	add_child(layer)
	_badge = Badge.new()
	layer.add_child(_badge.edge)
	layer.add_child(_badge)
	visible = false


func set_target(pos: Vector3, kind: String) -> void:
	if _finishing:
		return
	var jump: bool = not _has or pos.distance_to(_goal) > 9.0
	_goal = pos
	if kind != _kind:
		_kind = kind
		jump = jump or kind == "self"
	if jump:
		_pos = pos
		if _alpha > 0.0 and _has:
			_alpha = 0.0  # fade in fresh at the new spot rather than streak across the map
			_arrive = minf(_arrive, 0.0)  # [opening-guide] and arrive there again
	_has = true


func clear() -> void:
	_has = false


## Checklist done, fade out and free.
func finish() -> void:
	_finishing = true
	_has = false
	var tw := create_tween()
	tw.tween_interval(1.2)
	tw.tween_callback(queue_free)


func shown_alpha() -> float:
	return _alpha


## [opening-guide] Holds the marker back for `s` seconds before it comes up (the film's hand-off).
func hold_arrival(s: float) -> void:
	_arrive = minf(_arrive, -s)


func _process(delta: float) -> void:
	var hud: CanvasLayer = world.get("hud") as CanvasLayer if world else null
	var blocked: bool = (hud != null and not hud.visible) or (world != null and world.has_method("any_modal_open") and bool(world.call("any_modal_open")))
	var want: float = 1.0 if _has and not blocked else 0.0
	_alpha = move_toward(_alpha, want, delta * (2.5 if want > _alpha else 4.0))
	visible = _alpha > 0.01
	if not visible:
		_badge.clear()
		_arrive = minf(_arrive + delta, 0.0)  # [opening-guide] the next showing arrives fresh
		return
	_arrive += delta
	if _kind == "self":
		_pos = _goal
	else:
		_pos = _pos.lerp(_goal, clampf(delta * 9.0, 0.0, 1.0))
	var pt := _pos + OrbitUp.up(_pos) * float(HEIGHTS.get(_kind, 1.0))
	var fade := Waypoint.arrive_curve(_arrive / Waypoint.ARRIVE_S)
	_badge.track(get_viewport().get_camera_3d(), pt, _kind == "bench", _alpha * fade, 0.0, hud as HUD)
