extends RefCounted
## [late] The Ice Run (ice_run.gd): the trough of blue ice, the timber cradle under it, the trestles, the ice block with
## the tunnel and the snow bank of the run-out. All of it follows ice_run_path.gd.

const Path := preload("ice_run_path.gd")
const Geo := preload("ice_run_mesh.gd")

const R: float = 1.7            # the bed's hollow, across
const THICK: float = 0.22
const TIMBER := Color(0.3, 0.165, 0.09, 0.3)
const TIMBER_PALE := Color(0.44, 0.29, 0.17, 0.3)
const ORANGE := Color(0.84, 0.31, 0.05, 0.0)
const RUST := Color(0.3, 0.11, 0.055, 0.0)
const STONE := Color(0.42, 0.46, 0.5, 0.0)
const GLOBE_R: float = 1600.0
const DEEP: float = 1.7         # footings go this far under the ground's own fall
## Where the trestles stand, metres along the line: chosen so that no leg comes within 3 m of a lower stretch.
const BENTS: Array[float] = [12.0, 23.2, 34.4, 45.6, 56.8, 68.0, 76.2, 87.4, 95.1, 106.3, 117.5, 128.7, 139.9, 151.1, 162.3, 173.5, 184.7, 195.9,
	207.1, 218.3, 227.0, 238.7, 249.9, 261.1, 272.3, 283.5, 319.0, 330.0, 341.0, 352.0, 363.0, 374.0, 385.0, 396.0]
const CAP_Y: float = -0.86      # the head of a trestle, under the bed
const CAP_X: float = 1.45
const BATTER: float = 0.07
const BERG := Vector2(294.5, 308.5)  # the ice block: from, to along the line
const BERG_C := Vector2(0.0, 1.7)    # the middle of its tunnel over the line
const BORE := Vector2(2.45, 2.4)
const BANK_FROM: float = 392.0       # the snow bank carries the trough from here


## The round planet's ground at (x, z), before its bumps.
static func ground(x: float, z: float) -> float:
	return -(x * x + z * z) / (2.0 * GLOBE_R)


static func on_ground(p: Vector3) -> Vector3:
	return Vector3(p.x, ground(p.x, p.z), p.z)


# --- the trough ---------------------------------------------------------------------------------------

## How much of its walls the trough has at `s`: they come up at the start and sink into the deck at the end.
static func _open(s: float) -> float:
	return lerpf(0.45, 1.0, smoothstep(0.0, 5.0, s)) * lerpf(1.0, 0.36, smoothstep(Path.length() - 9.0, Path.length() - 1.0, s))


## One wall from the bed's middle up, in the line's own frame: [points, normals (into the trough), metres]. `q` 0 to
## 1: how far this is the high outer wall of a bend; under 0 the low inner one.
static func _wall(q: float, open: float, k: int) -> Array:
	var up: float = maxf(q, 0.0)
	var a1: float = deg_to_rad(lerpf(62.0, 26.0, up) if q >= 0.0 else lerpf(62.0, 80.0, -q)) * open
	var l1: float = R * a1
	var l2: float = 2.05 * up * open
	var bend: float = deg_to_rad(16.0) * up
	var p := PackedVector2Array()
	var nn := PackedVector2Array()
	var m := PackedFloat32Array()
	for i: int in range(0, k + 1):
		var l: float = (l1 + l2) * i / k
		var a: float = minf(l, l1) / R
		var at := Vector2(sin(a), 1.0 - cos(a)) * R
		if l > l1 and l2 > 0.001:
			var e: float = l - l1
			var a2: float = a1 + bend * e / l2
			var am: float = (a1 + a2) * 0.5
			at += Vector2(cos(am), sin(am)) * e
			a = a2
		p.append(at)
		nn.append(Vector2(-sin(a), cos(a)))
		m.append(l)
	return [p, nn, m]


