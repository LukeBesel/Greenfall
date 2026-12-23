class_name TankHillGauge
extends Node3D
## Tank Hill's water coming back (issue 98, V03): the covered reservoir's level gauge and the valve
## on its main to the pump house. No watering mechanic: it only shows the flow.
##
## The gauge is the old float-and-board kind: a tall graduated board on two posts on the ground at
## the reservoir's front-west corner, its back to the wall (facing the street towards the Hill Tank's
## console, and the yard side on the slant), a pulley at its head, a cable from the float in the
## reservoir (through a sleeve in the roof) over the pulley to a weighted pointer that slides on the
## board. Low enough to sit in the play camera's view below the objective card. As the water rises the float lifts and the pointer
## comes DOWN: the board's red band (empty) is at the top, its green band (full) low down.
##
## Asleep (broken): the pointer rests at the top in the red, the valve's handwheel is shut with its
## chain on, the pressure dial reads nothing. On a live wake: the handwheel turns open (two and a half
## turns, its stem rising), one clunk as it reaches the stop; the dial's needle swings up (a small
## overshoot, settling); then the pointer creeps down the board into the green, the pulley turning
## with the cable. Settled: valve open, the dial at working pressure, the pointer in the green.
##
## Pure pose_at(t) (0 broken .. DURATION settled), the rules of bus_depot_bay.gd and
## art/base-restarts' gantry_lift.gd: only a live broken -> powered change plays it.
##
## Frame: this node sits in the reservoir block's frame (tank_hill.gd _block_xf: +z to the yard).
## The gauge and the valve are children placed by setup().

signal settled

const DURATION: float = 11.0
const T_WHEEL0: float = 0.6
const T_WHEEL1: float = 3.6    # fully open: clunk
const TURNS: float = 2.5
const T_DIAL0: float = 3.0
const T_DIAL1: float = 4.6
const T_FILL0: float = 4.0
const T_FILL1: float = 10.6
const FAR_M: float = 160.0

const BOARD_Y0: float = 0.5    # board bottom above the ground
const BOARD_H: float = 4.0
const PTR_EMPTY: float = 3.95  # pointer height when empty: in the red band
const PTR_FULL: float = 1.2    # ...when full: in the green band
const PULLEY_Y: float = 4.75
const PULLEY_R: float = 0.24
const DIAL_DEG: float = 210.0  # working pressure
## The dial faces out to the side of the main (its -x in the valve's frame: west, to the yard path).
const DIAL_XF: Transform3D = Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, 1, 0), Vector3(-1, 0, 0)), Vector3.ZERO)

## Where the float cable goes into the reservoir (gauge frame): a sleeve on the roof behind the board.
var sleeve := Vector3(0.3, 1.9, -1.2)
var played: int = 0
var t: float = DURATION
var playing: bool = false

var _state: String = "broken"
var _calm: bool = false
var _clunked: bool = false
var _gauge: Node3D        # on the ground, board facing its +z
var _pointer: Node3D
var _pulley: Node3D
var _cable_a: MeshInstance3D   # pointer -> pulley (front)
var _valve: Node3D        # on the main, the stem along its +y
var _wheel: Node3D
var _needle: Node3D
var _chain: MeshInstance3D
var _all: Array[MeshInstance3D] = []


