class_name WakeView
extends Node3D
## The look at a landmark while its base wakes (wake_moment.gd): the view drifts from behind Lumi to
## a place that shows the landmark whole with him in front of it, holds, and drifts back. It takes
## nothing from the player: a move, a look, a click or a key sends it home.

const OUT_S: float = 1.6
const HOME_S: float = 1.3
const CUT_S: float = 0.45
const GRACE_S: float = 0.35     # the key that woke the base is still down
const MOUSE_PX: float = 60.0    # a hand resting on the mouse is no look
const BEARINGS: Array[float] = [0.0, 25.0, -25.0, 50.0, -50.0, 80.0, -80.0]

var over: bool = false
var cam: Camera3D
var _from: Camera3D
var _world: Node
var _at := Transform3D.IDENTITY
var _start := Transform3D.IDENTITY
var _hold: float = 4.0
var _t: float = 0.0
var _home: float = -1.0     # seconds since it turned home, -1: not yet
var _home_s: float = HOME_S
var _k0: float = 1.0        # how far out it was when it turned
var _mouse: float = 0.0


func start(purpose: HubPurpose, where: Dictionary, look: Dictionary) -> void:
	_world = purpose.so.w
	_from = get_viewport().get_camera_3d()
	if _from == null:
		over = true
		return
	_hold = float(look.get("hold", 4.0))
	var foot: Vector3 = where["pos"]
	var up: Vector3 = where["up"]
	var tall: float = clampf(((where["top"] as Vector3) - foot).dot(up), 5.0, 40.0)
	var lumi: Vector3 = (_world.get("patch") as Node3D).global_position
	var ahead: Vector3 = (lumi - foot).slide(up)
	if ahead.length() < 1.0:
		ahead = (purpose.sm.pad_xf(purpose.site).origin - foot).slide(up)
	ahead = ahead.normalized()
	var back: float = float(look.get("back", clampf(tall * 1.45, 13.0, 38.0)))
	var high: float = float(look.get("up", clampf(tall * 0.35, 3.0, 12.0)))
	var aim: Vector3 = foot + up * tall * float(look.get("aim", 0.5))
	ahead = ahead.rotated(up, deg_to_rad(float(look.get("side", 0.0))))
	var best: Vector3 = foot + ahead * back + up * high
	var best_clear: float = -1.0
	for deg: float in BEARINGS:
		var eye: Vector3 = foot + ahead.rotated(up, deg_to_rad(deg)) * back + up * high
		var clear: float = _clear(aim, eye)
		if clear > best_clear + 0.05:
			best_clear = clear
			best = aim.lerp(eye, clampf(clear - 0.06, 0.35, 1.0))
		if clear >= 1.0:
			break
	_at = Transform3D(Basis.looking_at(aim - best, up), best)
	_start = _from.global_transform
	cam = Camera3D.new()
	cam.fov = _from.fov
	cam.near = _from.near
	cam.far = _from.far
	cam.cull_mask = _from.cull_mask
	cam.attributes = _from.attributes
	cam.environment = _from.environment
	add_child(cam)
	cam.global_transform = _start
	cam.current = true


## The share of the way from a to b with nothing solid on it, looking from the camera's end so the
## landmark's own body does not count.
func _clear(a: Vector3, b: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(b, a.lerp(b, 0.35), PhysLayers.WORLD)
	q.hit_from_inside = true
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	return 1.0 if hit.is_empty() else 0.0


## Turns home now, quickly.
func cut() -> void:
	if _home < 0.0 and not over:
		_turn(CUT_S)


func _turn(s: float) -> void:
	_k0 = _k()
	_home = 0.0
	_home_s = s


func _k() -> float:
	return smoothstep(0.0, OUT_S, _t)


func _process(delta: float) -> void:
	if over:
		return
	if not is_instance_valid(_from) or not cam.current:  # a screen, film or flight took the view
		return stop()
	_t += delta
	if _home < 0.0:
		if _t > GRACE_S and (Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.3 or _busy()):
			_turn(CUT_S)
		elif _t > OUT_S + _hold:
			_turn(HOME_S)
	else:
		_home += delta
		if _home >= _home_s:
			return stop()
	var k: float = _k() if _home < 0.0 else _k0 * (1.0 - smoothstep(0.0, _home_s, _home))
	cam.global_transform = _from.global_transform.interpolate_with(_at, k)


func _busy() -> bool:
	return StoryScene.busy(_world) or (_world.has_method("any_screen_open") and bool(_world.call("any_screen_open")))


func _input(event: InputEvent) -> void:
	if over or _home >= 0.0 or _t < GRACE_S:
		return
	if event is InputEventMouseMotion:
		_mouse += (event as InputEventMouseMotion).relative.length()
		if _mouse > MOUSE_PX:
			cut()
	elif StoryScene.is_press(event):
		cut()  # the press still does what it does


func stop() -> void:
	if over:
		return
	over = true
	if cam and is_instance_valid(cam):
		if cam.current and is_instance_valid(_from):
			_from.current = true
		cam.queue_free()
	cam = null


func _exit_tree() -> void:
	stop()
