class_name TidewellEvenings
extends EveningAct
## The crews' little mechanical shows. On the seaward edge of the landmark rafts there's a
## long, shallow strip of dry boards. The audience stands in one row, with a gap for Lumi.
## The toy is part of the trace. A visit after the photo finds it in its last pose, even
## after a load. Only the crew and their tripod pack up. See docs/EVENINGS.md.

const Props := preload("res://story/town_evening_props.gd")
const STRIP := Rect2(-4.5, -0.64, 9.0, 1.74)
const BACK: float = -0.36
const PHOTO := Vector3(3.92, 1.26, BACK)
const POSE_S: float = 6.8  # everyone is ready before the camera goes off
const OAK := Color(0.54, 0.37, 0.23)
const INK := Color(0.12, 0.20, 0.24)
const TEAL := Color(0.19, 0.46, 0.46)
const RUST := Color(0.78, 0.31, 0.19)
const OCHRE := Color(0.87, 0.63, 0.28)
const CANVAS := Color(0.93, 0.87, 0.72)

var _playing: bool = false
var _crab: Node3D
var _hat: Node3D
var _wheels: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _branches: Array[Node3D] = []
var _terns: Array[Node3D] = []


func rooms() -> Array[Rect2]:
	return [STRIP]


func in_trace(at: Vector2) -> bool:
	return absf(at.y - BACK) < 1.35 and absf(at.x) < STRIP.end.x + 1.0