## gauge_xf / valve_xf: where the gauge (on the ground, board facing its +z) and the valve (on the
## pipe's axis) stand, in this node's frame. Set `sleeve` first.
func setup(seed_: int, gauge_xf: Transform3D, valve_xf: Transform3D) -> void:
	_gauge = Node3D.new()
	_gauge.name = "LevelGauge"
	_gauge.transform = gauge_xf
	add_child(_gauge)
	var b := KitMesh.Builder.new(seed_)
	# Two posts on base plates, a head beam, the board with its bands and ticks, a guide rod.
	for s: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(0.12, PULLEY_Y + 0.1, 0.12), KitMesh.xf(Vector3(s * 0.52, (PULLEY_Y + 0.1) * 0.5, 0)), 0.01)
		b.box("dark_steel", Vector3(0.4, 0.05, 0.4), KitMesh.xf(Vector3(s * 0.52, 0.025, 0)), 0.005)
		b.rod("dark_steel", Vector3(s * 0.52, 1.3, -0.06), Vector3(s * 0.52, 1.3, -0.5), 0.03, 4)  # bracket to the wall
		b.rod("dark_steel", Vector3(s * 0.52, 3.4, -0.06), Vector3(s * 0.52, 1.95, -0.85), 0.03, 4)  # stay to the roof edge
	b.box("dark_steel", Vector3(1.2, 0.12, 0.2), KitMesh.xf(Vector3(0, PULLEY_Y + 0.12, 0)), 0.01)
	b.box("paint:#d9d4c6", Vector3(0.9, BOARD_H, 0.05), KitMesh.xf(Vector3(0, BOARD_Y0 + BOARD_H * 0.5, -0.04)), 0.01)
	b.box("paint:#a8432e", Vector3(0.9, 0.9, 0.012), KitMesh.xf(Vector3(0, BOARD_Y0 + BOARD_H - 0.55, -0.01)), 0.002)
	b.box("paint:#4f7a3a", Vector3(0.9, 1.1, 0.012), KitMesh.xf(Vector3(0, BOARD_Y0 + 0.85, -0.01)), 0.002)
	var nt: int = int(BOARD_H / 0.25)
	for k: int in nt + 1:
		var y: float = BOARD_Y0 + k * 0.25
		b.box("dark_steel", Vector3(0.5 if k % 4 == 0 else 0.26, 0.035, 0.01), KitMesh.xf(Vector3(-0.17 if k % 4 == 0 else -0.29, y, 0.0)), 0.001)
	b.rod("steel", Vector3(0.3, BOARD_Y0, 0.08), Vector3(0.3, BOARD_Y0 + BOARD_H, 0.08), 0.02, 5)  # the pointer's guide
	for yy: float in [BOARD_Y0, BOARD_Y0 + BOARD_H]:
		b.box("dark_steel", Vector3(0.1, 0.06, 0.14), KitMesh.xf(Vector3(0.3, yy, 0.03)), 0.005)
	# The roof sleeve the float cable goes down through, behind the board, and that side of the cable.
	b.cyl("dark_steel", 0.16, 0.35, KitMesh.xf(sleeve), 0.02, 10)
	b.rod("steel", sleeve + Vector3(0, 0.35, 0), Vector3(0.3, PULLEY_Y, -0.25 - PULLEY_R), 0.012, 4)
	_all.append(_mesh(b, "GaugeFrame", _gauge))
	# The pulley (turns with the cable), on the head beam's back.
	_pulley = Node3D.new()
	_pulley.name = "Pulley"
	_pulley.position = Vector3(0.3, PULLEY_Y, -0.25)
	_gauge.add_child(_pulley)
	var pb := KitMesh.Builder.new(seed_ + 1)
	pb.rod("dark_steel", Vector3(-0.05, 0, 0), Vector3(0.05, 0, 0), PULLEY_R, 12)
	for k: int in 3:
		pb.box("paint:#a8432e", Vector3(0.11, PULLEY_R * 1.7, 0.05), Transform3D(Basis(Vector3.RIGHT, TAU * k / 3.0), Vector3.ZERO), 0.003)
	_all.append(_mesh(pb, "PulleyMesh", _pulley))
	# The pointer: a weight on the guide with a dark arrow plate across the board (reads on red, white and green).
	_pointer = Node3D.new()
	_pointer.name = "Pointer"
	_gauge.add_child(_pointer)
	var wb := KitMesh.Builder.new(seed_ + 2)
	wb.box("dark_steel", Vector3(0.16, 0.34, 0.16), KitMesh.xf(Vector3(0.3, 0, 0.08)), 0.02)
	wb.box("paint:#24282a", Vector3(0.62, 0.12, 0.04), KitMesh.xf(Vector3(-0.05, 0, 0.06)), 0.01)
	wb.add("paint:#24282a", _tri_arrow(), KitMesh.xf(Vector3(-0.36, 0, 0.06)))
	_all.append(_mesh(wb, "PointerMesh", _pointer))
	var cb := KitMesh.Builder.new(seed_ + 3)
	cb.rod("steel", Vector3.ZERO, Vector3.UP, 0.012, 4)
	_cable_a = _mesh(cb, "Cable", _gauge)
	_all.append(_cable_a)
	# --- The valve on the main: body, bonnet, rising stem, handwheel, the dial on a bracket, the chain.
	_valve = Node3D.new()
	_valve.name = "MainValve"
	_valve.transform = valve_xf
	add_child(_valve)
	var vb := KitMesh.Builder.new(seed_ + 4)
	vb.cyl("paint:#4c5558", 0.36, 0.5, KitMesh.xf(Vector3(0, 0, -0.25), Vector3(90, 0, 0)), 0.04, 12)  # along the pipe
	vb.box("paint:#4c5558", Vector3(0.36, 0.55, 0.3), KitMesh.xf(Vector3(0, 0.3, 0)), 0.03)
	vb.cyl("dark_steel", 0.12, 0.25, KitMesh.xf(Vector3(0, 0.55, 0)), 0.02, 8)
	# the pressure dial on a bracket, turned out to the side of the main (DIAL_XF)
	vb.rod("steel", DIAL_XF * Vector3(0.0, 0.4, 0.2), DIAL_XF * Vector3(0.0, 1.0, 0.45), 0.03, 4)
	vb.cyl("paint:#d9d4c6", 0.17, 0.05, DIAL_XF * KitMesh.xf(Vector3(0, 1.05, 0.48), Vector3(70, 0, 0)), 0.01, 14)
	vb.cyl("dark_steel", 0.19, 0.04, DIAL_XF * KitMesh.xf(Vector3(0, 1.03, 0.47), Vector3(70, 0, 0)), 0.01, 14)
	_all.append(_mesh(vb, "ValveBody", _valve))
	_wheel = Node3D.new()
	_wheel.name = "Handwheel"
	_valve.add_child(_wheel)
	var hb := KitMesh.Builder.new(seed_ + 5)
	hb.rod("steel", Vector3(0, -0.35, 0), Vector3(0, 0.1, 0), 0.035, 6)  # the stem (rises as it opens)
	var n: int = 16
	for k: int in n:
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		hb.rod("paint:#a8432e", Vector3(cos(a0) * 0.36, 0, sin(a0) * 0.36), Vector3(cos(a1) * 0.36, 0, sin(a1) * 0.36), 0.035, 5)
	for k2: int in 3:
		var a: float = TAU * k2 / 3.0
		hb.rod("paint:#a8432e", Vector3.ZERO, Vector3(cos(a) * 0.36, 0, sin(a) * 0.36), 0.025, 4)
	_all.append(_mesh(hb, "WheelMesh", _wheel))
	# The dial's needle (turns in the dial's plane).
	_needle = Node3D.new()
	_needle.name = "Needle"
	_valve.add_child(_needle)
	var nb := KitMesh.Builder.new(seed_ + 6)
	nb.box("dark_steel", Vector3(0.02, 0.012, 0.14), KitMesh.xf(Vector3(0, 0, 0.06)), 0.001)
	_all.append(_mesh(nb, "NeedleMesh", _needle))
	# The chain and padlock on the shut wheel (gone once the base wakes).
	var chb := KitMesh.Builder.new(seed_ + 7)
	for k3: int in 7:
		var a3: float = -0.5 + k3 * 0.16
		chb.box("rusty", Vector3(0.05, 0.08, 0.03), KitMesh.xf(Vector3(cos(a3) * 0.36, 0.62 - k3 * 0.09, sin(a3) * 0.36 + 0.02), Vector3(0, 0, 30 * (k3 % 2))), 0.004)
	chb.box("rusty", Vector3(0.12, 0.14, 0.05), KitMesh.xf(Vector3(0.3, 0.0, 0.22)), 0.01)
	_chain = _mesh(chb, "Chain", _valve)
	_all.append(_chain)
	set_process(false)


