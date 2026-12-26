extends CleanMark
## 65%, Bench Cut, slip No. 8: the bench Bench Cut never had. The slip gave no size. Planks and girders, the seat
## well over Lumi's head, a ramp up the side; seen from the road long before the base. A bench of the usual size
## stands beside it, in case.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const AT := Vector2(27.0, 43.0)
const YAW: float = -2.58         # who sits on it looks back over the yard at the benches of the pit
const SEAT_Y: float = 3.0
const HALF_W: float = 5.2
const DEEP: float = 3.4
const RAMP_L: float = 8.4        # along the ground

var _xf: Transform3D
var _sat: float = 0.0
var _last: Node3D


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "bench", on_ground(AT.x, AT.y, YAW) * Transform3D(Basis(), Vector3(2.8, 0, 0)), Vector2(11.3, 3.6))


func stand() -> void:
	_xf = on_ground(AT.x, AT.y, YAW)
	put(P.kit(30, _big), _xf)
	_last = put(P.kit(32, _front), _xf * _slot())
	_last.visible = not P.Early.fresh(self)
	put(P.kit(31, _small), _xf * _beside())
	var tag: Node3D = put(Node3D.new(), _xf * _beside())
	P.words(tag, tr("P. NAIR"), P.X(Vector3(0, 0.79, 0.0), Vector3(-8, 0, 0)), 0.09, P.INK, 20.0, 0.74)
	P.words(tag, tr("ALSO NOT ME"), P.X(Vector3(0, 0.66, 0.02), Vector3(-8, 0, 0)), 0.09, P.INK, 20.0, 0.74)
	solid(_xf * Transform3D(Basis(), Vector3(0, SEAT_Y - 0.3, 0)), Vector3(HALF_W * 2.0, 0.3, DEEP))
	solid(_xf * Transform3D(Basis(), Vector3(0, SEAT_Y, -DEEP * 0.5 - 0.1)), Vector3(HALF_W * 2.0, 3.6, 0.4))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			solid(_xf * Transform3D(Basis(), Vector3(sx * 4.3, 0, sz * 1.35)), Vector3(0.6, SEAT_Y - 0.3, 0.6))
	var steep: float = atan2(SEAT_Y, RAMP_L)
	solid(_xf * Transform3D(Basis(Vector3.BACK, -steep), Vector3(HALF_W + RAMP_L * 0.5, SEAT_Y * 0.5, 0.3)) * Transform3D(Basis(), Vector3(0, -0.3, 0)), Vector3(sqrt(SEAT_Y * SEAT_Y + RAMP_L * RAMP_L), 0.3, 1.9))
	solid(_xf * _beside(), Vector3(1.5, 0.45, 0.5))


static func _beside() -> Transform3D:
	return P.X(Vector3(-7.4, 0, 1.0), Vector3(0, 14, 0))


