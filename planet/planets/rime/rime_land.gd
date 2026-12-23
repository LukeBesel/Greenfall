extends RefCounted
## [rime] What stands out of the snow between Rime's bases (planet/planets/rime/rime_outskirts.gd puts it
## there): shapes made in code, once each, for one MultiMesh a kind.
##   land: rock crags, tall horns that show over the near horizon, glacier blocks, ice arches, boulders,
##   wind-carved snow. Rock and ice share rime_land.gdshader.
##   worn-out works: a broken drill tower, a fuel depot sunk in the snow, an ice cutter with its wheel,
##   a bare dome, cargo boxes under a drift, spare pipe, snow fences.
## Lumi's horizon on this small moon is only about 100 m away, so what should be seen from afar is tall.
## Every shape stands on y = 0, reaches well under it for uneven ground, and has a drift at its foot, so
## no hard line shows where it meets the snow.

const SHADER := preload("res://planet/planets/rime/rime_land.gdshader")
const SMOOTH_COS: float = 0.8  # corners flatter than about 37 degrees are drawn round

static var _mats: Dictionary = {}


## what: rock, ice, carved (snow that shows once the ground is clean) or heap (snow against the old works).
static func material(what: String) -> ShaderMaterial:
	var key: String = what
	var ice: bool = what == "ice"
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("ice", 1.0 if ice else 0.0)
		m.set_shader_parameter("carved", 1.0 if what == "carved" else 0.0)
		m.set_shader_parameter("heap", 1.0 if what == "heap" else 0.0)
		m.set_shader_parameter("bands", 0.9 if ice else 0.62)
		m.set_shader_parameter("rock_alb", AssetLib.tex("quarry_wall", "diff"))
		m.set_shader_parameter("rock_nrm", AssetLib.tex("quarry_wall", "nor_gl"))
		m.set_shader_parameter("snow_alb", AssetLib.tex("snow_02", "diff"))
		m.set_shader_parameter("snow_nrm", AssetLib.tex("snow_02", "nor_gl"))
		_mats[key] = m
	return _mats[key]


# --- Rock and ice -----------------------------------------------------------------------------

## Loose triangles with a colour a corner (r snow, g shade), made into one indexed mesh whose normals
## are round over gentle bends and sharp over hard ones.
class Soup:
	var pts := PackedVector3Array()
	var cols := PackedColorArray()

	func tri(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		if (b - a).cross(c - a).length_squared() < 1e-8:
			return
		pts.append_array([a, b, c])
		cols.append_array([ca, cb, cc])

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ca: Color, cb: Color, cc: Color, cd: Color) -> void:
		tri(a, b, c, ca, cb, cc)
		tri(a, c, d, ca, cc, cd)

	func mesh() -> ArrayMesh:
		var face := PackedVector3Array()
		var at: Dictionary = {}
		for i: int in range(0, pts.size(), 3):
			var n: Vector3 = (pts[i + 2] - pts[i]).cross(pts[i + 1] - pts[i])  # (its length is twice the area)
			face.append(n)
			for k: int in 3:
				var key := Vector3i((pts[i + k] * 200.0).round())
				if not at.has(key):
					at[key] = PackedInt32Array()
				var l: PackedInt32Array = at[key]
				l.append(face.size() - 1)
				at[key] = l
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i: int in pts.size():
			@warning_ignore("integer_division")
			var own: Vector3 = face[i / 3].normalized()
			var sum := Vector3.ZERO
			for f: int in at[Vector3i((pts[i] * 200.0).round())]:
				if face[f].normalized().dot(own) > (0.3 if cols[i].r > 0.5 else SMOOTH_COS):  # (snow is soft)
					sum += face[f]
			st.set_normal(sum.normalized() if sum.length_squared() > 0.0 else own)
			st.set_color(cols[i])
			st.add_vertex(pts[i])
		st.index()
		return st.commit()


## A body of layered rock or ice, `half` metres to each side and `h` high: walls that step back a little
## bed by bed, broken by upright joints, its beds tipped by `tip`, with a drift at its foot that runs out
## downwind (+X). `sharp` 0 keeps a flat top, 1 draws it to a point.
static func crag(sd: int, half: Vector2, h: float, beds: int, tip: float, sharp: float, sides: int = 40) -> ArrayMesh:
	var s := Soup.new()
	_crag(s, sd, half, h, beds, tip, sharp, sides, Transform3D.IDENTITY, true)
	return s.mesh()