static func _tri_arrow() -> Array:
	var v := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.16, 0.12, 0), Vector3(0.16, -0.12, 0), Vector3(0, 0, 0), Vector3(0.16, -0.12, 0), Vector3(0.16, 0.12, 0)])
	var nn := PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
	var col := PackedColorArray()
	for k: int in 6:
		col.append(Color(0, 1, 0.5))
	var uv := PackedVector2Array([Vector2(0, 0.5), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0.5), Vector2(1, 1), Vector2(1, 0)])
	var idx := PackedInt32Array()
	KitMesh._emit_tri(idx, 0, 1, 2, v[0], v[1], v[2], Vector3.BACK)
	KitMesh._emit_tri(idx, 3, 4, 5, v[3], v[4], v[5], Vector3.FORWARD)
	return [v, nn, col, uv, idx]


func _mesh(b: KitMesh.Builder, nm: String, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = b.commit()
	parent.add_child(mi)
	return mi


# --- State and playing ---------------------------------------------------------------------------

func set_look(state: String) -> void:
	_state = state
	for mi: MeshInstance3D in _all:
		if is_instance_valid(mi):
			KitMat.apply(mi, state, state != "broken")


func show_broken() -> void:
	_stop_at(0.0)


func show_settled() -> void:
	_stop_at(DURATION)


func play() -> void:
	if playing or t >= DURATION and played > 0:
		return
	if _too_far():
		print("[base-restart] tank_hill: woken out of sight, settled at once")
		show_settled()
		return
	played += 1
	_calm = _reduced_motion()
	t = 0.0
	_clunked = false
	playing = true
	pose_at(t)
	set_process(true)
	print("[base-restart] tank_hill: the main valve opens (%s)" % ("reduced motion" if _calm else "normal"))


func _stop_at(at_t: float) -> void:
	var was: bool = playing
	playing = false
	t = at_t
	set_process(false)
	pose_at(t)
	if was and at_t >= DURATION:
		settled.emit()


func _process(delta: float) -> void:
	if not playing:
		set_process(false)
		return
	if _too_far():
		show_settled()
		return
	var t0: float = t
	t = minf(t + delta, DURATION)
	if t0 < T_WHEEL1 and t >= T_WHEEL1 and not _clunked:
		_clunked = true
		if is_inside_tree() and has_node("/root/Audio"):
			Audio.play_machine("clunk", _valve, 1.1, -10.0)  # the wheel reaches its stop
	pose_at(t)
	if t >= DURATION:
		playing = false
		set_process(false)
		print("[base-restart] tank_hill: reservoir full, gauge settled")
		settled.emit()


func _too_far() -> bool:
	if not is_inside_tree():
		return true
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return false
	return cam.global_position.distance_to(_gauge.global_position) > FAR_M


static func _reduced_motion() -> bool:
	var s: Variant = Engine.get_main_loop().root.get_node_or_null("/root/Settings") if Engine.get_main_loop() is SceneTree else null
	return s != null and bool(s.get("reduced_motion"))


# --- The pose ------------------------------------------------------------------------------------

static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))