## The cut through the trough at `s` as one line from the left rim's inside round to the right and back underneath:
## [points, normals, uv (0, metres), uv2]. A bend's cuts are shared.
static func _cut(s: float, k: int, cache: Dictionary) -> Array:
	var b: float = roundf(Path.bank(s) * 40.0) / 40.0
	var o: float = roundf(_open(s) * 50.0) / 50.0
	var key := Vector2(b, o)
	if cache.has(key):
		return cache[key]
	var q: float = clampf(absf(b) / 0.95, 0.0, 1.0)
	var out_side: float = -1.0 if b > 0.0 else 1.0
	var w: Array = [_wall(q if out_side < 0.0 else -q, o, k), _wall(q if out_side > 0.0 else -q, o, k)]
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var add := func(at: Vector2, nn: Vector2, m: float, face: float, across: float) -> void:
		p.append(Vector3(at.x, at.y, 0))
		n.append(Vector3(nn.x, nn.y, 0))
		u.append(Vector2(0, m))
		u2.append(Vector2(face, across))
	for i: int in range(k, -1, -1):
		var a: Vector2 = w[0][0][i]
		var a2: Vector2 = w[0][1][i]
		add.call(Vector2(-a.x, a.y), Vector2(-a2.x, a2.y), -w[0][2][i], 0.0, -float(i) / k)
	for i: int in range(1, k + 1):
		add.call(w[1][0][i], w[1][1][i], w[1][2][i], 0.0, float(i) / k)
	for sd: int in 2:  # the right lip and the outside from there down to the middle, then up to the left lip
		var sx: float = 1.0 if sd == 0 else -1.0
		var ws: Array = w[1 - sd]
		var top: Vector2 = ws[0][k]
		var nn: Vector2 = ws[1][k]
		var up := Vector2(nn.y, -nn.x)
		var lip: Array = []
		for j: int in 5:
			var a: float = PI * j / 4.0
			lip.append([top + nn * (0.03 - (THICK + 0.06) * (0.5 - 0.5 * cos(a))) + up * (0.13 * sin(a) + 0.01), (nn * cos(a) + up * sin(a)).normalized()])
		var under: Array = []
		for i: int in range(k, -1, -2 if k % 2 == 0 else -1):
			var th: float = THICK + 0.1 * (1.0 - float(i) / k)
			under.append([ws[0][i] - ws[1][i] * th, -ws[1][i], ws[2][i], float(i) / k])
		if sd == 0:
			for l: Array in lip:
				add.call(l[0], l[1], ws[2][k], 1.0, 1.0)
			for l: Array in under:
				add.call(l[0], l[1], l[2], 2.0, l[3])
		else:
			for i: int in range(under.size() - 1, -1, -1):
				var l: Array = under[i]
				add.call(Vector2(l[0].x * sx, l[0].y), Vector2(l[1].x * sx, l[1].y), -l[2], 2.0, -l[3])
			for i: int in range(4, -1, -1):
				var l: Array = lip[i]
				add.call(Vector2(l[0].x * sx, l[0].y), Vector2(l[1].x * sx, l[1].y), -ws[2][k], 1.0, -1.0)
	cache[key] = [p, n, u, u2]
	return cache[key]


static func trough(parent: Node3D, mat: Material, low: bool) -> void:
	var k: int = 6 if low else 8
	var cache: Dictionary = {}
	var total: float = Path.length()
	var runs: int = 5
	for r: int in runs:
		var g := Geo.new()
		var a: float = total * r / runs
		var b: float = total * (r + 1) / runs
		var m: int = roundi((b - a) / (2.0 if low else 1.35))
		var w: int = 0
		for i: int in m + 1:
			var s: float = lerpf(a, b, float(i) / m)
			var f: Transform3D = Path.frame(s)
			var q: Array = _cut(s, k, cache)
			g.v.append_array(f * (q[0] as PackedVector3Array))
			g.n.append_array(Transform3D(f.basis, Vector3.ZERO) * (q[1] as PackedVector3Array))
			g.uv.append_array(Transform2D(0.0, Vector2(s, 0)) * (q[2] as PackedVector2Array))
			g.uv2.append_array(q[3])
			w = q[0].size()
		g.cust.resize(g.v.size())
		g.rows(0, w, m + 1, false)
		var mi := MeshInstance3D.new()
		mi.name = "Trough%d" % r
		mi.mesh = g.commit(true)
		mi.material_override = mat
		mi.set_meta("no_collide", true)
		parent.add_child(mi)


# --- the timber under it ------------------------------------------------------------------------------

## The highest point of the outer wall's back at `s`, in the line's frame, and which side it is.
static func outer_rim(s: float) -> Vector3:
	var b: float = Path.bank(s)
	var q: float = clampf(absf(b) / 0.95, 0.0, 1.0)
	var w: Array = _wall(q, _open(s), 4)
	var p: Vector2 = w[0][4] - w[1][4] * (THICK + 0.04)
	return Vector3(-p.x if b > 0.0 else p.x, p.y, 0.0)


