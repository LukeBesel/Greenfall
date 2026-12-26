extends CleanMark
## 100%, Spring Terraces, slip No. 1, the first one ever put in the box: one table for all five of B shift, and no
## bell. It stands after the film in which the spring runs (story/finish/ochre_finish.gd): a thread of that water
## goes past its foot and keeps the bottles cool. Five places, a low sixth one, and a hook for a lantern.

const P := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const Ride := preload("res://planet/planets/ochre/marks/marks_late_ride.gd")
const AT := Vector2(34.0, 33.0)
const YAW: float = -2.36
const NAMES: Array[String] = ["SAM", "MEI", "ANA", "LARS", "PRIYA"]
const LOW := Vector3(3.55, 0.36, 0.0)  # Lumi's place at the table's end

var _xf: Transform3D
var _lamps: Node3D
var _ride: Node3D
var _sat: float = 0.0
var _glow: OmniLight3D


func stand_point() -> Variant:
	return site_xf() * Vector3(AT.x, 0, AT.y)


func plan() -> void:
	P.clear_ground(self, "table", on_ground(AT.x, AT.y, YAW), Vector2(6.2, 5.0))


func stand() -> void:
	_xf = on_ground(AT.x, AT.y, YAW)
	put(P.kit(95, _table), _xf)
	put(sail(), _xf)
	put(P.water(0.0, Vector2(12.2, 0.72)), _xf * Transform3D(Basis(), Vector3(0, 0.1, -2.9)))
	_lamps = put(P.lit(96, _lights), _xf) as Node3D
	places(put(Node3D.new(), _xf))
	_glow = OmniLight3D.new()
	_glow.light_color = OchreLampLine.WARM
	_glow.omni_range = 8.0
	_glow.light_energy = 0.0
	put(_glow, _xf * Transform3D(Basis(), Vector3(0, 2.5, 0)))
	solid(_xf, Vector3(5.6, 0.85, 1.1))
	for sx: float in [-4.0, 4.0]:
		for sz: float in [-2.0, 2.2]:
			solid(_xf * Transform3D(Basis(), Vector3(sx, 0, sz)), Vector3(0.3, 3.0, 0.3))
	use_at(_xf * Transform3D(Basis(), Vector3(LOW.x + 0.9, 0, 0)), _words, _sit, 2.4)
	_lamps.visible = not P.Early.fresh(self)
	tend(Vector3.ZERO)


## The little lantern comes on after the table has settled.
func play() -> void:
	_lamps.visible = false
	_glow.visible = false
	P.arrive(self, _xf, Vector2(4.0, 2.4))
	if not Settings.reduced_motion:
		await get_tree().create_timer(0.8).timeout
	_lamps.visible = true
	P.sound("oc_table_lamps", "chime", _lamps.global_position, 0.8, -8.0)
	_light()


func tend(_lumi: Vector3) -> void:
	if not P.swept(self):
		plan()
	if not _lamps.visible and not P.Early.fresh(self) and marks.playing_id != id:
		_lamps.visible = true
	_light()


func _light() -> void:
	var sky := world.get("sky_director") as SkyDirector
	var day: float = clampf(sky.daylight, 0.0, 1.0) if sky != null else 1.0
	var level: float = 1.5 * (1.0 - day) if _lamps.visible else 0.0
	_glow.light_energy = lerpf(_glow.light_energy, level, 0.2)
	_glow.visible = _lamps.visible and _glow.light_energy > 0.03


func _words() -> String:
	return "" if is_instance_valid(_ride) else tr("%s   sit down") % Settings.glyph("interact")


func _sit() -> void:
	if is_instance_valid(_ride):
		return
	_sat = 0.0
	_ride = Ride.start(self, func(d: float) -> Transform3D:
		_sat += d
		if _sat > 3.0 and not state().has("sat") and chat([
				{"lumi": tr("Nobody rings. We can stay as long as we like.")},
				{"juno": tr("There is one sandwich wrapped in blue, Lumi. It says: whoever turns up.")}]):
			state()["sat"] = true
		return _xf * P.X(LOW, Vector3(0, 90, 0)))
	if is_instance_valid(_ride):
		P.sound("oc_sit", "thud", _xf * LOW, 1.4, -14.0)


# --- How it looks: the table runs along X, the water behind it on -Z ---------------------------------

## Where each of the five sits: two in front, three behind.
static func _place(k: int) -> Transform3D:
	var front: bool = k < 2
	var x: float = [-1.25, 1.25, -1.95, 0.0, 1.95][k]
	return Transform3D(Basis(Vector3.UP, 0.0 if front else PI), Vector3(x, 0.0, 0.0))