## How far open the valve is (0 shut .. 1 open).
func open_at(at: float) -> float:
	return _ease((at - T_WHEEL0) / (T_WHEEL1 - T_WHEEL0))


## The dial needle's angle (deg): 0 at rest; a small overshoot as it comes up (none in reduced motion).
func dial_at(at: float) -> float:
	var k: float = clampf((at - T_DIAL0) / (T_DIAL1 - T_DIAL0), 0.0, 1.0)
	if _calm or k <= 0.0:
		return DIAL_DEG * _ease(k)
	var rise: float = 1.0 - pow(1.0 - k, 3.0)
	var over: float = 0.07 * sin(k * PI) * (1.0 - smoothstep(0.85, 1.0, k))
	return DIAL_DEG * (rise + over)


## The pointer's height: it comes down as the float goes up (slowing as it fills).
func pointer_at(at: float) -> float:
	var k: float = clampf((at - T_FILL0) / (T_FILL1 - T_FILL0), 0.0, 1.0)
	var f: float = k if _calm else 1.0 - pow(1.0 - k, 2.0)
	return lerpf(PTR_EMPTY, PTR_FULL, f)


func pose_at(at: float) -> void:
	if _gauge == null:
		return
	var o: float = open_at(at)
	_wheel.transform = Transform3D(Basis(Vector3.UP, -TAU * TURNS * o), Vector3(0, 0.95 + 0.08 * o, 0))
	_chain.visible = _state == "broken" and at <= 0.0
	_needle.transform = DIAL_XF * Transform3D(Basis.from_euler(Vector3(deg_to_rad(70.0), 0, 0)) * Basis(Vector3.UP, deg_to_rad(-dial_at(at))), Vector3(0, 1.05, 0.48)).translated_local(Vector3(0, 0.03, 0))
	var py: float = pointer_at(at)
	_pointer.position = Vector3(0, py, 0)
	_pulley.basis = Basis(Vector3.RIGHT, (PTR_EMPTY - py) / PULLEY_R)
	# the cable from the weight up to the pulley's front
	var a := Vector3(0.3, py + 0.17, 0.08)
	var e := Vector3(0.3, PULLEY_Y, -0.25 + PULLEY_R)
	var d: Vector3 = e - a
	var l: float = d.length()
	var y: Vector3 = d / l
	var x: Vector3 = y.cross(Vector3.FORWARD).normalized()
	_cable_a.transform = Transform3D(Basis(x, y * l, x.cross(y)), a)


# --- For tests and tools ---------------------------------------------------------------------------

func focus_point() -> Vector3:
	return _gauge.global_transform * Vector3(0, 2.4, 0)


## The pointer's height above the gauge's foot now, and whether the cable runs from it to the pulley.
func pointer_height() -> float:
	return _pointer.position.y


func cable_connected(tol: float = 0.01) -> bool:
	var c: Transform3D = _cable_a.transform
	var a := Vector3(0.3, _pointer.position.y + 0.17, 0.08)
	var e := Vector3(0.3, PULLEY_Y, -0.25 + PULLEY_R)
	return c.origin.distance_to(a) < tol and (c.origin + c.basis.y).distance_to(e) < tol


func wheel_turns() -> float:
	return -_wheel.basis.get_euler().y / TAU  # wraps: use open_at for the amount


func chain_on() -> bool:
	return _chain.visible
