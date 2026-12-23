extends RefCounted
## Small finds the crews of Rime dress their snow robots with: caps, spoons, pipes, pans, scarves. Each
## makes parts for ProcMesh.merge() (vertex colours, one shared material), so a dressed snow robot is one
## mesh of snow and one of scrap. Used by the bake (tools/rime_snow_bake.gd) and by snow_bots.gd.

const RUST := Color(0.33, 0.17, 0.1)
const IRON := Color(0.22, 0.22, 0.24)
const TIN := Color(0.5, 0.51, 0.53)
const BRASS := Color(0.6, 0.42, 0.16)
const COPPER := Color(0.56, 0.27, 0.15)
const RUBBER := Color(0.05, 0.05, 0.055)
const RED := Color(0.56, 0.1, 0.07)
const BLUE := Color(0.1, 0.24, 0.42)
const GREEN := Color(0.13, 0.32, 0.2)
const CREAM := Color(0.72, 0.66, 0.52)
const ORANGE := Color(0.72, 0.27, 0.06)
const WOOD := Color(0.35, 0.23, 0.13)

static var _mat: StandardMaterial3D


static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.55
		_mat.metallic = 0.25
	return _mat


## A frame at `at` whose +Y is `out`, turned `roll` about it.
static func frame(at: Vector3, out: Vector3, roll: float = 0.0) -> Transform3D:
	var y: Vector3 = out.normalized()
	var x: Vector3 = y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.UP).normalized()
	return Transform3D(Basis(x, y, x.cross(y)).rotated(y, roll), at)


static func _p(out: Array, mesh: Mesh, xf: Transform3D, col: Color) -> void:
	out.append(ProcMesh.part(mesh, xf, col))


static func rod(out: Array, a: Vector3, b: Vector3, r: float, col: Color, xf: Transform3D = Transform3D.IDENTITY) -> void:
	_p(out, ProcMesh.cyl(r, r, a.distance_to(b), 7), xf * frame((a + b) * 0.5, b - a), col)


## Eyes and buttons: they lie flat in the snow, +Y out of it.
static func disc(out: Array, kind: String, xf: Transform3D, r: float = 0.04) -> void:
	match kind:
		"cap_red", "cap_blue", "cap_tin":
			var col: Color = {"cap_red": RED, "cap_blue": BLUE, "cap_tin": TIN}[kind]
			_p(out, ProcMesh.cyl(r * 0.86, r, r * 0.5, 12), xf, col)
			_p(out, ProcMesh.cyl(r * 0.6, r * 0.6, r * 0.52, 10), xf.translated_local(Vector3.UP * 0.002), col.lightened(0.25))
		"nut":
			_p(out, ProcMesh.torus(r * 0.45, r, 6, 5), xf, IRON)
			_p(out, ProcMesh.cyl(r * 0.5, r * 0.5, r * 0.3, 8), xf, RUBBER)
		"button":
			_p(out, ProcMesh.cyl(r, r, r * 0.35, 12), xf, RUBBER)
			_p(out, ProcMesh.torus(r * 0.72, r * 1.02, 12, 4), xf.translated_local(Vector3.UP * r * 0.18), IRON)
		"lens":
			_p(out, ProcMesh.torus(r * 0.8, r * 1.1, 14, 5), xf, BRASS)
			_p(out, ProcMesh.sphere(r * 0.86, 10, 5), xf.scaled_local(Vector3(1, 0.4, 1)), RUBBER)
		"gear":
			_p(out, ProcMesh.cyl(r * 0.85, r * 0.85, r * 0.4, 10), xf, RUST)
			for k: int in 8:
				var a: float = TAU * k / 8.0
				_p(out, ProcMesh.box(Vector3(r * 0.32, r * 0.38, r * 0.3)), xf * Transform3D(Basis(Vector3.UP, a), Basis(Vector3.UP, a) * Vector3(r * 0.95, 0, 0)), RUST)
			_p(out, ProcMesh.cyl(r * 0.35, r * 0.35, r * 0.45, 8), xf, RUBBER)
		"cork":
			_p(out, ProcMesh.cyl(r * 0.8, r, r, 9), xf, WOOD.lightened(0.15))