static func _crag(s: Soup, sd: int, half: Vector2, h: float, beds: int, tip: float, sharp: float, sides: int, at: Transform3D, drift: bool) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX
	nz.frequency = 1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = sd * 7 + 1
	var tip_at: float = rng.randf() * TAU
	# Joints: runs of two to four sides stand out or back together.
	var block := PackedFloat32Array()
	while block.size() < sides:
		var v: float = rng.randf_range(-1.0, 1.0)
		for k: int in rng.randi_range(2, 4):
			block.append(v)
	# Levels: [height 0..1, width, how much the joints show, snow, shade]
	var lv: Array = []
	if drift:
		lv.append([-1.0, 1.75, 0.1, 1.0, 1.0])
		lv.append([-0.5, 1.5, 0.15, 1.0, 1.0])
		lv.append([-0.2, 1.2, 0.4, 1.0, 0.94])
	else:
		lv.append([-1.0, 1.0, 1.0, 0.0, 0.7])
	var y0: float = 0.0
	var wide: float = 1.0
	var lean := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)) * half * 0.5 * sharp
	var arete: float = rng.randf() * TAU
	for b: int in beds:
		var y1: float = float(b + 1) / beds
		y1 = clampf(y1 + rng.randf_range(-0.25, 0.25) / beds, y0 + 0.4 / beds, 1.0) if b < beds - 1 else 1.0
		wide = minf(wide - rng.randf_range(0.05, 0.2) * (1.0 - 0.9 * sharp), _girth(y0, sharp)) if b > 0 else 1.0
		lv.append([y0 + 0.07 / h, wide, 1.0, 0.0, 0.62])
		lv.append([lerpf(y0, y1, 0.5), wide * 0.985 - 0.01, 1.15, 0.0, 0.95])
		lv.append([y1 - 0.07 / h, lerpf(wide, minf(wide, _girth(y1, sharp)), 0.4), 1.0, 0.0, 1.0])
		y0 = y1
	lv.append([1.0, minf(wide, _girth(1.0, sharp)) * 0.6, 0.6, 0.0, 1.0])
	var rows: Array[PackedVector3Array] = []
	for l: int in lv.size():
		var e: Array = lv[l]
		var row := PackedVector3Array()
		var skirt: bool = drift and l < 3
		for k: int in sides:
			var a: float = TAU * k / sides
			var dir := Vector2(cos(a), sin(a))
			var r: float = 1.0 / pow(pow(absf(dir.x) / half.x, 2.6) + pow(absf(dir.y) / half.y, 2.6), 1.0 / 2.6)
			var lump: float = nz.get_noise_2d(dir.x * 1.1 + 5.0, dir.y * 1.1)
			var fine: float = nz.get_noise_3d(dir.x * 3.4, dir.y * 3.4, float(l) * 0.45)
			var w: float = float(e[1])
			if skirt:  # the drift: a tail on the lee side, scoured thin to windward
				w = 1.0 + (w - 1.0) * (0.75 + 0.75 * smoothstep(-0.2, 1.0, dir.x) + 0.35 * lump)
			var rr: float = r * w * (1.0 + 0.2 * lump + ((0.1 + 0.09 * sharp) * block[k] + 0.1 * fine) * (0.0 if skirt else float(e[2])))
			var y: float
			if skirt:
				y = [-1.6, 0.1 + 0.12 * fine, 0.55 + 0.3 * lump + 0.3 * smoothstep(-0.3, 1.0, dir.x)][l]
				y *= clampf(h / 6.0, 0.35, 1.3)
			elif not drift and l == 0:
				y = -0.6
			else:
				var tilt: float = 1.0 + tip * cos(a - tip_at) * minf(1.0, w)
				# Each joint block breaks off at its own height: a stepped skyline, not a lid.
				y = float(e[0]) * h * tilt * (1.0 + (0.13 if beds > 5 else 0.3 * (1.0 - 0.5 * float(e[0]))) * block[k] * float(e[0]) + 0.05 * fine)
			# Sharp ones are not cones: three ridges run up them, and the top stands off to one side.
			var up: float = clampf(float(e[0]), 0.0, 1.0)
			rr *= 1.0 + (0.0 if skirt and l < 2 else sharp) * (0.16 + 0.34 * up) * cos(3.0 * (a - arete) + 0.8 * sin(a))
			var off: Vector2 = lean * up * up
			row.append(at * Vector3(dir.x * rr + off.x, y, dir.y * rr + off.y))
		rows.append(row)
	for l: int in rows.size() - 1:
		var c0 := Color(float(lv[l][3]), float(lv[l][4]), 0.0)
		var c1 := Color(float(lv[l + 1][3]), float(lv[l + 1][4]), 0.0)
		for k: int in sides:
			var j: int = (k + 1) % sides
			s.quad(rows[l][k], rows[l][j], rows[l + 1][j], rows[l + 1][k], c0, c0, c1, c1)
	var last: PackedVector3Array = rows[rows.size() - 1]
	var mid := Vector3.ZERO
	for p: Vector3 in last:
		mid += p / float(sides)
	mid += at.basis.y * h * (0.03 + 0.06 * sharp)
	for k: int in sides:
		s.tri(last[k], last[(k + 1) % sides], mid, Color(0, 1, 0), Color(0, 1, 0), Color(0.9, 1, 0))


static func _girth(t: float, sharp: float) -> float:
	return lerpf(1.0 - 0.28 * t, 1.0 - 0.93 * pow(t, 0.8), sharp)


## Two or three crags grown together: [seed, half, height, x, z, yaw] each.
static func crags(parts: Array, beds: int, tip: float, sharp: float, sides: int = 32) -> ArrayMesh:
	var s := Soup.new()
	for p: Array in parts:
		_crag(s, int(p[0]), p[1], float(p[2]), beds, tip, sharp, sides, Transform3D(Basis(Vector3.UP, float(p[5])), Vector3(float(p[3]), 0, float(p[4]))), true)
	return s.mesh()


## An arch of ice left standing: two thick feet and a leaning span, thin at the crown.
static func arch(sd: int, span: float, h: float) -> ArrayMesh:
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX
	nz.frequency = 1.0
	var s := Soup.new()
	const RINGS := 26
	const SIDES := 16
	var rows: Array[PackedVector3Array] = []
	for i: int in RINGS + 1:
		var t: float = float(i) / RINGS
		var a: float = PI * lerpf(-0.09, 1.09, t)
		var c := Vector3(-cos(a) * span * 0.5, sin(a) * h, 0.9 * sin(a) * nz.get_noise_1d(sd * 0.37) * 3.0)
		var tan := Vector3(sin(a) * span * 0.5, cos(a) * h, 0).normalized()
		var up: Vector3 = Vector3(0, 0, 1).cross(tan).normalized()
		var foot: float = absf(t - 0.5) * 2.0
		var fat: float = lerpf(1.0, 2.3, pow(foot, 2.2)) * (1.12 if t < 0.5 else 0.9)
		var row := PackedVector3Array()
		for k: int in SIDES:
			var b: float = TAU * k / SIDES
			var o := Vector2(cos(b), sin(b))
			var rough: float = 1.0 + 0.3 * nz.get_noise_3d(o.x * 0.9 + t * 4.0, o.y * 0.9, t * 6.0) + 0.16 * nz.get_noise_3d(o.x * 2.6, o.y * 2.6, t * 15.0)
			row.append(c + (up * o.x * 0.95 + Vector3(0, 0, 1) * o.y * 1.25) * fat * rough)
		rows.append(row)
	for i: int in RINGS:
		for k: int in SIDES:
			var j: int = (k + 1) % SIDES
			var lo: float = clampf(0.76 + rows[i][k].y * 0.05, 0.76, 1.0)
			var c := Color(0, lo, 0)
			s.quad(rows[i][k], rows[i + 1][k], rows[i + 1][j], rows[i][j], c, c, c, c)
	for sd2: float in [-1.0, 1.0]:  # the drift each foot stands in
		_mound(s, nz, Vector3(sd2 * span * 0.5 + 0.7, 0, 0.2), Vector3(4.2, 0.85, 3.6), sd2 * 3.0)
	return s.mesh()


