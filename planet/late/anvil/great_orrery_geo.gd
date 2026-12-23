extends "res://planet/late/ochre/night_sun_geo.gd"
## [late] Geometry for the Great Orrery (great_orrery.gd): the Night Sun's builder with gears, rivets and the
## orrery's own colours. Every key "iron:<name>" lands in the one surface "iron", drawn by
## great_orrery_iron.gdshader: colour and kind travel in CUSTOM0.

const COLOURS: Dictionary = {  # name -> [colour, kind]
	"dark": [Color("#4a4543"), 0.0],     # cast iron, blacked
	"plate": [Color("#5d5550"), 0.0],    # its lighter plates
	"red": [Color("#7d3a2a"), 0.0],      # gears and weights: red lead paint
	"bare": [Color("#8b8178"), 0.0],     # bearings, worn bare
	"slag": [Color("#6b5a52"), 0.25],
	"glow": [Color("#ff7a2a"), 1.0],
	"lamp": [Color("#ffc07a"), 1.0],
}


func _route(key: String) -> Array:
	var c: Array = COLOURS.get(key.substr(5), [])
	var col: Color = (c[0] as Color if not c.is_empty() else Color(key.substr(5))).srgb_to_linear()
	col.a = c[1] if not c.is_empty() else 0.5
	return ["iron", col]


static func turn(deg: float, pos: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), pos)


## Lays a part made round +Z flat, its axis up.
static func flat_at(y: float, deg: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(deg)) * Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, y, 0))


## A spoked gear round +Z, `w` thick: teeth from rr to ro, an open ring from ri, arms to a hub of radius
## `hub`. No spokes: a full disc from ri outwards.
func gear(key: String, ro: float, rr: float, teeth: int, w: float, ri: float, spokes: int, hub: float, t: Transform3D = Transform3D.IDENTITY) -> void:
	add(key, _gear(ro, rr, teeth, w, ri), t)
	if spokes <= 0:
		return
	var sw: float = maxf(ro * 0.13, 0.12)
	for i: int in spokes:
		var s: Transform3D = t * Transform3D(Basis(Vector3.BACK, TAU * i / spokes), Vector3.ZERO)
		var l: float = ri - hub * 0.6 + 0.1
		box(key, Vector3(sw, l, w * 0.4), s * KitMesh.xf(Vector3(0, hub * 0.6 + l * 0.5, 0)), sw * 0.18)
		if ro > 2.5:
			box(key, Vector3(sw * 0.36, l, w * 0.86), s * KitMesh.xf(Vector3(0, hub * 0.6 + l * 0.5, 0)), 0.04)
	var up: Transform3D = t * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)
	var h: float = w * 0.62
	ring("iron:bare", PackedVector3Array([Vector3(0, -h, 0), Vector3(hub * 0.92, -h, 1), Vector3(hub, -h + hub * 0.08, 1), Vector3(hub, h - hub * 0.08, 1), Vector3(hub * 0.92, h, 1), Vector3(0, h, 0)]), 0.0, 360.0, 16, up)


static func _gear(ro: float, rr: float, teeth: int, w: float, ri: float) -> Array:
	return KitMesh._prim("go_gear:%.2f,%.2f,%d,%.2f,%.2f" % [ro, rr, teeth, w, ri], func() -> Array:
		var g := Grid.new()
		var out := PackedVector2Array()
		var pitch: float = TAU / teeth
		for i: int in teeth:
			for k: Vector2 in [Vector2(0.2, rr), Vector2(0.34, ro), Vector2(0.66, ro), Vector2(0.8, rr)]:
				var a: float = (i + k.x) * pitch
				out.append(Vector2(cos(a), sin(a)) * k.y)
		var inset: float = minf((rr - ri) * 0.4, 0.16)
		var n: int = out.size()
		for i: int in n:
			var p: Vector2 = out[i]
			var q: Vector2 = out[(i + 1) % n]
			var m: Vector2 = Vector2((q - p).y, -(q - p).x).normalized()
			var h: float = w * 0.5
			g.quad(Vector3(p.x, p.y, -h), Vector3(q.x, q.y, -h), Vector3(q.x, q.y, h), Vector3(p.x, p.y, h), Vector3(m.x, m.y, 0))
			for k: int in 4:
				g.c.append(Color(0.65, 1, 0.5))
			var rings: Array = [[p, q, 1.0], [p.normalized() * (rr - inset), q.normalized() * (rr - inset), 0.0], [p.normalized() * ri, q.normalized() * ri, 0.0]]
			for sg: float in [-1.0, 1.0]:
				for r: int in 2:
					var o: Array = rings[r]
					var u: Array = rings[r + 1]
					var a: Vector2 = o[0]
					var b: Vector2 = o[1]
					var c: Vector2 = u[1]
					var d: Vector2 = u[0]
					g.quad(Vector3(a.x, a.y, h * sg), Vector3(b.x, b.y, h * sg), Vector3(c.x, c.y, h * sg), Vector3(d.x, d.y, h * sg), Vector3(0, 0, sg))
					g.c.append_array([Color(o[2], 1, 0.5), Color(o[2], 1, 0.5), Color(u[2], 1, 0.5), Color(u[2], 1, 0.5)])
			if ri > 0.05:
				var a: Vector2 = p.normalized()
				var b: Vector2 = q.normalized()
				var mid: Vector2 = -(a + b).normalized()
				g.quad(Vector3(a.x * ri, a.y * ri, -h), Vector3(b.x * ri, b.y * ri, -h), Vector3(b.x * ri, b.y * ri, h), Vector3(a.x * ri, a.y * ri, h), Vector3(mid.x, mid.y, 0))
				for k: int in 4:
					g.c.append(Color(0.2, 0.8, 0.5))
		return g.arrays())


## A rivet's head, foot on the origin, up +Y.
static func rivet(r: float) -> Array:
	return KitMesh._prim("go_rivet:%.3f" % r, func() -> Array:
		var g := Grid.new()
		for i: int in 6:
			for e: Array in [[1.0, 0.0], [0.72, 0.5]]:
				var a: float = TAU * i / 6.0
				g.v.append(Vector3(cos(a) * r * e[0], r * e[1], sin(a) * r * e[0]))
				g.n.append(Vector3(cos(a), 0.4 + e[1], sin(a)).normalized())
				g.c.append(Color(0.75, 1, 0.5))
				g.uv.append(Vector2.ZERO)
		for i: int in 6:
			var j: int = (i + 1) % 6
			g.face(i * 2, j * 2, j * 2 + 1, i * 2 + 1)
		for k: int in range(1, 5):
			KitMesh._emit_tri(g.i, 1, k * 2 + 1, k * 2 + 3, g.v[1], g.v[k * 2 + 1], g.v[k * 2 + 3], Vector3.UP)
		return g.arrays())


## Two bevelled ends and a straight drum between them, axis +Y, from y0 to y1.
func drum(key: String, r: float, y0: float, y1: float, sides: int, t: Transform3D = Transform3D.IDENTITY, ch: float = 0.08) -> void:
	ring(key, PackedVector3Array([Vector3(0, y0, 0), Vector3(r - ch, y0, 1), Vector3(r, y0 + ch, 1), Vector3(r, y0 + ch * 2.5, 0),
		Vector3(r, y1 - ch * 2.5, 0), Vector3(r, y1 - ch, 1), Vector3(r - ch, y1, 1), Vector3(0, y1, 0)]), 0.0, 360.0, sides, t)