## One plank was still missing: it comes down on the seat.
func play() -> void:
	_last.visible = false
	P.arrive(self, _xf, Vector2(5.0, 2.4))
	if not bool(get_meta("waited", false)):
		await get_tree().create_timer(0.45).timeout
	var rest: Vector3 = (_xf * _slot()).origin
	_last.visible = true
	if not Settings.reduced_motion:
		_last.global_position = rest + _xf.basis.y * 5.0
		var tw := create_tween()
		tw.tween_property(_last, "global_position", rest, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		await tw.finished
		Vfx.burst("dust", rest, Color(0.8, 0.6, 0.4), 1.2)
	P.sound("oc_plank", "thud", rest, 0.7, -3.0)


## He has climbed up and stays a while.
func tend(lumi: Vector3) -> void:
	if not P.swept(self):
		plan()
	if not _last.visible and not P.Early.fresh(self) and marks.playing_id != id:
		_last.visible = true
	var p: Vector3 = _xf.affine_inverse() * lumi
	var up_here: bool = absf(p.x) < HALF_W and absf(p.z) < DEEP * 0.6 and p.y > SEAT_Y - 0.4
	_sat = _sat + 0.3 if up_here else 0.0
	if _sat > 3.0 and not state().has("sat") and chat([
			{"lumi": tr("Good bench. Room for the whole shift.")},
			{"juno": tr("From here the whole pit fits in one look. I think that is what the bench was for.")}]):
		state()["sat"] = true


# --- How it looks -----------------------------------------------------------------------------------

static func _slot() -> Transform3D:
	return P.X(Vector3(0, SEAT_Y - 0.13, 1.42))


static func _front(b: KitMesh.Builder) -> void:
	b.box(P.PLANK, Vector3(HALF_W * 2.0, 0.24, 0.6), Transform3D.IDENTITY, 0.03)


static func _big(b: KitMesh.Builder) -> void:
	for i: int in range(1, 5):
		b.box(P.PLANK, Vector3(HALF_W * 2.0, 0.24, 0.6), P.X(Vector3(0.08 * (i % 2), SEAT_Y - 0.13, 1.42 - 0.69 * i)), 0.03)
	var lean := Vector3(-10, 0, 0)
	for i: int in 4:
		b.box(P.PLANK, Vector3(HALF_W * 2.0, 0.66, 0.22), P.X(Vector3(-0.08 * (i % 2), SEAT_Y + 0.95 + 0.76 * i, -1.62 - 0.134 * i), lean), 0.03)
	# Its ironwork: girders, as a garden bench has them in cast iron.
	for sx: float in [-4.3, 0.0, 4.3]:
		for sz: float in [-1.35, 1.35]:
			b.box(P.TEAL, Vector3(0.44, SEAT_Y - 0.4, 0.14), P.X(Vector3(sx, SEAT_Y * 0.5 - 0.1, sz - 0.18)), 0.02)
			b.box(P.TEAL, Vector3(0.44, SEAT_Y - 0.4, 0.14), P.X(Vector3(sx, SEAT_Y * 0.5 - 0.1, sz + 0.18)), 0.02)
			b.box(P.TEAL, Vector3(0.12, SEAT_Y - 0.4, 0.3), P.X(Vector3(sx, SEAT_Y * 0.5 - 0.1, sz)), 0.0)
			b.box("concrete", Vector3(1.0, 0.5, 1.0), P.X(Vector3(sx, -0.1, sz)), 0.05)
		b.box(P.TEAL, Vector3(0.44, 0.3, DEEP), P.X(Vector3(sx, SEAT_Y - 0.4, 0)), 0.03)
		b.box(P.TEAL, Vector3(0.34, 3.7, 0.2), P.X(Vector3(sx, SEAT_Y + 1.6, -1.88), lean), 0.03)
	for sx: float in [-4.9, 4.9]:
		if sx > 0.0:
			continue  # the ramp comes up here
		b.box(P.TEAL, Vector3(0.3, 1.25, 0.3), P.X(Vector3(sx, SEAT_Y + 0.6, 1.2)), 0.03)
		b.box(P.TEAL, Vector3(0.4, 0.2, 3.0), P.X(Vector3(sx, SEAT_Y + 1.28, -0.1)), 0.06)
	# The ramp, with cleats, on trestles.
	var steep: float = rad_to_deg(atan2(SEAT_Y, RAMP_L))
	var run: float = sqrt(SEAT_Y * SEAT_Y + RAMP_L * RAMP_L)
	var r: Transform3D = P.X(Vector3(HALF_W + RAMP_L * 0.5, SEAT_Y * 0.5 - 0.06, 0.3), Vector3(0, 0, -steep))
	for sz: float in [-0.64, 0.0, 0.64]:
		b.box(P.PLANK, Vector3(run + 0.1, 0.12, 0.6), r * P.X(Vector3(0, 0, sz)), 0.02)
	for k: int in 13:
		b.box(P.PLANK_DARK, Vector3(0.1, 0.05, 1.8), r * P.X(Vector3(-run * 0.5 + 0.5 + 0.65 * k, 0.08, 0)), 0.01)
	for k: int in 2:
		var x: float = HALF_W + 2.4 + 2.8 * k
		var h: float = SEAT_Y * (1.0 - (x - HALF_W) / RAMP_L) - 0.15
		for sz: float in [-0.55, 1.15]:
			b.box(P.PLANK_DARK, Vector3(0.18, h + 0.3, 0.18), P.X(Vector3(x, h * 0.5 - 0.15, sz)), 0.02)
	b.decal("num_05", Vector2(0.8, 0.8), P.X(Vector3(-4.3, 1.5, 1.61)))


static func _small(b: KitMesh.Builder) -> void:
	for i: int in 3:
		b.box(P.PLANK, Vector3(1.5, 0.04, 0.13), P.X(Vector3(0, 0.44, 0.17 - 0.16 * i)), 0.008)
	for i: int in 2:
		b.box(P.PLANK, Vector3(1.5, 0.14, 0.035), P.X(Vector3(0, 0.62 + 0.17 * i, -0.22 - 0.02 * i), Vector3(-8, 0, 0)), 0.008)
	for sx: float in [-0.6, 0.6]:
		b.box(P.TEAL, Vector3(0.06, 0.44, 0.06), P.X(Vector3(sx, 0.21, 0.17)), 0.01)
		b.box(P.TEAL, Vector3(0.06, 0.9, 0.06), P.X(Vector3(sx, 0.43, -0.24), Vector3(-6, 0, 0)), 0.01)
		b.box(P.TEAL, Vector3(0.06, 0.06, 0.45), P.X(Vector3(sx, 0.4, -0.02)), 0.01)
	b.box(P.CREAM, Vector3(0.8, 0.27, 0.02), P.X(Vector3(0, 0.72, -0.02), Vector3(-8, 0, 0)), 0.005)


static func bench(_what: String) -> Array[Node3D]:
	var n := Node3D.new()
	n.add_child(P.kit(30, _big))
	var front := P.kit(32, _front)
	front.transform = _slot()
	n.add_child(front)
	var s: MeshInstance3D = P.kit(31, _small)
	s.transform = _beside()
	n.add_child(s)
	return [n]
