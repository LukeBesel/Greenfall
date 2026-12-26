extends CleanMark
## 55%, Truck Stop OH-7, slip No. 10: a swing made of one of OH-7's old tyres. Lumi can ride it: it finds its own
## swing and never gets faster than a rocking chair. The first of the four who say it was not them.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const Ride := preload("res://planet/planets/ochre/marks/marks_late_ride.gd")
const AT := Vector2(-7.0, 41.0)
const YAW: float = 2.9
const BAR_Y: float = 7.6
const ROPE: float = 5.0          # from the bar to the tyre's middle
const TYRE_R: float = 1.7
const SEAT := Vector3(0, -ROPE - 0.95, 0)  # inside, on the tyre's lower rim
const MOST: float = 0.44         # radians
const IDLE: float = 0.045

var _xf: Transform3D
var _arm: Node3D
var _ride: Node3D
var _t: float = 0.0
var _amp: float = IDLE


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "swing", on_ground(AT.x, AT.y, YAW), Vector2(5.0, 6.0))


func stand() -> void:
	_xf = on_ground(AT.x, AT.y, YAW)
	put(P.kit(10, _frame), _xf)
	_arm = put(Node3D.new(), _xf * Transform3D(Basis(), Vector3(0, BAR_Y, 0))) as Node3D
	_arm.add_child(P.kit(11, _tyre))
	P.words(_arm, tr("NOT ME. MEI"), P.X(Vector3(0, -ROPE - 1.32, 0.485)), 0.17, P.INK, 40.0, 1.20)
	for sx: float in [-3.6, 3.6]:
		for sz: float in [-2.4, 2.4]:
			solid(_xf * Transform3D(Basis(), Vector3(sx, 0, sz)), Vector3(0.7, 2.6, 0.7))
	use_at(_xf, _words, _sit, 3.4)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


func play() -> void:
	P.arrive(self, _xf, Vector2(3.6, 2.4))
	_amp = 0.3
	P.sound("oc_swing_creak", "groan", _arm.global_position, 1.5, -18.0)


func _words() -> String:
	return "" if is_instance_valid(_ride) else tr("%s   get on the swing") % Settings.glyph("interact")


func _sit() -> void:
	if is_instance_valid(_ride):
		return
	_ride = Ride.start(self, _seat, func() -> Transform3D: return _xf * P.X(Vector3(2.4, 0.3, 0.4), Vector3(0, -90, 0)))


func _seat(_delta: float) -> Transform3D:
	return _arm.global_transform * P.X(SEAT, Vector3(0, 180, 0))


func _process(delta: float) -> void:
	if _arm == null:
		return
	var on: bool = is_instance_valid(_ride)
	_amp = move_toward(_amp, MOST if on else IDLE, delta * (0.055 if on else 0.05))
	var before: float = sin(_t)
	_t += delta * 1.35  # a rope of five metres
	if on and before * sin(_t) < 0.0 and _amp > 0.2:
		P.sound("oc_swing_creak", "groan", _arm.global_position, 1.5 + 0.1 * signf(cos(_t)), -24.0)
	_arm.global_transform = _xf * P.X(Vector3(0, BAR_Y, 0), Vector3(rad_to_deg(sin(_t) * _amp), 0, 0))


# --- How it looks -----------------------------------------------------------------------------------