func trace(caption: String, colors: Array, robots: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Trace"
	var parts: Array = []
	n.add_child(Props.frame(parts, PHOTO, caption, colors, robots))
	EggProps.collider(n, Vector3(1.08, 1.7, 0.18), Vector3(PHOTO.x, 0.85, BACK))
	match str(def["act"]):
		"crab":
			_fish_tin(n, parts)
		"octopus":
			_rigging(n, parts)
		"tree":
			_lookout(n, parts)
		"terns":
			_counting_rail(n, parts)
	_joint(n, "Stand", parts, Vector3.ZERO)
	_pose(POSE_S if TownEvenings.peek(eve.hub_index).get("done", false) else 0.0)
	return n


func party() -> Node3D:
	var n := Node3D.new()
	n.name = "Party"
	var parts: Array = []
	Props.camera(n, parts, Vector3(-4.05, 1.12, 0.72))
	_joint(n, "Camera", parts, Vector3.ZERO)
	return n


func use_at() -> Vector3:
	return Vector3(0, 0.9, 0.65)


func place(k: int, _n: int) -> Array:
	var side: float = -1.0 if k % 2 == 0 else 1.0
	var x: float = side * (1.06 + 1.07 * floorf(k * 0.5))
	return [Vector3(x, 0, 0.38 + 0.04 * absf(x)), Vector3(-x * 0.45, 0, 2.0)]


func begin() -> void:
	_playing = not Settings.reduced_motion
	_pose(0.0 if _playing else POSE_S)


func step(_delta: float, t: float, _dance: float) -> void:
	if not _playing:
		return
	_playing = t >= 0.0 and t < POSE_S and not Settings.reduced_motion
	_pose(t if _playing else POSE_S)


func _pose(t: float) -> void:
	match str(def["act"]):
		"crab":
			_borrow_hat(t)
		"octopus":
			for k: int in _arms.size():
				var side: float = -1.0 if k % 2 == 0 else 1.0
				var i: float = floorf(k * 0.5)
				var u: float = t - 0.46 * (7 - k)
				var rise: float = smoothstep(0.0, 1.15, u)
				var wave: float = sin(PI * smoothstep(1.15, 3.3, u))
				_arms[k].rotation.z = side * (0.05 + 0.15 * i + (0.20 + 0.34 * i) * rise + 0.24 * wave)
		"tree":
			for k: int in _branches.size():
				var spread: float = (k - 3) / 3.0
				_branches[k].rotation.z = spread * lerpf(0.18, 1.43, smoothstep(0.3, 6.0 - 2.0 * absf(spread), t))
		"terns":
			for k: int in _terns.size():
				var up: float = 1.0 if k == 0 else smoothstep(k - 0.35, k + 0.7, t)
				_terns[k].position.y = lerpf(1.24, 2.13 + 0.12 * (k % 3), up)


# All the fixed timber and hardware share one mesh. Only a part with its own pivot gets another.
static func _joint(n: Node3D, label: String, p: Array, at: Vector3) -> MeshInstance3D:
	var part := Props._merged(p)
	part.name = label
	part.position = at
	n.add_child(part)
	return part


static func _upright(n: Node3D, p: Array, x: float, h: float) -> void:
	var mid := Vector3(x, h * 0.5, BACK)
	Props._p(p, ProcMesh.box(Vector3(0.14, h, 0.14)), mid, OAK)
	for y: float in [0.11, h - 0.15]:
		Props._p(p, ProcMesh.box(Vector3(0.18, 0.13, 0.18)), Vector3(x, y, BACK), INK)
		if Settings.quality > Settings.Quality.LOW:
			Props._p(p, ProcMesh.cyl(0.032, 0.032, 0.04, 6), Vector3(x, y, BACK + 0.09), Props.STEEL, Vector3(90, 0, 0))
	EggProps.collider(n, Vector3(0.18, h, 0.18), mid)


static func _sides() -> int:
	return 8 if Settings.quality == Settings.Quality.LOW else 16


# North Quay. Two spoked wheels carry the tin along a shelf. The brim slips off
# its peg just when the crab is underneath, and rides back with him.
const RAIL_Y: float = 1.82
const WHEEL_R: float = 0.115


func _fish_tin(n: Node3D, p: Array) -> void:
	for side: float in [-1.0, 1.0]:
		_upright(n, p, side * 2.22, RAIL_Y - 0.14)
		Props._rod(p, Vector3(side * 2.22, 1.22, BACK), Vector3(side * 1.62, RAIL_Y - 0.10, BACK), 0.045, OAK)
	# Inset the timber under the steel running surface. Coincident top faces flicker.
	Props._p(p, ProcMesh.box(Vector3(4.68, 0.10, 0.44)), Vector3(0, RAIL_Y - 0.09, -0.25), TEAL)
	Props._p(p, ProcMesh.box(Vector3(4.70, 0.04, 0.46)), Vector3(0, RAIL_Y - 0.02, -0.25), Props.STEEL)
	EggProps.collider(n, Vector3(4.68, 0.14, 0.44), Vector3(0, RAIL_Y - 0.07, -0.25))
	var peg := Vector3(1.16, RAIL_Y + 0.92, -0.55)
	Props._rod(p, peg - Vector3.UP * 1.05, peg, 0.048, OAK)
	Props._rod(p, peg, peg + Vector3.BACK * 0.17, 0.03, INK)
	Props._rod(p, peg - Vector3.UP * 1.0, Vector3(1.16, RAIL_Y - 0.08, -0.33), 0.05, OAK)
	var tin: Array = []
	Props._p(tin, ProcMesh.cyl(0.45, 0.42, 0.31, _sides()), Vector3(0, 0.34, 0), RUST, Vector3.ZERO, Vector3(1, 1, 0.58))
	for y: float in [0.19, 0.49]:
		Props._p(tin, ProcMesh.cyl(0.46, 0.46, 0.036, _sides()), Vector3(0, y, 0), Props.STEEL, Vector3.ZERO, Vector3(1, 1, 0.58))
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 0.17, 0.60, 0.12)
		Props._rod(tin, eye - Vector3.UP * 0.14, eye, 0.027, INK)
		Props._p(tin, ProcMesh.sphere(0.085, _sides(), 4), eye, CANVAS)
		Props._p(tin, ProcMesh.sphere(0.047, 8, 4), eye + Vector3(0.02, 0, 0.057), INK)
		var claw := Vector3(side * 0.62, 0.46, 0)
		Props._rod(tin, Vector3(side * 0.38, 0.29, 0), claw, 0.055, RUST)
		for tip: float in [-0.11, 0.11]:
			Props._rod(tin, claw, claw + Vector3(tip, 0.18, 0), 0.064, RUST)
	_crab = _joint(n, "Crab", tin, Vector3(0, RAIL_Y, -0.18))
	_wheels.clear()
	for side: int in [-1, 1]:
		var wheel: Array = []
		Props._p(wheel, ProcMesh.cyl(WHEEL_R, WHEEL_R, 0.09, _sides()), Vector3.ZERO, INK, Vector3(90, 0, 0))
		Props._p(wheel, ProcMesh.box(Vector3(0.18, 0.03, 0.02)), Vector3(0, 0, 0.05), OCHRE)
		_wheels.append(_joint(_crab, "Wheel%d" % side, wheel, Vector3(0.26 * side, WHEEL_R, 0.12)))
	var hat: Array = []
	Props._p(hat, ProcMesh.cyl(0.52, 0.54, 0.05, _sides()), Vector3.ZERO, OCHRE, Vector3.ZERO, Vector3(1, 1, 0.57))
	Props._p(hat, ProcMesh.cyl(0.22, 0.29, 0.24, _sides()), Vector3(0, 0.13, 0), CANVAS)
	Props._p(hat, ProcMesh.cyl(0.29, 0.30, 0.07, _sides()), Vector3(0, 0.06, 0), TEAL)
	_hat = _joint(n, "SunHat", hat, Vector3.ZERO)


