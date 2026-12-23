extends Node3D
## The ladle of the casting yard (home_light.gd): it takes the melt from the furnace's spout, rolls along
## its track with the bowl swaying, and pours. A and D roll it to the cup, hold W tips it; let go and it
## sinks back slowly, so a good stream is a tap now and then. Too thin fills slowly, too thick spits and
## fills slowly too. Nothing runs beside the cup: away from it the bowl does not tip.
##   setup(yard, seat, props), begin(job), tick(delta), bot(delta), view(), to_state(), from_state(d)
##   as cast_crane.gd. It stands in the yard's own frame.
##   job   {"kind": "ring" | "two_gates" | "turning" | "cool", "metal", "rate": [lo, hi], "need"}
##         rate: the good stream, 0..1 of what the lip can give; need: how much, 1 = POUR_S of good stream
##         two_gates: two cups, and the metal in one half may not run far ahead of the other
##         turning:   once at the cup, A and D turn the mould, so that every side gets its share
##         cool:      four vents round the poured ring: the walking keys pick one, hold E blows on that
##                    quarter. Only a quarter that is not already far cooler than the rest takes the air
##   mould               the mould on the floor now ("Lid", "Turn/Fill")
##   set_mould(job, full)   puts a job's mould there, empty or poured and set (after a load, before a lift)
##   empty_mould()       the ring has been taken out

signal finished

const Crane := preload("res://planet/planets/anvil/cast_crane.gd")
const STEP: float = 1.0 / 60.0
const REST_S: float = 30.0
const MOULD_AT := Vector3(8.0, 0.0, 0.0)
const TRACK_Z: float = -4.2
const TRACK := Vector2(-0.2, 10.4)
const TILT_RAD: float = 0.85
const SPOUT := Vector3(-0.37, 1.96, -4.0)
const FILL_S: float = 2.4           # the furnace fills the ladle
const ROLL: float = 2.3             # m/s: two tons, gently
const ROLL_ACCEL: float = 1.5
const AT_CUP_M: float = 0.32
const HELP_M: float = 1.0           # rolling out this near a cup it finds the middle by itself
const SLOSH_W: float = 4.2
const TIP_RATE: float = 0.3         # of the whole tilt per second, W held
const SINK_RATE: float = 0.085      # let go
const BACK_RATE: float = 0.55       # S
const BRIM := Vector2(0.14, 0.32)   # the tilt where it starts to run, full and nearly empty
const POUR_S: float = 30.0
const SPIT_KEEPS: float = 0.35      # what is left of the filling at full spate
const FALL_S: float = 0.3
const PARTS: int = 24               # pieces of the ring that rise by themselves
const AHEAD: float = 0.4            # two_gates: one half may be this much fuller
const TURN_MAX: float = 0.62        # rad/s
const TURN_ACCEL: float = 0.55
const TURN_DRAG: float = 0.1
const SPREAD: float = 0.55          # how fast the metal levels out along the ring (parts²/s · 1/PARTS)
const START_HEAT: Array[float] = [0.72, 1.0, 0.6, 0.88]
const COLD: float = 0.12
const COOL_RATE: float = 0.07
const TOO_COOL: float = 0.28        # a quarter this far under the hottest takes hardly any more air
const VIEW_M: float = 7.4            # for the smallest ring; a bigger one is seen from further off
const VIEW_COOL_M: float = 9.2
const VIEW_FROM := Vector3(-0.42, 0.0, -1.0)   # past the furnace and its gauge, which hide the ladle from the front

var yard: Node3D
var seat: Node
var job: Dictionary = {}
var kind: String = "ring"
var active: bool = false
var mould: Node3D
var x: float = TRACK.x              # the ladle on its track
var vx: float = 0.0
var tilt: float = 0.0               # 0..1
var flow: float = 0.0               # the stream, 0..1
var level: Array[float] = [0.0, 0.0]   # of each half (two_gates), else only the first
var bed: PackedFloat32Array = []    # turning: how full each part of the ring is
var turned: float = 0.0             # rad, the mould
var turn_v: float = 0.0
var heat: Array[float] = [1.0, 1.0, 1.0, 1.0]
var vent: int = 0                   # the one the player has picked
var open: Array[float] = [0.0, 0.0, 0.0, 0.0]

