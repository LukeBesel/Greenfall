class_name AnvilLandKit
extends RefCounted
## [anvil-ways] Shapes the foundry land needs that the kit has no part for: brick walls with real
## arched openings and broken tops, eight-sided stacks, six-sided basalt columns, crust slabs, boulders,
## crushed scrap, sheet torn off a pipe. All in the kit's vertex format ([positions, normals, colours,
## uvs, indices], KitMesh), flat shaded, cached by their numbers.


## Collects flat faces. COLOR: r edge (unused here), g shade at the foot, b the part (set by the builder).
class Geo:
	extends RefCounted
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var foot: float = 0.0  # height where the shade begins

	func poly(pts: Array[Vector3], out: Vector3) -> void:
		var nrm := Vector3.ZERO
		for i: int in pts.size():  # Newell: also right for a slightly bent face
			var p: Vector3 = pts[i]
			var q: Vector3 = pts[(i + 1) % pts.size()]
			nrm += Vector3((p.y - q.y) * (p.z + q.z), (p.z - q.z) * (p.x + q.x), (p.x - q.x) * (p.y + q.y))
		if nrm.length() < 1e-9:
			return
		nrm = nrm.normalized()
		if nrm.dot(out) < 0.0:
			nrm = -nrm
		var base: int = v.size()
		for p2: Vector3 in pts:
			v.append(p2)
			n.append(nrm)
			c.append(Color(0.0, clampf(0.55 + (p2.y - foot) * 0.4, 0.55, 1.0), 0.0))
			uv.append(Vector2(p2.x + p2.z, p2.y))
		for k: int in range(1, pts.size() - 1):
			KitMesh._emit_tri(idx, base, base + k, base + k + 1, v[base], v[base + k], v[base + k + 1], nrm)

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, out: Vector3) -> void:
		poly([a, b, d, e] as Array[Vector3], out)

	func done() -> Array:
		return [v, n, c, uv, idx]


## A wall `length` along x (centred), `thick` along z, from `base` up. tops: the height of each of
## tops.size() equal lengths, left to right (one value = level; at or below base = no wall there).
## holes: [centre x, sill y, width, spring y, rise]: an opening with an arched head (rise 0 = flat).
## An opening whose head would come out above the wall's top is open to the sky.
static func wall(length: float, thick: float, base: float, tops: PackedFloat32Array, holes: Array = [], arc: int = 8) -> Array:
	return KitMesh._prim("anvland_wall:%d" % hash([length, thick, base, tops, holes, arc]), func() -> Array:
		var xs: Array[float] = []
		var nt: int = tops.size()
		for i: int in nt + 1:
			if i == 0 or i == nt or absf(tops[i] - tops[i - 1]) > 0.001:
				xs.append(-length * 0.5 + length * i / nt)
		for h: Array in holes:
			var m: int = arc if float(h[4]) > 0.0 else 1
			for k: int in m + 1:
				# Closer together towards the springing, where the curve is steep.
				xs.append(float(h[0]) - cos(PI * k / m) * float(h[2]) * 0.5)
		xs.sort()
		var g := Geo.new()
		g.foot = maxf(base, 0.0)
		var hz: float = thick * 0.5
		var prev: Array = []  # [y0, y1] spans at the right edge of the last column
		var px: float = xs[0]
		for i: int in xs.size() - 1:
			var x0: float = xs[i]
			var x1: float = xs[i + 1]
			if x1 - x0 < 0.004:
				continue
			var mid: float = (x0 + x1) * 0.5
			var top: float = tops[clampi(int((mid / length + 0.5) * nt), 0, nt - 1)]
			var spans: Array = [[base, base, top]] if top > base + 0.01 else []  # [low left, low right, top]
			for h: Array in holes:
				if absf(mid - float(h[0])) < float(h[2]) * 0.5 and not spans.is_empty():
					spans = []
					if minf(float(h[1]), top) > base + 0.01:
						spans.append([base, base, minf(float(h[1]), top)])
					var a0: float = _arch(h, x0)
					var a1: float = _arch(h, x1)
					if top > maxf(a0, a1) + 0.02:
						spans.append([a0, a1, top])
			var left: Array = []
			var right: Array = []
			for s: Array in spans:
				var l0: float = s[0]
				var l1: float = s[1]
				var t: float = s[2]
				for sz: float in [-1.0, 1.0]:
					g.quad(Vector3(x0, l0, sz * hz), Vector3(x1, l1, sz * hz), Vector3(x1, t, sz * hz), Vector3(x0, t, sz * hz), Vector3(0, 0, sz))
				g.quad(Vector3(x0, t, -hz), Vector3(x1, t, -hz), Vector3(x1, t, hz), Vector3(x0, t, hz), Vector3.UP)
				if l0 > base + 0.001 or l1 > base + 0.001:
					g.quad(Vector3(x0, l0, -hz), Vector3(x1, l1, -hz), Vector3(x1, l1, hz), Vector3(x0, l0, hz), Vector3.DOWN)
				left.append([l0, t])
				right.append([l1, t])
			_sides(g, px, prev, left, hz)
			prev = right
			px = x1
		_sides(g, px, prev, [], hz)
		return g.done())