## Sleepers, risers and stringers: the ice lies in them as in a boat's ribs.
static func cradle(g: Geo, low: bool) -> void:
	var step: float = 3.2 if not low else 5.0
	var s: float = 1.6
	var end: float = BANK_FROM + 6.0
	var last: Transform3D
	var first: bool = true
	while s < end:
		var f: Transform3D = Path.frame(s)
		g.paint = TIMBER
		g.beam(f * Vector3(-1.5, -0.5, 0), f * Vector3(1.5, -0.5, 0), 0.2, 0.2, f.basis.z, low)
		var b: float = Path.bank(s)
		var q: float = clampf(absf(b) / 0.95, 0.0, 1.0)
		var out_side: float = -1.0 if b > 0.0 else 1.0
		for sx: float in [-1.0, 1.0]:
			var high: bool = sx == out_side and q > 0.12
			var w: Array = _wall(q if high else 0.0, 1.0, 4)
			var a: Vector2 = w[0][3] - w[1][3] * (THICK + 0.07)
			g.beam(f * Vector3(sx * 1.32, -0.5, 0), f * Vector3(sx * a.x, a.y + 0.1, 0), 0.16, 0.16, f.basis.z, true)
			if high and q > 0.35:
				var m: Vector2 = w[0][2] - w[1][2] * (THICK + 0.07)
				g.beam(f * Vector3(sx * 0.5, -0.5, 0), f * Vector3(sx * m.x, m.y, 0), 0.13, 0.13, f.basis.z, true)
		if not first:
			g.paint = RUST
			for sx: float in [-0.95, 0.95]:
				g.beam(last * Vector3(sx, -0.68, 0), f * Vector3(sx, -0.68, 0), 0.2, 0.26, f.basis.x, true)
			# A steel strap along the back of the high wall holds the blocks together.
			if not low and q > 0.3 and Path.bank(s - step) * b > 0.0 and absf(Path.bank(s - step)) > 0.28:
				g.beam(last * outer_rim(s - step) + last.basis.y * -0.42, f * outer_rim(s) + f.basis.y * -0.42, 0.07, 0.16, f.basis.x, true)
		last = f
		first = false
		s += step


## The four points of a trestle at `s`: its head's ends and its feet on the ground, left and right.
static func bent(s: float) -> Array[Vector3]:
	var f: Transform3D = Path.frame(s)
	var out: Array[Vector3] = []
	var side: Vector3 = (f.basis.x * Vector3(1, 0, 1)).normalized()
	var feet: Array[Vector3] = []
	for sx: float in [-1.0, 1.0]:
		var top: Vector3 = f * Vector3(sx * CAP_X, CAP_Y, 0)
		out.append(top)
		feet.append(on_ground(top + side * sx * (0.25 + BATTER * top.y)))
	out.append_array(feet)
	return out