var _lo: float = 0.35
var _hi: float = 0.65
var _need_s: float = POUR_S
var _filled: float = 0.0            # the ladle, 0..1: before the pour
var _docked: bool = false           # turning: the ladle stays at the cup
var _slosh: float = 0.0
var _slosh_v: float = 0.0
var _front: float = 0.0             # how far the stream's head has fallen, 0..1
var _tail: float = 0.0
var _last_flow: float = 0.0
var _glow: float = 0.0              # the metal in the mould, 1 = just poured
var _lid: float = 1.0               # 1 = off, 0 = on
var _lid_y: float = 0.0
var _flick: bool = false            # the stick has picked and must come back first
var _idle: int = 99
var _rest_s: float = 0.0            # s since anything happened here: after REST_S it costs nothing
var _gates: PackedVector3Array = []
var _vents: Array[Node3D] = []
var _model: Node3D
var _lip: Node3D
var _stream: Node3D
var _spout: Node3D
var _fill_mat: Material
var _pieces: Array[MeshInstance3D] = []
var _spot: Node3D
var _puff_t: float = 0.0            # s until the next spatter or breath of steam
var _even: float = 1.0              # cool: how far the quarters have drawn apart to see
var _eye: Node3D
var _props: GDScript


func setup(p_yard: Node3D, p_seat: Node, props: GDScript) -> void:
	yard = p_yard
	seat = p_seat
	_props = props
	if get_parent() == null:
		yard.add_child(self)
	add_child(props.call("ladle_track"))
	_model = props.call("ladle")
	add_child(_model)
	_lip = _model.get_node("Bowl/Lip")
	_stream = props.call("stream")
	add_child(_stream)
	_spout = props.call("stream")
	add_child(_spout)
	_spot = props.call("land_mark", 0.8)
	add_child(_spot)
	_eye = Node3D.new()
	_eye.name = "Eye"
	add_child(_eye)
	set_mould({"kind": "ring", "metal": "copper"}, false)
	_eye.position = _eye_goal()
	_show()


# --- The mould ---------------------------------------------------------------------------------------

func set_mould(p_job: Dictionary, full: bool) -> void:
	if mould != null:
		mould.queue_free()
	for v: Node3D in _vents:
		v.queue_free()
	_vents.clear()
	_pieces.clear()
	kind = str(p_job.get("kind", "ring"))
	var metal: String = str(p_job.get("metal", ""))
	mould = _props.call("mould", kind, metal)
	mould.position = MOULD_AT
	mould.set_meta("made", metal)
	add_child(mould)
	_gates = PackedVector3Array()
	while mould.has_node("Gate%d" % _gates.size()):
		_gates.append(MOULD_AT + (mould.get_node("Gate%d" % _gates.size()) as Node3D).position)
	var lid: Node3D = mould.get_node_or_null("Lid")
	_lid_y = lid.position.y if lid != null else 0.0
	turned = 0.0
	turn_v = 0.0
	level.fill(1.0 if full else 0.0)
	bed.resize(PARTS)
	bed.fill(1.0 if full else 0.0)
	_glow = 0.0
	_lid = 0.0 if full else 1.0
	heat = [1.0, 1.0, 1.0, 1.0]
	_build_pieces()
	_rest_s = 0.0
	if metal != "":
		_props.call("set_metal", _model, metal)
	if kind == "cool":
		for k: int in 4:
			var v: Node3D = _props.call("vent")
			mould.get_node("Vent%d" % k).add_child(v)
			_vents.append(v)
	_show()


func empty_mould() -> void:
	level = [0.0, 0.0]
	bed.fill(0.0)
	_glow = 0.0
	_show()


