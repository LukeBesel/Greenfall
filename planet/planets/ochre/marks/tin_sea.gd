extends CleanMark
## 85%, Spring Terraces, slip No. 4, two words long: the sea. Six metres of it, with a beach, a lighthouse made of
## a flask, two chairs and five boats folded from lunch tin lids, one for each of B shift. By now Lumi has seen
## the real one (Ochre past 75% needs Tidewell's pump). E makes a wave.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const AT := Vector2(-6.0, 45.0)
const YAW: float = 3.0
const R: float = 3.1
const Y: float = 0.3             # the water
const NAMES: Array[String] = ["SAM", "MEI", "ANA", "LARS", "PRIYA"]

var _xf: Transform3D
var _boats: Array[Node3D] = []
var _ring: MeshInstance3D
var _t: float = 0.0
var _wave: float = 9.0           # seconds since the last one


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "sea", on_ground(AT.x, AT.y, YAW), Vector2(5.6, 5.2))


func stand() -> void:
	_xf = on_ground(AT.x, AT.y, YAW)
	put(P.kit(70, _shore), _xf)
	put(P.water(R), _xf * Transform3D(Basis(), Vector3(0, Y, 0)))
	var flags: Node3D = put(Node3D.new(), _xf)
	P.words(flags, tr("SEA"), P.X(Vector3(-3.5, 1.33, 2.2), Vector3(0, -20, 0)), 0.3, P.INK, 60.0, 0.86)
	for k: int in NAMES.size():
		var b: Node3D = P.kit(71 + k, _boat.bind(k))
		P.words(b, NAMES[k], P.X(Vector3(0.075, 0.075, 0.02), Vector3(0, 90, 0)), 0.07, P.INK, 12.0)
		_boats.append(put(b, _xf) as Node3D)
	_ring = put(ripple(), _xf * Transform3D(Basis(), Vector3(0, Y + 0.03, 0))) as MeshInstance3D
	_ring.visible = false
	# The rim keeps wheels out; the beach side is open.
	for k: int in 7:
		var a: float = PI + PI * (k + 0.5) / 7.0
		solid(_xf * Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * (R + 0.3)), Vector3(0.6, 0.55, 1.5))
	use_at(_xf * Transform3D(Basis(), Vector3(0, 0, R + 0.7)), tr("%s   make a wave"), _splash, 3.0)
	_float(0.0)


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()


func play() -> void:
	P.arrive(self, _xf, Vector2(4.4, 4.4))
	await get_tree().create_timer(0.6).timeout
	_splash()


func _splash() -> void:
	if _wave < 1.6:
		return
	_wave = 0.0
	P.sound("oc_small_wave", "whoosh", _xf.origin, 0.55, -12.0)


func _process(delta: float) -> void:
	if _boats.is_empty():
		return
	_wave += delta
	_float(delta)
	_ring.visible = _wave < 2.4
	if _ring.visible:
		var k: float = _wave / 2.4
		_ring.scale = Vector3(1, 1, 1) * lerpf(0.15, 1.0, k)
		(_ring.material_override as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - k)


## Five boats on their own slow rounds, never in each other's way.
func _float(delta: float) -> void:
	_t += delta
	for k: int in _boats.size():
		_boats[k].global_transform = _xf * boat_xf(k, _t, _wave)


static func boat_xf(k: int, t: float, wave: float) -> Transform3D:
	var r: float = 0.75 + 0.42 * k
	var a: float = t * (0.16 - 0.018 * k) + k * 2.2
	var here := Vector3(cos(a) * r, Y, sin(a) * r)
	var since: float = wave - r / 2.6  # the wave runs out from the middle
	var toss: float = sin(since * 5.0) * exp(-since * 0.9) if since > 0.0 else 0.0
	here.y += 0.012 * sin(t * 1.7 + k) + 0.14 * toss
	return Transform3D(Basis(Vector3.UP, -a + PI) * Basis(Vector3.RIGHT, 0.05 * sin(t * 1.3 + k * 2.0) + 0.4 * toss) * Basis(Vector3.BACK, 0.06 * sin(t * 1.1 + k)), here)


# --- How it looks -----------------------------------------------------------------------------------