static func _arch(h: Array, x: float) -> float:
	var f: float = clampf((x - float(h[0])) / (float(h[2]) * 0.5), -1.0, 1.0)
	return float(h[3]) + float(h[4]) * sqrt(1.0 - f * f)


## The upright faces where one column of a wall meets the next: what only one of them covers.
static func _sides(g: Geo, x: float, a: Array, b: Array, hz: float) -> void:
	for turn: int in 2:
		for s: Array in (a if turn == 0 else b):
			var parts: Array = [[float(s[0]), float(s[1])]]
			for o: Array in (b if turn == 0 else a):
				var next: Array = []
				for p: Array in parts:
					if float(o[1]) <= float(p[0]) or float(o[0]) >= float(p[1]):
						next.append(p)
						continue
					if float(o[0]) > float(p[0]):
						next.append([p[0], o[0]])
					if float(o[1]) < float(p[1]):
						next.append([o[1], p[1]])
				parts = next
			for p2: Array in parts:
				if float(p2[1]) - float(p2[0]) > 0.01:
					g.quad(Vector3(x, p2[0], -hz), Vector3(x, p2[0], hz), Vector3(x, p2[1], hz), Vector3(x, p2[1], -hz), Vector3(1.0 if turn == 0 else -1.0, 0, 0))


## The ring of bricks round an arched head: `band` wide, `depth` along z, springing at y = 0.
static func arch_ring(width: float, rise: float, band: float, depth: float, arc: int = 10) -> Array:
	return KitMesh._prim("anvland_ring:%.2f,%.2f,%.2f,%.2f,%d" % [width, rise, band, depth, arc], func() -> Array:
		var g := Geo.new()
		g.foot = -3.0
		var hz: float = depth * 0.5
		for k: int in arc:
			var a: float = PI * k / arc
			var b: float = PI * (k + 1) / arc
			var i0 := Vector3(-cos(a) * width * 0.5, sin(a) * rise, 0)
			var i1 := Vector3(-cos(b) * width * 0.5, sin(b) * rise, 0)
			var o0 := Vector3(-cos(a) * (width * 0.5 + band), sin(a) * (rise + band), 0)
			var o1 := Vector3(-cos(b) * (width * 0.5 + band), sin(b) * (rise + band), 0)
			var z := Vector3(0, 0, hz)
			g.quad(i0 + z, i1 + z, o1 + z, o0 + z, Vector3.BACK)
			g.quad(i0 - z, i1 - z, o1 - z, o0 - z, Vector3.FORWARD)
			g.quad(o0 + z, o1 + z, o1 - z, o0 - z, o0 + o1)
			g.quad(i0 + z, i1 + z, i1 - z, i0 - z, -(i0 + i1) - Vector3(0, 0.01, 0))
		return g.done())


