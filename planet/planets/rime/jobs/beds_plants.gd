extends RefCounted
## The five plants of the keeper's beds (beds.gd), as seedlings (in a pot or not) and grown. Each is one mesh
## with one material. Order: cress, strawberries, sunflower, beans, pine.

const SHADER := preload("res://planet/planets/rime/jobs/beds_plant.gdshader")
const TALL: Array[float] = [0.3, 0.34, 0.6, 0.75, 0.55]
const POT := Color("#b5623f")
const POT_DARK := Color("#8c4a30")
const EARTH := Color("#3b2a20")
const WOOD := Color("#b08a5a")

static var _made: Dictionary = {}

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var idx := PackedInt32Array()
var rng := RandomNumberGenerator.new()


## what: "pot" (in the coat or carried), "seedling" (planted), "grown".
static func instance(k: int, what: String) -> MeshInstance3D:
	var key: String = "%d_%s" % [k, what]
	if not _made.has(key):
		var p := new()
		p.rng.seed = 40 + k * 7
		var at := Vector3.ZERO
		if what == "pot":
			p.pot()
			at.y = 0.2
		if what == "grown":
			p.call("_grown_" + ["cress", "berries", "sun", "beans", "pine"][k])
		else:
			p.call("_young_" + ["cress", "berries", "sun", "beans", "pine"][k], at)
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("tall", TALL[k] + at.y if what != "grown" else 2.0)
		_made[key] = [p.mesh(), m]
	var mi := MeshInstance3D.new()
	mi.mesh = _made[key][0]
	mi.material_override = _made[key][1]
	mi.visibility_range_end = 140.0
	return mi


func mesh() -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


# --- Parts -----------------------------------------------------------------------------------------------

func _put(at: Vector3, nrm: Vector3, col: Color, bend: float) -> int:
	v.append(at)
	n.append(nrm.normalized())
	c.append(Color(col.r, col.g, col.b, bend))
	return v.size() - 1


func _tri(i: int, j: int, k: int) -> void:
	KitMesh._emit_tri(idx, i, j, k, v[i], v[j], v[k], n[i] + n[j] + n[k])


## A round body: profile [[radius, y], ..] turned about the axis at `at`.
func _turned(at: Vector3, profile: Array, col: Color, bend: float, sides: int = 12, turn := Basis()) -> void:
	var from: int = v.size()
	for r: int in profile.size():
		var a: Array = profile[maxi(r - 1, 0)]
		var b: Array = profile[mini(r + 1, profile.size() - 1)]
		var slope := Vector2(float(b[1]) - float(a[1]), float(a[0]) - float(b[0]))
		for s: int in sides + 1:
			var ang: float = TAU * s / sides
			var out := Vector3(cos(ang), 0, sin(ang))
			_put(at + turn * (out * float(profile[r][0]) + Vector3.UP * float(profile[r][1])), turn * (out * slope.x + Vector3.UP * slope.y + Vector3.UP * 0.001), col, bend)
	for r: int in profile.size() - 1:
		for s: int in sides:
			var q: int = from + r * (sides + 1) + s
			_tri(q, q + 1, q + sides + 2)
			_tri(q, q + sides + 2, q + sides + 1)


func _ball(at: Vector3, rad: Vector3, col: Color, bend: float = 1.0, turn := Basis()) -> void:
	var from: int = v.size()
	for r: int in 6:
		var lat: float = PI * r / 5.0
		for s: int in 9:
			var d := Vector3(sin(lat) * cos(TAU * s / 8.0), cos(lat), sin(lat) * sin(TAU * s / 8.0))
			_put(at + turn * (d * rad), turn * (d / rad), col, bend)
	for r: int in 5:
		for s: int in 8:
			var q: int = from + r * 9 + s
			_tri(q, q + 1, q + 10)
			_tri(q, q + 10, q + 9)


func _stem(pts: Array, r0: float, r1: float, col: Color, bend: float = 1.0, sides: int = 5) -> void:
	var from: int = v.size()
	for p: int in pts.size():
		var along: Vector3 = ((pts[mini(p + 1, pts.size() - 1)] as Vector3) - (pts[maxi(p - 1, 0)] as Vector3)).normalized()
		var x: Vector3 = along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
		var z: Vector3 = x.cross(along)
		var r: float = lerpf(r0, r1, float(p) / (pts.size() - 1))
		for s: int in sides + 1:
			var d: Vector3 = x * cos(TAU * s / sides) + z * sin(TAU * s / sides)
			_put((pts[p] as Vector3) + d * r, d, col, bend)
	for p: int in pts.size() - 1:
		for s: int in sides:
			var q: int = from + p * (sides + 1) + s
			_tri(q, q + 1, q + sides + 2)
			_tri(q, q + sides + 2, q + sides + 1)


