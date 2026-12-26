extends CleanMark
## 90%, Slag Dunes, slip No. 3: a balloon sewn from the mine's tarpaulins, filled at the smelter. It stands high
## over the base on its rope, to be seen from far away, and comes down when Lumi does. He can go up in it: from
## there the furrows of No. 7 are a sandwich, with four bites out of it.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const Ride := preload("res://planet/planets/ochre/marks/marks_late_ride.gd")
const AT := Vector2(-9.0, -25.5) # beside the raked field, so that it lies right below him
const HIGH: float = 30.0
const NEAR_M: float = 60.0
const CLIMB: float = 3.6         # m/s
const FLOOR: float = 0.32        # the basket's floor over the basket's foot
const COLS: Array[String] = ["#b5452f", "#e3cfa4", "#d99a1c", "#2f7f7c", "#e3cfa4", "#7a3b2a"]

var _xf: Transform3D
var _ship: Node3D
var _rope: MeshInstance3D
var _ride: Node3D
var _y: float = HIGH
var _v: float = 0.0
var _t: float = 0.0
var _near: bool = false
var _seen: float = 0.0
var _show: float = 0.0          # it stays up this long the first time, so that he sees it rise


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "mast", on_ground(AT.x, AT.y), Vector2(3.6, 3.0))


func stand() -> void:
	_xf = on_ground(AT.x, AT.y)
	put(P.kit(80, _winch), _xf)
	_ship = put(ship(), _xf) as Node3D
	_rope = put(P.kit(82, func(b: KitMesh.Builder) -> void: b.rod("paint:#c9b183", Vector3.ZERO, Vector3(0, 1, 0), 0.03, 5)), _xf) as MeshInstance3D
	_place()
	use_at(_xf * Transform3D(Basis(), Vector3(0, 0, 0.6)), _words, _board, 3.6)


func play() -> void:
	P.arrive(self, _xf, Vector2(2.2, 2.2))
	_y = 0.4
	_show = 17.0
	P.sound("oc_balloon_burner", "steam", _xf.origin, 0.7, -10.0)


func tend(lumi: Vector3) -> void:
	if not P.swept(self):
		plan()
	_show -= 0.33
	_near = _show <= 0.0 and lumi.distance_to(_xf.origin) < NEAR_M


func _words() -> String:
	return "" if is_instance_valid(_ride) or _y > 1.2 else tr("%s   go up") % Settings.glyph("interact")


func _board() -> void:
	if is_instance_valid(_ride) or _y > 1.2:
		return
	_seen = 0.0
	_ride = Ride.start(self, func(_d: float) -> Transform3D: return _ship.global_transform * Transform3D(Basis(), Vector3(0, FLOOR, 0)),
			func() -> Transform3D: return _xf * P.X(Vector3(0, 0.3, 2.4), Vector3(0, 180, 0)))
	if is_instance_valid(_ride):
		_ride.set("wait_low", func() -> bool: return _y < 1.0)
		P.sound("oc_balloon_burner", "steam", _xf.origin, 0.7, -10.0)


func _process(delta: float) -> void:
	if _ship == null:
		return
	_t += delta
	var up_there: bool = is_instance_valid(_ride)
	var want: float = 0.0 if _near else HIGH
	if up_there:
		want = 0.0 if bool(_ride.get("leaving")) else HIGH
	var go: float = clampf((want - _y) * 0.6, -CLIMB, CLIMB)
	_v = move_toward(_v, go, delta * 1.6)
	_y = clampf(_y + _v * delta, 0.0, HIGH)
	_place()
	if up_there and _y > HIGH - 3.0:
		_seen += delta
		if _seen > 1.5 and not state().has("seen") and chat([
				{"lumi": tr("It is a sandwich. They raked a sandwich.")},
				{"juno": tr("With bites out of it. One, two, three. Four. Lumi, those are not the same mouth.")}]):
			state()["seen"] = true


func _place() -> void:
	var sway: float = smoothstep(0.0, 8.0, _y)
	_ship.global_transform = _xf * Transform3D(Basis(Vector3.UP, 0.16 * sin(_t * 0.11) * sway) * Basis(Vector3.BACK, 0.02 * sin(_t * 0.5) * sway), Vector3(0.9 * sin(_t * 0.23) * sway, _y + 0.03 * sin(_t * 0.9), 0.8 * sin(_t * 0.17) * sway))
	var from: Vector3 = _xf * Vector3(-2.2, 0.75, 0)
	var to: Vector3 = _ship.global_transform * Vector3(-0.6, 0.1, 0)
	_rope.global_transform = KitMesh.look_y(from, to - from) * Transform3D(Basis.from_scale(Vector3(1, maxf(from.distance_to(to), 0.1), 1)), Vector3.ZERO)


# --- How it looks -----------------------------------------------------------------------------------

static func ship() -> Node3D:
	var n := Node3D.new()
	n.add_child(_skin())
	n.add_child(P.kit(81, _basket))
	return n