static func ripple() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = R - 0.16
	t.outer_radius = R - 0.04
	t.rings = 40
	t.ring_segments = 4
	mi.mesh = t
	mi.material_override = P.colour_mat(Color(0.85, 0.98, 0.96, 0.5), 0.2)
	(mi.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _shore(b: KitMesh.Builder) -> void:
	b.cyl("concrete", R + 0.15, 0.24, P.X(Vector3(0, 0.0, 0)), 0.02, 36)
	# Rocks round the back, a beach of pale sand towards the yard.
	for k: int in 19:
		var a: float = PI + PI * (k - 0.6) / 17.0
		var s: float = 0.95 + 0.3 * sin(k * 2.3)
		OchreHinterProps._stone(b, Vector3(cos(a), 0, sin(a)) * (R + 0.28) + Vector3(0, 0.1, 0), s * 0.62, k * 67.0, 3 + k % 4)
	b.add("paint:#a98a5e", KitMesh.lathe(PackedVector3Array([Vector3(R + 2.3, -0.1, 0), Vector3(R + 1.4, 0.16, 0), Vector3(R + 0.3, 0.34, 0), Vector3(R - 0.35, 0.27, 0), Vector3(R - 0.35, 0.1, 0)]), 30, 180.0), Transform3D.IDENTITY, 0.5, 0.0)
	# The lighthouse: a flask with a lamp for a lid, on the biggest rock.
	var l := Vector3(1.5, 0.3, -R - 0.05)
	OchreHinterProps._stone(b, l + Vector3(0, -0.2, 0), 1.25, 40.0, 5)
	for i: int in 5:
		b.cyl(P.RED if i % 2 == 0 else P.CREAM, 0.26 - 0.018 * i, 0.26, P.X(l + Vector3(0, 0.22 + 0.26 * i, 0)), 0.01, 16)
	b.cyl("dark_steel", 0.24, 0.05, P.X(l + Vector3(0, 1.52, 0)), 0.01, 16)
	b.cyl("trim:warm", 0.13, 0.24, P.X(l + Vector3(0, 1.57, 0)), 0.02, 12)
	b.add(P.RED, KitMesh.lathe(PackedVector3Array([Vector3(0.22, 1.8, 1), Vector3(0.03, 2.0, 1), Vector3(0, 2.06, 1)]), 14), P.X(l))
	# Two chairs, a parasol, a bucket: somebody could come back any minute.
	for k: int in 2:
		var c: Transform3D = P.X(Vector3(-0.2 + 1.5 * k, 0.24, R + 1.15), Vector3(0, 172 + 14 * k, 0))
		for sx: float in [-0.32, 0.32]:
			b.rod(P.PLANK, c * Vector3(sx, 0, 0.45), c * Vector3(sx, 0.85, -0.5), 0.025, 6)
			b.rod(P.PLANK, c * Vector3(sx, 0, -0.4), c * Vector3(sx, 0.5, 0.42), 0.025, 6)
		for i: int in 6:
			var u: float = i / 5.0
			var y: float = lerpf(0.44, 0.84, u) - 0.2 * sin(u * PI)
			b.box((P.RED if i % 2 == 0 else P.CREAM) if k == 0 else (P.BLUE if i % 2 == 0 else P.CREAM), Vector3(0.62, 0.02, 0.21), c * P.X(Vector3(0, y, lerpf(0.4, -0.48, u)), Vector3(lerpf(-22, 48, u), 0, 0)), 0.0)
	var p := Vector3(2.35, 0.1, R + 0.4)
	b.rod(P.PLANK, p, p + Vector3(0.12, 2.3, 0), 0.03, 7)
	for i: int in 10:
		b.add(P.TEAL if i % 2 == 0 else P.CREAM, KitMesh.lathe(PackedVector3Array([Vector3(1.25, -0.34, 1), Vector3(0.75, -0.1, 0), Vector3(0, 0.02, 0)]), 4, 36.0), P.X(p + Vector3(0.12, 2.3, 0), Vector3(0, 36.0 * i, -6)))
	b.add(P.RIG, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.1, 0, 1), Vector3(0.15, 0.24, 1), Vector3(0.13, 0.24, 1), Vector3(0, 0.2, 0)]), 12), P.X(Vector3(-1.3, 0.24, R + 1.0)))
	# The sign.
	b.box(P.PLANK_DARK, Vector3(0.09, 1.5, 0.09), P.X(Vector3(-3.5, 0.7, 2.12), Vector3(0, -20, 0)), 0.01)
	b.box(P.CREAM, Vector3(0.95, 0.44, 0.05), P.X(Vector3(-3.5, 1.33, 2.17), Vector3(0, -20, 0)), 0.01)


## A boat folded from a tin lid, half a metre long, with its owner's colour for a sail.
static func _boat(b: KitMesh.Builder, k: int) -> void:
	for sx: float in [-1.0, 1.0]:
		b.box(P.TIN, Vector3(0.02, 0.13, 0.36), P.X(Vector3(sx * 0.1, 0.05, 0), Vector3(0, 0, -sx * 24)), 0.0)
		for sz: float in [-1.0, 1.0]:
			b.box(P.TIN, Vector3(0.02, 0.13, 0.2), P.X(Vector3(sx * 0.056, 0.06, sz * 0.25), Vector3(0, -sx * sz * 32, -sx * 20)), 0.0)
	b.box(P.TIN, Vector3(0.15, 0.02, 0.42), P.X(Vector3(0, 0.0, 0)), 0.0)
	b.rod("dark_steel", Vector3(0, 0, 0.03), Vector3(0, 0.46, 0.03), 0.01, 5)
	b.box(P.CREAM, Vector3(0.012, 0.28, 0.26), P.X(Vector3(0, 0.3, -0.11)), 0.0)
	b.box(P.SHIFT[k], Vector3(0.016, 0.1, 0.262), P.X(Vector3(0, 0.32, -0.11)), 0.0)


static func bench(_what: String) -> Array[Node3D]:
	var n := Node3D.new()
	n.add_child(P.kit(70, _shore))
	var w: MeshInstance3D = P.water(R)
	w.position.y = Y
	n.add_child(w)
	P.words(n, "SEA", P.X(Vector3(-3.5, 1.33, 2.2), Vector3(0, -20, 0)), 0.3, P.INK, 60.0, 0.86)
	for k: int in NAMES.size():
		var b: MeshInstance3D = P.kit(71 + k, _boat.bind(k))
		b.transform = boat_xf(k, 3.0, 9.0)
		P.words(b, NAMES[k], P.X(Vector3(0.075, 0.075, 0.02), Vector3(0, 90, 0)), 0.07)
		n.add_child(b)
	return [n]