## Two A-frames of drill pipe and a bar of the same.
static func _frame(b: KitMesh.Builder) -> void:
	for sx: float in [-1.0, 1.0]:
		var top := Vector3(sx * 3.1, BAR_Y, 0)
		for sz: float in [-1.0, 1.0]:
			var f := Vector3(sx * 3.6, 0, sz * 2.4)
			b.rod(P.RIG, f - Vector3(0, 0.5, 0), top + Vector3(0, 0.15, 0), 0.16, 12)
			b.cyl("concrete", 0.55, 0.5, P.X(f + Vector3(0, -0.28, 0)), 0.05, 14)
			b.rod("dark_steel", f.lerp(top, 0.34), f.lerp(top, 0.4), 0.185, 12)
		b.rod("dark_steel", Vector3(sx * 3.44, BAR_Y * 0.32, -1.62), Vector3(sx * 3.44, BAR_Y * 0.32, 1.62), 0.07, 8)
		b.box("dark_steel", Vector3(0.42, 0.5, 0.5), P.X(top), 0.05)
	b.rod(P.RIG, Vector3(-3.5, BAR_Y, 0), Vector3(3.5, BAR_Y, 0), 0.17, 14)
	for sx: float in [-0.95, 0.95]:
		b.cyl("dark_steel", 0.24, 0.22, P.X(Vector3(sx - 0.11, BAR_Y, 0), Vector3(0, 0, -90)), 0.03, 14)
	# A bunch of flags left from some shift's last day.
	var cols: Array[String] = P.SHIFT
	for k: int in 9:
		var x: float = -2.6 + 0.65 * k
		if absf(absf(x) - 0.95) < 0.3:
			continue
		b.box(cols[k % 5], Vector3(0.3, 0.42, 0.015), P.X(Vector3(x, BAR_Y - 0.36, 0.0), Vector3(0, 8 - 4 * (k % 4), 0)), 0.0)


## The tyre on its two ropes, from the bar down.
static func _tyre(b: KitMesh.Builder) -> void:
	var c := Vector3(0, -ROPE, 0)
	var lie: Transform3D = P.X(c, Vector3(90, 0, 0))
	var prof := PackedVector3Array()
	for p: Vector2 in [Vector2(1.02, -0.3), Vector2(1.1, -0.42), Vector2(1.42, -0.46), Vector2(1.64, -0.38), Vector2(TYRE_R, -0.2), Vector2(TYRE_R, 0.2), Vector2(1.64, 0.38), Vector2(1.42, 0.46), Vector2(1.1, 0.42), Vector2(1.02, 0.3), Vector2(1.3, 0.22), Vector2(1.36, 0.0), Vector2(1.3, -0.22), Vector2(1.02, -0.3)]:
		prof.append(Vector3(p.x, p.y, 0))
	b.add("rubber", KitMesh.lathe(prof, 40), lie)
	for k: int in 36:
		var a: float = TAU * k / 36.0
		for s: float in [-1.0, 1.0]:
			b.box("rubber", Vector3(0.1, 0.3, 0.12), lie * Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, s * 0.5), Vector3.ZERO) * P.X(Vector3(TYRE_R + 0.01, s * 0.2, 0)), 0.01)
	b.box(P.PLANK, Vector3(1.5, 0.07, 0.62), P.X(c + Vector3(0, -1.02, 0)), 0.02)
	b.box(P.CREAM, Vector3(1.3, 0.27, 0.02), P.X(c + Vector3(0, -1.29, 0.465)), 0.01)
	for sx: float in [-0.95, 0.95]:
		var hold := Vector3(sx, -ROPE + 1.36, 0)
		b.rod("paint:#c9b183", Vector3(sx, 0.1, 0), hold, 0.055, 8)
		b.tube("paint:#c9b183", PackedVector3Array([hold + Vector3(0, 0.1, 0.1), hold + Vector3(0, -0.1, 0.5), hold + Vector3(0, -0.5, 0.42), hold + Vector3(0, -0.5, -0.42), hold + Vector3(0, -0.1, -0.5), hold + Vector3(0, 0.1, -0.1)]), 0.05, 6, 0.1)


static func bench(_what: String) -> Array[Node3D]:
	var n := Node3D.new()
	n.add_child(P.kit(10, _frame))
	var a := Node3D.new()
	a.position.y = BAR_Y
	a.rotation.x = 0.25
	a.add_child(P.kit(11, _tyre))
	P.words(a, "NOT ME. MEI", P.X(Vector3(0, -ROPE - 1.32, 0.485)), 0.17, P.INK, 60.0, 1.20)
	n.add_child(a)
	return [n]
