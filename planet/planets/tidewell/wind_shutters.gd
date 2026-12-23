extends Node3D
## Banging shutters: a watch hut whose shutters swing loose in the wind. Lumi stands at a window and
## drops the latch with E while the shutter is shut (about half of every swing; the latch gleams then).
## Too early or too late: it bounces, and he tries again; the third press always holds. A window with
## its shutter fast shines through the slats, and the hut is lit when all are.
## A job of wind_work.gd, one unit a window. Its things are built in wind_hut_props.gd.

const Props := preload("res://planet/planets/tidewell/wind_hut_props.gd")
const KIND_OF: Dictionary = {3: 0, 6: 1, 7: 2}  # site -> Props.KINDS
const STAND_M: float = 1.2
const SWING_S: float = 2.4
const SWING_GUST_S: float = 1.8
## A swing: shut until SHUT, out until OUT, then back. A press counts from EARLY to LATE of the next.
const SHUT: float = 0.42
const OUT: float = 0.72
const EARLY: float = 0.94
const LATE: float = 0.46
const MISSES: int = 2
const MISS_S: float = 0.55
const LATCH_UP: float = 1.75
const GLOW: float = 1.3
const LAMP: float = 1.5
const HEAR_M: float = 22.0

var run: Node3D
var site: int
var id: String
var _kind: int
var _hut: Node3D
var _windows: Array[Window_] = []
var _plain: Array[StandardMaterial3D] = []  # the panes of the windows that need nothing
var _lamp: OmniLight3D
var _flame: MeshInstance3D
var _lit: float = 0.0
var _aim: int = -1


class Window_:
	extends RefCounted
	var spot: Node3D
	var leaves: Array[MeshInstance3D] = []
	var latch: MeshInstance3D
	var glint: MeshInstance3D
	var pane: StandardMaterial3D
	var at: float = 0.0     # where in its swing it is, 0 to 1
	var angle: float = 0.0
	var bar: float = LATCH_UP
	var glow: float = 0.0
	var misses: int = 0
	var missed: float = 0.0  # seconds left of a bounce
	var done: bool = false


func setup(p_run: Node3D, p_site: int, p_id: String, spec: Dictionary, at: Array[Transform3D]) -> void:
	run = p_run
	site = p_site
	id = p_id
	_kind = int(KIND_OF.get(site, 1))
	var n: int = int(spec["n"])
	_hut = Props.hut(_kind, n)
	add_child(_hut)
	_hut.global_transform = _level(at[0])
	var places: Array = Props.windows(n)
	for k: int in places.size():
		var frame := Node3D.new()
		_hut.add_child(frame)
		frame.transform = Props.window_at(places[k][0], places[k][1])
		var pane: MeshInstance3D = Props.pane()
		frame.add_child(pane)
		if k < n:
			_windows.append(_window(frame, pane.material_override as StandardMaterial3D, k))
		else:
			_plain.append(pane.material_override as StandardMaterial3D)
	_lamp = Props.lamp()
	_flame = Props.flame()
	_hut.add_child(_lamp)
	_hut.add_child(_flame)
	_lit = 1.0 if _all_done() else 0.0
	_shine()
	set_process(not _all_done())


## The hut's floor lies at the middle height of the ground under its corners.
func _level(at: Transform3D) -> Transform3D:
	var up: Vector3 = at.basis.y
	var sum: float = 0.0
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			sum += (_ground(at * Vector3(x * Props.WIDE, 0, z * Props.DEEP)) - at.origin).dot(up)
	return Transform3D(at.basis, at.origin + up * sum * 0.25)


func _ground(at: Vector3) -> Vector3:
	return Props.ground(self, run.work.terrain(), at)


func _window(frame: Node3D, pane: StandardMaterial3D, k: int) -> Window_:
	var w := Window_.new()
	w.pane = pane
	var pair: bool = _kind == 1
	var wide: float = Props.WIN_W * (0.5 if pair else 1.0)
	var hands: Array[float] = [1.0]
	if pair:
		hands.append(-1.0)
	for hand: float in hands:
		var leaf: MeshInstance3D = Props.leaf(_kind, wide, hand)
		leaf.position = Vector3(-Props.WIN_W * 0.5 * hand, 0.006, 0.1)
		frame.add_child(leaf)
		w.leaves.append(leaf)
	var hook := Vector3(Props.WIN_W * 0.5 + 0.05, Props.WIN_H * 0.46, 0.14)
	w.latch = Props.latch(0.6 if pair else 0.2)
	w.latch.position = hook
	frame.add_child(w.latch)
	w.glint = Props.glint()
	w.glint.position = hook + Vector3(0, 0, 0.07)
	w.glint.visible = false
	frame.add_child(w.glint)
	w.spot = Node3D.new()
	add_child(w.spot)
	w.spot.global_transform = Transform3D(_hut.global_basis, _ground(frame.to_global(Vector3(0, 0, STAND_M))))
	w.at = fposmod(0.37 * k, 1.0)
	w.done = run.unit_done(site, _unit(k))
	if w.done:
		w.bar = 0.0
		w.glow = 1.0
	else:
		run.use_spot(w.spot, float(run.cfg["use_m"]), tr("%s   latch the shutter") % "E", _press.bind(k),
			func() -> bool: return run.work.is_now(id) and not w.done)
	_pose(w)
	return w


