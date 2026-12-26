extends "res://planet/planets/rime/jobs/rime_job.gd"
## Pipe Bend: a lever sends a warm pulse down the frosted heat pipe. It runs as far as the next bad joint
## and dies there; Lumi follows it, mends that joint with his hands, and sends the next one from the
## nearest lever. Five joints, each its own small task:
##   0 plug    ice round the base's own pipe: walk under it with the heat lamp
##   1 flange  six bolts round an upright pipe: always the one straight across (steam shows where)
##   2 collar  half of it rolled off through the snow: follow the furrow, carry it back
##   3 gate    the pulse takes the wrong way at a fork: free the stuck wheel, shut the door-size gate
##   4 jacks   a sunk stretch: wind two jacks in turn until the pipe is level
## The pipe is the base's own (rime_more_bases.gd _bend, from the big elbow to where it dives under the
## snow) and goes on as a run of this job's, out over the snow. Metres along it are `s`; a joint counts as
## mended once a pulse has gone through it, the last one once the pulse has reached the end.
## state(): run [x, y, z, yaw, side] where the new run lies, thaw, reached, mended, and each joint's own
## ice [k..], bolts [k..], half 0/1, knocks, shut, jacks [a, b].
## Dev: --pulse-keys: the test player works the gate's wheel with real key presses.

const Props := preload("res://planet/planets/rime/jobs/pulse_props.gd")

const FAR_M: float = 75.0  # nothing moves when Lumi is further from the whole pipe than this
const PULSE_MS: float = 4.4  # a little slower than Lumi walks
const HIDDEN_M: float = 2.0  # metres of `s` between the old pipe's end and the new one's start
const TICK_S: float = 1.15
const LOW: float = 1.15  # the new pipe's middle over the snow: where Lumi works on it
const HIGH: float = 3.2  # ... and where he walks under it
const MID := Vector2(15.0, 12.0)  # the middle of the template below
## The new run on the map: [u, v, height over the snow]. The high parts are Lumi's ways through.
const WAY: Array = [[0.0, 0.0, -1.0], [0.0, 0.0, HIGH], [7.0, 0.0, HIGH], [7.0, 0.0, LOW], [17.0, 0.0, LOW],
	[17.0, 0.0, HIGH], [22.0, 0.0, HIGH], [22.0, 0.0, LOW], [28.0, 0.0, LOW], [28.0, 4.0, LOW], [28.0, 4.0, HIGH],
	[28.0, 9.0, HIGH], [28.0, 9.0, LOW], [28.0, 20.0, LOW], [28.0, 20.0, HIGH], [28.0, 24.0, HIGH],
	[22.0, 24.0, HIGH], [22.0, 24.0, LOW], [19.8, 24.0, 0.42]]
const COIL := Vector3(18.0, 21.6, 2.4)  # the last turn on the snow: middle u, v, radius
const BRANCH_U: float = 34.0
const GATE_U: float = 31.0
const COLLAR := Vector2(12.0, 0.0)
const HALF_AT := Vector2(14.5, -14.0)
const SPAN := Vector2(10.4, 18.8)  # the sunk stretch, v
const JACK_V: Array[float] = [12.4, 16.8]
const LEVERS_FAR: Array = [[3.4, 2.4], [24.6, -2.6]]
const ICE_X: Array[float] = [12.2, 12.95, 13.7, 14.45, 15.2, 15.95, 16.7, 17.45]
const MELT_S: float = 0.55
const MELT_M: float = 0.95
const KNOCKS: int = 6
const SHUT_TURNS: float = 1.5
const NOTCHES: int = 4
const NOTCH_M: float = 0.19
const AHEAD: int = 2  # a jack may be this many notches ahead of the other
const WRONG_SHOWS: int = 2
const LOOK_S: float = 40.0  # so long after looking for the collar the marker helps

enum {PLUG, FLANGE, COLLAR_, GATE, JACKS}

var _near: Node3D  # the base's own space
var _far: Node3D  # the new run's
var _side: float = 1.0  # the template's v, mirrored or not
var _near_pts: PackedVector3Array
var _near_len: PackedFloat32Array
var _far_pts: PackedVector3Array
var _far_len: PackedFloat32Array
var _s0: float = 0.0  # where the new run starts
var _end: float = 0.0
var _bad: PackedFloat32Array = [0, 0, 0, 0, 0]  # s of the five joints
var _mat: ShaderMaterial
var _side_mat: ShaderMaterial  # the wrong way at the fork
var _levers: Array[Node3D] = []
var _lever_s: PackedFloat32Array = []

var _front: float = -10.0
var _heat: float = 0.0
var _running: bool = false
var _dying: float = 0.0
var _astray: float = -1.0  # metres down the wrong pipe
var _tick: float = 0.0
var _awake: bool = false

var _drip: CPUParticles3D
var _steam: CPUParticles3D
var _patch: ShaderMaterial
var _tufts: MultiMeshInstance3D

var _stand_lamp: Node3D
var _lamp_look: Node3D
var _in_hand: Node3D  # the lamp or the collar half on Lumi
var _lamp: bool = false
var _ice: Array[Node3D] = []
var _warmed: PackedFloat32Array = [0, 0, 0, 0, 0, 0, 0, 0]
var _joint: Node3D
var _wrench: Node3D
var _wrong: int = 0
var _busy: bool = false
var _half: Node3D  # lying in the snow
var _on: Node3D  # the half that closes
var _looked: float = 0.0
var _gate: Node3D
var _gate_stand: Node3D
var _aboard: bool = false
var _saved_motor: Dictionary = {}
var _angle: float = 0.0
var _last_side: float = 0.0
var _stuck_s: float = 0.0
var _told: bool = false
var _span: Node3D
var _span_y: Vector2  # how low its two jacks hang now, metres
var _jack: Array[Node3D] = []


# --- Rules (tests/test_rime_job_pulse.gd) ------------------------------------------------------------------

## Whether bolt k may be tightened after `tight`: the first of a pair anywhere, the second straight across.
static func bolt_fits(tight: Array, k: int) -> bool:
	for b: Variant in tight:
		if int(b) == k:
			return false
	return tight.size() % 2 == 0 or k == across(int(tight[-1]))


static func across(k: int) -> int:
	return (k + Props.BOLTS / 2) % Props.BOLTS


static func next_bolt(tight: Array) -> int:
	for k: int in Props.BOLTS:
		if bolt_fits(tight, k):
			return k
	return -1


## Whether jack k may go up one more notch when they stand at h.
static func jack_fits(h: Array, k: int) -> bool:
	return int(h[k]) < NOTCHES and int(h[k]) - int(h[1 - k]) < AHEAD


## How far the gate's wheel turns to each side before the ice stops it.
static func wheel_play(knocks: int) -> float:
	return 0.3 + 0.17 * knocks


# --- Where the new run lies ----------------------------------------------------------------------------------

func plan() -> Array:
	var lie: Array = await _find_lie()
	if lie.is_empty():
		return []
	state()["run"] = lie
	var out: Array = []
	for k: int in int(step["count"]):
		var at: Vector3 = Vector3(lie[0], lie[1], lie[2])
		out.append([at.x, at.y, at.z, -1])
	return out