## A low heap of drifted snow whose rim lies under the ground.
static func _mound(s: Soup, nz: FastNoiseLite, at: Vector3, size: Vector3, key: float) -> void:
	const SEG := 18
	var rows: Array[PackedVector3Array] = []
	for l: int in 5:
		var t: float = float(l) / 4.0
		var row := PackedVector3Array()
		for k: int in SEG:
			var a: float = TAU * k / SEG
			var n: float = nz.get_noise_3d(cos(a) * 0.9 + key, sin(a) * 0.9, t * 0.8)
			var r: float = (1.0 - t) * (1.0 + 0.3 * n)
			row.append(at + Vector3(cos(a) * r * size.x, size.y * (1.0 - pow(1.0 - t, 2.0) * 1.35) * (1.0 + 0.25 * n) - 0.12, sin(a) * r * size.z))
		rows.append(row)
	var c := Color(1, 1, 0)
	for l: int in 4:
		for k: int in SEG:
			var j: int = (k + 1) % SEG
			s.quad(rows[l][k], rows[l][j], rows[l + 1][j], rows[l + 1][k], c, c, c, c)


## Boulders the ice carried here: a few lying against each other, half in one drift.
static func boulders(sd: int, n: int, big: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var nz := FastNoiseLite.new()
	nz.seed = sd
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX
	nz.frequency = 1.0
	var s := Soup.new()
	for i: int in n:
		var r: float = big * (1.0 if i == 0 else rng.randf_range(0.3, 0.68))
		var a: float = rng.randf() * TAU
		var c: Vector3 = Vector3.ZERO if i == 0 else Vector3(cos(a), 0, sin(a)) * (big * 0.8 + r * 0.55)
		c.y = r * rng.randf_range(0.18, 0.4)
		_stone(s, nz, c, Vector3(r * rng.randf_range(0.9, 1.25), r * rng.randf_range(0.65, 0.9), r * rng.randf_range(0.8, 1.05)), rng.randf() * TAU, float(i) * 5.3)
	_mound(s, nz, Vector3(big * 0.55, 0, 0.1), Vector3(big * 2.5, big * 0.3, big * 1.8), 9.0)
	return s.mesh()


## One stone: a ball cut by a dozen planes, so it has flat faces and blunt corners.
static func _stone(s: Soup, nz: FastNoiseLite, c: Vector3, size: Vector3, yaw: float, key: float) -> void:
	const RINGS := 9
	const SEG := 14
	var cuts := PackedVector3Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(key * 10.0), nz.seed])
	for k: int in 13:
		cuts.append(Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized() * rng.randf_range(0.7, 0.92))
	var b := Basis(Vector3.UP, yaw)
	var rows: Array[PackedVector3Array] = []
	for i: int in RINGS + 1:
		var v: float = PI * i / RINGS
		var row := PackedVector3Array()
		for k: int in SEG:
			var u: float = TAU * k / SEG
			var d := Vector3(sin(v) * cos(u), cos(v), sin(v) * sin(u))
			var r: float = 1.0
			for q: Vector3 in cuts:
				var m: float = q.length()
				var f: float = d.dot(q / m)
				if f > 0.05:
					r = minf(r, m / f)
			r += 0.05 * nz.get_noise_3d(d.x * 2.6 + key, d.y * 2.6, d.z * 2.6)
			row.append(c + b * (d * r * size))
		rows.append(row)
	for i: int in RINGS:
		for k: int in SEG:
			var j: int = (k + 1) % SEG
			var c0 := Color(0, clampf(0.55 + rows[i][k].y / (size.y * 1.4), 0.5, 1.0), 0)
			var c1 := Color(0, clampf(0.55 + rows[i + 1][k].y / (size.y * 1.4), 0.5, 1.0), 0)
			s.quad(rows[i + 1][k], rows[i + 1][j], rows[i][j], rows[i][k], c1, c1, c0, c0)


