extends Node3D
## The storm board at the foot of the Pan Light (wind_run.gd): here Lumi hears the storm warning,
## opens the storm chart, lights the lamp for the night and hangs up Ruth's lantern. Its shutters,
## barometer and cones tell how far things are; they are read from the run, so nothing is saved.
## It stands as soon as the home base does, and stays after the chapter. Looks: wind_board_props.gd.

const Props := preload("res://planet/planets/tidewell/wind_board_props.gd")
const Chart := preload("res://planet/planets/tidewell/wind_chart.gd")
const POLL_S: float = 0.3
const REACH_M: float = 3.0
const FRONT_M: float = 1.2       # where Lumi stands before it
const SEEN_M: float = 40.0       # nearer than this, a change is played, not just there
const TURN_S: float = 0.9
const CRACKLE_S: float = 0.9
const LEVEL_M: float = 0.12      # a deck this even
const ROOM := Vector3(2.9, 2.0, 1.5)

var run: Node3D
var _look: Node3D
var _spot: Node3D
var _flaps: Array[Node3D] = []
var _cones: Array[Node3D] = []
var _needle: Node3D
var _sites: Array[int] = []
var _shown: Array[bool] = []
var _up: int = 0
var _wait: float = 0.0
var _hearing: bool = false


func _init() -> void:
	name = "WindBoard"


func _process(delta: float) -> void:
	if _needle != null:
		var to: float = lerpf(Props.NEEDLE_FAIR, Props.NEEDLE_LOW, _low())
		_needle.rotation.z = lerpf(_needle.rotation.z, to, 1.0 - exp(-delta * 0.8))
	_wait -= delta
	if _wait > 0.0 or run == null or not run.ready_:
		return
	_wait = POLL_S
	if _look != null:
		_follow()
		return
	var light: Dictionary = run.light()
	if not light.is_empty():
		_stand(light)


## Where the barometer points: 0 fair, 1 storm.
func _low() -> float:
	return clampf(float(run.sky.get("level")), 0.0, 1.0)


# --- Standing it up -------------------------------------------------------------------------------

func _stand(light: Dictionary) -> void:
	for r: Dictionary in run.rows():
		_sites.append(int(r["site"]))
		_shown.append(run.is_ready(int(r["site"])))
	var names: Array = _sites.map(func(s: int) -> String: return HubPlan.hub_name("tidewell", s))
	_look = Props.assembled(names, Chart.places(run.mail.hubs, _sites), _shown, _low())
	add_child(_look)
	_look.global_transform = _place(light)
	_up = _shown.count(true)
	_needle = _look.get_node("Needle")
	for k: int in _sites.size():
		_flaps.append(_look.get_node("Flap%d" % k))
	for k: int in Props.CONES:
		_cones.append(_look.get_node("Cone%d" % k))
	_solid(Vector3(0, 1.25, 0), Vector3(2.5, 2.5, 0.3))
	_spot = Node3D.new()
	_look.add_child(_spot)
	_spot.position = Vector3(0, 0, FRONT_M)
	run.use_spot(_spot, REACH_M, _words, _use, _open)