## The ring in pieces, so that it can rise unevenly: where the stream comes in first, round to the far side.
func _build_pieces() -> void:
	var fill: MeshInstance3D = mould.get_node("Turn/Fill")
	_fill_mat = fill.get_active_material(0)
	var r: float = float(mould.get_meta("r", 1.5))
	var deep: float = float(_props.get_script_constant_map().get("FILL_DEEP", 0.28))
	var angle: float = TAU / PARTS
	for k: int in PARTS:
		var a: float = angle * k
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in 3:  # each piece is its own wedge of the ring, in the ring's own frame
			for rad: float in [r - 0.122, r + 0.122]:
				var at: float = a + angle * (i / 2.0 - 0.5)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(at / TAU, 0.0 if rad < r else 1.0))
				st.add_vertex(Vector3(cos(at) * rad, deep, sin(at) * rad))
		for i: int in 2:
			for q: int in [0, 1, 2, 2, 1, 3]:
				st.add_index(i * 2 + q)
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		m.material_override = _fill_mat
		m.position = fill.position
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mould.get_node("Turn").add_child(m)
		_pieces.append(m)


## How full piece k of the ring is, as it is seen.
func _piece(k: int) -> float:
	if kind == "turning":
		return bed[k]
	var a: float = TAU * k / PARTS
	if kind == "two_gates":
		return lerpf(level[0], level[1], smoothstep(-0.5, 0.5, cos(a)))
	# It runs in at the back and meets itself in front.
	var way: float = absf(angle_difference(a, -PI * 0.5)) / PI
	return clampf(level[0] * 1.5 - 0.5 * way, 0.0, 1.0)


# --- The job -----------------------------------------------------------------------------------------

func begin(p_job: Dictionary) -> void:
	job = p_job
	var to_cool: bool = str(job.get("kind")) == "cool"
	set_mould(job, to_cool)
	_lid = 1.0
	var rate: Array = job.get("rate", [0.35, 0.65])
	_lo = clampf(float(rate[0]), 0.05, 0.7)
	_hi = clampf(float(rate[1]), _lo + 0.15, 0.9)
	_need_s = maxf(0.1, float(job.get("need", 1.0))) * POUR_S
	flow = 0.0
	tilt = 0.0
	_front = 0.0
	_tail = 0.0
	_docked = false
	_filled = 0.0
	if to_cool:
		heat = START_HEAT.duplicate()
		vent = 0
		open = [0.0, 0.0, 0.0, 0.0]
		_even = 0.0
		_glow = 1.0
	else:
		x = TRACK.x
		vx = 0.0
	active = true
	_rest_s = 0.0
	_show()


func progress() -> float:
	if kind == "cool":
		var all: float = 0.0
		var left: float = 0.0
		for k: int in 4:
			all += START_HEAT[k] - COLD
			left += maxf(0.0, heat[k] - COLD)
		return clampf(1.0 - left / all, 0.0, 1.0)
	if kind == "turning":
		var sum: float = 0.0
		for v: float in bed:
			sum += v
		return sum / PARTS
	return (level[0] + level[1]) * 0.5 if kind == "two_gates" else level[0]


func mark() -> Vector3:
	var p: Vector3 = _gates[_gate_due()] if not _gates.is_empty() else MOULD_AT
	if kind == "cool":
		p = _vent_at(_hottest())
	return global_transform * p if is_inside_tree() else p


func view() -> Dictionary:
	var cool: bool = kind == "cool"
	return {"at": _model.get_node("Seat"), "look": _eye, "distance": VIEW_COOL_M if cool else VIEW_M + (float(mould.get_meta("r", 1.5)) - 1.5) * 1.5, "pitch": -0.78 if cool else -0.46,
			"fwd": -yard.global_basis.z if cool else yard.global_basis * VIEW_FROM.normalized(), "keys": _keys()}


func _vent_at(k: int) -> Vector3:
	return MOULD_AT + (mould.get_node("Vent%d" % k) as Node3D).position


func _hottest() -> int:
	return heat.find(heat.max())