## [x, y, z, yaw, side] of the template's middle: as near to the old pipe's end as open, dry, even ground
## allows. The points it must not touch are looked at from cheap to dear: hexes, heights, then rays.
func _find_lie() -> Array:
	var from: Vector3 = base_point(43.5, -21.0)
	var mid: Vector3 = base().global_position
	var field: SphereField = null if on_stage() else world.get("field") as SphereField
	var free: Dictionary = {}
	if field != null:
		for c: int in jobs.call("_candidates_all", 20.0, 190.0):
			free[c] = true
	var f: Basis = SphereGrid.frame(from.normalized())
	var out_way: Vector3 = (from - mid).slide(from.normalized()).normalized()
	var found: Array = []
	var tries: int = 0
	for away: float in [3.0, 8.0, 14.0, 22.0, 32.0, 44.0, 58.0]:
		for a: int in (1 if away < 4.0 else 9):
			var start: Vector3 = from + out_way.rotated(from.normalized(), 0.0 if a == 0 else (a - 4.5) * 0.38) * away
			for turn: int in 24:
				for side: float in [1.0, -1.0]:
					var way: Basis = f.rotated(from.normalized(), TAU * turn / 24.0)
					var at: Vector3 = start + way.x * MID.x + way.z * MID.y * side
					at = ground(at)
					var xf: Transform3D = _lie_xf([at.x, at.y, at.z, TAU * turn / 24.0, side])
					var cost: float = _cost(xf, side, field, free, mid)
					tries += 1
					if cost < INF:
						found.append([cost + away * 0.12, at, TAU * turn / 24.0, side])
					if tries % 60 == 0:
						if not await _base_frame():
							return []
		if found.size() > 14:
			break
	found.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	for lie: Array in found.slice(0, 60):
		var at: Vector3 = lie[1]
		var out: Array = [at.x, at.y, at.z, lie[2], lie[3]]
		if _clear(_lie_xf(out), lie[3]):
			print("[rime-jobs] pulse: run laid %.0f m from the old pipe, %.1f rough, %d places" % [at.distance_to(from), lie[0], found.size()])
			return out
		if not await _base_frame():
			return []
	push_warning("[rime-jobs] pulse: no open ground for the run (%d places)" % found.size())
	var at: Vector3 = ground(from + out_way * 24.0)
	return [at.x, at.y, at.z, 0.0, 1.0] if found.is_empty() else [found[0][1].x, found[0][1].y, found[0][1].z, found[0][2], found[0][3]]


func _lie_xf(lie: Array) -> Transform3D:
	var at := Vector3(lie[0], lie[1], lie[2])
	var up: Vector3 = at.normalized()
	return Transform3D(SphereGrid.frame(up).rotated(up, float(lie[3])).orthonormalized(), at)


## Points the pipe and Lumi's ways round it take up.
func _marks(side: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for u: float in [0.0, 4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 33.0]:
		for v: float in [-3.0, 0.0, 3.0]:
			out.append(Vector3(u - MID.x, 0, (v - MID.y) * side))
	for v: float in [5.0, 9.0, 13.0, 17.0, 21.0, 25.0]:
		for u: float in [24.5, 28.0, 31.0]:
			out.append(Vector3(u - MID.x, 0, (v - MID.y) * side))
	for p: Vector2 in [Vector2(23, 24), Vector2(19, 26), Vector2(15, 22), Vector2(18, 18), Vector2(21, 21), HALF_AT, Vector2(13, -8)]:
		out.append(Vector3(p.x - MID.x, 0, (p.y - MID.y) * side))
	return out


func _cost(xf: Transform3D, side: float, field: SphereField, free: Dictionary, mid: Vector3) -> float:
	var low: float = INF
	var high: float = -INF
	var last: float = 0.0
	var rough: float = 0.0
	for p: Vector3 in _marks(side):
		var at: Vector3 = xf * p
		if at.distance_to(mid) < 47.0:
			return INF
		if field != null and not free.has(field.hex_at(at)):
			return INF
		var y: float = (xf.affine_inverse() * ground(at)).y
		low = minf(low, y)
		high = maxf(high, y)
		if high - low > 5.0:
			return INF
		rough += absf(y - last)
		last = y
	return (high - low) + rough * 0.12


func _clear(xf: Transform3D, side: float) -> bool:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for p: Vector3 in _marks(side):
		var at: Vector3 = ground(xf * p)
		var up: Vector3 = at.normalized()
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + up * 14.0, at + up * 0.7, PhysLayers.SOLID)).is_empty():
			return false
	return true


# --- What stands there --------------------------------------------------------------------------------------

func lay_out() -> void:
	if not state().get("run") is Array:
		return
	_settle(state())
	_near = Node3D.new()
	_near.name = "OldPipe"
	add_child(_near)
	_near.global_transform = base().global_transform
	_far = Node3D.new()
	_far.name = "NewRun"
	add_child(_far)
	_far.global_transform = _lie_xf(state()["run"])
	_side = float(state()["run"][4])
	_mat = Props.frost_mat()
	_side_mat = Props.frost_mat()
	_ways()
	var home: RimeHubSite = base()
	await _rooms()
	if not _same_base(home):
		return
	_build_near()
	if not await _base_frame():
		return
	_build_far()
	if not await _base_frame():
		return
	_build_levers()
	_build_plug()
	_build_flange()
	_build_collar()
	if not await _base_frame():
		return
	_build_gate()
	_build_jacks()
	_build_end()
	_drip = _drops()
	_steam = _plume()
	_awake = true
	if all_done():
		state()["mended"] = 5
		state()["reached"] = 5
		_set_thaw(_end + 4.0)
		_mat.set_shader_parameter("calm", 1.0)
		_open_patch(1.0)
	else:
		_set_thaw(float(state().get("thaw", -10.0)))
	_show_fault()
	if not on_stage() and world.get("interactables") is Interactables:
		var walk := preload("res://planet/planets/rime/jobs/pulse_walk.gd").new()
		walk.name = "PulseWalk"
		add_child(walk)
		var stops := [_levers[0], _stand_lamp, _joint, _on.get_parent(), _gate_stand, _jack[0]]
		walk.setup(self, stops, _bad, _end, _spot(_end), _mat)


## A template point in the new run's space, h over the snow.
func _u(u: float, v: float, h: float = 0.0) -> Vector3:
	return _on_snow(Vector3(u - MID.x, 0, (v - MID.y) * _side)) + Vector3(0, h, 0)


func _on_snow(p: Vector3) -> Vector3:
	return Vector3(p.x, _far.to_local(ground(_far.to_global(p))).y, p.z)


func _ways() -> void:
	var py: float = _pipe_y()
	var a: Array = [Vector3(-8.0, py, -32.6)]
	for k: int in 13:
		var t: float = PI - k * (PI * 0.5) / 12.0
		a.append(Vector3(1.0 + cos(t) * 9.0, py, -30.0 + sin(t) * 9.0))
	a.append_array([Vector3(11.0, py, -21.0), Vector3(11.0, py, -17.2), Vector3(19.0, py, -17.2), Vector3(19.0, py, -21.0), Vector3(36.5, py, -21.0), Vector3(40.5, -1.0, -21.0)])
	_near_pts = PackedVector3Array(a)
	_near_len = Props.lengths(_near_pts)
	_s0 = _near_len[-1] + HIDDEN_M
	var b: Array = []
	for w: Array in WAY:
		b.append(_u(w[0], w[1], w[2]))
	for k: int in 16:
		var t: float = PI * 0.5 + PI * 1.5 * k / 15.0
		b.append(_u(COIL.x + cos(t) * COIL.z, COIL.y + sin(t) * COIL.z, 0.36))
	_far_pts = Props.rounded(b, 0.95)
	_far_len = Props.lengths(_far_pts)
	_end = _s0 + _far_len[-1]
	_bad[PLUG] = _s_near(Vector3(11.7, py, -17.2))
	_bad[FLANGE] = _s_far(_u(0, 0, LOW)) - 0.15
	_bad[COLLAR_] = _s_far(_u(COLLAR.x, 0, LOW)) - 0.45
	_bad[GATE] = _s_far(_u(28.0, 0, LOW)) - 0.4
	_bad[JACKS] = _s_far(_u(28.0, SPAN.x, LOW)) - 0.1


## The old pipe's middle, as rime_more_bases.gd _bend lays it.
func _pipe_y() -> float:
	return base().ground_y(-8.0, -27.0) + 3.1


func _s_near(p: Vector3) -> float:
	return Props.along(_near_pts, _near_len, p)


func _s_far(p: Vector3) -> float:
	return _s0 + Props.along(_far_pts, _far_len, p)