## Snow the wind has carved: a handful of low blades, steep to windward and long to leeward (+X).
static func sastrugi(sd: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var s := Soup.new()
	var c := Color(1, 1, 0)
	for i: int in 7:
		var o := Vector3(rng.randf_range(-4.5, 3.0), 0, (i - 3) * 1.15 + rng.randf_range(-0.3, 0.3))
		var ln: float = rng.randf_range(2.6, 5.2)
		var h: float = rng.randf_range(0.13, 0.27)
		var wd: float = rng.randf_range(0.55, 0.95)
		const N := 9
		const M := 4
		var rows: Array[PackedVector3Array] = []
		var bend: float = rng.randf_range(-0.5, 0.5)
		for a: int in N + 1:
			var t: float = float(a) / N
			var top: float = h * smoothstep(0.0, 0.16, t) * pow(1.0 - t, 0.8) * 1.25
			var half: float = wd * (0.25 + 0.75 * smoothstep(0.0, 0.35, t)) * (1.0 - 0.6 * t)
			var row := PackedVector3Array()
			for m: int in M + 1:
				var q: float = lerpf(-1.0, 1.0, float(m) / M)
				var y: float = top * (1.0 - pow(absf(q), 1.5)) - 0.05 * absf(q) - 0.02
				row.append(o + Vector3(t * ln - (1.0 - q * q) * 0.35 * (1.0 - t), y, q * half + bend * t * t + 0.08 * sin(t * 9.0 + i)))
			rows.append(row)
		for a: int in N:
			for m: int in M:
				s.quad(rows[a][m], rows[a + 1][m], rows[a + 1][m + 1], rows[a][m + 1], c, c, c, c)
	return s.mesh()


# --- What the mine left -----------------------------------------------------------------------

const O := Vector3.ZERO
const I := Basis.IDENTITY


static func _m(k: String) -> String:
	return TideProps.m(null, k)


## Snow heaped against something: a soft lump whose rim is under the ground.
static func heap(b: KitMesh.Builder, site: RimeHubSite, v: int, at: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	TideProps.add_mesh(b, _m("snow"), site._lumpy(v, 0.24, 1.3), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), at))


## A drill tower that has lost its head: the top third has folded over and hangs down one side.
static func derrick(b: KitMesh.Builder, site: RimeHubSite) -> void:
	var st: String = _m("steel")
	var red: String = _m("orange")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			TideProps.box(b, O, I, Vector3(sx * 2.7, 0.2, sz * 2.7), Vector3(0.42, 5.4, 0.42), st, Vector3.ZERO, 0.04)
			TideProps.box(b, O, I, Vector3(sx * 2.7, -0.4, sz * 2.7), Vector3(1.3, 1.6, 1.3), _m("concrete"), Vector3.ZERO, 0.08)
		TideProps.pipe(b, O, I, Vector3(sx * 2.7, 0.5, -2.6), Vector3(sx * 2.7, 2.8, 2.6), 0.07, st, 6)
		TideProps.pipe(b, O, I, Vector3(-2.6, 0.5, sx * 2.7), Vector3(2.6, 2.8, sx * 2.7), 0.07, st, 6)
	TideProps.box(b, O, I, Vector3(0, 2.95, 0), Vector3(6.6, 0.3, 6.6), st, Vector3.ZERO, 0.04)
	TideProps.striped_edge(b, O, I, Vector3(0, 3.12, 0), Vector3(6.6, 0.06, 6.6), 0.22, "hazard")
	var rail: Array[Vector3] = [Vector3(-3.2, 3.12, 1.2), Vector3(-3.2, 3.12, 3.2), Vector3(3.2, 3.12, 3.2), Vector3(3.2, 3.12, -3.2)]
	TideProps.rail(b, O, I, rail, 1.05, _m("ledger"))
	TideProps.tower(b, O, I, O, 3.1, 19.0, 2.25, 1.05, 4, red, 0.13, 2.6, PI * 0.25)
	# The fallen head, hinged on one leg.
	var hang := Basis(Vector3(0, 0, 1), deg_to_rad(-152.0)) * Basis(Vector3.UP, 0.2)
	TideProps.tower(b, Vector3(1.35, 18.9, 0), hang, O, 0.2, 8.6, 1.0, 0.55, 4, red, 0.11, 2.1, PI * 0.25)
	TideProps.box(b, Vector3(1.35, 18.9, 0), hang, Vector3(0, 8.8, 0), Vector3(1.5, 0.5, 1.5), _m("ledger"), Vector3.ZERO, 0.05)
	for z: float in [-0.35, 0.35]:
		TideProps.pipe(b, O, I, Vector3(0.75, 19.0, z * 2.0), Vector3(1.7, 18.3, z * 2.0), 0.08, st, 6)
	# The drill string, the winch house on the deck, stairs, a mud pump beside.
	TideProps.pipe(b, O, I, Vector3(0, -0.5, 0), Vector3(0, 14.6, 0), 0.13, st, 8)
	TideProps.pipe(b, O, I, Vector3(0, 7.2, 0), Vector3(0, 8.6, 0), 0.42, _m("ledger"), 10)
	TideProps.pipe(b, O, I, Vector3(0, 3.1, 0), Vector3(0, 3.7, 0), 0.6, _m("slate"), 12)
	TideProps.container(b, O, I, Vector3(-1.7, 4.3, -2.1), Vector3(2.8, 2.3, 1.9), _m("ledger"), Vector3.ZERO, 0.15)
	TideProps.box(b, O, I, Vector3(-1.7, 5.56, -2.1), Vector3(2.9, 0.2, 2.0), _m("snow"), Vector3.ZERO, 0.09)
	for k: int in 9:
		TideProps.box(b, O, I, Vector3(-5.9 + k * 0.32, 0.3 + k * 0.33, 0.2), Vector3(0.34, 0.06, 1.1), st, Vector3.ZERO, 0.01)
	for z: float in [-0.36, 0.76]:
		TideProps.pipe(b, O, I, Vector3(-6.2, -0.05, z), Vector3(-3.2, 3.02, z), 0.06, st, 6)
	TideProps.box(b, O, I, Vector3(0, 3.2, 0.9), Vector3(4.6, 0.24, 3.4), _m("snow"), Vector3.ZERO, 0.1)
	# Snow blown through the legs; ice where the water ran.
	heap(b, site, 1, Vector3(0.6, -0.1, 0.4), Vector3(4.0, 1.25, 3.5))
	heap(b, site, 2, Vector3(3.9, -0.15, -0.6), Vector3(3.3, 0.8, 2.6), 0.4)
	heap(b, site, 3, Vector3(-3.2, -0.15, 2.9), Vector3(2.4, 0.55, 1.9), 1.0)