## The cup the ladle is at, or -1.
func _at_gate() -> int:
	for i: int in _gates.size():
		if absf(x - _gates[i].x) < AT_CUP_M:
			return i
	return -1


## The cup that wants metal next: the emptier half, but no running to and fro over a drop.
func _gate_due() -> int:
	if _gates.size() < 2:
		return 0
	var here: int = _at_gate()
	if here >= 0 and level[here] < 1.0 and level[here] - level[1 - here] < AHEAD:
		return here
	if here >= 0:
		return 1 - here
	return 0 if level[0] <= level[1] else 1


# --- The play ----------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	_idle = 0
	_rest_s = 0.0
	_run(delta, seat.call("axis"), bool(seat.call("held", "interact")))
	seat.call("set_keys", _keys() + [["drop", tr("Step off")]])
	seat.call("say", _line())
	var goal: Vector3 = _eye_goal()
	_eye.position = _eye.position.lerp(goal, 1.0 - exp(-3.0 * delta))


## Nobody there: the bowl rights itself, the vents fall shut, the metal goes on cooling.
func _process(delta: float) -> void:
	_idle += 1
	_rest_s += delta
	if _idle > 12 and _model != null and _rest_s < REST_S:
		_run(delta, Vector2(0, -1), false)


func _run(delta: float, ax: Vector2, blow: bool) -> void:
	var left: float = clampf(delta, 0.0, 4.0)
	while left > 0.0001:
		var h: float = minf(STEP, left)
		left -= h
		_puff_t = maxf(0.0, _puff_t - h)
		_even = minf(1.0, _even + h / 2.0)
		if kind == "cool":
			_sim_cool(h, ax if _idle == 0 else Vector2.ZERO, blow)
		else:
			_sim_pour(h, ax)
		_sim_mould(h)
	_show()


func _sim_pour(h: float, ax: Vector2) -> void:
	if _filled < 1.0 and active:
		if _idle == 0:
			_filled = minf(1.0, _filled + h / FILL_S)
	var gate: int = _at_gate()
	if kind == "turning" and gate >= 0 and _filled >= 1.0 and (absf(vx) < 0.05 or absf(_gates[gate].x - x) < 0.1):
		_docked = true
	# Rolling. While it pours the brake is on.
	var go: float = ax.x * _side() if _filled >= 1.0 and not _docked and tilt < BRIM.x else 0.0
	var want: float = go * ROLL
	if not _gates.is_empty() and absf(_gates[_gate_due()].x - x) < 0.8:
		want = clampf(want, -0.8, 0.8)  # a worn place in the rails before the cup: hard to roll past it
	if absf(go) < 0.15:
		for g: Vector3 in _gates:
			if absf(g.x - x) < HELP_M and _filled >= 1.0:
				want = clampf((g.x - x) * 1.6, -0.7, 0.7)
	var was: float = vx
	vx = move_toward(vx, want, ROLL_ACCEL * h)
	x += vx * h
	if x < TRACK.x or x > TRACK.y:
		x = clampf(x, TRACK.x, TRACK.y)
		vx = 0.0
	_slosh_v += (-(vx - was) / h * 0.09 - _slosh * SLOSH_W * SLOSH_W * 0.09 - _slosh_v * 0.9) * h
	_slosh += _slosh_v * h
	# The bowl.
	var w: float = ax.y
	var full: bool = gate >= 0 and (level[gate] >= 1.0 if kind == "two_gates" else progress() >= 1.0)
	var tip: float = -SINK_RATE
	if not active or full or gate < 0 or absf(vx) > 0.25:
		tip = -BACK_RATE
		if w > 0.1 and active and not full and tilt < BRIM.x * 0.6 and _filled >= 1.0:
			tip = TIP_RATE * w  # a nod: it answers, but nothing runs beside the cup
	elif w > 0.1:
		tip = TIP_RATE * w
	elif w < -0.1:
		tip = BACK_RATE * w
	tilt = clampf(tilt + tip * h, 0.0, 1.0)
	var brim: float = lerpf(BRIM.x, BRIM.y, progress())
	var run: float = clampf((tilt - brim) / (1.0 - BRIM.y), 0.0, 1.0) if gate >= 0 else 0.0
	flow += (run - flow) * (1.0 - exp(-3.2 * h))
	if flow < 0.004 and run <= 0.0:
		flow = 0.0
	# The stream's head falls, and at the end its tail.
	if flow > 0.02:
		if _front <= 0.0:
			_sound("an_light_pour", 1.0)
		_front = minf(1.0, _front + h / FALL_S) if _tail <= 0.0 else 0.0
		_tail = 0.0
		_last_flow = flow
	elif _front > 0.0:
		_front = 1.0
		_tail += h / FALL_S
		if _tail >= 1.0:
			_front = 0.0
			_tail = 0.0
	if active and gate >= 0 and _front >= 1.0 and _tail <= 0.0:
		_fill(h * good(flow) / _need_s, gate)
		if progress() >= 0.996:
			level = [1.0, 1.0]
			bed.fill(1.0)
			active = false
			_sound("an_light_mould_hiss", 1.0)
			finished.emit()
	# The mould on its turntable: heavy, and it rolls on for a while.
	if kind == "turning":
		var push: float = ax.x if _docked and active else 0.0
		turn_v += push * TURN_ACCEL * h
		turn_v = move_toward(clampf(turn_v, -TURN_MAX, TURN_MAX), 0.0, TURN_DRAG * h * (1.0 if active else 4.0))
		turned = wrapf(turned + turn_v * h, 0.0, TAU)