func _unit(k: int) -> String:
	return "%s:%d" % [id, k]


func _all_done() -> bool:
	return _windows.all(func(w: Window_) -> bool: return w.done)


## Where a chair stands out of the wind: under the porch, {"at": on the ground, "stand": where Lumi
## stands to put it there, "out": the way out from the wall}.
func lee_place() -> Dictionary:
	return {"at": _ground(_hut.to_global(Props.CHAIR_AT)), "stand": _ground(_hut.to_global(Props.CHAIR_AT + Vector3(0, 0, -1.0))),
		"out": -_hut.global_basis.z}


# --- The swing --------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var gust: float = float(run.sky.gust)
	var step: float = delta / lerpf(SWING_S, SWING_GUST_S, gust)
	var far: float = lerpf(0.75, 0.92, gust) * (1.35 if _kind == 1 else 1.0)
	var busy: bool = false
	for k: int in _windows.size():
		var w: Window_ = _windows[k]
		if w.done:
			if w.glow < 1.0 or w.angle > 0.0:
				busy = true
				w.angle = move_toward(w.angle, 0.0, delta * 7.0)
				w.bar = move_toward(w.bar, 0.0, delta * 8.0)
				w.glow = move_toward(w.glow, 1.0, delta / 1.4)
				_pose(w)
			continue
		busy = true
		w.at += step
		if w.at >= 1.0:
			w.at -= 1.0
			_clack(w)
		w.angle = _angle(w.at, far)
		w.bar = LATCH_UP
		if w.missed > 0.0:
			w.missed = maxf(w.missed - delta, 0.0)
			var hop: float = sin(PI * w.missed / MISS_S)
			w.bar = lerpf(LATCH_UP, 0.45, hop)
			w.angle += 0.22 * hop * absf(cos(TAU * w.missed / MISS_S))
		_pose(w)
	if _all_done():
		_lit = move_toward(_lit, 1.0, delta / 1.8)
		_shine()
		if not busy and _lit >= 1.0:
			set_process(false)


## How far open the shutter is (radians): it rests against its frame after a small bounce, is lifted
## out and falls back.
func _angle(at: float, far: float) -> float:
	if at < SHUT:
		return 0.09 * sin(PI * at / 0.09) if at < 0.09 else 0.0
	if at < OUT:
		return far * smoothstep(SHUT, OUT, at)
	var back: float = (at - OUT) / (1.0 - OUT)
	return far * (1.0 - back * back)


func _pose(w: Window_) -> void:
	for i: int in w.leaves.size():
		w.leaves[i].rotation.y = w.angle * (-1.0 if i == 0 else 1.0)
	w.latch.rotation.z = -w.bar
	w.pane.emission_energy_multiplier = GLOW * w.glow
	# The latch gleams while a press would hold.
	var cue: float = 0.0 if w.done else smoothstep(0.0, 0.1, w.at) * (1.0 - smoothstep(SHUT - 0.08, LATE, w.at))
	w.glint.visible = cue > 0.02 and run.work.is_now(id)
	if w.glint.visible:
		w.glint.scale = Vector3.ONE * cue


func _clack(w: Window_) -> void:
	if not run.mail._hopping():
		Audio.play_at("thunk", w.spot.global_position, 1.5, -17.0, 0.08, "", 7.0, HEAR_M)


func _press(k: int) -> void:
	var w: Window_ = _windows[k]
	if w.done:
		return
	if w.misses < MISSES and w.at > LATE and w.at < EARLY:
		w.misses += 1
		w.missed = MISS_S
		Audio.play("clunk", 1.6, -12.0)
		return
	w.done = true
	run.free_spot(w.spot)
	Audio.play("thunk", 1.15, -8.0)
	Audio.play("click", 0.8, -8.0)
	run.finish_unit(site, _unit(k))
	if _all_done():
		Audio.play("chime", 0.75, -12.0)


func _shine() -> void:
	for pane: StandardMaterial3D in _plain:
		pane.emission_energy_multiplier = GLOW * _lit
	_lamp.light_energy = LAMP * _lit
	_lamp.visible = _lit > 0.0
	_flame.visible = _lit > 0.0


func _exit_tree() -> void:
	for w: Window_ in _windows:
		if not w.done:
			run.free_spot(w.spot)


# --- For the card ----------------------------------------------------------------------------------

## The nearest window that still bangs. It stays the one until another is clearly nearer.
func focus() -> Dictionary:
	var from: Vector3 = run.lumi().global_position
	var best: int = -1
	var best_m: float = INF
	for k: int in _windows.size():
		var m: float = _windows[k].spot.global_position.distance_to(from)
		if not _windows[k].done and m < best_m:
			best = k
			best_m = m
	if best < 0:
		return {}
	if _aim < 0 or _windows[_aim].done or _windows[_aim].spot.global_position.distance_to(from) > best_m + 2.0:
		_aim = best
	return {"pos": _windows[_aim].spot.global_position}