## A stack of rings [radius, y] with flat sides, hollow at the top. jag: extra height per side (a
## broken top), wall: how thick the top's rim is, deep: how far down the inside goes.
static func tower(rings: PackedVector2Array, sides: int, jag: PackedFloat32Array = PackedFloat32Array(), rim: float = 0.4, deep: float = 2.5) -> Array:
	return KitMesh._prim("anvland_tower:%d" % hash([rings, sides, jag, rim, deep]), func() -> Array:
		var g := Geo.new()
		g.foot = maxf(rings[0].y, 0.0)
		for k: int in sides:
			var a: float = TAU * k / sides
			var b: float = TAU * (k + 1) / sides
			var da := Vector3(cos(a), 0, sin(a))
			var db := Vector3(cos(b), 0, sin(b))
			var out: Vector3 = da + db
			for r: int in rings.size() - 1:
				g.quad(da * rings[r].x + Vector3.UP * rings[r].y, db * rings[r].x + Vector3.UP * rings[r].y,
					db * rings[r + 1].x + Vector3.UP * rings[r + 1].y, da * rings[r + 1].x + Vector3.UP * rings[r + 1].y,
					out + Vector3.UP * (4.0 * (rings[r].x - rings[r + 1].x)))
			var top: Vector2 = rings[rings.size() - 1]
			var up: float = jag[k % jag.size()] if not jag.is_empty() else 0.0
			var y0 := Vector3.UP * top.y
			var y1 := Vector3.UP * (top.y + up)
			var ri: float = top.x - rim
			if up > 0.01:
				g.quad(da * top.x + y0, db * top.x + y0, db * top.x + y1, da * top.x + y1, out)
				var nx: float = jag[(k + 1) % jag.size()]
				var pv: float = jag[(k + jag.size() - 1) % jag.size()]
				if nx < up:
					g.quad(db * ri + Vector3.UP * (top.y + nx), db * top.x + Vector3.UP * (top.y + nx), db * top.x + y1, db * ri + y1, db - da)
				if pv < up:
					g.quad(da * ri + Vector3.UP * (top.y + pv), da * top.x + Vector3.UP * (top.y + pv), da * top.x + y1, da * ri + y1, da - db)
			g.quad(da * ri + y1, db * ri + y1, db * top.x + y1, da * top.x + y1, Vector3.UP)
			g.quad(da * ri + y1, db * ri + y1, db * ri + y0 - Vector3.UP * deep, da * ri + y0 - Vector3.UP * deep, -out)
			g.poly([y0 - Vector3.UP * deep, da * ri + y0 - Vector3.UP * deep, db * ri + y0 - Vector3.UP * deep] as Array[Vector3], Vector3.UP)
		return g.done())


## One basalt column, about 1 m across, its top at y = 1 (scale it to height) and its foot at 0:
## six uneven sides, a worn rim, a top that slopes a little. Eight of them.
static func column(vi: int) -> Array:
	return KitMesh._prim("anvland_column:%d" % (vi % 8), func() -> Array:
		var rng := RandomNumberGenerator.new()
		rng.seed = 3301 + vi % 8
		var g := Geo.new()
		g.foot = -1.0
		var lo: Array[Vector3] = []
		var hi: Array[Vector3] = []
		var cap: Array[Vector3] = []
		var tilt := Vector2(rng.randf_range(-0.035, 0.035), rng.randf_range(-0.035, 0.035))
		for k: int in 6:
			var a: float = TAU * (k + rng.randf_range(-0.16, 0.16)) / 6.0
			var r: float = rng.randf_range(0.5, 0.6)
			var d := Vector3(cos(a) * r, 0, sin(a) * r)
			lo.append(d)
			hi.append(d * 0.985 + Vector3.UP * (0.985 + d.x * tilt.x + d.z * tilt.y))
			cap.append(d * 0.86 + Vector3.UP * (1.0 + d.x * tilt.x + d.z * tilt.y))
		for k: int in 6:
			var q: int = (k + 1) % 6
			g.quad(lo[k], lo[q], hi[q], hi[k], lo[k] + lo[q])
			g.quad(hi[k], hi[q], cap[q], cap[k], lo[k] + lo[q] + Vector3.UP * 0.6)
		g.poly(cap, Vector3.UP)
		return g.done())