static func places(on: Node3D) -> void:
	for k: int in 5:
		P.words(on, NAMES[k], _place(k) * P.X(Vector3(0, 0.79, 0.545)), 0.09, Color(0.95, 0.9, 0.76), 25.0, 0.71)
	P.words(on, TranslationServer.translate("WHOEVER TURNS UP"), P.X(Vector3(2.93, 0.72, 0), Vector3(0, 90, 0)), 0.075, Color(0.95, 0.9, 0.76), 25.0, 1.02)


static func _table(b: KitMesh.Builder) -> void:
	for i: int in 5:
		b.box(P.PLANK if i % 2 == 0 else "wood:#96703f", Vector3(5.8, 0.09, 0.208), P.X(Vector3(0.03 * (i % 2), 0.82, -0.42 + 0.21 * i)), 0.012)
	b.box(P.TEAL, Vector3(5.7, 0.13, 0.05), P.X(Vector3(0, 0.79, 0.51)), 0.01)
	b.box(P.TEAL, Vector3(5.7, 0.13, 0.05), P.X(Vector3(0, 0.79, -0.51)), 0.01)
	b.box(P.TEAL, Vector3(0.05, 0.13, 1.0), P.X(Vector3(2.89, 0.72, 0)), 0.01)
	for sx: float in [-2.2, 2.2]:
		for sz: float in [-1.0, 1.0]:
			b.rod(P.PLANK_DARK, Vector3(sx, 0, sz * 0.5), Vector3(sx, 0.78, -sz * 0.28), 0.06, 6)
	for sz: float in [-1.05, 1.05]:
		b.box(P.PLANK, Vector3(5.4, 0.07, 0.36), P.X(Vector3(0, 0.46, sz)), 0.015)
		for sx: float in [-2.2, 0.0, 2.2]:
			b.box(P.PLANK_DARK, Vector3(0.1, 0.44, 0.3), P.X(Vector3(sx, 0.22, sz)), 0.012)
	# A place each: a plate, a mug in his or her colour, a wrapped sandwich.
	for k: int in 5:
		var t: Transform3D = _place(k) * P.X(Vector3(0, 0.865, 0.27))
		b.add(P.CREAM, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.12, 0, 0), Vector3(0.17, 0.025, 1), Vector3(0.12, 0.012, 0), Vector3(0, 0.01, 0)]), 16), t)
		b.box("paint:#e8dcc0", Vector3(0.17, 0.07, 0.12), t * P.X(Vector3(0, 0.05, 0), Vector3(0, 12 - 7 * k, 0)), 0.012)
		b.box(P.SHIFT[k], Vector3(0.03, 0.074, 0.124), t * P.X(Vector3(0, 0.05, 0), Vector3(0, 12 - 7 * k, 0)), 0.0)
		P.mug(b, t * P.X(Vector3(0.26, 0, -0.06)), P.SHIFT[k])
	# The low place: a step from an ore cart, a sandwich in blue, a hook over it for a lantern.
	b.box(P.RIG, Vector3(1.0, 0.3, 1.0), P.X(Vector3(LOW.x, 0.15, 0)), 0.05)
	b.box(P.RED, Vector3(0.86, 0.07, 0.86), P.X(Vector3(LOW.x, 0.32, 0)), 0.03)
	b.box("paint:#6fa3c4", Vector3(0.12, 0.07, 0.17), P.X(Vector3(2.6, 0.9, 0), Vector3(0, 6, 0)), 0.012)
	b.tube("dark_steel", PackedVector3Array([Vector3(3.0, 0.0, -0.95), Vector3(3.0, 2.0, -0.95), Vector3(3.1, 2.15, -0.6), Vector3(3.1, 2.05, -0.5), Vector3(3.1, 1.95, -0.58)]), 0.025, 6, 0.06)
	# In the middle: the shift's bell, upside down, with flowers in it.
	b.add("paint:#d8a83c", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0.0, 0), Vector3(0.1, 0.04, 0), Vector3(0.125, 0.12, 0), Vector3(0.14, 0.22, 0), Vector3(0.23, 0.31, 0), Vector3(0.23, 0.34, 0), Vector3(0.18, 0.34, 0), Vector3(0, 0.27, 0)]), 18), P.X(Vector3(0.62, 0.865, 0)))
	KitProps.bush(b, P.X(Vector3(0.62, 1.12, 0)), 0.2)
	for i: int in 7:
		var a: float = i * 2.4
		b.add(["paint:#ff7a48", "paint:#fff0c8", "paint:#ffc23c"][i % 3], KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.075, 0.035, 0), Vector3(0, 0.05, 0)]), 7), P.X(Vector3(0.62 + cos(a) * 0.12, 1.32 + 0.04 * (i % 3), sin(a) * 0.12), Vector3(20 * sin(a), 0, -20 * cos(a))))
	# Four posts for the sail.
	for p: Vector3 in _corners():
		b.rod("paint:pole", Vector3(p.x, -0.3, p.z), p + Vector3(0, 0.1, 0), 0.07, 10)
		b.cyl("concrete", 0.28, 0.24, P.X(Vector3(p.x, -0.1, p.z)), 0.03, 12)
	# The spring's thread: a stone channel, bottles cooling in it.
	for sz: float in [-3.36, -2.44]:
		for i: int in 14:
			b.box("paint:#c2ab88", Vector3(0.84, 0.26 + 0.03 * (i % 3), 0.22), P.X(Vector3(-5.7 + 0.88 * i, 0.06, sz), Vector3(0, 2.0 - 1.3 * (i % 4), 0)), 0.04)
	b.box("concrete", Vector3(12.2, 0.1, 0.8), P.X(Vector3(0, -0.03, -2.9)), 0.0)
	for i: int in 5:
		var q: Transform3D = P.X(Vector3(-1.0 + 0.24 * i, -0.02, -2.78 - 0.07 * (i % 2)), Vector3(6 * (i % 2), 0, -8 + 4 * i))
		b.add(["paint:#3f6b4a", "paint:#8a5a2a"][i % 2], KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.06, 0, 0), Vector3(0.06, 0.24, 0), Vector3(0.025, 0.33, 0), Vector3(0.025, 0.42, 1), Vector3(0, 0.42, 0)]), 10), q)