## A fuel depot that has sunk: one tank down at an angle, one on its side, their pipes torn.
static func tanks(b: KitMesh.Builder, site: RimeHubSite) -> void:
	_tank(b, Vector3(-2.6, -1.1, 0), Basis(Vector3(0.35, 0, 1).normalized(), deg_to_rad(8.0)), 3.6, 7.4, _m("white"), _m("orange"))
	_tank(b, Vector3(3.1, 1.35, 3.0), Basis(Vector3(1, 0, 0.15).normalized(), deg_to_rad(-86.0)), 2.0, 6.4, _m("ledger"), _m("slate"))
	var bent := PackedVector3Array([Vector3(0.4, 0.9, 0.6), Vector3(1.7, 1.0, 0.2), Vector3(2.6, 1.9, -0.9), Vector3(3.3, 2.0, -1.2)])
	b.tube(_m("orange"), bent, 0.18, 10, 0.4)
	TideProps.pipe(b, O, I, Vector3(3.25, 1.99, -1.17), Vector3(3.42, 2.02, -1.26), 0.3, _m("steel"), 12)
	heap(b, site, 1, Vector3(-1.0, -0.25, 2.3), Vector3(5.2, 1.35, 3.0), 0.2)
	heap(b, site, 4, Vector3(1.9, -0.2, -1.6), Vector3(3.6, 1.0, 2.5), -0.3)
	heap(b, site, 2, Vector3(4.6, -0.3, 0.8), Vector3(2.6, 1.3, 4.2), 0.1)
	heap(b, site, 3, Vector3(-5.4, -0.2, -1.4), Vector3(2.4, 0.9, 3.2), 0.2)


static func _tank(b: KitMesh.Builder, at: Vector3, bs: Basis, r: float, h: float, paint: String, band: String) -> void:
	var t := Transform3D(bs, at)
	var prof := PackedVector3Array([Vector3(r, 0, 0.4), Vector3(r, h, 0.4), Vector3(r + 0.07, h + 0.05, 1), Vector3(r + 0.07, h + 0.17, 1), Vector3(r * 0.5, h + r * 0.17, 0), Vector3(0.001, h + r * 0.24, 0)])
	b.add(paint, KitMesh.lathe(prof, 30), t)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.001, 0.05, 0), Vector3(r, 0.05, 1)]), 30), t)
	for k: int in 4:
		var y: float = h * (0.12 + 0.25 * k)
		b.add(band if k == 3 else _m("steel"), KitMesh.lathe(PackedVector3Array([Vector3(r - 0.02, y, 0), Vector3(r + 0.06, y + 0.02, 1), Vector3(r + 0.06, y + (0.5 if k == 3 else 0.12), 1), Vector3(r - 0.02, y + (0.52 if k == 3 else 0.14), 0)]), 30), t)
	# A ladder with its hoops up the side, a hatch and a vent on the roof.
	for sd: float in [-0.24, 0.24]:
		TideProps.pipe(b, at, bs, Vector3(sd, 0.3, r + 0.2), Vector3(sd, h + 0.9, r + 0.2), 0.05, _m("steel"), 6)
	for k: int in int(h / 0.42):
		b.rod(_m("steel"), t * Vector3(-0.24, 0.5 + k * 0.42, r + 0.2), t * Vector3(0.24, 0.5 + k * 0.42, r + 0.2), 0.022, 5)
	TideProps.pipe(b, at, bs, Vector3(r * 0.35, h + r * 0.12, 0), Vector3(r * 0.35, h + r * 0.17 + 0.4, 0), 0.34, _m("steel"), 12)
	TideProps.pipe(b, at, bs, Vector3(-r * 0.4, h + r * 0.1, r * 0.2), Vector3(-r * 0.4, h + r * 0.17 + 0.8, r * 0.2), 0.09, _m("steel"), 8)