## A folded leaf from `at` along `dir`, bowing down toward its tip. wide: half its width at the widest.
func _leaf(at: Vector3, dir: Vector3, ln: float, wide: float, col: Color, bow: float = 0.35, belly: float = 0.45, rows: int = 4) -> void:
	var ahead: Vector3 = dir.normalized()
	var side: Vector3 = ahead.cross(Vector3.UP if absf(ahead.y) < 0.95 else Vector3.RIGHT).normalized()
	var top: Vector3 = side.cross(ahead).normalized()
	var from: int = v.size()
	for r: int in rows + 1:
		var t: float = float(r) / rows
		var w: float = wide * pow(sin(PI * pow(clampf(t * 0.96 + 0.02, 0.0, 1.0), log(0.5) / log(belly))), 0.8)
		var mid: Vector3 = at + ahead * ln * t - top * bow * ln * t * t
		for s: int in 3:
			var o: float = s - 1.0
			_put(mid + side * o * w + top * absf(o) * w * 0.3, top - side * o * 0.35 + ahead * bow * t, col.darkened(0.22 if s == 1 else 0.0).lightened(0.1 * t), 1.0)
	for r: int in rows:
		for s: int in 2:
			var q: int = from + r * 3 + s
			_tri(q, q + 1, q + 4)
			_tri(q, q + 4, q + 3)


func pot() -> void:
	_turned(Vector3.ZERO, [[0.0, 0.0], [0.095, 0.0], [0.13, 0.17]], POT, 0.0)
	_turned(Vector3.ZERO, [[0.13, 0.16], [0.15, 0.165], [0.152, 0.215], [0.132, 0.22], [0.125, 0.19]], POT_DARK.lerp(POT, 0.6), 0.0)
	_turned(Vector3(0, 0.196, 0), [[0.13, 0.0], [0.07, 0.012], [0.0, 0.018]], EARTH, 0.0)


# --- Cress: a dense mat of thin stems, each with two round little leaves --------------------------------

func _cress(at: Vector3, spread: Vector2, count: int, high: float, size: float) -> void:
	for i: int in count:
		var f: float = sqrt((i + 0.5) / count)
		var root: Vector3 = at + Vector3(cos(i * 2.4) * f * spread.x, 0, sin(i * 2.4) * f * spread.y)
		if count > 60:  # a bed is not round
			root = at + Vector3(rng.randf_range(-1, 1) * spread.x, 0, rng.randf_range(-1, 1) * spread.y)
		var tip: Vector3 = root + Vector3(rng.randf_range(-0.03, 0.03) + (root.x - at.x) * 0.25, high * rng.randf_range(0.7, 1.1), rng.randf_range(-0.03, 0.03) + (root.z - at.z) * 0.25)
		_stem([root, tip], 0.004, 0.004, Color("#c9e6a0"), 1.0, 3)
		var a: float = rng.randf() * TAU
		var col: Color = Color("#5fb53a").lerp(Color("#8fd350"), rng.randf())
		for sd: float in [0.0, PI]:
			_leaf(tip, Vector3(cos(a + sd), 0.55, sin(a + sd)), size, size * 0.42, col, 0.3, 0.6, 2)


func _young_cress(at: Vector3) -> void:
	_cress(at, Vector2(0.12, 0.12), 46, 0.17, 0.055)


func _grown_cress() -> void:
	_cress(Vector3.ZERO, Vector2(0.66, 0.44), 300, 0.27, 0.085)


# --- Strawberries: leaves in threes, white flowers, red fruit ------------------------------------------------

func _berry(at: Vector3, size: float) -> void:
	_turned(at, [[0.0, -size * 1.5], [size * 0.55, -size * 1.0], [size * 0.95, -size * 0.3], [size * 0.8, size * 0.15], [0.0, size * 0.3]], Color("#d3202a"), 1.0, 8)
	for i: int in 5:
		_leaf(at + Vector3(0, size * 0.25, 0), Vector3(cos(i * TAU / 5), 0.15, sin(i * TAU / 5)), size * 1.1, size * 0.3, Color("#4f8f35"), 0.6, 0.4, 2)