static func _corners() -> Array[Vector3]:
	return [Vector3(-4.0, 3.1, -2.0), Vector3(4.0, 3.6, -2.0), Vector3(4.0, 3.0, 2.2), Vector3(-4.0, 3.5, 2.2)]


## Shade: a sail between the posts, hung a little slack.
static func sail() -> MeshInstance3D:
	var c: Array[Vector3] = _corners()
	var rows: Array = []
	for j: int in 9:
		var row := PackedVector3Array()
		for i: int in 13:
			var u: float = i / 12.0
			var v: float = j / 8.0
			var p: Vector3 = c[0].lerp(c[1], u).lerp(c[3].lerp(c[2], u), v)
			var into: float = 0.09 * (sin(u * PI) * absf(v - 0.5) * 2.0)  # its edges are cut hollow
			p.z = lerpf(p.z, 0.1, into)
			p.x = lerpf(p.x, 0.0, 0.07 * sin(v * PI) * absf(u - 0.5) * 2.0)
			p.y -= 0.42 * sin(u * PI) * sin(v * PI)
			row.append(p)
		rows.append(row)
	var cols: Array[Color] = [Color("#e3cfa4"), Color("#e3cfa4"), Color("#c9703f")]
	return P.skin(rows, cols)


## Twelve small lamps on two wires under the sail.
static func _lights(b: KitMesh.Builder) -> void:
	for w: int in 2:
		var a: Vector3 = _corners()[0 if w == 0 else 3] + Vector3(0, -0.1, 0)
		var c: Vector3 = _corners()[2 if w == 0 else 1] + Vector3(0, -0.1, 0)
		var pts := PackedVector3Array()
		for i: int in 13:
			var u: float = i / 12.0
			pts.append(a.lerp(c, u) - Vector3(0, 0.85 * sin(u * PI), 0))
		b.tube("rubber", pts, 0.012, 4)
		for i: int in range(1, 12, 2):
			b.cyl("dark_steel", 0.03, 0.06, P.X(pts[i] - Vector3(0, 0.07, 0)), 0.0, 6)
			b.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.2, 0), Vector3(0.05, -0.16, 0), Vector3(0.055, -0.11, 0), Vector3(0.025, -0.06, 0), Vector3(0, -0.06, 0)]), 8), P.X(pts[i]))


static func bench(_what: String) -> Array[Node3D]:
	var n := Node3D.new()
	n.add_child(P.kit(95, _table))
	n.add_child(sail())
	n.add_child(P.lit(96, _lights))
	var w: MeshInstance3D = P.water(0.0, Vector2(12.2, 0.72))
	w.position = Vector3(0, 0.1, -2.9)
	n.add_child(w)
	places(n)
	return [n]
