class_name OchreMotion
extends Node3D
## [planet-ochre] The calm motion of a woken landmark (OchreLandmarks). One small node per moving part:
##   spinner   turns its children round an axis (the bucket wheel, the wind pump's rotor, a cup wheel)
##   blinker   a lamp that swells and fades slowly (the survey mast, the stack's warning lamps)
##   tracker   a field of sun mirrors (one MultiMesh) that turns, slowly, to throw the brighter
##             sun onto the receiver; when no sun is up the panes lie flat
## Nothing here moves fast: a turn of the big wheel takes about a minute.

enum Mode { SPIN, BLINK, TRACK }

var mode: Mode = Mode.SPIN
var axis := Vector3.FORWARD
var speed: float = 0.1          # radians a second
var lamp: StandardMaterial3D
var light: OmniLight3D
var period: float = 5.0
var energy: float = 2.5
var heads: MultiMesh
var pivots := PackedVector3Array()
var aim := Vector3.ZERO
var _t: float = 0.0
var _tick: float = 0.0
var _sun: DirectionalLight3D
var _sun_dir := Vector3(0.35, 0.8, 0.3).normalized()
var _look_t: float = 0.0


static func spinner(p_axis: Vector3, p_speed: float) -> OchreMotion:
	var m := OchreMotion.new()
	m.mode = Mode.SPIN
	m.axis = p_axis.normalized()
	m.speed = p_speed
	return m


static func blinker(p_lamp: StandardMaterial3D, p_light: OmniLight3D, p_period: float, p_energy: float) -> OchreMotion:
	var m := OchreMotion.new()
	m.mode = Mode.BLINK
	m.lamp = p_lamp
	m.light = p_light
	m.period = p_period
	m.energy = p_energy
	return m


static func tracker(p_heads: MultiMesh, p_pivots: PackedVector3Array, p_aim: Vector3) -> OchreMotion:
	var m := OchreMotion.new()
	m.mode = Mode.TRACK
	m.heads = p_heads
	m.pivots = p_pivots
	m.aim = p_aim
	return m


func _ready() -> void:
	_t = float(hash(get_path()) % 1000) * 0.01  # neighbours do not move in step
	if mode == Mode.TRACK:
		_aim_heads(_sun_dir)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	match mode:
		Mode.SPIN:
			rotate_object_local(axis, speed * delta)
		Mode.BLINK:
			var k: float = pow(0.5 + 0.5 * sin(TAU * _t / period), 3.0)
			if lamp:
				lamp.emission_energy_multiplier = 0.25 + energy * k
			if light:
				light.light_energy = energy * 0.5 * k
		Mode.TRACK:
			_tick -= delta
			if _tick > 0.0:
				return
			_tick = 0.2
			_look_t -= 0.2
			if _look_t <= 0.0 and not is_instance_valid(_sun):
				_look_t = 15.0
				_sun = _find_sun()
			var want := Vector3.UP
			if is_instance_valid(_sun):
				var s: Vector3 = global_transform.basis.inverse() * _sun.global_transform.basis.z
				if s.y > 0.08:
					want = s.normalized()
			if _sun_dir.dot(want) < 0.99999:
				_sun_dir = _sun_dir.slerp(want, 0.03).normalized()
				_aim_heads(_sun_dir)


## The brightest sun shining in this world (Ochre has two; the mirrors follow the stronger).
func _find_sun() -> DirectionalLight3D:
	var best: DirectionalLight3D = null
	for n: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var l: DirectionalLight3D = n
		if l.is_visible_in_tree() and (best == null or l.light_energy > best.light_energy):
			best = l
	return best


## A mirror throws the sun onto the receiver when its face looks half way between the two.
func _aim_heads(sun: Vector3) -> void:
	if heads == null:
		return
	for i: int in pivots.size():
		heads.set_instance_transform(i, head_xf(pivots[i], aim, sun))


static func head_xf(pivot: Vector3, target: Vector3, sun: Vector3) -> Transform3D:
	var n: Vector3 = ((target - pivot).normalized() + sun).normalized()
	if n.y < 0.25:
		n = (n + Vector3.UP * (0.25 - n.y)).normalized()
	var x: Vector3 = Vector3.UP.cross(n)
	x = x.normalized() if x.length() > 0.01 else Vector3.RIGHT
	return Transform3D(Basis(x, n, x.cross(n).normalized()), pivot)