## No heaps on the run, on Lumi's ways round it, or where the lost half lies.
func _rooms() -> void:
	for p: Vector2 in [Vector2(-3, 0), Vector2(1, 0), Vector2(5, 0), Vector2(9, 0), Vector2(13, 0), Vector2(17, 0), Vector2(21, 0), Vector2(25, -1), Vector2(29, 0), Vector2(33, 0),
			Vector2(28, 5), Vector2(28, 9), Vector2(28, 13), Vector2(28, 17), Vector2(28, 21), Vector2(27, 25), Vector2(23, 24), Vector2(19, 25), Vector2(16, 21), Vector2(20, 20),
			Vector2(12.5, -4), Vector2(13, -8), Vector2(14, -11), HALF_AT]:
		make_room(_far.to_global(_u(p.x, p.y)), 3.6)
		if not await _base_frame():
			return
	for p: Vector2 in [Vector2(-1.6, -13.4), Vector2(12, -15), Vector2(15, -15), Vector2(18, -15), Vector2(30, -18), Vector2(42, -21)]:
		make_room(base_point(p.x, p.y), 3.2)


func _slice(pts: PackedVector3Array, lens: PackedFloat32Array, a: float, b: float) -> PackedVector3Array:
	var out := PackedVector3Array([Props.point_at(pts, lens, a)])
	for i: int in pts.size():
		if lens[i] > a + 0.02 and lens[i] < b - 0.02:
			out.append(pts[i])
	out.append(Props.point_at(pts, lens, b))
	return out


func _frost(into: Node3D, mesh: Mesh, mat: ShaderMaterial) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Frost"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	into.add_child(mi)


func _build_near() -> void:
	var py: float = _pipe_y()
	var bend: Vector2 = Vector2(_s_near(Vector3(-8, py, -30)), _s_near(Vector3(1, py, -21)))
	# Over the flanges of the elbow the frost is thicker (their size: rime_more_bases.gd _bend).
	var fat: Callable = func(s: float) -> float:
		var at_flange: float = minf(absf(s - bend.x), absf(s - bend.y))
		return maxf(1.06 if s > bend.x and s < bend.y else 0.98, 1.36 - maxf(at_flange - 0.3, 0.0) * 1.4)
	_frost(_near, Props.jacket(_near_pts, 0.0, fat, 16, 77, 0.8,
		func(s: float) -> float: return 0.05 if s > bend.x - 0.5 and s < bend.y + 0.5 else 0.12), _mat)


## The new pipe, cut where a joint is open, its frost, its legs and what Lumi bumps into.
func _build_far() -> void:
	var b: KitMesh.Builder = Props.kit(7)
	var cuts: Array = [[0.0, _bad[FLANGE] - _s0 - 0.05], [_bad[FLANGE] - _s0 + 0.3, _bad[COLLAR_] - _s0 + 0.2],
		[_bad[COLLAR_] - _s0 + 0.7, _bad[JACKS] - _s0], [_s_far(_u(28.0, SPAN.y, LOW)) - _s0 + 0.1, _far_len[-1]]]
	var fat: Callable = func(_s: float) -> float: return Props.R + 0.13
	var hug: Callable = func(_s: float) -> float: return 0.08
	for k: int in cuts.size():
		var part: PackedVector3Array = _slice(_far_pts, _far_len, cuts[k][0], cuts[k][1])
		Props.pipe(b, part)
		var pad_m := Vector2(0.0 if k == 0 else 0.35, 0.0 if k == 3 else 0.35)
		_frost(_far, Props.jacket(_slice(_far_pts, _far_len, cuts[k][0] + pad_m.x, cuts[k][1] - pad_m.y), _s0 + cuts[k][0] + pad_m.x, fat, 12, 90 + k, 1.0, hug), _mat)
		for e: int in 2:
			if k == 0 and e == 0 or k == 3 and e == 1:
				continue
			var p: Vector3 = part[0] if e == 0 else part[-1]
			var d: Vector3 = (part[0] - part[1] if e == 0 else part[-1] - part[-2]).normalized()
			b.rod(Props.M("dark"), p, p + d * 0.02, Props.R - 0.05, 14)
	var end: Vector3 = _far_pts[-1]
	var d_end: Vector3 = (end - _far_pts[-2]).normalized()
	b.rod(Props.M(Props.FLANGE), end - d_end * 0.1, end + d_end * 0.12, Props.R + 0.14, 18)
	b.rod(Props.M("steel"), end + d_end * 0.1, end + d_end * 0.2, Props.R - 0.04, 14)
	# The wrong way: straight on from the fork, through the gate, broken off.
	var t0: Vector3 = _u(28.0, 0, LOW)
	var t1: Vector3 = _u(BRANCH_U, 0, LOW)
	b.rod(Props.M(Props.HERO), t0 - Vector3(0.85, 0, 0), t0 + Vector3(0.85, 0, 0), Props.R + 0.12, 16)
	b.rod(Props.M(Props.HERO), t0, t0 + Vector3(0, 0, 0.95 * _side), Props.R + 0.12, 16)
	var side_pts := PackedVector3Array([t0 + Vector3(0.8, 0, 0), t1])
	Props.pipe(b, side_pts)
	b.rod(Props.M("dark"), t1, t1 + Vector3(0.02, 0, 0), Props.R - 0.05, 14)
	_frost(_far, Props.jacket(side_pts, 0.0, fat, 12, 99, 1.0, hug), _side_mat)
	# Legs under the low parts; a broad foot where a pipe comes down or goes up needs none.
	var x := Vector3(1, 0, 0)
	var z := Vector3(0, 0, 1)
	for l: Array in [[8.6, 0.0, x], [14.6, 0.0, x], [24.0, 0.0, x], [33.0, 0.0, x], [28.0, 2.4, z]]:
		var p: Vector3 = _u(l[0], l[1])
		Props.low_trestle(b, Vector3(p.x, _low_y(p), p.z), p.y, l[2])
	# Snow banked where it comes up, and along the coil.
	var snow: Mesh = base()._lumpy(1, 0.3, 1.4)
	for q: Array in [[0.1, 0.1, 1.15, 0.2], [16.0, 23.9, 0.8, 0.28], [35.0, 0.6, 1.2, 0.35]]:
		TideProps.add_mesh(b, Props.M("snow"), snow, Transform3D(Basis.from_scale(Vector3(q[2], q[3], q[2])), _u(q[0], q[1])))
	Props.put(b, _far)
	# Solid: the low parts and the uprights. Under the high parts Lumi walks through.
	for w: int in range(1, WAY.size()):
		var p0: Vector3 = _u(WAY[w - 1][0], WAY[w - 1][1], WAY[w - 1][2])
		var p1: Vector3 = _u(WAY[w][0], WAY[w][1], WAY[w][2])
		if minf(WAY[w - 1][2], WAY[w][2]) > LOW + 0.1:
			continue
		if absf(p0.x - p1.x) + absf(p0.z - p1.z) < 0.5:
			var foot: Vector3 = _u(WAY[w][0], WAY[w][1])
			TideProps.solid_cyl(_far, Vector3.ZERO, Basis(), foot - Vector3(0, 0.3, 0), foot + Vector3(0, HIGH, 0), Props.R + 0.06)
		else:
			_wall(p0, p1)
	_wall(t0, t1)
	var c: Vector3 = _u(COIL.x, COIL.y)
	for k: int in 6:
		var a0: float = PI * 0.5 + PI * 0.25 * k
		var a1: float = a0 + PI * 0.25
		_wall(c + Vector3(cos(a0), 0, sin(a0) * _side) * COIL.z + Vector3(0, 0.3, 0), c + Vector3(cos(a1), 0, sin(a1) * _side) * COIL.z + Vector3(0, 0.3, 0))


func _low_y(p: Vector3) -> float:
	var s: float = Props.along(_far_pts, _far_len, p + Vector3(0, LOW, 0))
	return Props.point_at(_far_pts, _far_len, s).y