## The ice cutter: crawler tracks, a turning house, a long lattice boom with a toothed wheel resting where
## it last cut, a counterweight behind and a mast with stays over the top.
static func cutter(b: KitMesh.Builder, site: RimeHubSite) -> void:
	var st: String = _m("steel")
	for sz: float in [-1.0, 1.0]:
		TideProps.box(b, O, I, Vector3(0, 0.62, sz * 2.0), Vector3(5.4, 0.72, 0.8), "dark_steel", Vector3.ZERO, 0.12)
		for k: int in 5:
			TideProps.pipe(b, O, I, Vector3(-2.3 + k * 1.15, 0.52, sz * 2.0 - 0.5), Vector3(-2.3 + k * 1.15, 0.52, sz * 2.0 + 0.5), 0.46, st, 12)
		for k: int in 13:
			TideProps.box(b, O, I, Vector3(-2.88 + k * 0.48, 1.08, sz * 2.0), Vector3(0.38, 0.12, 1.15), st, Vector3.ZERO, 0.02)
			TideProps.box(b, O, I, Vector3(-2.88 + k * 0.48, 0.02, sz * 2.0), Vector3(0.38, 0.12, 1.15), st, Vector3.ZERO, 0.02)
		for e: float in [-1.0, 1.0]:
			for q: float in [-0.5, 0.0, 0.5]:
				TideProps.box(b, O, I, Vector3(e * (3.0 + 0.24 * (1.0 - absf(q) * 1.6)), 0.55 + q * 0.7, sz * 2.0), Vector3(0.12, 0.36, 1.15), st, Vector3(0, 0, -e * q * 90.0), 0.02)
	TideProps.box(b, O, I, Vector3(0, 1.2, 0), Vector3(3.2, 0.5, 4.2), _m("slate"), Vector3.ZERO, 0.06)
	TideProps.pipe(b, O, I, Vector3(0, 1.4, 0), Vector3(0, 1.9, 0), 1.5, st, 20)
	var up := Basis(Vector3.UP, 0.22)  # the house stands turned a little on its tracks
	TideProps.box(b, O, up, Vector3(-0.8, 2.05, 0), Vector3(6.2, 0.34, 3.4), _m("orange"), Vector3.ZERO, 0.06)
	TideProps.container(b, O, up, Vector3(-1.7, 3.3, 0), Vector3(3.6, 2.2, 2.9), _m("orange"), Vector3.ZERO, 0.12)
	TideProps.box(b, O, up, Vector3(-1.7, 4.56, 0), Vector3(3.7, 0.26, 3.0), _m("snow"), Vector3.ZERO, 0.11)
	TideProps.box(b, O, up, Vector3(1.2, 3.1, -1.05), Vector3(1.5, 1.8, 1.2), _m("ledger"), Vector3.ZERO, 0.08)
	TideProps.box(b, O, up, Vector3(1.97, 3.3, -1.05), Vector3(0.06, 0.95, 0.95), _m("glass"), Vector3(0, 0, -6), 0.02)
	TideProps.box(b, O, up, Vector3(1.2, 3.35, -1.67), Vector3(1.0, 0.8, 0.06), _m("glass"), Vector3.ZERO, 0.02)
	TideProps.box(b, O, up, Vector3(1.2, 4.08, -1.05), Vector3(1.6, 0.16, 1.3), _m("snow"), Vector3.ZERO, 0.07)
	TideProps.pipe(b, O, up, Vector3(-2.6, 4.4, 0.9), Vector3(-2.6, 5.5, 0.9), 0.13, st, 8)
	# Boom, wheel, counterweight.
	var root := Vector3(1.3, 2.7, 0.35)
	var tip := Vector3(10.2, 2.35, 0.35)
	TideProps.truss(b, O, up, root, tip, 1.1, 1.0, _m("orange"), 0.09, 0.75)
	TideProps.box(b, O, up, Vector3(5.7, 2.95, 0.35), Vector3(8.6, 0.08, 0.7), "rubber", Vector3(0, 0, -2.2), 0.02)
	var hub: Vector3 = tip + Vector3(0.7, -0.15, 0)
	for z: float in [-0.42, 0.42]:
		b.add(_m("steel"), KitMesh.lathe(PackedVector3Array([Vector3(1.75, -0.06, 1), Vector3(2.0, -0.06, 1), Vector3(2.0, 0.06, 1), Vector3(1.75, 0.06, 1), Vector3(1.75, -0.06, 1)]), 26), Transform3D(up, up * (hub + Vector3(0, 0, z))) * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), O))
		for k: int in 8:
			var a: float = TAU * k / 8.0
			TideProps.pipe(b, O, up, hub + Vector3(0, 0, z), hub + Vector3(cos(a) * 1.8, sin(a) * 1.8, z), 0.06, st, 6)
	TideProps.pipe(b, O, up, hub + Vector3(0, 0, -0.75), hub + Vector3(0, 0, 0.75), 0.3, _m("slate"), 12)
	for k: int in 10:
		var a: float = TAU * k / 10.0 + 0.16
		var d := Vector3(cos(a), sin(a), 0)
		TideProps.box(b, O, up, hub + d * 2.12, Vector3(0.62, 0.62, 1.0), _m("ledger"), Vector3(0, 0, rad_to_deg(a)), 0.05)
		for z: float in [-0.32, 0.0, 0.32]:
			TideProps.box(b, O, up, hub + d * 2.44 + Vector3(-d.y, d.x, 0) * 0.3 + Vector3(0, 0, z), Vector3(0.34, 0.1, 0.12), st, Vector3(0, 0, rad_to_deg(a) + 25.0), 0.01)
	TideProps.truss(b, O, up, Vector3(-3.4, 2.5, 0), Vector3(-6.8, 2.9, 0), 1.3, 0.9, _m("orange"), 0.09)
	TideProps.box(b, O, up, Vector3(-7.0, 2.6, 0), Vector3(1.5, 1.7, 2.4), _m("concrete"), Vector3.ZERO, 0.1)
	TideProps.box(b, O, up, Vector3(-7.0, 3.5, 0), Vector3(1.4, 0.2, 2.3), _m("snow"), Vector3.ZERO, 0.09)
	for z: float in [-0.9, 0.9]:
		TideProps.pipe(b, O, up, Vector3(0.2, 2.2, z), Vector3(-0.3, 8.4, z * 0.35), 0.13, _m("orange"), 8)
		TideProps.pipe(b, O, up, Vector3(-0.3, 8.3, z * 0.35), Vector3(-6.8, 3.4, z), 0.035, "dark_steel", 5)
		TideProps.pipe(b, O, up, Vector3(-0.3, 8.3, z * 0.35), Vector3(9.0, 3.1, 0.35 + z * 0.3), 0.035, "dark_steel", 5)
	TideProps.box(b, O, up, Vector3(-0.3, 8.45, 0), Vector3(0.5, 0.4, 1.0), _m("ledger"), Vector3.ZERO, 0.05)
	TideProps.box(b, O, up, Vector3(-0.05, 5.4, 0), Vector3(0.14, 0.14, 1.3), st, Vector3.ZERO, 0.02)
	heap(b, site, 1, Vector3(-0.8, -0.1, 2.5), Vector3(4.2, 1.0, 1.7))
	heap(b, site, 3, Vector3(0.6, -0.2, -2.3), Vector3(3.2, 0.7, 1.5), 0.2)
	heap(b, site, 2, up * Vector3(11.4, -0.15, 0.6), Vector3(2.6, 0.9, 1.9))