## How well a stream fills, 1 = a good one.
func good(f: float) -> float:
	if f <= 0.02:
		return 0.0
	if f < _lo:
		return maxf(0.12, f / _lo)
	return 1.0 if f <= _hi else lerpf(1.0, SPIT_KEEPS, smoothstep(_hi, 1.0, f))


func _fill(m: float, gate: int) -> void:
	_glow = minf(1.0, _glow + m * 40.0)
	match kind:
		"two_gates":
			var more: float = m * 2.0
			if level[gate] - level[1 - gate] > AHEAD:
				more *= 0.06  # it is running over to the other side as fast as it comes in
			level[gate] = minf(1.0, level[gate] + more)
			if level[1 - gate] > 0.99 and level[gate] > 0.99:
				level = [1.0, 1.0]
		"turning":
			var left: float = m * PARTS
			var k: int = _under_stream()
			for step: int in 5:  # what one place cannot take runs to its neighbours
				for q: int in [posmod(k + step, PARTS), posmod(k - step, PARTS)]:
					var take: float = minf(left * (0.5 if step > 0 else 1.0), 1.0 - bed[q])
					bed[q] += take
					left -= take
		_:
			level[0] = minf(1.0, level[0] + m)


func _under_stream() -> int:
	# The cup's runner comes in at the back; Turn's own frame has gone round by `turned`.
	return posmod(roundi((-PI * 0.5 + turned) / TAU * PARTS), PARTS)


## Metal finds its level along the ring, slowly. What it is worth is only moved, never lost.
func _sim_mould(h: float) -> void:
	if kind == "turning" and active:
		var k: float = minf(0.4, SPREAD * h * PARTS * 0.25)
		var was: PackedFloat32Array = bed.duplicate()
		for i: int in PARTS:
			bed[i] += (was[posmod(i + 1, PARTS)] + was[posmod(i - 1, PARTS)] - 2.0 * was[i]) * k * 0.5
	if not active:
		if kind != "cool" and not job.is_empty() and str(job.get("metal")) != "cold":
			_glow = move_toward(_glow, 0.0, h / 9.0)
			_lid = move_toward(_lid, 0.0, h / 1.1)
		elif kind == "cool" and not job.is_empty():
			_lid = move_toward(_lid, 0.0, h / 1.1)


# --- Cooling -----------------------------------------------------------------------------------------