func _wall(p0: Vector3, p1: Vector3) -> void:
	var d: Vector3 = p1 - p0
	var flat := Vector3(d.x, 0, d.z).normalized()
	var top: float = maxf(p0.y, p1.y) + Props.R
	var low: float = minf(p0.y, p1.y) - 1.4
	var body := TideProps.solid_box(_far, Vector3((p0.x + p1.x) * 0.5, (top + low) * 0.5, (p0.z + p1.z) * 0.5), Basis(Vector3.UP.cross(flat), Vector3.UP, flat), Vector3.ZERO, Vector3(0.84, top - low, Vector2(d.x, d.z).length() + 0.3))
	# To the camera it is a little taller: it looks over the pipe down at him, not past its edge.
	var view := Node3D.new()
	_far.add_child(view)
	view.transform = body.transform
	var size: Vector3 = ((body.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
	YardArt.view_wall(view, size + Vector3(0, 0.4, 0), Vector3(0, 0.2, 0))


# --- Levers and the pulse ------------------------------------------------------------------------------------

func _build_levers() -> void:
	_lever(_near, Vector3(-1.6, base().ground_y(-1.6, -13.4), -13.4), 0.0, 0.0)
	_lever(_near, Vector3(30.0, base().ground_y(30.0, -18.4), -18.4), 0.0, _s_near(Vector3(29.0, _pipe_y(), -21.0)))
	for l: Array in LEVERS_FAR:
		_lever(_far, _u(l[0], l[1]), 0.0 if l[1] * _side > 0.0 else PI, _s_far(_u(l[0], 0, HIGH if l[0] < 7.0 else LOW)))


func _lever(into: Node3D, at: Vector3, yaw: float, s: float) -> void:
	var n: Node3D = Props.lever()
	n.name = "Lever%d" % _levers.size()
	into.add_child(n)
	n.position = at
	n.rotation.y = yaw
	TideProps.solid_box(n, Vector3.ZERO, Basis(), Vector3(0, 0.6, 0), Vector3(0.6, 1.2, 0.5))
	var k: int = _levers.size()
	_levers.append(n)
	_lever_s.append(s)
	usable(n, 2.3, str(step["lever"]["prompt"]), _pull.bind(k), _can_pull.bind(k))


## A lever works once the warmth has come as far as it.
func _can_pull(k: int) -> bool:
	return due() and _awake and not _running and _dying <= 0.0 and not _lamp and not _carrying() and not _aboard and not all_done() \
		and (k == 0 or float(state().get("thaw", -10.0)) > _lever_s[k])


func _pull(k: int) -> void:
	if not _can_pull(k):
		return
	Props.pull(_levers[k])
	sound("ri_pulse_lever", "clunk", 0.85, -3.0)
	sound("ri_pulse_run", "steam", 0.6, -9.0)
	_front = _lever_s[k]
	_heat = 0.0
	_astray = -1.0
	_running = true
	_tick = 0.6
	_steam.emitting = false
	_drip.emitting = true


## The last bolt and the last notch are kept at once, the joint only when their half second is over. Who quit
## in between has everything in its place: the joint is mended.
static func _settle(s: Dictionary) -> void:
	var at: int = int(s.get("mended", 0))
	var whole: bool = false
	match at:
		FLANGE:
			whole = (s.get("bolts", []) as Array).size() >= Props.BOLTS
		JACKS:
			whole = (s.get("jacks", [0, 0]) as Array).all(func(h: Variant) -> bool: return int(h) >= NOTCHES)
	if whole:
		s["mended"] = at + 1


func _mended() -> int:
	return int(state().get("mended", 0))


## The joint a pulse has died at and that is still bad; -1: the next thing to do is to send one.
func _at_fault() -> int:
	return _mended() if _mended() < 5 and int(state().get("reached", 0)) > _mended() else -1


func _last_lever() -> int:
	var best: int = 0
	for k: int in range(1, _levers.size()):
		if float(state().get("thaw", -10.0)) > _lever_s[k]:
			best = k
	return best


func _set_thaw(s: float) -> void:
	_mat.set_shader_parameter("thaw", s)


func _process(delta: float) -> void:
	if not _awake:
		return
	var at: Vector3 = lumi().global_position
	if at.distance_to(_near.global_position) > FAR_M and at.distance_to(_far.global_position) > FAR_M:
		return
	if _running:
		_run(delta)
	elif _dying > 0.0:
		_fade(delta)
	if _lamp:
		_warm_ice(delta)
	if _aboard:
		_steer(delta)
	if _at_fault() == FLANGE:
		_point_wrench()
	elif _at_fault() == COLLAR_ and not _carrying():
		_looked += delta


func _run(delta: float) -> void:
	_heat = move_toward(_heat, 1.0, delta * 1.6)
	var hidden: bool = _front > _near_len[-1] - 1.5 and _front < _s0 + 0.8
	if _astray >= 0.0:
		_astray += delta * PULSE_MS
		_side_mat.set_shader_parameter("front", _astray)
		_side_mat.set_shader_parameter("thaw", _astray - 0.25)
		_side_mat.set_shader_parameter("heat", _heat)
		if _astray > BRANCH_U - 28.0 - 0.5:
			_die()
	else:
		_front += delta * PULSE_MS * (2.0 if hidden else 1.0)
	var stop: float = _bad[_mended()] if _mended() < 5 else _end
	if _front >= stop and _astray < 0.0:
		_front = stop
		if _mended() == GATE:
			_astray = 0.0
		elif _mended() < 5:
			_die()
		else:
			_arrive_at_end()
	for k: int in mini(_mended(), 4):
		if _front > _bad[k] + 0.6 and not done(k):
			finish(k)
			sound("ri_pulse_through", "ding", 0.8 + 0.06 * k, -7.0)
	if _front - 0.3 > float(state().get("thaw", -10.0)):
		state()["thaw"] = _front - 0.3
		_set_thaw(_front - 0.3)
	_mat.set_shader_parameter("front", _front)
	_mat.set_shader_parameter("heat", _heat)
	_drip.emitting = not hidden and _running
	_drip.global_position = _front_at()
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK_S
		sound("ri_pulse_tick", "tick", 0.7 + 0.08 * (int(_front) % 5), -8.0)


## Where the warmth is, in the world.
func _front_at() -> Vector3:
	if _astray >= 0.0:
		return _far.to_global(_u(28.8 + _astray, 0, LOW))
	return _spot(_front)


func _spot(s: float) -> Vector3:
	if s < _s0:
		return _near.to_global(Props.point_at(_near_pts, _near_len, s))
	return _far.to_global(Props.point_at(_far_pts, _far_len, s - _s0))


func _die() -> void:
	_running = false
	_dying = 1.0
	_drip.emitting = false
	var k: int = _mended()
	var fresh: bool = int(state().get("reached", 0)) <= k
	state()["reached"] = k + 1
	_looked = 0.0
	sound("ri_pulse_stop", "groan", 1.1, -9.0)
	_show_fault()
	if fresh:
		_wren(str(step["faults"][k]["lines"][0]))


## The warmth goes out slowly where it was stopped.
func _fade(delta: float) -> void:
	_dying = maxf(_dying - delta * 0.4, 0.0)
	_mat.set_shader_parameter("heat", _heat * _dying)
	_side_mat.set_shader_parameter("heat", _heat * _dying)


func _arrive_at_end() -> void:
	_running = false
	_drip.emitting = false
	state()["thaw"] = _end + 4.0
	finish(4)
	sound("ri_pulse_end", "chime", 0.7, -4.0)
	var t: Tween = create_tween()
	t.tween_method(_set_thaw, _end - 0.3, _end + 4.0, 1.2)
	t.parallel().tween_method(func(v: float) -> void: _mat.set_shader_parameter("heat", v), 1.0, 0.0, 6.0)
	t.parallel().tween_method(func(v: float) -> void: _mat.set_shader_parameter("calm", v), 0.0, 1.0, 6.0)
	t.parallel().tween_method(_open_patch, 0.0, 1.0, 7.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_wren(str(step["finish"]["lines"][0]))


func _wren(text: String) -> void:
	var w: Wren = world.get("wren") as Wren
	if w != null and w.awake():
		w.speak(tr(text), w.stage())


# --- What the joints look like ----------------------------------------------------------------------------------

## Everything at the joints as state() says, and the steam at the one that is bad now.
func _show_fault() -> void:
	var k: int = _at_fault()
	_steam.emitting = false
	if k == FLANGE:
		_tilt(true)
		return
	if k == COLLAR_:
		_blow(_u(COLLAR.x, 0, LOW + 0.1), Vector3(0, 1, -0.5 * _side))
	elif k == GATE:
		_blow(_u(BRANCH_U + 0.2, 0, LOW), Vector3(1, 0.35, 0))
	elif k == JACKS:
		_blow(_u(28.0, SPAN.x - 0.1, LOW), Vector3(0, 1, 0.3))


func _blow(at: Vector3, way: Vector3) -> void:
	_steam.global_transform = Transform3D(_far.global_basis, _far.to_global(at))
	_steam.direction = way.normalized()
	_steam.emitting = true
	sound("ri_pulse_hiss", "steam", 1.2, -10.0)


func _mend(k: int) -> void:
	if _mended() != k:
		return
	state()["mended"] = k + 1
	_steam.emitting = false
	sound("ri_pulse_mended", "confirm", 0.8, -6.0)


## The joint Lumi is working on, with nothing in the way.
func _on_it(k: int) -> bool:
	return due() and _awake and _at_fault() == k and not _busy and not _running


# 0: the plug

func _build_plug() -> void:
	_stand_lamp = Node3D.new()
	_stand_lamp.name = "LampStand"
	_near.add_child(_stand_lamp)
	_stand_lamp.position = Vector3(10.2, base().ground_y(10.2, -14.6), -14.6)
	_lamp_look = Props.heat_lamp(false)
	_stand_lamp.add_child(_lamp_look)
	usable(_stand_lamp, 2.3, str(step["faults"][PLUG]["prompt"]), _take_lamp, func() -> bool: return _on_it(PLUG) and not _lamp)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(base()._lumpy(2, 0.3, 1.5), 0, Transform3D(Basis.from_scale(Vector3(0.74, 1.24, 1.24)), Vector3.ZERO))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.5
	cone.bottom_radius = 0.0
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1
	for c: Array in [[-0.2, -0.3, 0.7], [0.15, 0.25, 0.95], [0.05, -0.65, 0.5], [-0.1, 0.6, 0.55]]:
		st.append_from(cone, 0, Transform3D(Basis.from_scale(Vector3(0.17, c[2], 0.17)), Vector3(c[0], -1.0 - c[2] * 0.4, c[1])))
	var lump: ArrayMesh = st.commit()
	var clear: StandardMaterial3D = Props.ice_mat()
	var gone: Array = state().get("ice", [])
	for k: int in ICE_X.size():
		var n := MeshInstance3D.new()
		n.name = "Ice%d" % k
		n.mesh = lump
		n.material_override = clear
		_near.add_child(n)
		n.position = Vector3(ICE_X[k], _pipe_y(), -17.2)
		n.rotation.x = 0.35 * sin(k * 2.4)
		n.visible = _mended() == 0 and not all_done() and not _has(gone, k)
		_ice.append(n)


static func _has(list: Array, k: int) -> bool:
	for v: Variant in list:
		if int(v) == k:
			return true
	return false


func _take_lamp() -> void:
	if not _on_it(PLUG) or _lamp:
		return
	_lamp = true
	_lamp_look.visible = false
	_hand(Props.heat_lamp(true), Vector3(0.42, 0.95, 0.12))
	sound("ri_pulse_lamp", "robot_start", 1.3, -8.0)


func _hand(what: Node3D, at: Vector3) -> void:
	if is_instance_valid(_in_hand):
		_in_hand.queue_free()
	_in_hand = what
	if what != null:
		lumi().add_child(what)
		what.position = at


func _warm_ice(delta: float) -> void:
	var p: Vector3 = _near.to_local(lumi().global_position)
	if p.distance_to(_stand_lamp.position) > 28.0:
		_lamp = false  # walked off with it: it stands where it was
		_hand(null, Vector3.ZERO)
		_lamp_look.visible = true
		return
	if absf(p.z + 17.2) > 1.7:
		_drip.emitting = false
		return
	var over: int = -1
	for k: int in ICE_X.size():
		if absf(p.x - ICE_X[k]) < MELT_M and _ice[k].visible and (over < 0 or absf(p.x - ICE_X[k]) < absf(p.x - ICE_X[over])):
			over = k
	_drip.emitting = over >= 0
	if over < 0:
		return
	_drip.global_position = _ice[over].global_position
	_warmed[over] += delta / MELT_S
	_ice[over].scale = Vector3.ONE * (1.0 - 0.22 * _warmed[over])
	if _warmed[over] >= 1.0:
		_melt(over)


func _melt(k: int) -> void:
	var gone: Array = state().get_or_add("ice", [])
	if _has(gone, k):
		return
	gone.append(k)
	var n: Node3D = _ice[k]
	sound("ri_pulse_ice", "crunch", 1.1 + 0.05 * k, -5.0)
	var foot: Vector3 = Vector3(n.position.x, base().ground_y(n.position.x, -17.2) + 0.1, n.position.z)
	var t: Tween = n.create_tween()
	t.tween_property(n, "position", foot, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(n, "scale", Vector3.ONE * 0.6, 0.42)
	t.tween_property(n, "scale", Vector3(0.7, 0.05, 0.7), 0.5).set_ease(Tween.EASE_OUT)
	t.tween_callback(n.hide)
	if gone.size() >= ICE_X.size():
		_lamp = false
		_drip.emitting = false
		_hand(null, Vector3.ZERO)
		_lamp_look.visible = true
		_mend(PLUG)


# 1: the flange

func _build_flange() -> void:
	_joint = Props.joint()
	_joint.name = "Flange"
	_far.add_child(_joint)
	_joint.position = _u(0, 0, LOW)
	_wrench = Props.wrench()
	_joint.add_child(_wrench)
	_wrench.visible = false
	for k: int in Props.BOLTS:
		_sink(k, _mended() > FLANGE or _has(state().get("bolts", []), k))
	usable(_joint, 2.4, str(step["faults"][FLANGE]["prompt"]), _use_bolt, func() -> bool: return _on_it(FLANGE) and not _has(state().get("bolts", []), _bolt_here()))
	_tilt(false)


func _sink(k: int, tight: bool) -> void:
	(_joint.get_node("Top/B%d" % k) as Node3D).position.y = 0.17 if tight else 0.32


## The bolt on Lumi's side.
func _bolt_here() -> int:
	var p: Vector3 = _joint.to_local(lumi().global_position)
	return posmod(roundi(atan2(p.z, p.x) / (TAU / Props.BOLTS)), Props.BOLTS)


func _point_wrench() -> void:
	var near: bool = lumi().global_position.distance_to(_joint.global_position) < 3.4
	_wrench.visible = near and not _busy or _busy
	if _busy or not near:
		return
	var k: int = _bolt_here()
	var tight: bool = _has(state().get("bolts", []), k)
	_wrench.visible = not tight
	_wrench.position = Props.bolt_at(k) + Vector3(0, 0.42 + 0.03 * sin(Time.get_ticks_msec() * 0.004), 0)
	_wrench.rotation.y = -TAU * k / Props.BOLTS - 0.5


func _use_bolt() -> void:
	_tighten(_bolt_here())


func _tighten(k: int) -> void:
	var tight: Array = state().get_or_add("bolts", [])
	if not _on_it(FLANGE) or _has(tight, k):
		return
	_busy = true
	var fits: bool = bolt_fits(tight, k)
	_wrench.visible = true
	_wrench.position = Props.bolt_at(k) + Vector3(0, 0.26, 0)
	var from: float = -TAU * k / Props.BOLTS - 0.5
	var t: Tween = create_tween()
	t.tween_property(_wrench, "rotation:y", from - 2.2, 0.5).from(from).set_trans(Tween.TRANS_SINE)
	if fits:
		tight.append(k)
		_wrong = 0
		sound("ri_pulse_bolt", "servo", 0.9 + 0.03 * tight.size(), -6.0)
		t.parallel().tween_method(func(y: float) -> void: (_joint.get_node("Top/B%d" % k) as Node3D).position.y = y, 0.32, 0.17, 0.5)
	else:
		_wrong += 1
		sound("ri_pulse_bolt_back", "squeak", 0.8, -7.0)
		t.tween_property(_wrench, "rotation:y", from, 0.4).set_trans(Tween.TRANS_BACK)
		if _wrong >= WRONG_SHOWS:
			EventBus.toast.emit(tr(str(step["faults"][FLANGE]["hint"])), "info")
	t.tween_callback(func() -> void:
		_busy = false
		if tight.size() >= Props.BOLTS:
			_wrench.visible = false
			_mend(FLANGE)
		_tilt(true))


## The joint gapes on the side across from the last single bolt, and the steam comes out there.
func _tilt(blow: bool) -> void:
	var top: Node3D = _joint.get_node("Top")
	var tight: Array = state().get("bolts", [])
	var turn := Basis()
	var lift: float = 0.0
	if _mended() <= FLANGE and not all_done():
		lift = 0.12 - 0.015 * tight.size()
		if tight.size() % 2 == 1:
			var gap: Vector3 = Props.bolt_at(across(int(tight[-1]))).normalized()
			turn = Basis(gap.cross(Vector3.UP).normalized(), 0.13)
			if blow and _at_fault() == FLANGE:
				_blow(_joint.position + gap * 0.85 + Vector3(0, 0.15, 0), gap + Vector3(0, 0.35, 0))
		elif blow and _at_fault() == FLANGE:
			_blow(_joint.position + Vector3(0, 0.1, 0), Vector3.UP)
	var t: Tween = top.create_tween()
	t.tween_property(top, "transform", Transform3D(turn, Vector3(0, lift, 0)), 0.35).set_trans(Tween.TRANS_SINE)


# 2: the collar

func _carrying() -> bool:
	return int(state().get("half", 0)) == 1 and _mended() == COLLAR_


func _build_collar() -> void:
	var at: Vector3 = _u(COLLAR.x, 0)
	var seat := Node3D.new()
	seat.name = "Collar"
	_far.add_child(seat)
	seat.position = Vector3(at.x, _low_y(at), at.z)
	seat.rotation.y = PI * 0.5 if _side > 0.0 else -PI * 0.5  # +x of the halves looks to -v / +v
	var there: Node3D = Props.half_collar()
	seat.add_child(there)
	there.rotation.z = PI
	_on = Props.half_collar()
	seat.add_child(_on)
	_on.visible = _mended() > COLLAR_ or all_done()
	usable(seat, 2.6, str(step["faults"][COLLAR_]["label"]), _fit_half, func() -> bool: return _on_it(COLLAR_) and _carrying())
	_half = Node3D.new()
	_half.name = "LostHalf"
	_far.add_child(_half)
	_half.position = _u(HALF_AT.x, HALF_AT.y, 0.1)
	var lies: Node3D = Props.half_collar()
	_half.add_child(lies)
	lies.basis = Basis.from_euler(Vector3(0.25, 0.7, 0.9))
	usable(_half, 2.4, str(step["faults"][COLLAR_]["prompt"]), _take_half, func() -> bool: return _on_it(COLLAR_) and not _carrying())
	_half.visible = not _carrying() and _mended() <= COLLAR_ and not all_done()
	if _carrying() and not all_done():
		_hand(Props.half_collar(), Vector3(0, 1.45, 0))
	if _half.visible or _carrying():
		var pts := PackedVector3Array()
		for k: int in 34:
			var f: float = k / 33.0
			pts.append(_u(lerpf(COLLAR.x + 0.2, HALF_AT.x, f) + sin(f * 5.2) * 1.3 * (1.0 - f), lerpf(-0.9, HALF_AT.y + 0.5, f)))
		var mi := MeshInstance3D.new()
		mi.name = "Furrow"
		mi.mesh = Props.furrow(pts, 0.42, func(p: Vector3) -> Vector3: return _lay(p, 0.05))
		mi.material_override = Props.ground_mat(true)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_far.add_child(mi)


## A point of the new run's space on what is really drawn there.
func _lay(p: Vector3, over: float) -> Vector3:
	var g: Vector3 = floor_under(_far.to_global(_on_snow(p)))
	return _far.to_local(g) + Vector3(0, over, 0)


func _take_half() -> void:
	if not _on_it(COLLAR_) or _carrying():
		return
	state()["half"] = 1
	_half.visible = false
	_hand(Props.half_collar(), Vector3(0, 1.45, 0))
	sound("ri_pulse_half", "thunk", 1.0, -6.0)


func _fit_half() -> void:
	if not _on_it(COLLAR_) or not _carrying():
		return
	_busy = true
	state()["half"] = 2
	_hand(null, Vector3.ZERO)
	_on.visible = true
	sound("ri_pulse_collar", "clunk", 0.75, -2.0)
	var t: Tween = create_tween()
	t.tween_property(_on, "position", Vector3.ZERO, 0.45).from(Vector3(0.75, 0.1, 0)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		_busy = false
		_mend(COLLAR_))


# 3: the gate

func _build_gate() -> void:
	var at: Vector3 = _u(GATE_U, 0)
	_gate = Props.gate(LOW)
	_gate.name = "Gate"
	_far.add_child(_gate)
	_gate.position = at
	_gate.rotation.y = PI if _side > 0.0 else 0.0  # the wheel looks away from the rest of the run
	for sd: float in [-1.0, 1.0]:
		TideProps.solid_box(_gate, Vector3.ZERO, Basis(), Vector3(0, 1.4, sd * 1.05), Vector3(0.7, 2.8, 0.7))
	_gate_stand = Node3D.new()
	_gate_stand.name = "WheelStand"
	_gate.add_child(_gate_stand)
	_gate_stand.position = Vector3(0, 0, 2.6)
	usable(_gate_stand, 2.2, _wheel_words, _use_wheel, func() -> bool: return _aboard or _on_it(GATE))
	_set_gate()
	if _mended() >= GATE and int(state().get("reached", 0)) > GATE or all_done():
		_side_mat.set_shader_parameter("thaw", 20.0)


func _shut() -> float:
	return 1.0 if _mended() > GATE or all_done() else float(state().get("shut", 0.0))


func _set_gate() -> void:
	(_gate.get_node("Plate") as Node3D).position.y = LOW + 1.55 * (1.0 - _shut())
	(_gate.get_node("Wheel") as Node3D).rotation.z = -_angle - _shut() * TAU * SHUT_TURNS


func _wheel_words() -> String:
	return tr(str(step["faults"][GATE]["label" if _aboard else "prompt"]))


func _use_wheel() -> void:
	if _aboard:
		_let_go()
	elif _on_it(GATE):
		_take_wheel()


func _take_wheel() -> void:
	_aboard = true
	_last_side = 0.0
	_stuck_s = 0.0
	sound("ri_pulse_grip", "clunk", 1.2, -9.0)
	var m: SphereMotor = lumi().get("sphere_motor") as SphereMotor
	if m == null:
		return
	_saved_motor = {"speed_mult": m.speed_mult, "can_jump": m.can_jump}
	m.speed_mult = 0.0
	m.can_jump = false
	m.hv = Vector3.ZERO
	lumi().set_meta("aboard", true)


func _let_go() -> void:
	if not _aboard:
		return
	_aboard = false
	if DevHooks.has("pulse-keys"):
		Input.action_release("move_left")
		Input.action_release("move_right")
	var body: Node3D = lumi() if is_instance_valid(world) else null
	if not is_instance_valid(body) or _saved_motor.is_empty():
		return
	var m: SphereMotor = body.get("sphere_motor") as SphereMotor
	m.speed_mult = _saved_motor["speed_mult"]
	m.can_jump = _saved_motor["can_jump"]
	_saved_motor = {}
	body.remove_meta("aboard")
	if DevHooks.has("pulse-keys"):
		print("[rime-jobs]   pulse: wheel let go, speed %.2f, hop %s, gate %.2f shut" % [m.speed_mult, m.can_jump, _shut()])


func _exit_tree() -> void:
	_let_go()
	if is_instance_valid(_in_hand):
		_in_hand.queue_free()


func _steer(delta: float) -> void:
	if world.get("launching") == true or lumi().global_position.distance_to(_gate_stand.global_position) > 6.0:
		return _let_go()
	var input: Object = lumi().get("input") as Object
	if input != null:
		_turn((input.call("get_world_move", 0.0) as Vector3).x, delta)


## x: how hard the wheel is pushed right (1) or left (-1).
func _turn(x: float, delta: float) -> void:
	if absf(x) < 0.3 or _busy:
		_stuck_s = 0.0
		return
	var knocks: int = int(state().get("knocks", 0))
	if knocks >= KNOCKS:
		var was: float = _shut()
		state()["shut"] = clampf(was + x * delta * 0.42, 0.0, 1.0)
		if int(was * 8.0) != int(_shut() * 8.0):
			sound("ri_pulse_gate", "hydraulic", 0.8, -9.0)
		if _shut() >= 1.0:
			_let_go()
			sound("ri_pulse_shut", "thud", 0.7, -2.0)
			_mend(GATE)
		return _set_gate()
	var play: float = wheel_play(knocks)
	_angle = clampf(_angle + x * delta * 2.3, -play, play)
	if absf(_angle) >= play - 0.001 and signf(_angle) == signf(x):
		if signf(x) != _last_side:
			_last_side = signf(x)
			_stuck_s = 0.0
			state()["knocks"] = knocks + 1
			sound("ri_pulse_knock", "clank" if Audio.has_sound("clank") else "clunk", 0.75 + 0.07 * knocks, -4.0)
			Vfx.burst("puff", _gate.to_global(Vector3(0, 1.3, 1.6)), Color(0.86, 0.93, 1.0, 0.7), 0.5)
			if knocks + 1 >= KNOCKS:
				_angle = 0.0
				sound("ri_pulse_free", "ice_crack", 1.1, -4.0)
		else:
			_stuck_s += delta
			if _stuck_s > 1.2 and not _told:
				_told = true
				EventBus.toast.emit(tr(str(step["faults"][GATE]["hint"])), "info")
	_set_gate()


# 4: the jacks

func _heights() -> Array:
	if _mended() > JACKS or all_done():
		return [NOTCHES, NOTCHES]
	return state().get_or_add("jacks", [0, 0])


func _build_jacks() -> void:
	var a: Vector3 = _u(28.0, SPAN.x)
	var c: Vector3 = _u(28.0, SPAN.y)
	a.y = _low_y(a)
	c.y = _low_y(c)
	_span = Node3D.new()
	_span.name = "Span"
	_far.add_child(_span)
	var mid: Vector3 = (a + c) * 0.5
	_span.position = mid
	var pts := PackedVector3Array([a - mid, c - mid])
	var b: KitMesh.Builder = Props.kit(71)
	Props.pipe(b, pts)
	for v: float in JACK_V:
		var q: Vector3 = _on_span(v)
		b.rod(Props.M("dark"), q - Vector3(0, 0, 0.1), q + Vector3(0, 0, 0.1), Props.R + 0.07, 16)
		b.rod(Props.M("#f5b324"), q + Vector3(-0.35, -0.22, 0), q + Vector3(-1.2, -0.22, 0), 0.08, 8)
	Props.put(b, _span)
	_frost(_span, Props.jacket(_slice(pts, Props.lengths(pts), 0.3, pts[0].distance_to(pts[1]) - 0.3), _bad[JACKS] + 0.3, func(_s: float) -> float: return Props.R + 0.13, 12, 98, 0.6,
		func(_s: float) -> float: return 0.08), _mat)
	for k: int in 2:
		var j: Node3D = Props.jack()
		j.name = "Jack%d" % k
		_far.add_child(j)
		j.position = _u(28.0 - 1.2, JACK_V[k])
		j.rotation.y = PI
		TideProps.solid_box(j, Vector3.ZERO, Basis(), Vector3(0, 0.8, 0), Vector3(0.7, 1.6, 0.9))
		_jack.append(j)
		usable(j, 2.1, str(step["faults"][JACKS]["prompt"]), _wind.bind(k), func() -> bool: return _on_it(JACKS) and int(_heights()[k]) < NOTCHES)
	var h: Array = _heights()
	_sag(Vector2(NOTCHES - int(h[0]), NOTCHES - int(h[1])) * NOTCH_M)


## A point of the sunk pipe in its own space, at the template's v.
func _on_span(v: float) -> Vector3:
	return Vector3(0, 0, (v - (SPAN.x + SPAN.y) * 0.5) * _side)


func _sag(low: Vector2) -> void:
	_span_y = low
	var mid_v: float = (SPAN.x + SPAN.y) * 0.5
	var slope: float = (low.x - low.y) / (JACK_V[1] - JACK_V[0])  # up along v
	var a: Vector3 = _u(28.0, SPAN.x)
	var c: Vector3 = _u(28.0, SPAN.y)
	_span.position.y = (_low_y(a) + _low_y(c)) * 0.5 - low.x + slope * (mid_v - JACK_V[0])
	_span.rotation.x = -atan(slope) * _side


func _wind(k: int) -> void:
	var h: Array = _heights()
	if not _on_it(JACKS) or int(h[k]) >= NOTCHES:
		return
	_busy = true
	var crank: Node3D = _jack[k].get_node("Crank")
	var t: Tween = create_tween()
	if not jack_fits(h, k):
		_wrong += 1
		sound("ri_pulse_jack_binds", "groan", 1.4, -9.0)
		t.tween_property(crank, "rotation:y", crank.rotation.y + 0.35, 0.2)
		t.tween_property(crank, "rotation:y", crank.rotation.y, 0.35).set_trans(Tween.TRANS_BACK)
		EventBus.toast.emit(tr(str(step["faults"][JACKS]["hint"])), "info")
		t.tween_callback(func() -> void: _busy = false)
		return
	h[k] = int(h[k]) + 1
	state()["jacks"] = h
	sound("ri_pulse_jack", "servo", 0.7 + 0.05 * int(h[k]), -5.0)
	t.tween_property(crank, "rotation:y", crank.rotation.y + TAU, 0.6).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_method(_sag, _span_y, Vector2(NOTCHES - int(h[0]), NOTCHES - int(h[1])) * NOTCH_M, 0.6).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func() -> void:
		_busy = false
		if int(h[0]) + int(h[1]) >= NOTCHES * 2:
			sound("ri_pulse_level", "thunk", 0.7, -3.0)
			_mend(JACKS))


# --- The end of the pipe ---------------------------------------------------------------------------------------

func _build_end() -> void:
	var c := Vector3(COIL.x - MID.x, 0, (COIL.y - MID.y) * _side)
	var mi := MeshInstance3D.new()
	mi.name = "Thawed"
	mi.mesh = Props.disc(c, 4.3, func(p: Vector3) -> Vector3: return _lay(p, 0.05))
	_patch = Props.ground_mat(false)
	mi.material_override = _patch
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.add_child(mi)
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = KitMesh.grass_tuft(9, 0.26)
	mm.instance_count = 46
	for k: int in mm.instance_count:
		var a: float = rng.randf() * TAU
		var r: float = sqrt(rng.randf()) * 1.75
		var p: Vector3 = _lay(c + Vector3(cos(a) * r, 0, sin(a) * r), 0.03)
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.25)), p))
	_tufts = MultiMeshInstance3D.new()
	_tufts.name = "Tufts"
	_tufts.multimesh = mm
	_tufts.material_override = Props.leaf_mat()
	_tufts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.add_child(_tufts)
	_open_patch(0.0)