## Arms: they grow out of the snow along +Y, `l` long.
static func arm(out: Array, kind: String, xf: Transform3D, l: float = 0.42) -> void:
	var tip := Vector3(0, l, 0)
	match kind:
		"spoon":
			rod(out, Vector3(0, -0.06, 0), tip, 0.011, TIN, xf)
			_p(out, ProcMesh.sphere(0.05, 10, 5), xf * ProcMesh.xf(tip + Vector3(0, 0.045, 0), Vector3.ZERO, Vector3(0.85, 1.35, 0.3)), TIN.lightened(0.08))
		"fork":
			rod(out, Vector3(0, -0.06, 0), tip, 0.011, TIN, xf)
			_p(out, ProcMesh.box(Vector3(0.075, 0.03, 0.014)), xf.translated_local(tip), TIN)
			for k: int in 4:
				rod(out, tip + Vector3(-0.03 + 0.02 * k, 0, 0), tip + Vector3(-0.033 + 0.022 * k, 0.095, 0.012), 0.005, TIN, xf)
		"pipe":
			var elbow := Vector3(0, l * 0.62, 0)
			rod(out, Vector3(0, -0.06, 0), elbow, 0.024, COPPER, xf)
			_p(out, ProcMesh.sphere(0.032, 8, 4), xf.translated_local(elbow), COPPER.darkened(0.2))
			rod(out, elbow, elbow + Vector3(0.05, l * 0.34, -0.08), 0.022, COPPER, xf)
			_p(out, ProcMesh.cyl(0.033, 0.033, 0.04, 8), xf * frame(elbow + Vector3(0.05, l * 0.34, -0.08), Vector3(0.05, l * 0.34, -0.08)), BRASS)
		"spanner":
			rod(out, Vector3(0, -0.06, 0), tip, 0.016, IRON, xf)
			for s: float in [-1.0, 1.0]:
				rod(out, tip, tip + Vector3(s * 0.04, 0.035, 0), 0.014, IRON, xf)
				rod(out, tip + Vector3(s * 0.04, 0.035, 0), tip + Vector3(s * 0.03, 0.085, 0), 0.013, IRON, xf)
		"brush":
			rod(out, Vector3(0, -0.06, 0), tip, 0.014, WOOD, xf)
			_p(out, ProcMesh.box(Vector3(0.16, 0.035, 0.05)), xf.translated_local(tip), WOOD.darkened(0.15))
			_p(out, ProcMesh.box(Vector3(0.15, 0.07, 0.04)), xf.translated_local(tip + Vector3(0, 0.05, 0)), CREAM.darkened(0.2))
		"spring":
			var last := Vector3(0, -0.05, 0)
			for k: int in 22:
				var a: float = k * TAU / 5.0
				var p := Vector3(cos(a) * 0.032, l * k / 22.0, sin(a) * 0.032)
				rod(out, last, p, 0.008, IRON, xf)
				last = p
			_p(out, ProcMesh.box(Vector3(0.1, 0.1, 0.025)), xf.translated_local(tip + Vector3(0, 0.03, 0)), RED)
		"stick":
			var mid := Vector3(0.03, l * 0.55, 0)
			rod(out, Vector3(0, -0.06, 0), mid, 0.013, WOOD, xf)
			rod(out, mid, tip, 0.01, WOOD, xf)
			rod(out, mid, mid + Vector3(-0.07, 0.1, 0.03), 0.007, WOOD, xf)