func _borrow_hat(t: float) -> void:
	var there: float = smoothstep(0.15, 2.9, t)
	var back: float = smoothstep(4.1, 6.6, t)
	_crab.position.x = lerpf(-1.16, 1.16, there) - 1.16 * back
	for wheel: Node3D in _wheels:
		wheel.rotation.z = -(_crab.position.x + 1.16) / WHEEL_R
	var off: float = smoothstep(2.9, 3.45, t)
	_hat.position = Vector3(1.16 * (1.0 - back), RAIL_Y + 0.97 - 0.26 * smoothstep(3.4, 3.95, t), -0.29 + 0.24 * off)


# Bell Moorings. A net float, the ends of eight mooring ropes and a little cork
# on each end. The arms answer one after another, the outside pair first.
func _rigging(n: Node3D, p: Array) -> void:
	for side: float in [-1.0, 1.0]:
		_upright(n, p, side * 2.43, 3.45)
	var beam := Vector3(0, 3.38, BACK)
	Props._p(p, ProcMesh.box(Vector3(5.14, 0.16, 0.16)), beam, TEAL)
	Props._rod(p, beam, Vector3(0, 2.99, BACK), 0.044, CANVAS)
	Props._rod(p, beam, Vector3(2.20, 3.17, BACK), 0.022, CANVAS)
	Props._rod(p, Vector3(2.20, 3.17, BACK), Vector3(2.20, 1.20, BACK), 0.022, CANVAS)
	Props._p(p, ProcMesh.cyl(0.07, 0.13, 0.20, _sides()), Vector3(2.20, 1.18, BACK), RUST)
	var head := Vector3(0, 2.56, -0.26)
	Props._p(p, ProcMesh.sphere(0.55, _sides(), 8), head, RUST, Vector3.ZERO, Vector3(1, 1.04, 0.60))
	Props._p(p, ProcMesh.cyl(0.50, 0.55, 0.12, _sides()), head + Vector3.UP * 0.17, CANVAS, Vector3.ZERO, Vector3(1, 1, 0.61))
	for side: float in [-1.0, 1.0]:
		var eye := head + Vector3(side * 0.21, -0.06, 0.29)
		Props._p(p, ProcMesh.sphere(0.113, _sides(), 5), eye, CANVAS)
		Props._p(p, ProcMesh.sphere(0.065, 8, 4), eye + Vector3(0, -0.02, 0.09), INK)
	_arms.clear()
	for k: int in 8:
		var side: float = -1.0 if k % 2 == 0 else 1.0
		var i: float = floorf(k * 0.5)
		var arm: Array = []
		var bend := Vector3(0.08 * side, -0.80, 0)
		var tip := Vector3(0.26 * side, -1.22 - i * 0.07, 0)
		Props._rod(arm, Vector3.ZERO, bend, 0.068, CANVAS)
		Props._rod(arm, bend, tip, 0.06, CANVAS)
		Props._p(arm, ProcMesh.sphere(0.09, _sides(), 4), bend, OAK)
		Props._p(arm, ProcMesh.sphere(0.12, _sides(), 5), tip, OCHRE if k % 4 < 2 else TEAL)
		var pin := head + Vector3(side * (0.08 + 0.086 * i), -0.44 + 0.05 * i, 0.10 - 0.06 * i)
		_arms.append(_joint(n, "Arm%d" % k, arm, pin))