## The envelope: eighteen gores of tarpaulin, patched, the seams showing. The basket's foot is the origin.
static func _skin() -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 90
	var gores: int = 18
	var n: int = gores * 3
	var prof: Array[Vector2] = [Vector2(0.95, 3.5), Vector2(1.6, 4.5), Vector2(2.9, 6.1), Vector2(4.3, 8.0), Vector2(5.15, 9.9), Vector2(5.35, 11.4), Vector2(5.0, 12.9), Vector2(4.1, 14.2), Vector2(2.7, 15.1), Vector2(1.2, 15.55), Vector2(0.02, 15.65)]
	var rows: Array = []
	for p: Vector2 in prof:
		var row := PackedVector3Array()
		for k: int in n:
			var a: float = TAU * k / n
			var bulge: float = 1.0 if k % 3 == 0 else 1.045
			row.append(Vector3(cos(a) * p.x * bulge, p.y, sin(a) * p.x * bulge))
		rows.append(row)
	var cols: Array[Color] = []
	for k: int in n:
		var c := Color(COLS[floori(k / 3.0) % COLS.size()])
		cols.append(c.darkened(rng.randf_range(0.0, 0.05)))
	return P.skin(rows, cols, true)


static func _basket(b: KitMesh.Builder) -> void:
	# A crate's floor and sides, a rail with a padded edge.
	b.box(P.PLANK_DARK, Vector3(1.9, 0.14, 1.9), P.X(Vector3(0, 0.12, 0)), 0.02)
	for sx: float in [-0.7, 0.7]:
		b.box(P.PLANK_DARK, Vector3(0.18, 0.1, 2.0), P.X(Vector3(sx, 0.03, 0)), 0.02)
	for side: int in 4:
		var t := Transform3D(Basis(Vector3.UP, PI * 0.5 * side), Vector3.ZERO)
		for i: int in 2:
			if side == 0 and i == 1:
				continue  # the way in
			b.box(P.PLANK, Vector3(1.9, 0.24, 0.05), t * P.X(Vector3(0, 0.34 + 0.28 * i, 0.93)), 0.01)
		if side != 0:
			b.rod(P.RED, t * Vector3(-0.95, 0.8, 0.93), t * Vector3(0.95, 0.8, 0.93), 0.06, 8)
		b.box("dark_steel", Vector3(0.1, 0.75, 0.1), t * P.X(Vector3(0.93, 0.44, 0.93)), 0.01)
		for u: float in [-0.93, 0.93]:
			b.rod("dark_steel", t * Vector3(u, 0.8, 0.93), t * Vector3(u * 0.72, 3.6, 0.68), 0.022, 5)
	# The burner, out of one of the smelter's nozzles.
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.0, 2.62, 0), Vector3(0.14, 2.62, 1), Vector3(0.24, 3.05, 1), Vector3(0.19, 3.05, 1), Vector3(0.1, 2.75, 0)]), 14), Transform3D.IDENTITY)
	b.cyl("trim:warm", 0.12, 0.2, P.X(Vector3(0, 2.78, 0)), 0.02, 10)
	for a: float in [0.25, 0.75, 1.25, 1.75]:
		b.rod("dark_steel", Vector3(0, 2.72, 0), Vector3(cos(a * PI) * 1.0, 3.0, sin(a * PI) * 1.0), 0.02, 5)
	for sx: float in [-1.0, 1.0]:
		for i: int in 2:
			b.box(P.PLANK_DARK, Vector3(0.22, 0.3, 0.22), P.X(Vector3(sx * 1.08, 0.5, -0.4 + 0.8 * i)), 0.07)


## The winch that holds it, bolted to a slab of slag concrete.
static func _winch(b: KitMesh.Builder) -> void:
	b.box("concrete", Vector3(1.5, 0.3, 1.7), P.X(Vector3(-2.2, 0.0, 0)), 0.04)
	for sz: float in [-0.55, 0.55]:
		b.box(P.RIG, Vector3(0.7, 0.8, 0.12), P.X(Vector3(-2.2, 0.5, sz)), 0.03)
	b.cyl("dark_steel", 0.14, 1.3, P.X(Vector3(-2.2, 0.68, -0.65), Vector3(90, 0, 0)), 0.02, 12)
	b.cyl("paint:#c9b183", 0.26, 0.9, P.X(Vector3(-2.2, 0.68, -0.45), Vector3(90, 0, 0)), 0.03, 14)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(1.55, 0.0, 0), Vector3(1.55, 0.05, 0), Vector3(1.4, 0.05, 0), Vector3(1.4, 0.0, 0)]), 30), Transform3D.IDENTITY)


static func bench(_what: String) -> Array[Node3D]:
	var n := Node3D.new()
	n.add_child(P.kit(80, _winch))
	var s: Node3D = ship()
	s.position.y = 0.2
	n.add_child(s)
	return [n]