## A slab of cooled lava crust, about 2 m across and 0.35 thick, top at y = 0: an uneven outline,
## a top that swells and wrinkles. Six of them.
static func slab(vi: int) -> Array:
	return KitMesh._prim("anvland_slab:%d" % (vi % 6), func() -> Array:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7170 + vi % 6
		var g := Geo.new()
		g.foot = -4.0
		var n: int = 9
		var rim: Array[Vector3] = []
		var mid: Array[Vector3] = []
		for k: int in n:
			var a: float = TAU * (k + rng.randf_range(-0.3, 0.3)) / n
			var r: float = rng.randf_range(0.78, 1.12)
			rim.append(Vector3(cos(a) * r, rng.randf_range(-0.05, 0.02), sin(a) * r * 0.8))
			mid.append(Vector3(cos(a) * r * 0.55, rng.randf_range(0.02, 0.13), sin(a) * r * 0.44))
		for k: int in n:
			var q: int = (k + 1) % n
			g.quad(rim[k], rim[q], mid[q], mid[k], Vector3.UP)
			g.poly([mid[k], mid[q], Vector3(0, 0.12, 0)] as Array[Vector3], Vector3.UP)
			var d := Vector3(0, rng.randf_range(0.26, 0.4), 0)
			g.quad(rim[k], rim[q], rim[q] * Vector3(0.94, 1, 0.94) - d, rim[k] * Vector3(0.94, 1, 0.94) - d, rim[k] + rim[q])
		return g.done())


## A boulder about 1 m across, sitting on y = 0 with its foot a little under it: broken faces, not a
## ball. Six of them.
static func boulder(vi: int) -> Array:
	return KitMesh._prim("anvland_boulder:%d" % (vi % 6), func() -> Array:
		var rng := RandomNumberGenerator.new()
		rng.seed = 990 + vi % 6
		# A ball cut flat by a dozen planes: each point goes in as far as the nearest cut.
		var cuts: Array[Vector4] = []
		for k: int in 13:
			var d := Vector3(rng.randfn(), rng.randfn() * 0.8 + 0.15, rng.randfn()).normalized()
			cuts.append(Vector4(d.x, d.y, d.z, rng.randf_range(0.33, 0.47)))
		var rows: int = 7
		var cols: int = 11
		var p: Array[Vector3] = []
		for j: int in rows + 1:
			for i: int in cols:
				var th: float = PI * j / rows
				var ph: float = TAU * (i + 0.5 * (j % 2)) / cols
				var d2 := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
				var r: float = 0.55
				for c: Vector4 in cuts:
					var f: float = d2.dot(Vector3(c.x, c.y, c.z))
					if f > 0.05:
						r = minf(r, c.w / f)
				p.append(d2 * r * Vector3(1.0, 0.85, 0.9) + Vector3(0, 0.27, 0))
		var g := Geo.new()
		g.foot = -0.1
		var cen := Vector3(0, 0.27, 0)
		for j: int in rows:
			for i: int in cols:
				var a: Vector3 = p[j * cols + i]
				var b: Vector3 = p[j * cols + (i + 1) % cols]
				var c2: Vector3 = p[(j + 1) * cols + i]
				var d3: Vector3 = p[(j + 1) * cols + (i + 1) % cols]
				if j % 2 == 0:
					g.poly([a, b, c2] as Array[Vector3], (a + b + c2) / 3.0 - cen)
					g.poly([b, d3, c2] as Array[Vector3], (b + d3 + c2) / 3.0 - cen)
				else:
					g.poly([a, b, d3] as Array[Vector3], (a + b + d3) / 3.0 - cen)
					g.poly([a, d3, c2] as Array[Vector3], (a + d3 + c2) / 3.0 - cen)
		return g.done())