func _sim_cool(h: float, ax: Vector2, blow: bool) -> void:
	var a: Vector2 = ax
	if a.length() < 0.3:
		_flick = false
	elif a.length() > 0.5 and not _flick and active:
		_flick = true
		var next: int = _beside(vent, a)
		if next != vent:
			vent = next
			_sound("tick", 0.9)
	for k: int in 4:
		var want: float = 1.0 if blow and active and k == vent else 0.0
		var had: float = open[k]
		open[k] = move_toward(open[k], want, h / 0.35)
		if had <= 0.0 and open[k] > 0.0:
			_sound("an_light_mould_hiss", 1.0)
	if not active:
		for k: int in 4:
			heat[k] = move_toward(heat[k], 0.0, h * 0.03)
		return
	var top: float = heat.max()
	for k: int in 4:
		var bite: float = lerpf(1.0, 0.08, smoothstep(TOO_COOL - 0.06, TOO_COOL, top - heat[k]))
		heat[k] = maxf(0.02, heat[k] - open[k] * bite * COOL_RATE * h)
	if heat.max() <= COLD:
		active = false
		_sound("an_light_ring_set", 1.0)
		finished.emit()


## The vent on that side of the picture: left and right, near and far. They stand on the corners:
## 0 right near, 1 left near, 2 left far, 3 right far (from +X towards +Z), seen along -Z.
func _beside(k: int, a: Vector2) -> int:
	var right: bool = k == 0 or k == 3
	var near: bool = k < 2
	var d: Vector2 = _in_yard(a)
	if absf(d.x) >= absf(d.y):
		right = d.x > 0.0
	else:
		near = d.y > 0.0
	return (0 if right else 1) if near else (3 if right else 2)


## A push of the stick as a direction over the yard (x, z), in the view the player sees.
func _in_yard(a: Vector2) -> Vector2:
	var ahead: Vector2 = _ahead()
	return Vector2(-ahead.y, ahead.x) * a.x + ahead * a.y


## Right in the picture is along the track or against it, from whichever side the player looks.
func _side() -> float:
	return -1.0 if _ahead().y > 0.3 else 1.0


func _ahead() -> Vector2:
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return Vector2(0, -1)
	var f: Vector3 = global_basis.inverse() * -cam.global_basis.z
	return Vector2(f.x, f.z).normalized() if Vector2(f.x, f.z).length() > 0.05 else Vector2(0, -1)


# --- What is seen ------------------------------------------------------------------------------------

func _show() -> void:
	if _model == null or mould == null or _eye == null:
		return
	_model.position = Vector3(x, 0, TRACK_Z)
	var left: float = _filled * lerpf(1.0, 0.12, progress()) if kind != "cool" else 0.0
	_model.set_meta("level", left)
	_props.call("tilt", _model, tilt * TILT_RAD)
	(_model.get_node("Bowl") as Node3D).rotation.z = clampf(_slosh, -0.09, 0.09)
	_props.call("set_heat", _model, 1.0 if left > 0.02 else 0.0)
	_show_stream()
	# The mould.
	var fill: Node3D = mould.get_node("Turn/Fill")
	var cool: bool = kind == "cool"
	fill.visible = cool and level[0] > 0.0
	fill.scale.y = 0.97
	(mould.get_node("Turn") as Node3D).rotation.y = turned
	for k: int in _pieces.size():
		var v: float = _piece(k)
		_pieces[k].visible = not cool and v > 0.01
		_pieces[k].scale.y = clampf(v, 0.02, 0.97)
	_props.call("set_heat", mould, 1.0 if cool else _glow)
	_props.call("set_quarters", mould, Vector4.ONE.lerp(Vector4(heat[0], heat[1], heat[2], heat[3]), smoothstep(0.0, 1.0, _even)) if cool else Vector4.ONE)
	var lid: Node3D = mould.get_node_or_null("Lid")
	if lid != null and _lid > 0.0:
		lid.visible = _lid < 1.0
		lid.position.y = _lid_y + smoothstep(0.0, 1.0, _lid) * 2.4
	elif lid != null and not lid.visible:
		lid.visible = true
		lid.position.y = _lid_y
	_spot.visible = active
	if cool:
		_show_vents()
	elif not _gates.is_empty():
		# On the floor before the cup the ladle is wanted at.
		var due: Vector3 = _gates[_gate_due()]
		_spot.position = Vector3(due.x, 0.05, TRACK_Z)
		_spot.visible = active and _at_gate() != _gate_due()
		_props.call("set_mark", _spot, 0.0, false)


