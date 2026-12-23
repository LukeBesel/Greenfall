extends RefCounted
## [late] The balls of the Great Orrery: their numbers, and the castings with relief and the two fields that
## great_orrery_planet.gdshader paints by (UV).

const KIND: Dictionary = {"verdance": 0, "ochre": 1, "tidewell": 2, "rime": 3, "anvil": 4}


static func ball(kind: String, rad: float, low: bool) -> ArrayMesh:
	return KitMesh.cached("go_ball:%s:%.2f:%s" % [kind, rad, low], func() -> ArrayMesh: return _ball(KIND[kind], rad, low)) as ArrayMesh


## The swell's long bend round the ocean ball.
static func bend_(p: Vector3) -> float:
	return sin(p.x * 3.0 + p.z * 1.7) * 0.35


static func _ball(kind: int, rad: float, low: bool) -> ArrayMesh:
	var na: int = 36 if low else 72
	var nb: int = 20 if low else 40
	if kind == 2 and not low:  # the biggest, and the lowest: seen from right under it
		na = 92
		nb = 48
	if kind >= 3:  # their plates are drawn, not cast
		na = 32 if low else 48
		nb = 16 if low else 26
	var one := FastNoiseLite.new()
	one.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	one.fractal_octaves = 3
	one.seed = [11, 5, 23, 0, 0][kind]
	one.frequency = [0.95, 1.0, 1.0, 1.0, 1.0][kind]
	var two := FastNoiseLite.new()
	two.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	two.fractal_octaves = 2
	two.seed = one.seed + 40
	two.frequency = [0.62, 0.9, 0.8, 1.0, 1.0][kind]
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for j: int in nb + 1:
		var th: float = PI * j / nb
		for i: int in na + 1:
			var ph: float = TAU * (i % na) / na
			var p := Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph))
			var f := Vector2.ZERO
			var h: float = 0.0
			match kind:
				0:
					f = Vector2(one.get_noise_3dv(p) * 1.5, two.get_noise_3dv(p))
					h = 0.02 * smoothstep(-0.46, -0.38, f.x) + 0.018 * smoothstep(0.06, 0.14, f.x) + 0.018 * smoothstep(0.32, 0.4, f.x)
					h -= 0.02 * (1.0 - smoothstep(0.06, 0.1, absf(f.y)))
				1:
					var bend: float = one.get_noise_3dv(p * Vector3(1.0, 1.6, 1.0))
					f = Vector2(sin(p.y * 7.0 + bend * 2.6) * 0.62, two.get_noise_3dv(p * 1.5 + Vector3(3, 0, 0)) * 1.35)
					h = 0.012 * f.x + 0.03 * smoothstep(0.38, 0.46, f.y) - 0.045 * smoothstep(0.52, 0.6, f.y)
				2:
					f = Vector2(one.get_noise_3dv(p * 1.25) * 1.45, two.get_noise_3dv(p * Vector3(0.8, 2.6, 0.8) + Vector3(0, bend_(p), 0)))
					h = 0.006 * smoothstep(0.31, 0.37, f.x) + 0.02 * smoothstep(0.51, 0.57, f.x) + 0.02 * smoothstep(0.65, 0.71, f.x) + 0.012 * absf(sin(f.y * 7.85))
			v.append(p * rad * (1.0 + h))
			uv.append(f)
	var nn := PackedVector3Array()
	nn.resize(v.size())
	var idx := PackedInt32Array()
	var w: int = na + 1
	for j: int in nb + 1:
		for i: int in w:
			var k: int = j * w + i
			var up: Vector3 = v[maxi(j - 1, 0) * w + i]
			var dn: Vector3 = v[mini(j + 1, nb) * w + i]
			var l: Vector3 = v[j * w + (i - 1 if i > 0 else na - 1)]
			var r: Vector3 = v[j * w + (i + 1 if i < na else 1)]
			var c: Vector3 = (dn - up).cross(r - l)
			nn[k] = c.normalized() if c.length_squared() > 0.000001 else v[k].normalized()
			if nn[k].dot(v[k]) < 0.0:
				nn[k] = -nn[k]
			if j < nb and i < na:
				if j > 0:
					idx.append_array([k, k + 1, k + w + 1])
				if j < nb - 1:
					idx.append_array([k, k + w + 1, k + w])
	# Clockwise seen from outside.
	var a: Vector3 = v[idx[0]]
	if (v[idx[1]] - a).cross(v[idx[2]] - a).dot(a) > 0.0:
		for t: int in range(0, idx.size(), 3):
			var s: int = idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = s
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m