static func trestles(g: Geo, low: bool) -> void:
	var prev: Array[Vector3] = []
	var prev_s: float = -100.0
	for s: float in BENTS:
		var f: Transform3D = Path.frame(s)
		var q: Array[Vector3] = bent(s)
		var along: Vector3 = (f.basis.z * Vector3(1, 0, 1)).normalized()
		var side: Vector3 = (f.basis.x * Vector3(1, 0, 1)).normalized()
		var h: float = minf(q[0].y - q[2].y, q[1].y - q[3].y)
		var th: float = clampf(0.36 + h * 0.008, 0.36, 0.56)
		g.paint = TIMBER
		# The head: two timbers either side of the legs.
		for e: float in [-1.0, 1.0]:
			var o: Vector3 = f.basis.z * e * (th * 0.5 + 0.1)
			g.beam(f * Vector3(-CAP_X - 0.4, CAP_Y, 0) + o, f * Vector3(CAP_X + 0.4, CAP_Y, 0) + o, 0.2, 0.34, f.basis.z)
		var leg := func(i: int, y: float) -> Vector3:
			return q[i].lerp(q[i + 2], clampf((q[i].y - y) / (q[i].y - q[i + 2].y), 0.0, 1.2))
		for i: int in 2:
			g.paint = TIMBER
			g.beam(q[i] + (q[i] - q[i + 2]).normalized() * 0.3, q[i + 2] + (q[i + 2] - q[i]).normalized() * 0.5, th, th, along)
			_foot(g, q[i + 2], th, side)
		# Level by level: a pair of walers and a cross, bays higher than they are wide.
		var top_y: float = minf(q[0].y, q[1].y) - 0.35
		var base_y: float = maxf(q[2].y, q[3].y) + 0.9
		var bays: int = maxi(1, roundi((top_y - base_y) / 4.6)) if top_y - base_y > 1.6 else 0
		for k: int in bays + 1:
			var y: float = lerpf(base_y, top_y, float(k) / maxi(bays, 1))
			var a: Vector3 = leg.call(0, y)
			var b: Vector3 = leg.call(1, y)
			var x: Vector3 = (b - a).normalized()
			if bays == 0:
				break
			g.paint = TIMBER
			for e: float in ([-1.0, 1.0] if not low else [1.0]):
				g.beam(a - x * 0.42 + along * e * (th * 0.5 + 0.07), b + x * 0.42 + along * e * (th * 0.5 + 0.07), 0.16, 0.36, along, true)
			g.paint = ORANGE
			for p: Vector3 in [a, b]:  # iron collars
				g.box(Vector3(th + 0.09, 0.36, th + 0.09), Transform3D(Basis(side, Vector3.UP, side.cross(Vector3.UP)), p + Vector3(0, -0.36, 0)))
			if k < bays:
				var y1: float = lerpf(base_y, top_y, float(k + 1) / bays)
				g.paint = TIMBER_PALE
				g.beam(a + along * 0.11, leg.call(1, y1) + along * 0.11, 0.18, 0.26, along, true)
				g.beam(b - along * 0.11, leg.call(0, y1) - along * 0.11, 0.18, 0.26, along, true)
		# The outer end of a leaning head stands high: a post inside carries it.
		if absf(Path.bank(s)) > 0.3:
			var hi: int = 0 if q[0].y > q[1].y else 1
			g.paint = TIMBER_PALE
			g.beam(leg.call(1 - hi, top_y), f * Vector3((-1.0 if hi == 0 else 1.0) * 0.55, CAP_Y, 0), 0.18, 0.2, along, true)
		# Long timbers from trestle to trestle, with struts up to the bed: the row stands as one.
		if not prev.is_empty() and s - prev_s < 13.0 and h > 9.5:
			for i: int in 2:
				var y2: float = minf(q[i].y, prev[i].y) - 4.9
				var a2: Vector3 = leg.call(i, y2)
				var b2: Vector3 = prev[i].lerp(prev[i + 2], (prev[i].y - y2) / (prev[i].y - prev[i + 2].y))
				g.paint = TIMBER
				g.beam(a2, b2, 0.18, 0.28, side, true)
				var m: Transform3D = Path.frame((s + prev_s) * 0.5)
				var up: Vector3 = m * Vector3(-0.95 if i == 0 else 0.95, -0.82, 0)
				g.paint = TIMBER_PALE
				g.beam(a2, up, 0.16, 0.2, side, true)
				g.beam(b2, up, 0.16, 0.2, side, true)
		prev = q
		prev_s = s


## An iron shoe on a block of stone, deep in the ground.
static func _foot(g: Geo, p: Vector3, th: float, side: Vector3) -> void:
	var b := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	g.paint = STONE
	g.block(Vector3(th + 0.75, th + 0.75, DEEP + 0.42), Transform3D(b * Basis(Vector3.RIGHT, -PI * 0.5), p + Vector3(0, (0.42 - DEEP) * 0.5, 0)))
	g.paint = ORANGE
	g.box(Vector3(th + 0.24, 0.5, th + 0.24), Transform3D(b, p + Vector3(0, 0.62, 0)))


# --- the ice block --------------------------------------------------------------------------------------

static func _h(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)