## The bare ribs of a growing dome, half full of snow; a few panes still hold.
static func dome(b: KitMesh.Builder, site: RimeHubSite) -> void:
	var r: float = 6.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	# An icosahedron with each face cut in four, pushed out to a ball.
	var g: float = (1.0 + sqrt(5.0)) * 0.5
	var v: Array[Vector3] = []
	for q: Vector3 in [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)]:
		v.append(q.normalized())
	var f: Array = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var done: Dictionary = {}
	for t: Array in f:
		var a: Vector3 = v[t[0]]
		var c: Vector3 = v[t[1]]
		var e: Vector3 = v[t[2]]
		var ac: Vector3 = (a + c).normalized()
		var ce: Vector3 = (c + e).normalized()
		var ea: Vector3 = (e + a).normalized()
		for tri: Array in [[a, ac, ea], [ac, c, ce], [ea, ce, e], [ac, ce, ea]]:
			var mid: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
			if mid.y < -0.12:
				continue
			var gone: bool = mid.normalized().dot(Vector3(0.55, 0.72, 0.42).normalized()) > 0.83
			for k: int in 3:
				var p: Vector3 = tri[k]
				var q: Vector3 = tri[(k + 1) % 3]
				var key: Vector3i = Vector3i(((p + q) * 100.0).round())
				if done.has(key) or (gone and rng.randf() < 0.6):
					continue
				done[key] = true
				b.rod(_m("white"), p * r, q * r, 0.075, 6)
				b.add(_m("steel"), KitMesh.bevel_cylinder(0.17, 0.12, 0.02, 8), KitMesh.look_y(p * (r - 0.04), p))
			if not gone and rng.randf() < 0.3:
				var n: Vector3 = mid.normalized()
				var pane := PackedVector3Array()
				for p: Vector3 in tri:
					pane.append(p.lerp(mid, 0.07) * (r - 0.02))
				b.add("paint:#a9c3cf", _pane(pane, n))
	b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(r + 0.35, -1.2, 0), Vector3(r + 0.35, 0.42, 1), Vector3(r + 0.25, 0.5, 1), Vector3(r - 0.35, 0.5, 1), Vector3(r - 0.4, 0.2, 0)]), 36))
	# A lock with its door gone, where the crews went in.
	TideProps.container(b, O, I, Vector3(0, 1.3, r + 0.7), Vector3(2.2, 2.6, 2.6), _m("orange"), Vector3.ZERO, 0.1)
	TideProps.box(b, O, I, Vector3(0, 1.2, r + 2.06), Vector3(1.2, 2.1, 0.08), "dark_steel", Vector3.ZERO, 0.03)
	TideProps.box(b, O, I, Vector3(0, 2.72, r + 0.7), Vector3(2.2, 0.24, 2.6), _m("snow"), Vector3.ZERO, 0.1)
	heap(b, site, 1, Vector3(-0.8, -0.1, -0.6), Vector3(5.0, 1.9, 4.6))
	heap(b, site, 2, Vector3(3.6, -0.15, 2.9), Vector3(3.7, 1.35, 3.0), 0.6)
	heap(b, site, 3, Vector3(5.6, -0.2, -2.0), Vector3(2.7, 0.8, 3.4))


static func _pane(p: PackedVector3Array, n: Vector3) -> Array:
	var o: Vector3 = n * 0.05
	var pts := PackedVector3Array([p[0] + o, p[1] + o, p[2] + o, p[0], p[1], p[2]])
	var nrm := PackedVector3Array([n, n, n, -n, -n, -n])
	var cols := PackedColorArray()
	cols.resize(6)
	cols.fill(Color(0.25, 1.0, 0.5))
	var uvs := PackedVector2Array()
	uvs.resize(6)
	var idx := PackedInt32Array([0, 1, 2, 3, 5, 4])
	if (p[1] - p[0]).cross(p[2] - p[0]).dot(n) > 0.0:
		idx = PackedInt32Array([0, 2, 1, 3, 4, 5])
	return [pts, nrm, cols, uvs, idx]


## Cargo boxes dropped off a sledge train and drifted over.
static func boxes(b: KitMesh.Builder, site: RimeHubSite) -> void:
	TideProps.container(b, O, I, Vector3(-1.2, 0.95, 0), Vector3(6.0, 2.5, 2.4), _m("orange"), Vector3(4, 8, -5), 0.06)
	TideProps.container(b, O, I, Vector3(1.0, 3.2, -0.4), Vector3(6.0, 2.5, 2.4), _m("white"), Vector3(-3, 27, 7), 0.1)
	TideProps.container(b, O, I, Vector3(4.3, 0.55, 2.0), Vector3(4.4, 2.4, 2.4), _m("navy"), Vector3(14, -38, 9), 0.16)
	TideProps.box(b, O, I, Vector3(0.85, 4.56, -0.4), Vector3(5.6, 0.24, 2.3), _m("snow"), Vector3(-3, 27, 7), 0.11)
	TideProps.box(b, O, I, Vector3(4.0, 1.85, 2.0), Vector3(3.6, 0.22, 2.0), _m("snow"), Vector3(14, -38, 9), 0.1)
	KitProps.crate(b, Transform3D(Basis(Vector3.UP, 0.5), Vector3(-3.3, -0.05, 2.1)), Vector3(1.0, 0.8, 0.9), _m("timber"))
	KitProps.crate(b, Transform3D(Basis(Vector3.UP, -0.2) * Basis(Vector3.RIGHT, 0.3), Vector3(-2.0, -0.1, 2.5)), Vector3(0.8, 0.7, 0.8), _m("timber2"))
	heap(b, site, 1, Vector3(1.5, -0.2, 1.9), Vector3(4.2, 1.15, 2.1), -0.2)
	heap(b, site, 2, Vector3(-3.0, -0.2, -1.4), Vector3(3.0, 1.1, 1.8), 0.2)
	heap(b, site, 4, Vector3(4.5, -0.25, -0.6), Vector3(2.6, 0.95, 2.5))