func _show_stream() -> void:
	var gate: int = _at_gate()
	var show: bool = _front > 0.0 and gate >= 0 and kind != "cool"
	if not show:
		_props.call("set_stream", _stream, Vector3.UP, Vector3.ZERO, 0.0)
	else:
		var lip: Vector3 = Crane.within(self, _lip).origin
		var cup: Vector3 = _gates[gate] - Vector3(0, 0.08, 0)
		# Falling: slow at the lip, fast at the cup.
		var top: Vector3 = lip.lerp(cup, _tail * _tail)
		var foot: Vector3 = lip.lerp(cup, maxf(0.03, _front * _front))
		_props.call("set_stream", _stream, top, foot, clampf(_last_flow, 0.05, 1.0))
		if flow > _hi + 0.03 and _front >= 1.0:
			_puff("spark", cup + Vector3(0, 0.1, 0), Color(1.0, 0.62, 0.25), 0.35)
	var pouring: bool = kind != "cool" and active and _filled > 0.0 and _filled < 1.0
	if pouring:
		var into := Vector3(TRACK.x - 0.05, lerpf(1.05, 1.6, _filled), TRACK_Z + 0.1)
		_props.call("set_stream", _spout, SPOUT, into, 0.75 * smoothstep(0.0, 0.12, _filled) * smoothstep(1.0, 0.9, _filled) + 0.02)
	else:
		_props.call("set_stream", _spout, Vector3.UP, Vector3.ZERO, 0.0)


func _show_vents() -> void:
	for k: int in _vents.size():
		_props.call("set_vent", _vents[k], smoothstep(0.0, 1.0, open[k]))
	var at: Vector3 = _vent_at(vent)
	_spot.position = at + Vector3(0, 0.03, 0)
	_props.call("set_mark", _spot, 0.0, true)
	var r: float = float(mould.get_meta("r", 2.3))
	if open[vent] > 0.5 and active and heat[vent] > COLD:
		_puff("steam", MOULD_AT + (at - MOULD_AT).normalized() * r + Vector3(0, 0.6, 0), Color(0.9, 0.9, 0.9, 0.35), 0.5)


## A little of the game's own spatter or steam, not more often than every `every` seconds.
func _puff(what: String, at: Vector3, color: Color, every: float) -> void:
	if _puff_t > 0.0 or not is_inside_tree():
		return
	_puff_t = every
	Vfx.burst(what, global_transform * at, color, 0.6)


func _eye_goal() -> Vector3:
	if kind == "cool":
		return MOULD_AT + Vector3(0, 0.0, -0.2)
	return Vector3(lerpf(x, MOULD_AT.x, 0.12), 0.1, lerpf(TRACK_Z, 0.0, 0.42))


# --- The words ---------------------------------------------------------------------------------------

func _keys() -> Array:
	if kind == "cool":
		return [["@move", tr("Choose a vent")], ["interact", tr("Hold: let the air in")]]
	if kind == "turning" and _docked:
		return [["move_left", ""], ["move_right", tr("Turn the mould")], ["move_forward", tr("Hold: pour")]]
	return [["move_left", ""], ["move_right", tr("Roll the ladle")], ["move_forward", tr("Hold: pour")]]