# Pim's Hill. A fan of painted boards on a single bolt. The red and green
# marks on the trunk are Pim's and the tree's, as on the growing stick.
func _lookout(n: Node3D, p: Array) -> void:
	_upright(n, p, 0, 2.07)
	for k: int in 2:
		var x: float = -0.47 if k == 0 else 0.47
		var y: float = 0.39 if k == 0 else 0.63
		for leg: float in [-0.25, 0.25]:
			Props._p(p, ProcMesh.box(Vector3(0.08, y, 0.28)), Vector3(x + leg, y * 0.5, -0.24), INK)
			Props._p(p, ProcMesh.box(Vector3(0.06, 0.44, 0.065)), Vector3(x + leg, y + 0.20, -0.48), OAK)
		Props._p(p, ProcMesh.box(Vector3(0.74, 0.09, 0.43)), Vector3(x, y, -0.24), OAK)
		for j: int in 2:
			Props._p(p, ProcMesh.box(Vector3(0.74, 0.14, 0.07)), Vector3(x, y + 0.18 + j * 0.17, -0.43), TEAL)
		Props._p(p, ProcMesh.box(Vector3(0.15, 0.05, 0.03)), Vector3(0, 1.31 - k * 0.15, BACK + 0.08), RUST if k == 0 else TEAL)
	EggProps.collider(n, Vector3(1.72, 1.06, 0.51), Vector3(0, 0.53, -0.27))
	var leaf := Props.cloth(PackedVector2Array([Vector2(0, 0.38), Vector2(-0.35, 0.78), Vector2(-0.29, 1.34),
		Vector2(0, 1.63), Vector2(0.29, 1.34), Vector2(0.35, 0.78)]))
	_branches.clear()
	for k: int in 7:
		var board: Array = []
		var green := Color(0.34, 0.53, 0.32) if k % 2 == 0 else TEAL
		Props._p(board, leaf, Vector3.ZERO, green.lightened(0.055 * (k % 3)))
		Props._p(board, ProcMesh.box(Vector3(0.078, 1.38, 0.05)), Vector3(0, 0.69, 0), OAK)
		if Settings.quality > Settings.Quality.LOW:
			for sign_x: float in [-1.0, 1.0]:
				Props._rod(board, Vector3(0, 0.74, 0.01), Vector3(sign_x * 0.24, 1.06, 0.01), 0.018, OCHRE)
		_branches.append(_joint(n, "Bough%d" % k, board, Vector3(0, 2.04, -0.27 + k * 0.065)))
	Props._rod(p, Vector3(0, 2.04, BACK), Vector3(0, 2.04, 0.19), 0.094, OCHRE)


# Tern Rocks. Only one bird above the rail at first, as in the counter's last entry.
# Five more slide up on their sticks from inside the painted box.
func _counting_rail(n: Node3D, p: Array) -> void:
	for side: float in [-1.0, 1.0]:
		_upright(n, p, side * 2.32, 2.06)
	for k: int in 5:
		var col: Color = [INK, TEAL, INK, TEAL, CANVAS][k]
		Props._p(p, ProcMesh.box(Vector3(4.60, 0.19, 0.065)), Vector3(0, 1.0 + 0.2 * k, -0.035), col)
	Props._p(p, ProcMesh.box(Vector3(4.6, 0.36, 0.58)), Vector3(0, 0.72, -0.30), OAK)
	Props._p(p, ProcMesh.box(Vector3(4.6, 1.0, 0.06)), Vector3(0, 1.40, -0.56), OAK)
	EggProps.collider(n, Vector3(4.6, 1.36, 0.58), Vector3(0, 1.22, -0.30))
	_terns.clear()
	for k: int in 6:
		var bird: Array = []
		var x: float = (k - 2.5) * 0.74
		Props._p(bird, ProcMesh.box(Vector3(0.06, 0.65, 0.06)), Vector3(0, -0.31, 0), OAK)
		Props._p(bird, ProcMesh.sphere(0.20, _sides(), 6), Vector3.ZERO, CANVAS, Vector3.ZERO, Vector3(1.30, 0.78, 0.74))
		Props._p(bird, ProcMesh.sphere(0.14, _sides(), 6), Vector3(0.14, 0.16, 0), CANVAS)
		Props._p(bird, ProcMesh.sphere(0.146, _sides(), 5), Vector3(0.14, 0.225, 0), INK, Vector3.ZERO, Vector3(1, 0.57, 1))
		Props._p(bird, ProcMesh.cyl(0.006, 0.042, 0.15, 6), Vector3(0.32, 0.15, 0), RUST, Vector3(0, 0, -94))
		for s: float in [-1.0, 1.0]:
			Props._p(bird, ProcMesh.sphere(0.027, 6, 3), Vector3(0.18, 0.17, s * 0.128), INK)
			Props._rod(bird, Vector3(-0.16, 0, 0), Vector3(-0.33, 0.11, s * 0.1), 0.036, CANVAS)
			Props._p(bird, ProcMesh.sphere(0.16, _sides(), 4), Vector3(-0.07, 0.015, s * 0.11), Props.STEEL, Vector3.ZERO, Vector3(1.14, 0.50, 0.36))
		var tern := _joint(n, "Tern%d" % k, bird, Vector3(x, 0, -0.29))
		tern.rotation.y = PI if k >= 3 else 0.0
		_terns.append(tern)