## A great block of clear ice with the run through the middle: broken faces outside, a smooth round bore inside.
static func berg(parent: Node3D, mat: Material, low: bool) -> void:
	var g := Geo.new()
	var m: int = 18 if low else 26
	var k: int = 6 if low else 9
	var ring := func(i: int, inner: bool) -> PackedVector3Array:
		var t: float = float(i) / k
		var s: float = lerpf(BERG.x, BERG.y, t)
		var f: Transform3D = Path.frame(s)
		var flat := Transform3D(Basis(f.basis.z.cross(Vector3.UP).normalized() * -1.0, Vector3.UP, (f.basis.z * Vector3(1, 0, 1)).normalized()), f.origin)
		var out := PackedVector3Array()
		var gy: float = ground(f.origin.x, f.origin.z) - f.origin.y - 1.9
		for j: int in m:
			var a: float = TAU * (j + 0.5) / m
			var d := Vector2(sin(a), -cos(a))
			var p: Vector2
			if inner:
				p = BERG_C + d * BORE
				# The mouths open like a trumpet.
				p += d * 0.35 * pow(absf(t * 2.0 - 1.0), 6.0)
			else:
				var j2: int = j / 2  # facets two steps wide
				var wide: float = 4.0 + 0.9 * _h(j2, i * 0.31) - 0.9 * pow(absf(t * 2.0 - 1.0), 3.0)
				var tall: float = 4.4 + 1.5 * _h(j2 + 7.0, floorf(i * 0.5)) + 1.3 * sin(t * PI) - (1.3 if t > 0.7 else 0.0)
				p = BERG_C + Vector2(d.x * wide * 1.12, d.y * tall)
				if d.y < 0.2:
					# Straight down into the ground, a little wider at the foot.
					var c: float = clampf((0.2 - d.y) / 1.2, 0.0, 1.0)
					var x: float = signf(d.x) * minf(absf(d.x) * 2.2, 1.0) * (wide + 0.5 * c)
					p = Vector2(x, lerpf(BERG_C.y + 0.2 * tall, gy, smoothstep(0.0, 0.75, c)))
			var z: float = 0.0
			if not inner and (i == 0 or i == k):
				z = (_h(j, i + 3.0) - 0.4) * 0.8
			out.append(flat * Vector3(p.x, p.y, z))
		return out
	var o_prev: PackedVector3Array = ring.call(0, false)
	var i_prev: PackedVector3Array = ring.call(0, true)
	var ends: Array = [[o_prev, i_prev]]
	for i: int in range(1, k + 1):
		var o: PackedVector3Array = ring.call(i, false)
		var n: PackedVector3Array = ring.call(i, true)
		var mid: Vector3 = Path.frame(lerpf(BERG.x, BERG.y, (i - 0.5) / k)) * Vector3(0, BERG_C.y, 0)
		for j: int in m:
			var j1: int = (j + 1) % m
			_facet(g, o_prev[j], o_prev[j1], o[j1], o[j], mid, 1.0)
			_facet(g, i_prev[j], i_prev[j1], n[j1], n[j], mid, -1.0)
		o_prev = o
		i_prev = n
	ends.append([o_prev, i_prev])
	for e: int in 2:
		var away: Vector3 = Path.frame(lerpf(BERG.x, BERG.y, 0.5)).origin
		for j: int in m:
			var j1: int = (j + 1) % m
			var o: PackedVector3Array = ends[e][0]
			var n: PackedVector3Array = ends[e][1]
			var out: Vector3 = Path.frame(BERG.x if e == 0 else BERG.y).basis.z * (1.0 if e == 0 else -1.0)
			var a: Vector3 = n[j].lerp(o[j], 0.35 + 0.3 * _h(j, e + 1.0)) + out * (0.15 + 0.75 * _h(j, e + 5.0))
			var b: Vector3 = n[j1].lerp(o[j1], 0.35 + 0.3 * _h(j1, e + 1.0)) + out * (0.15 + 0.75 * _h(j1, e + 5.0))
			_facet(g, o[j], o[j1], b, a, away, 1.0)
			_facet(g, a, b, n[j1], n[j], away, 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "IceBlock"
	mi.mesh = g.commit(true)
	mi.material_override = mat
	parent.add_child(mi)


## A flat broken face (two triangles, each with its own way of facing) that looks away from `mid` (or at it).
static func _facet(g: Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, mid: Vector3, out: float) -> void:
	for t: Array in [[a, b, c], [a, c, d]]:
		var nn: Vector3 = (t[1] - t[0]).cross(t[2] - t[0])
		if nn.length_squared() < 1e-6:
			continue
		nn = nn.normalized()
		var s: int = g.v.size()
		var flip: bool = nn.dot((t[0] + t[1] + t[2]) / 3.0 - mid) * out < 0.0
		if flip:
			nn = -nn
		for p: Vector3 in t:
			g._vert(p, nn)
		g.idx.append_array([s, s + 1, s + 2] if flip else [s, s + 2, s + 1])


## Rings of light in the bore, a hand's breadth into the ice.
static func bore_lights(g: Geo) -> void:
	for i: int in 5:
		var s: float = lerpf(BERG.x + 1.4, BERG.y - 1.4, i / 4.0)
		var f: Transform3D = Path.frame(s)
		var p := PackedVector3Array()
		for j: int in 19:
			var a: float = lerpf(-2.0, 2.0, j / 18.0)
			p.append(f * Vector3(BERG_C.x + sin(a) * (BORE.x - 0.02), BERG_C.y + cos(a) * (BORE.y - 0.02), 0))
		var from: int = g.v.size()
		g.tube(p, 0.075, 0.075, 6)
		for q: int in range(from, g.v.size()):
			g.uv[q] = Vector2(s, 0)


# --- the run-out ------------------------------------------------------------------------------------------

## A bank of packed snow carries the trough over its last metres: [left foot, left shoulder, middle, right ...].
static func bank_cut(s: float) -> PackedVector3Array:
	var f: Transform3D = Path.frame(s)
	var side: Vector3 = (f.basis.x * Vector3(1, 0, 1)).normalized()
	var b: float = Path.bank(s)
	var q: float = clampf(absf(b) / 0.95, 0.0, 1.0)
	var o: float = _open(s)
	var grow: float = smoothstep(BANK_FROM - 1.0, BANK_FROM + 10.0, s)
	var out := PackedVector3Array()
	for sx: float in [-1.0, 1.0]:
		var outer: bool = (b > 0.0) == (sx < 0.0)
		var w: Array = _wall(q if outer else -q, o, 6)
		var i: int = 5 if o > 0.9 else 6
		var a: Vector2 = w[0][i] - w[1][i] * THICK
		var p: Vector3 = f * Vector3(sx * a.x, a.y - 0.1, 0)
		var low: Vector3 = f * Vector3(sx * 1.1, -0.35, 0)
		p = low.lerp(p, grow)
		var n1: float = sin(s * 0.83 + sx) * 0.5 + sin(s * 0.31 + 2.0 * sx) * 0.5
		var shoulder: Vector3 = p + side * sx * (0.42 + 0.12 * n1)
		shoulder.y -= 0.06
		var gy: float = ground(p.x, p.z)
		var h: float = maxf(shoulder.y - gy, 0.2)
		var mid: Vector3 = shoulder + side * sx * (h * 0.36 + 0.1 + 0.1 * n1)
		mid.y = gy + h * (0.52 + 0.06 * n1)
		var foot: Vector3 = shoulder + side * sx * (h * 0.86 + 0.35 + 0.15 * n1)
		foot.y = gy + 0.02
		var deep: Vector3 = foot + side * sx * 0.5
		deep.y = gy - 1.3
		var q4: Array[Vector3] = [deep, foot, mid, shoulder, p]
		if sx < 0.0:
			for v: Vector3 in q4:
				out.append(v)
			out.append(f * Vector3(0, -0.36, 0))
		else:
			for j: int in range(4, -1, -1):
				out.append(q4[j])
	return out


static func bank(parent: Node3D) -> void:
	var g := Geo.new()
	var to: float = Path.length() - 1.2
	var m: int = roundi((to - BANK_FROM) / 1.5)
	var cuts: Array[PackedVector3Array] = []
	for i: int in m + 1:
		cuts.append(bank_cut(lerpf(BANK_FROM, to, float(i) / m)))
	var w: int = cuts[0].size()
	for i: int in m + 1:
		for j: int in w:
			var t: Vector3 = cuts[mini(i + 1, m)][j] - cuts[maxi(i - 1, 0)][j]
			var x: Vector3 = cuts[i][mini(j + 1, w - 1)] - cuts[i][maxi(j - 1, 0)]
			var nn: Vector3 = x.cross(t).normalized()
			g._vert(cuts[i][j], nn if nn.y >= 0.0 else -nn)
	g.rows(0, w, m + 1, false)
	# Its blunt ends.
	for e: int in 2:
		var s: int = g.v.size()
		for p: Vector3 in cuts[0 if e == 0 else m]:
			g._vert(p, Path.frame(BANK_FROM).basis.z if e == 0 else -Path.frame(to).basis.z)
		for j: int in range(1, w - 1):
			g.idx.append_array([s, s + j, s + j + 1] if e == 0 else [s, s + j + 1, s + j])
	var mi := MeshInstance3D.new()
	mi.name = "SnowBank"
	mi.mesh = g.commit()
	mi.material_override = KitMat.snow()
	parent.add_child(mi)