func _open_patch(v: float) -> void:
	_patch.set_shader_parameter("open", v)
	var up: float = smoothstep(0.45, 1.0, v)
	_tufts.visible = up > 0.02
	_tufts.scale = Vector3(1, maxf(up, 0.05), 1)
	_tufts.position.y = _u(COIL.x, COIL.y).y * (1.0 - _tufts.scale.y)


# --- Drops and steam --------------------------------------------------------------------------------------------

func _drops() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Drops"
	p.amount = 26
	p.lifetime = 0.85
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.8, 0.3, 0.8)
	p.spread = 8.0
	p.gravity = Vector3.ZERO
	var m := SphereMesh.new()
	m.radius = 0.03
	m.height = 0.14
	m.radial_segments = 5
	m.rings = 3
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.78, 0.92)
	mat.roughness = 0.1
	m.material = mat
	p.mesh = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	add_child(p)
	p.global_transform = Transform3D(_far.global_basis, _far.global_position)
	var down: Vector3 = -_far.global_basis.y
	p.direction = Vector3.DOWN
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = down * 9.0  # particle gravity is the world's: down here is toward the planet's middle
	return p


func _plume() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "Steam"
	p.amount = 26
	p.lifetime = 1.9
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.12
	p.spread = 11.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 2.4
	p.damping_min = 0.5
	p.damping_max = 0.9
	p.gravity = Vector3(0, 0.5, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	base()._setup_steam_resources(p)
	(p.mesh as QuadMesh).size = Vector2(0.95, 0.95)
	((p.mesh as QuadMesh).material as StandardMaterial3D).albedo_color = Color(2.1, 2.3, 2.6, 0.85)  # over 1: it must show against sunlit snow
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	add_child(p)
	return p


# --- The card and the test player --------------------------------------------------------------------------------

func focus() -> Dictionary:
	if not _awake or all_done():
		return {}
	if _running or _dying > 0.4:
		return {"pos": _floor(_front_at()), "text": tr(str(step["follow"]["text"]))}
	var k: int = _at_fault()
	if k < 0:
		return {"pos": _levers[_last_lever()].global_position, "text": says(str(step["text"]))}
	var f: Dictionary = step["faults"][k]
	match k:
		PLUG:
			if not _lamp:
				return {"pos": _stand_lamp.global_position, "text": tr(str(f["text"]))}
			for i: int in ICE_X.size():
				if not _has(state().get("ice", []), i):
					return {"pos": _near.to_global(Vector3(ICE_X[i], base().ground_y(ICE_X[i], -17.2), -17.2)), "text": tr(str(f["text_1"]))}
		COLLAR_:
			if _carrying():
				return {"pos": _far.to_global(_u(COLLAR.x, 0)), "text": tr(str(f["text_1"]))}
			if _looked > LOOK_S:
				return {"pos": _half.global_position, "text": tr(str(f["text"]))}
			return {"pos": _far.to_global(_u(COLLAR.x, 0)), "text": tr(str(f["text"]))}
		GATE:
			var line: String = "text" if not _aboard else ("caption" if int(state().get("knocks", 0)) >= KNOCKS else "text_1")
			return {"pos": _gate_stand.global_position, "text": tr(str(f[line]))}
		FLANGE:
			var at: Vector3 = _joint.position - Vector3(0, LOW, 0)
			if _wrong >= WRONG_SHOWS:
				at += Props.bolt_at(next_bolt(state().get("bolts", []))) * 2.0
			return {"pos": _far.to_global(at), "text": tr(str(f["text"]))}
		JACKS:
			return {"pos": _jack[_jack_next()].global_position, "text": tr(str(f["text"]))}
	return {}


func _floor(at: Vector3) -> Vector3:
	var p: Vector3 = _near.to_local(at)
	return base_point(p.x, p.z) if Vector2(p.x, p.z).length() < 43.0 else ground(at)


func _jack_next() -> int:
	return 0 if jack_fits(_heights(), 0) else 1


func use_focus() -> void:
	if not _awake or _running or _dying > 0.0 or _busy:
		return
	match _at_fault():
		-1:
			_pull(_last_lever())
		PLUG:
			if not _lamp:
				_take_lamp()
			else:
				for i: int in ICE_X.size():
					if not _has(state().get("ice", []), i):
						_melt(i)
						break
		FLANGE:
			_tighten(next_bolt(state().get("bolts", [])))
		COLLAR_:
			if _carrying():
				_fit_half()
			else:
				_take_half()
		GATE:
			if not _aboard:
				_take_wheel()
			elif DevHooks.has("pulse-keys"):
				var right: bool = int(state().get("knocks", 0)) >= KNOCKS or not Input.is_action_pressed("move_right")
				Input.action_release("move_left" if right else "move_right")
				Input.action_press("move_right" if right else "move_left")
			else:
				_turn(1.0 if int(state().get("knocks", 0)) >= KNOCKS or _last_side <= 0.0 else -1.0, 1.0)
		JACKS:
			_wind(_jack_next())


# --- Pictures ----------------------------------------------------------------------------------------------------

func stage_shots() -> Array:
	var set_: Callable = func(n: int, reached: int, thaw: float, front: float) -> void:
		state()["mended"] = n
		state()["reached"] = reached
		_set_thaw(thaw)
		_mat.set_shader_parameter("front", front)
		_mat.set_shader_parameter("heat", 1.0 if front > 0.0 else 0.0)
		for k: int in _ice.size():
			_ice[k].visible = n == 0
		_drip.global_position = _spot(maxf(front, 1.0))
		_drip.emitting = front > 0.0
		_show_fault()
	var b: Callable = func(x: float, h: float, z: float) -> Vector3: return base_point(x, z) + _near.global_basis.y * h
	var w: Callable = func(u: float, h: float, v: float) -> Vector3: return _far.to_global(_u(u, v, h))
	return [
		{"name": "elbow", "set": set_.bind(0, 0, 11.0, 11.3), "eye": b.call(1.0, 5.0, -7.0), "look": b.call(-2.0, 2.6, -24.0), "wait": 1.6},
		{"name": "plug", "set": func() -> void:
			set_.call(0, 1, _bad[PLUG] - 0.3, _bad[PLUG])
			lumi().global_transform = _near.global_transform * Transform3D(Basis(Vector3.UP, PI), Vector3(13.4, base().ground_y(13.4, -16.6) + 0.3, -16.6))
			_take_lamp(), "eye": b.call(12.0, 4.3, -8.0), "look": b.call(14.0, 1.9, -17.0), "wait": 0.4},
		{"name": "run", "set": func() -> void:
			_hand(null, Vector3.ZERO)
			_lamp = false
			set_.call(2, 2, _s0 + 9.0, _s0 + 9.3), "eye": w.call(6.0, 9.0, -15.0), "look": w.call(17.0, 0.5, 6.0), "wait": 1.6},
		{"name": "flange", "set": func() -> void:
			state()["bolts"] = [4]
			for k: int in Props.BOLTS:
				_sink(k, k == 4)
			set_.call(1, 2, _bad[FLANGE] - 0.3, _bad[FLANGE])
			lumi().global_position = _far.to_global(_u(-1.4, -1.4, 0.3)), "eye": w.call(-4.6, 4.2, -4.2), "look": w.call(0.3, 1.2, 0.2), "wait": 2.2},
		{"name": "collar", "set": func() -> void:
			set_.call(2, 3, _bad[COLLAR_] - 0.3, _bad[COLLAR_])
			lumi().global_position = _far.to_global(_u(10.5, -2.6, 0.3)), "eye": w.call(8.0, 4.4, -9.0), "look": w.call(13.0, 0.8, -3.0), "wait": 1.6},
		{"name": "gate", "set": func() -> void:
			set_.call(3, 4, _bad[GATE] - 0.3, _bad[GATE])
			_side_mat.set_shader_parameter("thaw", 5.5)
			_side_mat.set_shader_parameter("front", 4.0)
			_side_mat.set_shader_parameter("heat", 1.0)
			lumi().global_position = _far.to_global(_u(GATE_U, -2.7, 0.3)), "eye": w.call(29.0, 3.9, -9.0), "look": w.call(30.5, 1.5, 0.0), "wait": 1.8},
		{"name": "jacks", "set": func() -> void:
			state()["jacks"] = [2, 0]
			_sag(Vector2(2, 4) * NOTCH_M)
			set_.call(4, 5, _bad[JACKS] - 0.3, _bad[JACKS])
			lumi().global_position = _far.to_global(_u(25.2, JACK_V[0], 0.3)), "eye": w.call(20.5, 4.0, 9.5), "look": w.call(28.0, 0.8, 14.5), "wait": 1.6},
		{"name": "end", "set": func() -> void:
			state()["jacks"] = [4, 4]
			_sag(Vector2.ZERO)
			set_.call(5, 5, _end + 4.0, _end - 3.0)
			_mat.set_shader_parameter("calm", 1.0)
			_open_patch(1.0)
			lumi().global_position = _far.to_global(_u(21.6, 21.0, 0.3)), "eye": w.call(24.5, 4.6, 14.5), "look": w.call(18.6, 0.4, 22.0), "wait": 1.0},
		{"name": "night", "set": set_.bind(4, 4, _bad[JACKS] - 7.0, _bad[JACKS] - 6.7), "eye": w.call(12.0, 5.5, -11.0), "look": w.call(24.0, 1.0, 4.0), "night": true, "wait": 1.6},
	]