## A cube of crushed scrap, 1 m a side, its foot at y = 0: folded and dented sheet, edges bitten out.
static func bale(vi: int) -> Array:
	return KitMesh._prim("anvland_bale:%d" % (vi % 4), func() -> Array:
		var nz := FastNoiseLite.new()
		nz.seed = 40 + vi % 4
		nz.frequency = 1.0
		nz.fractal_octaves = 2
		var m: int = 5
		var g := Geo.new()
		g.foot = 0.0
		var cen := Vector3(0, 0.5, 0)
		for f: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.BACK], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
				[Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]]:
			for i: int in m:
				for j: int in m:
					var q: Array[Vector3] = []
					for o: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
						var s: float = (i + o.x) / m - 0.5
						var t: float = (j + o.y) / m - 0.5
						var p: Vector3 = (f[0] as Vector3) * 0.5 + (f[1] as Vector3) * s + (f[2] as Vector3) * t
						var d: Vector3 = p.normalized() * minf(p.length(), 0.74)
						d += Vector3(nz.get_noise_3dv(p * 3.1), nz.get_noise_3dv(p * 3.1 + Vector3(9, 0, 0)) * 0.6, nz.get_noise_3dv(p * 3.1 + Vector3(0, 0, 9))) * 0.17
						d.y = maxf(d.y, -0.5)
						q.append(d + cen)
					g.poly([q[0], q[1], q[2]] as Array[Vector3], f[0])
					g.poly([q[0], q[2], q[3]] as Array[Vector3], f[0])
		return g.done())


## Sheet that has come away from round a pipe: a length of shell `r` in radius from the top round to
## `open_deg`, its loose edge torn and curling out. Along x, 1 m long.
static func torn_shell(r: float, vi: int) -> Array:
	return KitMesh._prim("anvland_shell:%.2f:%d" % [r, vi % 4], func() -> Array:
		var rng := RandomNumberGenerator.new()
		rng.seed = 512 + vi % 4
		var g := Geo.new()
		g.foot = -9.0
		var nx: int = 5
		var na: int = 7
		var p: Array[Vector3] = []
		for i: int in nx + 1:
			var last: float = rng.randf_range(150.0, 235.0)
			for k: int in na + 1:
				var f: float = float(k) / na
				var a: float = deg_to_rad(-60.0 + last * f)
				var out: float = r + 0.02 + 0.42 * pow(maxf(f - 0.45, 0.0) / 0.55, 1.7) * r
				p.append(Vector3(float(i) / nx - 0.5, cos(a) * out, sin(a) * out))
		for i: int in nx:
			for k: int in na:
				var a0: Vector3 = p[i * (na + 1) + k]
				var b0: Vector3 = p[(i + 1) * (na + 1) + k]
				var a1: Vector3 = p[i * (na + 1) + k + 1]
				var b1: Vector3 = p[(i + 1) * (na + 1) + k + 1]
				var o := Vector3(0, a0.y + a1.y, a0.z + a1.z)
				g.quad(a0, b0, b1, a1, o)
				var inn: Vector3 = -o.normalized() * 0.012
				g.quad(a0 + inn, b0 + inn, b1 + inn, a1 + inn, -o)
		return g.done())


## A puddle or a stain: a flat patch about 1 m in radius with an uneven shore, `y` high in the middle.
static func pool(vi: int) -> Array:
	return KitMesh._prim("anvland_pool:%d" % (vi % 4), func() -> Array:
		var g := Geo.new()
		g.foot = -9.0
		var n: int = 26
		var rim: Array[Vector3] = []
		for k: int in n:
			var a: float = TAU * k / n
			var r: float = 0.8 + 0.13 * sin(a * 2.0 + vi) + 0.09 * sin(a * 3.0 + vi * 2.1) + 0.05 * sin(a * 7.0 + vi)
			rim.append(Vector3(cos(a) * r, 0, sin(a) * r))
		g.poly(rim, Vector3.UP)
		return g.done())


## Heights for a broken wall: n lengths, level at hi for most of its run, with bites taken out down to
## lo that step in courses of 0.23 m.
static func ragged(rng: RandomNumberGenerator, n: int, lo: float, hi: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n)
	out.fill(hi)
	for bite: int in maxi(1, n / 13):
		var at: float = rng.randf() * n
		var half: float = rng.randf_range(1.5, 4.5)
		var deep: float = (hi - lo) * rng.randf_range(0.45, 1.0)
		for k: int in n:
			var f: float = absf(k + 0.5 - at) / half
			if f < 1.0:
				out[k] = minf(out[k], hi - deep * minf(1.0, (1.0 - f) * 1.6) + rng.randf_range(0.0, 0.2))
	for k: int in n:
		out[k] = hi - roundf((hi - out[k]) / 0.23) * 0.23
	return out