func _berry_plant(at: Vector3, size: float, berries: int, flowers: int, phase: float) -> void:
	for i: int in 8:
		var a: float = phase + i * 2.4
		var lean: float = 0.75 if i > 2 else 0.35
		var top: Vector3 = at + Vector3(cos(a) * lean, 1.0 - lean * 0.45, sin(a) * lean) * size * 0.75
		_stem([at, at.lerp(top, 0.5) + Vector3.UP * size * 0.08, top], 0.009, 0.006, Color("#7fa650"))
		var col: Color = Color("#2f7a35").lerp(Color("#4d9c3f"), rng.randf())
		for l: float in [-1.0, 0.0, 1.0]:
			_leaf(top, Vector3(cos(a + l * 1.05), 0.25, sin(a + l * 1.05)), size * 0.52, size * 0.21, col, 0.35, 0.6, 3)
	for i: int in berries:
		var a: float = phase + 0.9 + i * TAU / maxi(berries, 1)
		var out := Vector3(cos(a), 0, sin(a) * 0.9)
		var end: Vector3 = at + out * size * 0.8 + Vector3.UP * size * 0.36
		_stem([at, at + out * size * 0.5 + Vector3.UP * size * 0.62, end], 0.006, 0.004, Color("#9dbb63"))
		_berry(end - Vector3.UP * size * 0.05, size * 0.17)
	for i: int in flowers:
		var a: float = phase + 2.0 + i * 2.1
		var f: Vector3 = at + Vector3(cos(a) * 0.45, 1.0, sin(a) * 0.45) * size
		_stem([at, f], 0.006, 0.004, Color("#9dbb63"))
		for p: int in 5:
			_leaf(f, Vector3(cos(p * TAU / 5), 0.35, sin(p * TAU / 5)), size * 0.2, size * 0.09, Color("#fbf7ee"), 0.1, 0.6, 2)
		_ball(f + Vector3.UP * 0.008, Vector3.ONE * size * 0.06, Color("#f2c230"))


func _young_berries(at: Vector3) -> void:
	_berry_plant(at, 0.27, 3, 1, 0.5)


func _grown_berries() -> void:
	for i: int in 6:
		_berry_plant(Vector3(-0.46 + (i % 3) * 0.46, 0, -0.22 + floorf(i / 3.0) * 0.42), 0.34, 5, 2, i * 1.3)


# --- Sunflower --------------------------------------------------------------------------------------------------

func _sunflower(at: Vector3, high: float, head: float, face: Vector3, leaves: int) -> void:
	var top: Vector3 = at + Vector3(0, high, 0)
	_stem([at, at + Vector3(0.012, high * 0.5, -0.01), top], 0.012 + high * 0.008, 0.009 + high * 0.006, Color("#6d9c45"), 1.0, 6)
	for i: int in leaves:
		var a: float = i * 2.4 + at.x * 5.0
		var y: float = high * lerpf(0.22, 0.8, float(i) / maxi(leaves - 1, 1))
		_leaf(at + Vector3(0, y, 0), Vector3(cos(a), 0.35, sin(a)), 0.16 + high * 0.11, 0.055 + high * 0.04, Color("#3f8a3a").lerp(Color("#5da544"), rng.randf()), 0.45, 0.4)
	var out: Vector3 = face.normalized()
	var x: Vector3 = Vector3.UP.cross(out).normalized()
	var y2: Vector3 = out.cross(x)
	var turn := Basis(x, out, -y2)
	for ring: int in 2:
		for p: int in 14:
			var a: float = (p + ring * 0.5) * TAU / 14.0
			var d: Vector3 = x * cos(a) + y2 * sin(a)
			_leaf(top + d * head * 0.4 + out * (0.012 - ring * 0.012), d + out * (0.28 - ring * 0.2), head * 0.68, head * 0.17, Color("#f6bd22") if ring == 0 else Color("#e69a14"), 0.0, 0.5, 2)
	_turned(top, [[0.0, -head * 0.16], [head * 0.42, -head * 0.08], [head * 0.5, 0.0]], Color("#5d8f3c"), 1.0, 12, turn)
	_turned(top, [[head * 0.5, 0.0], [head * 0.48, head * 0.09], [head * 0.3, head * 0.13]], Color("#5a3516"), 1.0, 14, turn)
	_turned(top, [[head * 0.3, head * 0.13], [head * 0.15, head * 0.1], [0.0, head * 0.08]], Color("#7c5a22"), 1.0, 14, turn)


func _young_sun(at: Vector3) -> void:
	_sunflower(at, 0.42, 0.115, Vector3(0.15, 0.35, 1.0), 5)


func _grown_sun() -> void:
	_sunflower(Vector3(-0.42, 0, -0.05), 0.98, 0.2, Vector3(-0.25, 0.3, 1), 8)
	_sunflower(Vector3(0.02, 0, 0.1), 1.2, 0.23, Vector3(0.05, 0.25, 1), 9)
	_sunflower(Vector3(0.44, 0, -0.1), 0.86, 0.19, Vector3(0.3, 0.3, 1), 7)


# --- Beans on their pole -------------------------------------------------------------------------------------------