## Hats: the brim's middle at the origin, +Y up.
static func hat(out: Array, kind: String, xf: Transform3D) -> void:
	match kind:
		"pan":  # upside down, its handle out to the side
			_p(out, ProcMesh.cyl(0.17, 0.2, 0.085, 18), xf.translated_local(Vector3(0, 0.03, 0)), IRON)
			_p(out, ProcMesh.torus(0.188, 0.21, 20, 4), xf.translated_local(Vector3(0, -0.01, 0)), IRON.lightened(0.12))
			rod(out, Vector3(0.19, 0.0, 0), Vector3(0.36, 0.035, 0), 0.014, IRON, xf)
			rod(out, Vector3(0.34, 0.03, 0), Vector3(0.5, 0.065, 0), 0.021, WOOD, xf)
		"bucket":
			_p(out, ProcMesh.cyl(0.1, 0.145, 0.22, 16), xf.translated_local(Vector3(0, 0.09, 0)), TIN)
			_p(out, ProcMesh.torus(0.135, 0.156, 16, 4), xf.translated_local(Vector3(0, -0.015, 0)), TIN.darkened(0.25))
			_p(out, ProcMesh.torus(0.112, 0.126, 16, 4), xf.translated_local(Vector3(0, 0.13, 0)), RUST)
		"cone":
			_p(out, ProcMesh.box(Vector3(0.27, 0.025, 0.27)), xf, ORANGE.darkened(0.25))
			_p(out, ProcMesh.cyl(0.075, 0.115, 0.13, 14), xf.translated_local(Vector3(0, 0.075, 0)), ORANGE)
			_p(out, ProcMesh.cyl(0.052, 0.075, 0.07, 14), xf.translated_local(Vector3(0, 0.175, 0)), CREAM)
			_p(out, ProcMesh.cyl(0.022, 0.052, 0.1, 14), xf.translated_local(Vector3(0, 0.26, 0)), ORANGE)
		"funnel":
			_p(out, ProcMesh.cyl(0.03, 0.17, 0.15, 16), xf.translated_local(Vector3(0, 0.06, 0)), BRASS)
			_p(out, ProcMesh.cyl(0.018, 0.028, 0.13, 10), xf.translated_local(Vector3(0, 0.2, 0)), BRASS.darkened(0.15))
		"lid":  # a pot lid with its knob
			_p(out, ProcMesh.sphere(0.19, 18, 8), xf.scaled_local(Vector3(1, 0.32, 1)), BLUE)
			_p(out, ProcMesh.torus(0.178, 0.202, 20, 4), xf, TIN)
			_p(out, ProcMesh.sphere(0.03, 8, 5), xf.translated_local(Vector3(0, 0.085, 0)), RUBBER)


## A strip of cloth round a neck: ring = its radii in 24 even directions (from +X toward +Z) at height y.
static func scarf(out: Array, mid: Vector3, ring: Array, col: Color, seed_v: int) -> void:
	var pts: Array[Vector3] = []
	var n: int = ring.size()
	for k: int in n:
		var a: float = TAU * k / n
		var r: float = maxf(float(ring[k]), maxf(float(ring[(k + 1) % n]), float(ring[(k + n - 1) % n]))) + 0.012
		pts.append(mid + Vector3(cos(a) * r, 0.012 * sin(a * 3.0 + seed_v), sin(a) * r))
	for k: int in n:
		var a: Vector3 = pts[k]
		var b: Vector3 = pts[(k + 1) % n]
		var c: Color = col if (k / 2) % 2 == 0 else CREAM
		_p(out, ProcMesh.capsule(0.046, a.distance_to(b) + 0.09), frame((a + b) * 0.5, b - a), c)
	# The two ends hang down in front, a little to one side.
	var at: Vector3 = pts[int(n * 0.71)] + Vector3(0, -0.02, -0.035)
	_p(out, ProcMesh.sphere(0.062, 10, 6), Transform3D(Basis.IDENTITY, at), col)
	for s: int in 2:
		var lean: float = -0.12 + 0.24 * s
		var l: float = 0.17 + 0.05 * s
		var xf := Transform3D(Basis(Vector3.BACK, lean), at + Vector3(lean * l * 0.5, -l * 0.5, -0.012))
		_p(out, RobotVisual._rbox(Vector3(0.075, l, 0.022), 0.01, 1), xf, col)
		_p(out, RobotVisual._rbox(Vector3(0.078, 0.03, 0.025), 0.01, 1), xf.translated_local(Vector3(0, -l * 0.28, 0)), CREAM)


## A rag on a stick, stuck in the snow: its foot at the origin.
static func flag(out: Array, xf: Transform3D, col: Color) -> void:
	rod(out, Vector3(0, -0.1, 0), Vector3(0, 1.0, 0), 0.012, WOOD, xf)
	for k: int in 3:
		_p(out, RobotVisual._rbox(Vector3(0.1, 0.17 - 0.02 * k, 0.014), 0.006, 1), xf * ProcMesh.xf(Vector3(0.055 + 0.092 * k, 0.88 - 0.012 * k, 0.016 * (k % 2)), Vector3(0, 14.0 if k % 2 == 0 else -14.0, -3.0 * k)), col if k != 1 else col.lightened(0.08))