func _solid(at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	body.add_child(shape)
	body.position = at
	_look.add_child(body)


## Before the light, facing the pad, on even deck with nothing in the way. The light stands on a
## raft of its own, and the straight line to the pad runs down its ramp: then a little to the side.
func _place(light: Dictionary) -> Transform3D:
	var foot: Vector3 = light["pos"]
	var up: Vector3 = foot.normalized()
	var pad: Vector3 = run.purpose().sm.pad_xf(0).origin
	var toward: Vector3 = (pad - foot).slide(up).normalized()
	var far: float = float(run.cfg["board_m"])
	for m: float in [far, far - 1.0, far + 1.0, far - 2.0, far - 3.0]:
		for turn: float in [0.0, 25.0, -25.0, 50.0, -50.0, 75.0, -75.0, 100.0, -100.0]:
			var at: Variant = _deck_at(foot + toward.rotated(up, deg_to_rad(turn)) * m, foot)
			if at is Vector3:
				var t: Transform3D = _facing(at, pad)
				if _fits(t, foot):
					return t
	return _facing(TargetReach.for_world(run.world(), true).open_spot(foot + toward * far), pad)


static func _facing(at: Vector3, to: Vector3) -> Transform3D:
	var up: Vector3 = at.normalized()
	return Transform3D(SphereMath.basis_from_up_fwd(up, (at - to).slide(up).normalized()), at)


## The floor under a point, null when it is not about as high as the light's foot.
func _deck_at(at: Vector3, foot: Vector3) -> Variant:
	var up: Vector3 = at.normalized()
	var on: Vector3 = up * foot.length()
	var ray := PhysicsRayQueryParameters3D.create(on + up * 1.2, on - up * 0.6, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.get("position")


func _fits(t: Transform3D, foot: Vector3) -> bool:
	for p: Vector2 in [Vector2(-1.5, -0.5), Vector2(1.7, -0.5), Vector2(-1.5, 0.5), Vector2(1.7, 0.5), Vector2(-0.6, FRONT_M + 0.6), Vector2(0.6, FRONT_M + 0.6)]:
		var on: Vector3 = t * Vector3(p.x, 0, p.y)
		var at: Variant = _deck_at(on, foot)
		if not at is Vector3 or absf((at as Vector3).length() - t.origin.length()) > LEVEL_M:
			return false
	var box := BoxShape3D.new()
	box.size = ROOM
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box
	ask.transform = t * Transform3D(Basis(), Vector3(0.1, ROOM.y * 0.5 + 0.2, 0.3))
	ask.collision_mask = PhysLayers.SOLID
	return get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


# --- What it shows --------------------------------------------------------------------------------

## A shutter turns and a cone goes up for each island made ready. Lumi sees it when he comes home.
func _follow() -> void:
	var near: bool = run.lumi().global_position.distance_to(_look.global_position) < SEEN_M
	var hoisted: int = run.order().size() if run.phase() in ["ready", "watch"] else 0
	for k: int in _sites.size():
		var is_so: bool = run.is_ready(_sites[k])
		if is_so == _shown[k]:
			continue
		_shown[k] = is_so
		_move(_flaps[k], "rotation:y", PI if is_so else 0.0, near)
		if near:
			Audio.play("clunk", 1.5, -14.0)
	if hoisted == _up:
		return
	_up = hoisted
	for k: int in _cones.size():
		_move(_cones[k], "position:y", Props.CONE_HIGH if k < _up else Props.CONE_LOW, near)


func _move(n: Node3D, what: String, to: float, near: bool) -> void:
	if not near:
		n.set_indexed(what, to)
		return
	n.create_tween().tween_property(n, what, to, TURN_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Where Ruth's lantern hangs: the hook's bend, y up, +Z the board's front.
func hook_xf() -> Transform3D:
	return _look.global_transform * Transform3D(Basis(), Props.HOOK) if _look != null else Transform3D()


# --- E --------------------------------------------------------------------------------------------

func _open() -> bool:
	return not _hearing and run.phase() in ["warn", "ready", "watch", "lamp"] and not bool(run.watch.get("running")) and not bool(run.shore.get("hanging")) and not run.mail._hopping()


func _words() -> String:
	match run.phase():
		"warn": return tr("%s   listen to the storm warning") % "E"
		"ready": return tr("%s   look at the storm chart") % "E"
		"watch": return tr("%s   light the Pan Light and sit out the storm") % "E"
		"lamp": return tr("%s   hang up Ruth's lantern") % "E"
	return ""


func _use() -> void:
	if run.phase() == "warn":
		_hear()
	else:
		run.use_board()


## The harbour's old voice, taken down as it speaks. The step is done once it has been read; a quit
## before that leaves the warning still to be heard.
func _hear() -> void:
	_hearing = true
	Audio.play("radio", 0.9, -4.0)
	await get_tree().create_timer(CRACKLE_S, false).timeout
	var viewer: DocumentView = run.world().get("doc_view") as DocumentView
	if viewer == null:
		_hearing = false
		run.use_board()
		return
	if run.mail._hopping() or bool(run.world().get("orbit").call("any_screen_open")):
		_hearing = false
		return
	run.world().get("orbit").call("set_input", false)
	viewer.show_doc({"kind": "log", "header": "S T O R M   W A R N I N G", "title": tr("The harbour radio"),
		"body": tr("All islands, all islands. Big wind coming in from the sea.\n\nTie down what is loose. Close what bangs. Bring in the chairs.\n\nThe Pan Light stays lit. Good night, and good luck.")})
	await viewer.closed
	_hearing = false
	run.use_board()


func focus() -> Dictionary:
	if _spot == null:
		return {}
	var lumi: Vector3 = _spot.global_transform.affine_inverse() * run.lumi().global_position
	if lumi.y < -0.3 and (absf(lumi.x) > 2.5 or lumi.z < 0.0):  # off the raft: round to its ramp first
		return {"pos": _spot.global_position, "way": _spot.global_transform * Vector3(0, 0, 7.0)}
	return {"pos": _spot.global_position}
