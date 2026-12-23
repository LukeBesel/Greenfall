extends "res://planet/late/ochre/night_sun_geo.gd"
## [late] Geometry for the Winter Wheel (winter_wheel.gd): the late works' builder and a few shapes more.
## The wheel lies in the plane z = 0; `wp(a, r, z)` is a point of it, a in degrees from the top, clockwise from +Z.


static func wp(deg: float, r: float, z: float) -> Vector3:
	var a: float = deg_to_rad(deg)
	return Vector3(sin(a) * r, cos(a) * r, z)


## A turn of the wheel's plane by deg, clockwise seen from +Z.
static func turn(deg: float) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, -deg_to_rad(deg)), Vector3.ZERO)


## A member with chamfered edges between two points: w wide, d deep, `out` the way its depth looks.
func girder(key: String, a: Vector3, b: Vector3, w: float, d: float, out: Vector3, ch: float = 0.04) -> void:
	var y: Vector3 = (b - a).normalized()
	var x: Vector3 = y.cross(out).normalized()
	add(key, _block(Vector3(w, a.distance_to(b), d), ch), Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5))


## A disc or drum along the z axis from z0 to z1, its rims chamfered.
func drum(key: String, r: float, z0: float, z1: float, sides: int = 28, at_: Vector3 = Vector3.ZERO, ch: float = 0.06) -> void:
	var h: float = z1 - z0
	var c: float = minf(ch, minf(h, r) * 0.3)
	var p := PackedVector3Array([Vector3(0, 0, 0), Vector3(r - c, 0, 0), Vector3(r, c, 1), Vector3(r, h - c, 0), Vector3(r - c, h, 1), Vector3(0, h, 0)])
	add(key, KitMesh.lathe(p, sides), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at_ + Vector3(0, 0, z0)), -1.0, 0.0)


## Lying snow: a soft pillow, size.y thick, its underside at t. Open below; 50 triangles.
func drift(size: Vector3, t: Transform3D) -> void:
	add("snow", KitMesh._prim("ww_drift:%.2f,%.2f,%.2f" % [size.x, size.y, size.z], func() -> Array:
		var g := Grid.new()
		var us: Array[float] = [-1.0, -0.86, -0.4, 0.4, 0.86, 1.0]
		var hs: Array[float] = [0.0, 0.7, 0.98, 1.0, 0.72, 0.0]
		var lip: float = minf(0.16, minf(size.x, size.z) * 0.2)
		for j: int in 6:
			for i: int in 6:
				var u: float = us[i]
				var w: float = us[j]
				var x: float = signf(u) * (size.x * 0.5 - (0.0 if absf(u) > 0.9 else (lip if absf(u) > 0.8 else size.x * 0.3)))
				var z: float = signf(w) * (size.z * 0.5 - (0.0 if absf(w) > 0.9 else (lip if absf(w) > 0.8 else size.z * 0.3)))
				g.v.append(Vector3(x, size.y * minf(hs[i], hs[j]), z))
				var e := Vector3([-1.0, -0.6, -0.08, 0.08, 0.6, 1.0][i], 0.0, [-1.0, -0.6, -0.08, 0.08, 0.6, 1.0][j])
				g.n.append((e + Vector3.UP * (1.05 - maxf(absf(e.x), absf(e.z)) * 0.7)).normalized())
				g.uv.append(Vector2(x, z))
				if i > 0 and j > 0:
					var k: int = j * 6 + i
					g.i.append_array([k - 7, k - 6, k, k - 7, k, k - 1])
		return g.flat()), t, 0.5, 0.0)


## A six-sided pointed crystal from a towards b, its thickest part a third of the way along.
func crystal(a: Vector3, b: Vector3, r: float) -> void:
	add("ice", KitMesh._prim("ww_crystal", func() -> Array:
		var g := Grid.new()
		for k: int in 6:
			var u := Vector3(cos(TAU * k / 6.0), 0, sin(TAU * k / 6.0))
			var w := Vector3(cos(TAU * (k + 1) / 6.0), 0, sin(TAU * (k + 1) / 6.0))
			var ys: Array[float] = [0.0, 0.22, 0.72, 1.0]
			var rs: Array[float] = [0.35, 1.0, 0.8, 0.0]
			for s: int in 3:
				var q: Array[Vector3] = [u * rs[s] + Vector3(0, ys[s], 0), w * rs[s] + Vector3(0, ys[s], 0), w * rs[s + 1] + Vector3(0, ys[s + 1], 0), u * rs[s + 1] + Vector3(0, ys[s + 1], 0)]
				var nn: Vector3 = (u + w).normalized() + Vector3(0, [-0.5, 0.05, 0.5][s], 0)
				g.quad(q[0], q[1], q[2], q[3], nn.normalized())
				for e: int in 4:
					g.uv[g.uv.size() - 4 + e] = Vector2(0, ys[s] if e < 2 else ys[s + 1])
		return g.flat()),
		_stretch(a, b, r))


static func _stretch(a: Vector3, b: Vector3, r: float) -> Transform3D:
	var t: Transform3D = KitMesh.look_y(a, b - a)
	t.basis = Basis(t.basis.x * r, t.basis.y * a.distance_to(b), t.basis.z * r)
	return t