## Spare lengths for the heat main, stacked between posts and never used.
static func spare_pipe(b: KitMesh.Builder, site: RimeHubSite) -> void:
	var r: float = 0.46
	for lay: int in 3:
		for k: int in 4 - lay:
			if lay == 2 and k == 1:
				continue
			var z: float = (k - (3 - lay) * 0.5) * r * 2.04
			var y: float = 0.25 + r + lay * r * 1.76
			var x: float = [0.0, 0.25, -0.2, 0.1][(k + lay * 2) % 4]
			_length(b, Vector3(x - 4.2, y, z), Vector3(x + 4.2, y, z), r)
	_length(b, Vector3(-3.1, r - 0.12, 2.75), Vector3(4.9, r - 0.05, 3.9), r)  # one has rolled off
	for x: float in [-2.8, 2.8]:
		TideProps.box(b, O, I, Vector3(x, 0.1, 0), Vector3(0.3, 0.3, 4.5), _m("timber2"), Vector3.ZERO, 0.03)
		for sd: float in [-1.0, 1.0]:
			TideProps.box(b, O, I, Vector3(x, 0.7, sd * 2.05), Vector3(0.2, 2.3, 0.2), _m("steel"), Vector3(sd * 4.0, 0, 0), 0.02)
	heap(b, site, 1, Vector3(0.4, 2.0, 0.1), Vector3(3.6, 0.42, 0.75))
	heap(b, site, 2, Vector3(0.8, -0.2, 2.0), Vector3(4.4, 0.75, 1.6), -0.1)
	heap(b, site, 3, Vector3(-0.6, -0.2, -2.0), Vector3(3.9, 0.65, 1.2))


static func _length(b: KitMesh.Builder, p: Vector3, q: Vector3, r: float) -> void:
	TideProps.pipe(b, O, I, p, q, r, _m("orange"), 16)
	var d: Vector3 = (q - p).normalized()
	for e: Vector3 in [p, q]:
		var out: Vector3 = d if e == q else -d
		TideProps.pipe(b, O, I, e - out * 0.34, e + out * 0.02, r + 0.05, _m("slate"), 16)
		TideProps.pipe(b, O, I, e, e + out * 0.03, r * 0.74, "rubber", 14)


## A snow fence: leaning slats wired between posts, the drift it was put up to catch lying behind it.
static func fence(b: KitMesh.Builder, site: RimeHubSite) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	for p: int in 4:
		var x: float = -3.75 + p * 2.5
		var lean := Basis(Vector3.RIGHT, deg_to_rad([6.0, 11.0, 4.0, 17.0][p]))
		var o := Vector3(x, 0.0, 0)
		TideProps.pipe(b, o, lean, Vector3(-1.2, -0.7, 0), Vector3(-1.2, 1.75, 0), 0.06, _m("steel"), 6)
		for y: float in [0.42, 1.42]:
			TideProps.box(b, o, lean, Vector3(0, y, 0.05), Vector3(2.46, 0.07, 0.04), _m("timber2"), Vector3.ZERO, 0.01)
		for k: int in 14:
			if rng.randf() < 0.13:
				continue
			var hh: float = 1.5 + rng.randf_range(-0.06, 0.09)
			TideProps.box(b, o, lean, Vector3(-1.1 + k * 0.17, 0.1 + hh * 0.5, 0), Vector3(0.085, hh, 0.025), _m("timber" if k % 3 else "timber2"), Vector3(0, 0, rng.randf_range(-2.5, 2.5)), 0.006)
	TideProps.pipe(b, O, I, Vector3(5.05, -0.7, 0.0), Vector3(5.05, 1.6, 0.35), 0.06, _m("steel"), 6)
	heap(b, site, 1, Vector3(-1.4, -0.16, 1.7), Vector3(4.4, 0.95, 1.55), 0.05)
	heap(b, site, 3, Vector3(2.9, -0.18, 1.9), Vector3(3.1, 0.75, 1.9), -0.1)


# --- Solid parts -------------------------------------------------------------------------------

## Boxes that fill a shape from the ground to over Lumi's head, one for each of n slices along its longer
## side: [[middle, size], ...]. The thin edge of a drift (under `from` metres) is walked over.
static func solids(m: Mesh, n: int, from: float = 0.75, top: float = 5.0) -> Array:
	var pts := PackedVector3Array()
	for s: int in m.get_surface_count():
		var a: Array = m.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for i: int in range(0, ix.size(), 3):
			# Points along each edge too, so a long wall counts in every slice it crosses.
			for e: int in 3:
				var p: Vector3 = v[ix[i + e]]
				var q: Vector3 = v[ix[i + (e + 1) % 3]]
				var k: int = maxi(1, int(ceil(p.distance_to(q) / 0.5)))
				for t: int in k:
					var x: Vector3 = p.lerp(q, float(t) / k)
					if x.y >= from and x.y <= 3.2:
						pts.append(x)
	if pts.is_empty():
		return []
	var lo: Vector3 = pts[0]
	var hi: Vector3 = pts[0]
	for p: Vector3 in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	var along: int = Vector3.AXIS_X if hi.x - lo.x >= hi.z - lo.z else Vector3.AXIS_Z
	var over: int = Vector3.AXIS_Z if along == Vector3.AXIS_X else Vector3.AXIS_X
	var step: float = (hi[along] - lo[along]) / n
	var out: Array = []
	for k: int in n:
		var a: float = INF
		var z: float = -INF
		for p: Vector3 in pts:
			if clampi(int((p[along] - lo[along]) / step), 0, n - 1) == k:
				a = minf(a, p[over])
				z = maxf(z, p[over])
		if z - a < 0.1:
			continue
		var mid := Vector3.ZERO
		mid[along] = lo[along] + step * (k + 0.5)
		mid[over] = (a + z) * 0.5
		mid.y = (top - 1.5) * 0.5
		var size := Vector3.ONE * (top + 1.5)
		size[along] = step + 0.02
		size[over] = z - a
		out.append([mid, size])
	return out
