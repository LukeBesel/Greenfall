extends Node3D
## One thing on its way past (fun_drift.gd): follows its line over the sea, rides the waves and
## leaves out of sight. What it does by itself is in fun_drift_acts.gd.

signal gone

const Acts := preload("res://planet/planets/tidewell/fun_drift_acts.gd")
const NEAR_FULL_M: float = 110.0  # from here on out it hurries
const CLOSE_M: float = 16.0       # it takes its time while Lumi is beside it

var fun: Node3D
var row: Dictionary
var kind: String = ""
var site: int = -1
var look: Node3D       # the prop; the acts move it about in the waves
var acts: Node3D
var m: float = 0.0
var length: float = 0.0
var hold: float = 1.0  # the acts slow it down with this
var leaving: bool = false

var _pace: float = 1.0
var _hurry: float = 5.0
var _way: PackedVector3Array
var _along := PackedFloat32Array([0.0])
var _r: float = 1.0
var _t: float = 0.0
var _speed: float = 0.0
var _face: Vector3 = Vector3.ZERO
var _crest: int = 0


func setup(p_fun: Node3D, p_row: Dictionary, cfg: Dictionary, way: PackedVector3Array, prop: Node3D) -> void:
	fun = p_fun
	row = p_row
	kind = str(row["id"])
	name = "Drift_" + kind
	_way = way
	_r = fun.field.terrain.R
	for i: int in range(1, way.size()):
		_along.append(_along[i - 1] + way[i - 1].angle_to(way[i]) * _r)
	length = _along[_along.size() - 1]
	_pace = float(cfg["pace_ms"]) * float(row.get("pace", 1.0))
	_hurry = float(cfg["hurry_ms"])
	_speed = _hurry
	look = prop
	look.scale = Vector3.ONE * float(row.get("size", 1.0))
	add_child(look)
	acts = Acts.new()
	acts.name = "Acts"
	acts.set("thing", self)
	add_child(acts)


func _ready() -> void:
	_place(0.0)


func dir_at(at_m: float) -> Vector3:
	var hi: int = clampi(_along.bsearch(at_m), 1, _along.size() - 1)
	return _way[hi - 1].slerp(_way[hi], clampf((at_m - _along[hi - 1]) / maxf(_along[hi] - _along[hi - 1], 0.001), 0.0, 1.0)).normalized()


func lumi_m() -> float:
	return fun.lumi.global_position.distance_to(global_position)


## The camera has it within `deg` of its middle.
func seen(deg: float, within_m: float) -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to: Vector3 = global_position + global_basis.y * 1.2 - cam.global_position
	return to.length() < within_m and (-cam.global_basis.z).angle_to(to) < deg_to_rad(deg)


func _process(delta: float) -> void:
	_t += delta
	var far: float = lumi_m()
	var want: float = lerpf(_pace, _hurry, smoothstep(NEAR_FULL_M, NEAR_FULL_M + 70.0, far))
	if far < CLOSE_M and not leaving:
		want *= 0.3
	_speed = move_toward(_speed, (_hurry if leaving else want) * hold, delta * 0.8)
	m = minf(m + _speed * delta, length)
	_place(delta)
	if m >= length and (far > 150.0 or (far > 60.0 and not seen(60.0, 400.0))):
		set_process(false)
		gone.emit()


func _place(delta: float) -> void:
	var up: Vector3 = dir_at(m)
	var on: Vector3 = (dir_at(minf(m + 4.0, length)) - dir_at(maxf(m - 4.0, 0.0))).slide(up).normalized()
	var want: Vector3 = on
	match str(row["faces"]):
		"lumi":
			want = (fun.lumi.global_position - up * _r).slide(up).normalized()
		"round":
			want = SphereGrid.frame(up).x.rotated(up, _t * 0.09)
	want = want.rotated(up, deg_to_rad(float(row["swing_deg"])) * sin(_t * 0.31))
	if _face == Vector3.ZERO or want.length() < 0.5:
		_face = want if want.length() > 0.5 else on
	else:
		var turn: float = _face.slide(up).normalized().signed_angle_to(want, up)
		_face = _face.slide(up).normalized().rotated(up, turn * (1.0 - exp(-0.7 * delta)))
	global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, -_face), fun.sea_top(up))
	var beat: float = _t / float(row["bob_s"])
	var rise: float = sin(beat * TAU) + 0.35 * sin(beat * TAU * 0.62 + 1.0)
	var lean: float = deg_to_rad(float(row["roll_deg"]))
	look.position.y = float(row["bob_m"]) * rise + float(acts.get("lift"))
	look.rotation = Vector3(0.6 * lean * sin(beat * TAU * 0.8 + 0.7), 0.0, lean * sin(beat * TAU * 0.5 + 2.0))
	if int(beat) != _crest:
		_crest = int(beat)
		acts.call("wave")
