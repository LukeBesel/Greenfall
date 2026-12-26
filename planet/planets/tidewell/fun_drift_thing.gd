extends Node3D
## One thing on its way past (fun_drift.gd): follows its line over the sea, rides the waves and
## leaves out of sight. It gets out of everybody's way: it waits while Lumi sails the mail boat near
## it, dives under a boat that comes straight at it, and is gone soon after leave().
## What it does by itself is in fun_drift_acts.gd.

signal gone

const Acts := preload("res://planet/planets/tidewell/fun_drift_acts.gd")
const Sea := preload("res://planet/planets/tidewell/fun_drift_sea.gd")
const NEAR_FULL_M: float = 110.0  # from here on out it hurries
const CLOSE_M: float = 16.0       # it takes its time while Lumi is beside it
const WAITS_M: float = 130.0      # it holds still while a boat is under way within this
const DEEP_M: float = 6.5         # so far under it is out of sight
const DIVE_MS: float = 5.0
const RISE_MS: float = 1.6
const PASSED_M: float = 45.0      # a boat so far off again: up it comes
const HULL_M: float = 9.0         # or one that lies still, no nearer than this
const UNSEEN_M: float = 60.0      # it may vanish out here when nobody looks
const FAR_M: float = 150.0        # and out here in any case

var fun: Node3D
var row: Dictionary
var kind: String = ""
var site: int = -1
var look: Node3D       # the prop; the acts move it about in the waves
var acts: Node3D
var sea: Sea
var m: float = 0.0
var length: float = 0.0
var hold: float = 1.0  # the acts slow it down with this
var leaving: bool = false
var under: bool = false  # it has gone under a boat, or for good

var _pace: float = 1.0
var _hurry: float = 5.0
var _way: PackedVector3Array
var _along := PackedFloat32Array([0.0])
var _r: float = 1.0
var _t: float = 0.0
var _speed: float = 0.0
var _face: Vector3 = Vector3.ZERO
var _crest: int = 0
var _deep: float = 0.0
var _stays: float = INF  # seconds until it goes under for good


func setup(p_fun: Node3D, p_row: Dictionary, cfg: Dictionary, way: PackedVector3Array, prop: Node3D) -> void:
	fun = p_fun
	row = p_row
	kind = str(row["id"])
	name = "Drift_" + kind
	sea = Sea.new(fun.field)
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


## It hurries on and is gone as soon as nobody looks; if somebody does, it goes under after `within_s`.
func leave(within_s: float = INF) -> void:
	leaving = true
	_stays = minf(_stays, within_s)


## All of it is under water.
func hidden() -> bool:
	return _deep >= DEEP_M


func _process(delta: float) -> void:
	_t += delta
	if Races.running(fun.world):
		leave(0.0)  # the sea is the race's
	_stays -= delta
	var far: float = lumi_m()
	var sails: Vector3 = Sea.sailing(fun)
	if _stays <= 0.0 or Sea.in_the_way(fun.lumi.global_position, sails, global_position):
		under = true
	elif under and (far > PASSED_M or not fun.aboard() or (far > HULL_M and sails.length() < 1.0)):
		under = false
	_deep = move_toward(_deep, DEEP_M if under else 0.0, delta * (DIVE_MS if under else RISE_MS))
	look.visible = not hidden()
	var want: float = lerpf(_pace, _hurry, smoothstep(NEAR_FULL_M, NEAR_FULL_M + 70.0, far))
	if far < CLOSE_M and not leaving:
		want *= 0.3
	if sails.length() > Sea.SAILS_MS and far < WAITS_M:
		want = 0.0  # no thing drifts into a boat's line
	elif leaving:
		want = _hurry
	_speed = move_toward(_speed, want * hold, delta * (0.8 if want > 0.0 else 3.0))
	m = minf(m + _speed * delta, length)
	_place(delta)
	if _done(far):
		set_process(false)
		gone.emit()


func _done(far: float) -> bool:
	if leaving and hidden():
		return true
	return (leaving or m >= length) and (far > FAR_M or (far > UNSEEN_M and not seen(60.0, 400.0)))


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
	global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, -_face), sea.top(up))
	var beat: float = _t / float(row["bob_s"])
	var rise: float = sin(beat * TAU) + 0.35 * sin(beat * TAU * 0.62 + 1.0)
	var lean: float = deg_to_rad(float(row["roll_deg"]))
	look.position.y = float(row["bob_m"]) * rise + float(acts.get("lift")) - _deep
	look.rotation = Vector3(0.6 * lean * sin(beat * TAU * 0.8 + 0.7), 0.0, lean * sin(beat * TAU * 0.5 + 2.0))
	if int(beat) != _crest:
		_crest = int(beat)
		if not under:
			acts.call("wave")