func _climber(foot: Vector3, top: Vector3, turns: float, leaf: float, pods: int, phase: float) -> void:
	_stem([foot - (top - foot) * 0.06, top], 0.014, 0.012, WOOD, 0.0, 6)
	var along: Vector3 = top - foot
	var ln: float = along.length()
	var x: Vector3 = along.cross(Vector3.FORWARD).normalized()
	var z: Vector3 = x.cross(along).normalized()
	var pts: Array = []
	var steps: int = int(turns * 9.0)
	for i: int in steps + 1:
		var a: float = phase + TAU * turns * i / steps
		pts.append(foot + along * (0.96 * i / steps) + (x * cos(a) + z * sin(a)) * 0.026)
	_stem(pts, 0.009, 0.006, Color("#6fa648"), 0.0, 4)
	var many: int = int(ln / leaf * 1.7)
	for i: int in many:
		var t: float = (i + 0.7) / many
		var a: float = phase + TAU * turns * t
		var out: Vector3 = x * cos(a) + z * sin(a)
		var at: Vector3 = foot + along * t * 0.96 + out * 0.03
		var col: Color = Color("#3d8b34").lerp(Color("#69ad43"), rng.randf())
		for l: float in [-0.8, 0.0, 0.8]:
			_leaf(at + out * leaf * 0.18, out.rotated(Vector3.UP, l) + Vector3(0, 0.12, 0), leaf * 0.85, leaf * 0.36, col, 0.55, 0.36, 3)
	for i: int in pods:
		var t: float = (i + 1.0) / (pods + 1.0)
		var a: float = phase + 1.6 + i * 2.2
		var out := Vector3(cos(a), 0, sin(a))
		var at: Vector3 = foot + along * t + out * 0.06
		_stem([at, at + out * 0.05 - Vector3.UP * leaf * 0.5, at + out * 0.045 - Vector3.UP * leaf * 1.05], 0.012, 0.006, Color("#a5d25c"))
		if i % 2 == 0:
			for p: int in 4:
				_leaf(at + Vector3.UP * 0.05, Vector3(cos(p * TAU / 4), 0.5, sin(p * TAU / 4)), 0.045, 0.022, Color("#e5482f"), 0.1, 0.6, 2)


func _young_beans(at: Vector3) -> void:
	_climber(at, at + Vector3(0.0, 0.66, 0), 2.5, 0.12, 2, 0.4)


func _grown_beans() -> void:
	var top := Vector3(0, 1.62, 0)
	for i: int in 4:
		var a: float = PI * 0.25 + i * PI * 0.5
		var foot := Vector3(cos(a) * 0.62, 0, sin(a) * 0.42)
		_climber(foot, top + (top - foot) * 0.08, 4.5, 0.17, 4, i * 1.1)
	_ball(top, Vector3(0.045, 0.035, 0.045), Color("#a08a60"), 0.0)


# --- Pine ---------------------------------------------------------------------------------------------------------

func _tree(at: Vector3, high: float, tiers: int, around: int, wide: float) -> void:
	_stem([at, at + Vector3(0, high * 0.95, 0)], 0.012 + high * 0.02, 0.006, Color("#6b4a30"), 0.6, 6)
	for t: int in tiers:
		var f: float = float(t) / tiers
		var y: float = high * lerpf(0.16, 0.93, f)
		var reach: float = wide * pow(1.0 - f, 0.85) + 0.02
		var here: int = maxi(5, int(around * (1.0 - f * 0.5)))
		for i: int in here:
			var a: float = (i + 0.5 * (t % 2)) * TAU / here + rng.randf_range(-0.12, 0.12)
			var d := Vector3(cos(a), 0.12 + f * 0.75, sin(a)).normalized()
			var ln: float = reach * rng.randf_range(0.88, 1.08)
			var from: Vector3 = at + Vector3(0, y, 0)
			var col: Color = Color("#1f5344").lerp(Color("#3a7a5a"), rng.randf() * 0.6 + f * 0.4)
			# A twig is a bundle of needles: a spine with a row of narrow leaves to both sides and up.
			for s: int in 4:
				var u: float = 0.12 + s * 0.24
				for sd: float in [-0.75, 0.0, 0.75]:
					_leaf(from + d * ln * u - Vector3.UP * ln * 0.22 * u * u, d.rotated(Vector3.UP, sd) + Vector3(0, 0.12 if sd != 0.0 else 0.4, 0), ln * 0.42, ln * 0.05 + 0.004, col.lightened(u * 0.12), 0.15, 0.4, 2)
	for i: int in 5:
		_leaf(at + Vector3(0, high * 0.92, 0), Vector3(cos(i * TAU / 5) * 0.4, 1, sin(i * TAU / 5) * 0.4), high * 0.14, high * 0.014 + 0.003, Color("#5a9a70"), 0.0, 0.4, 2)


func _young_pine(at: Vector3) -> void:
	_tree(at, 0.46, 6, 8, 0.2)


func _grown_pine() -> void:
	_tree(Vector3.ZERO, 1.5, 11, 12, 0.56)