## A heap seen from far off: unit radius, about 0.9 high, 84 triangles.
static func mound(vi: int) -> Array:
	return KitMesh._prim("anvland_mound:%d" % (vi % 3), func() -> Array:
		var g := Geo.new()
		var n: int = 12
		var ring: Array = []
		for r: Vector2 in [Vector2(1.02, -0.05), Vector2(0.8, 0.3), Vector2(0.5, 0.68), Vector2(0.18, 0.86)]:
			var row: Array[Vector3] = []
			for k: int in n:
				var a: float = TAU * k / n
				var w: float = 1.0 + 0.1 * sin(a * 3.0 + vi * 2.0) + 0.06 * sin(a * 5.0 + vi)
				row.append(Vector3(cos(a) * r.x * w, r.y, sin(a) * r.x * w))
			ring.append(row)
		for j: int in 3:
			for k: int in n:
				var q: int = (k + 1) % n
				g.quad(ring[j][k], ring[j][q], ring[j + 1][q], ring[j + 1][k], (ring[j][k] as Vector3) + Vector3.UP)
		g.poly(ring[3] as Array[Vector3], Vector3.UP)
		return g.done())


## Creeper on a wall, facing +Z, w wide: from y = 0 up in uneven tongues to at most h, or (hang) from
## y = h down. For the kit's "planting" key (cut into leaves, ragged where COLOR.r nears 1).
static func ivy(w: float, h: float, hang: bool, vi: int) -> Array:
	return KitMesh._prim("anvland_ivy:%.1f,%.1f,%s,%d" % [w, h, hang, vi % 4], func() -> Array:
		var rng := RandomNumberGenerator.new()
		rng.seed = 88 + vi % 4
		var ph: float = rng.randf() * TAU
		var nx: int = clampi(ceili(w / 0.32), 4, 18)
		var ny: int = clampi(ceili(h / 0.45), 3, 12)
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var cc := PackedColorArray()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for i: int in nx + 1:
			var f: float = float(i) / nx
			var px: float = (f - 0.5) * w
			var tall: float = h * clampf(0.62 + 0.24 * sin(px * 1.9 + ph) + 0.2 * sin(px * 4.3 + ph * 2.3), 0.18, 1.0) * (0.35 + 0.65 * sin(PI * clampf(f, 0.04, 0.96)))
			for j: int in ny + 1:
				var g: float = float(j) / ny
				# Wider at the root, wandering a little on its way.
				var y: float = tall * g
				var sway: float = 0.22 * sin(y * 1.7 + ph) * g
				var rim: float = minf((0.5 - absf(f - 0.5)) * w, tall - y)
				var fat: float = 0.05 + 0.2 * clampf(rim / 0.7, 0.0, 1.0) + 0.05 * sin(px * 5.0 + y * 4.0)
				v.append(Vector3(px + sway, h - y if hang else y, fat))
				nn.append(Vector3(sin(px * 5.0 + y * 3.0) * 0.35, 0.3 + sin(y * 5.0 + px * 2.0) * 0.3, 1.0).normalized())
				cc.append(Color(1.0 - clampf(rim / 0.55, 0.0, 1.0), 1.0, 0.5, 1.0))
				uv.append(Vector2(px, y))
		for i: int in nx:
			for j: int in ny:
				var a: int = i * (ny + 1) + j
				var b: int = a + ny + 1
				KitMesh._emit_tri(idx, a, b, b + 1, v[a], v[b], v[b + 1], Vector3.BACK)
				KitMesh._emit_tri(idx, a, b + 1, a + 1, v[a], v[b + 1], v[a + 1], Vector3.BACK)
		return [v, nn, cc, uv, idx])