func _line() -> String:
	if not active:
		return ""
	if kind == "cool":
		if heat.max() - heat[vent] > TOO_COOL - 0.04 or heat[vent] <= COLD:
			return tr("~ This side is cool enough for now. Go to the brightest")
		return tr("~ Good. It is losing its glow") if open[vent] > 0.5 else tr("E   Hold to let the air in")
	if _filled < 1.0:
		return tr("~ The furnace fills the ladle")
	var gate: int = _at_gate()
	if gate < 0:
		return tr("~ Roll the ladle to the cup")
	if kind == "two_gates" and gate != _gate_due():
		return tr("~ This half is ahead. Let it settle and roll to the other cup")
	if flow > _hi:
		return tr("~ Too much, it spits. Let it sink back a little")
	if flow >= _lo:
		if kind == "turning" and bed[_under_stream()] > 0.97:
			return tr("~ This side is full. Turn the mould")
		return tr("~ A good stream. Filled: %d of 100") % int(progress() * 100.0)
	return tr("~ A little more") if flow > 0.02 else tr("~ Hold it tipped until it runs")


func _sound(what: String, pitch: float) -> void:
	if is_inside_tree():
		Audio.play_machine(what, mould if kind == "cool" else _model, pitch)


# --- The test player ---------------------------------------------------------------------------------

func bot(_delta: float) -> void:
	var ax := Vector2.ZERO
	seat.set("bot_axis", ax)
	if not active:
		return
	if kind == "cool":
		var hot: int = _hottest()
		if heat[vent] > COLD and heat.max() - heat[vent] < TOO_COOL - 0.07:
			seat.call("bot_press", "interact")
		elif hot != vent and not _flick:
			var want: Vector2 = Vector2(_vent_at(hot).x - _vent_at(vent).x, _vent_at(hot).z - _vent_at(vent).z)
			want = Vector2(signf(want.x), 0) if absf(want.x) > 0.5 else Vector2(0, signf(want.y))
			var ahead: Vector2 = _ahead()
			ax = Vector2(want.dot(Vector2(-ahead.y, ahead.x)), want.dot(ahead))
		seat.set("bot_axis", ax)
		return
	var due: int = _gate_due()
	if not _docked and _at_gate() != due:
		if tilt < BRIM.x:
			ax.x = clampf((_gates[due].x - x) * 1.2, -1.0, 1.0)
			if absf(ax.x) < 0.4:
				ax.x = 0.0 if absf(_gates[due].x - x) < HELP_M * 0.9 else 0.4 * signf(ax.x)
		else:
			ax.y = -1.0
	else:
		var brim: float = lerpf(BRIM.x, BRIM.y, progress())
		if tilt < brim + (_lo + _hi) * 0.5 * (1.0 - BRIM.y):
			ax.y = 1.0
		if _docked and absf(turn_v) < 0.25:
			ax.x = 1.0
	if not _docked:
		ax.x *= _side()
	seat.set("bot_axis", ax)


# --- Saves -------------------------------------------------------------------------------------------

func to_state() -> Dictionary:
	return {"x": x, "tilt": tilt, "filled": _filled, "level": level.duplicate(), "bed": Array(bed), "turned": turned, "docked": _docked,
			"heat": heat.duplicate(), "vent": vent, "active": active}


func from_state(d: Dictionary) -> void:
	_rest_s = 0.0
	x = clampf(float(d.get("x", TRACK.x)), TRACK.x, TRACK.y)
	vx = 0.0
	turn_v = 0.0
	flow = 0.0
	tilt = 0.0  # he comes back to a ladle that stands level
	_filled = clampf(float(d.get("filled", 0.0)), 0.0, 1.0)
	turned = float(d.get("turned", 0.0))
	_even = 1.0
	_docked = bool(d.get("docked", false))
	vent = clampi(int(d.get("vent", 0)), 0, 3)
	for i: int in 2:
		level[i] = clampf(float((d.get("level", [0, 0]) as Array)[i]), 0.0, 1.0)
	var was: Array = d.get("bed", [])
	for i: int in mini(was.size(), PARTS):
		bed[i] = clampf(float(was[i]), 0.0, 1.0)
	var hot: Array = d.get("heat", [])
	for i: int in mini(hot.size(), 4):
		heat[i] = clampf(float(hot[i]), 0.0, 1.0)
	active = bool(d.get("active", true))
	if progress() > 0.0:
		_glow = 1.0
	_show()
