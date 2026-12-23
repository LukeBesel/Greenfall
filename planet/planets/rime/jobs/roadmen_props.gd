extends RefCounted
## What stands and lies at Ice Road Halt's marker stands (roadmen.gd), from the bases' own kit. All in the
## stand's own frame: y up, z toward the road, on the heights of its Snow.

const Snow := preload("res://planet/planets/rime/jobs/roadmen_snow.gd")
const RING_X: float = 1.5  # the gate's two rings, left and right of the middle
const HEAP := Vector2(-5.4, 0.6)
const HEAP_R: float = 0.95
const FINDS: Array[Vector2] = [Vector2(-3.9, -4.2), Vector2(4.6, -3.4)]
const LEAN: float = 0.17
const LAMP_H: float = 0.62

static var _kept: Dictionary = {}


static func m(key: String) -> String:
	return TideProps.m(null, key)


static func kit(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, TideProps.PALETTES["rime"], "repaired")


static func shown(b: KitMesh.Builder, parent: Node3D, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, "repaired", true)
	for k: int in mi.mesh.get_surface_count():
		if (mi.mesh as ArrayMesh).surface_get_name(k) == "snow":
			mi.set_surface_override_material(k, _bank_mat())
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A round lump, radius about 1, smooth: a snowball (little amp) or a stone or a bank (more).
static func lump(k: int, amp: float, segs: int = 14, rings: int = 9) -> ArrayMesh:
	var key: String = "lump%d_%.2f_%d" % [k, amp, segs]
	if _kept.has(key):
		return _kept[key]
	var nz := FastNoiseLite.new()
	nz.seed = 900 + k * 37
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 1.0
	nz.fractal_octaves = 3
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var out: Callable = func(d: Vector3) -> Vector3: return d * (1.0 + nz.get_noise_3dv(d * 1.1) * amp + nz.get_noise_3dv(d * 3.1 + Vector3.ONE * 5.0) * amp * 0.4)
	for i: int in rings + 1:
		var a: float = PI * i / rings
		for j: int in segs + 1:
			var u: float = TAU * (j % segs) / segs
			var d := Vector3(sin(a) * cos(u), cos(a), sin(a) * sin(u))
			var side: Vector3 = d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			var up: Vector3 = side.cross(d)
			var at: Vector3 = out.call(d)
			var nrm: Vector3 = ((out.call((d + side * 0.12).normalized()) as Vector3) - at).cross((out.call((d + up * 0.12).normalized()) as Vector3) - at).normalized()
			v.append(at)
			n.append(nrm if nrm.dot(d) > 0.0 else -nrm)
			# Rolled snow is not white all over: grey where it is packed, a little ice.
			var grey: float = clampf(0.5 + nz.get_noise_3dv(d * 2.3 + Vector3.ONE * 11.0) * 1.3, 0.0, 1.0)
			c.append(Color(0.74, 0.8, 0.88).lerp(Color(1.0, 1.0, 1.0), smoothstep(0.25, 0.65, grey)))
	for i: int in rings:
		for j: int in segs:
			var q: int = i * (segs + 1) + j
			idx.append_array([q, q + segs + 1, q + 1, q + 1, q + segs + 1, q + segs + 2])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_kept[key] = mesh
	return mesh


static func snow_mat() -> StandardMaterial3D:
	if not _kept.has("snow"):
		var s := StandardMaterial3D.new()
		s.albedo_color = Color(0.78, 0.84, 0.92)
		s.vertex_color_use_as_albedo = true
		s.albedo_texture = AssetLib.tex("snow_02", "diff")
		s.normal_enabled = true
		s.normal_scale = 1.3
		s.normal_texture = AssetLib.tex("snow_02", "nor_gl")
		s.uv1_triplanar = true  # in the ball's own space: it is seen to turn
		s.uv1_scale = Vector3.ONE * 0.8
		s.roughness = 0.9
		_kept["snow"] = s
	return _kept["snow"]


## Banks and heaps: the same snow, without the balls' grey patches.
static func _bank_mat() -> StandardMaterial3D:
	if not _kept.has("bank"):
		var s: StandardMaterial3D = snow_mat().duplicate()
		s.vertex_color_use_as_albedo = false
		s.albedo_color = Color(0.66, 0.73, 0.84)
		_kept["bank"] = s
	return _kept["bank"]


static func ball(k: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = lump(k % 4, 0.13, 26, 16)
	mi.material_override = snow_mat()
	return mi


## The flat stone under every ball but the lowest, as in a cairn. A child of the ball, in its size.
static func slate(k: int, under: Node3D) -> void:
	var b: KitMesh.Builder = kit(60 + k)
	TideProps.add_mesh(b, "paint:#59636e", lump(k % 5, 0.3, 11, 6), Transform3D(Basis.from_scale(Vector3(0.98, 0.1, 0.86)), Vector3(0.05, -0.95, 0.03)))
	shown(b, under)


static func _lay(b: KitMesh.Builder, key: String, k: int, at: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	TideProps.add_mesh(b, key, lump(k % 5, 0.42, 9, 6), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), at))


static func _ring(b: KitMesh.Builder, snow: Snow, at: Vector2, r: float, size: float, seed_: int) -> void:
	var n: int = maxi(int(TAU * r / (size * 2.5)), 7)
	for k: int in n:
		var a: float = TAU * k / n + seed_
		var p: Vector2 = at + Vector2(cos(a), sin(a)) * r
		var s: float = size * (0.8 + 0.4 * absf(sin(k * 7.3 + seed_)))
		_lay(b, "paint:#6b747e" if k % 3 else "paint:#565f6a", k + seed_, Vector3(p.x, snow.height(p) + s * 0.2, p.y), Vector3(s, s * 0.72, s * 0.86), a * 3.0)


static func rings_of(stand: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var n: int = (stand["cols"] as Array).size()
	for k: int in n:
		out.append(Vector2.ZERO if n == 1 else Vector2(-RING_X if k == 0 else RING_X, 0.0))
	return out


static func pole_foot(stand: Dictionary) -> Vector2:
	var r: float = float(stand["cols"][0][0])
	var ring: Vector2 = rings_of(stand)[-1]
	return ring + Vector2(r * 1.14 + 0.3, -0.35)


static func pole_top(stand: Dictionary, snow: Snow) -> Vector3:
	var f: Vector2 = pole_foot(stand)
	var h: float = 4.3 if (stand["cols"][0] as Array).size() > 3 else 3.0
	return Vector3(f.x, snow.height(f), f.y) + (Basis(Vector3.BACK, -LEAN) if stand.has("lean") else Basis(Vector3.BACK, 0.03)) * Vector3(0, h, 0)


## What does not move: the ring, the new pole with its number, the banks round the cleared place, the
## old poles that fell; while there is work, the heap and the stones that show the sizes.
static func yard(stand: Dictionary, k: int, snow: Snow, done: bool, parent: Node3D) -> void:
	var b: KitMesh.Builder = kit(40 + k)
	var rng := RandomNumberGenerator.new()
	rng.seed = 610 + k
	for ring: Vector2 in rings_of(stand):
		_ring(b, snow, ring, float(stand["cols"][0][0]) * 1.14 + 0.2, 0.17, k * 3)
	var f: Vector2 = pole_foot(stand)
	var foot := Vector3(f.x, snow.height(f), f.y)
	var top: Vector3 = pole_top(stand, snow)
	b.rod(m("timber2"), foot - Vector3(0, 0.3, 0), top, 0.075, 8)
	for band: Array in [[0.86, 0.98, "orange"], [0.76, 0.86, "cream"], [0.66, 0.76, "orange"]]:
		b.rod(m(band[2]), foot.lerp(top, band[0]), foot.lerp(top, band[1]), 0.095, 8)
	# Its number on a small board, on the side away from the balls.
	var side: Vector3 = foot.lerp(top, 0.52) + Vector3(0.36, 0, 0.02)
	b.rod(m("steel"), foot.lerp(top, 0.52), side + Vector3(0.24, 0, 0), 0.025, 6)
	b.box("paint:#2f4a61", Vector3(0.62, 0.62, 0.045), Transform3D(Basis(), side + Vector3(0.03, -0.02, 0.03)), 0.015)
	b.box(m("orange"), Vector3(0.62, 0.09, 0.05), Transform3D(Basis(), side + Vector3(0.03, -0.27, 0.031)), 0.01)
	b.decal("num_0%d" % (k + 1), Vector2(0.42, 0.42), Transform3D(Basis(), side + Vector3(0.03, 0.04, 0.056)))
	# The old poles, blown over by the road and half drifted in.
	for q: int in 3:
		var p := Vector2(-8.5 + q * 7.6 + rng.randf_range(-1.0, 1.0), 4.0 if q % 2 else 9.2)
		if p.length() > 12.0:
			p = p.normalized() * 12.0
		var a: float = rng.randf_range(-0.7, 0.7)
		var p2: Vector2 = p + Vector2(cos(a), sin(a) * 0.5) * 2.3
		var from := Vector3(p.x, snow.height(p) - 0.06, p.y)
		var to := Vector3(p2.x, snow.height(p2) + 0.1, p2.y)
		b.rod(m("timber2"), from, to, 0.06, 6)
		b.rod(m("orange"), from.lerp(to, 0.8), from.lerp(to, 0.96), 0.08, 6)
		_lay(b, m("snow"), q + k, from.lerp(to, 0.3), Vector3(0.7, 0.16, 0.42), a)
	# Low banks where the drifts begin; open to the road.
	for q: int in 34:
		var a: float = TAU * q / 34.0 + rng.randf_range(-0.05, 0.05)
		var p := Vector2(cos(a), sin(a)) * (11.9 + rng.randf_range(-0.1, 0.3))
		if p.y > 3.6:
			continue
		_lay(b, m("snow"), q + k, Vector3(p.x, snow.height(p) - 0.12, p.y), Vector3(1.9, rng.randf_range(0.45, 0.8), 1.0), -a + PI * 0.5)
	if not done:
		var h := Vector3(HEAP.x, snow.height(HEAP), HEAP.y)
		_lay(b, m("snow"), k, h + Vector3(0, 0.05, 0), Vector3(1.05, 0.62, 0.95), k * 1.1)
		_lay(b, m("snow"), k + 2, h + Vector3(0.45, -0.02, 0.42), Vector3(0.6, 0.36, 0.55), 2.0)
		# A shovel stands in it.
		var grip: Vector3 = h + Vector3(-0.42, 1.55, -0.2)
		b.rod(m("timber"), h + Vector3(-0.1, 0.4, -0.05), grip, 0.03, 6)
		b.rod(m("steel"), grip - Vector3(0.0, 0.0, 0.13), grip + Vector3(0.0, 0.0, 0.13), 0.028, 6)
		b.box(m("steel"), Vector3(0.34, 0.42, 0.03), Transform3D(Basis(Vector3.BACK, 0.26), h + Vector3(-0.02, 0.5, -0.04)), 0.01)
		# The sizes, laid out in stones on the snow: bottom, next, top.
		var x: float = rings_of(stand)[-1].x + float(stand["cols"][0][0]) + 1.5
		for r: Variant in stand["cols"][0]:
			_ring(b, snow, Vector2(x + float(r), 1.9), float(r), 0.085, 1)
			x += float(r) * 2.0 + 0.42
	var mi: MeshInstance3D = shown(b, parent)
	mi.name = "Yard"


## The skin of cleared snow over the whole place.
static func skin(snow: Snow) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	const N := Snow.N
	for j: int in N:
		for i: int in N:
			var g := Vector2(i, j) / (N - 1)
			var at: Vector2 = (g * 2.0 - Vector2.ONE) * Snow.HALF_M
			v.append(Vector3(at.x, snow.heights[j * N + i] + 0.02, at.y))
			uv.append(g)
			if i < N - 1 and j < N - 1:
				var q: int = j * N + i
				idx.append_array([q, q + 1, q + N, q + 1, q + N + 1, q + N])
	return _mesh(v, uv, PackedColorArray(), idx)


## The road's worn band through these points, fading out at both ends. rows: 5 points across each.
static func band(rows: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var along: float = 0.0
	for j: int in rows.size():
		var row: PackedVector3Array = rows[j]
		if j > 0:
			along += row[2].distance_to((rows[j - 1] as PackedVector3Array)[2])
		for i: int in 5:
			v.append(row[i])
			uv.append(Vector2(i / 4.0, along))
			c.append(Color(1, 1, 1, clampf(minf(j, rows.size() - 1 - j) / 5.0, 0.0, 1.0)))
			if i < 4 and j < rows.size() - 1:
				var q: int = j * 5 + i
				idx.append_array([q, q + 1, q + 5, q + 1, q + 6, q + 5])
	return _mesh(v, uv, c, idx)


static func _mesh(v: PackedVector3Array, uv: PackedVector2Array, c: PackedColorArray, idx: PackedInt32Array) -> ArrayMesh:
	var n := PackedVector3Array()
	n.resize(v.size())
	for t: int in range(0, idx.size(), 3):
		var f: Vector3 = (v[idx[t + 2]] - v[idx[t]]).cross(v[idx[t + 1]] - v[idx[t]])
		for q: int in 3:
			n[idx[t + q]] += f
	var up: float = 1.0 if v.is_empty() or n[0].dot(v[0] if v[0].length() > 100.0 else Vector3.UP) > 0.0 else -1.0
	for q: int in n.size():
		n[q] = n[q].normalized() * up
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	if not c.is_empty():
		arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


# --- What is found beside the stand -----------------------------------------------------------------

## The thing itself, its foot at the parent's place (the lamp for the gate hangs: its ring at the place).
static func find(kind: String, parent: Node3D, lit: bool = false, hung: bool = false) -> void:
	var b: KitMesh.Builder = kit(7)
	match kind:
		"lamp":
			var o := Vector3(0, -LAMP_H - 0.12 if hung else 0.0, 0)
			b.cyl(m("red"), 0.2, 0.13, KitMesh.xf(o), 0.03, 14)
			b.cyl(m("red"), 0.15, 0.06, KitMesh.xf(o + Vector3(0, 0.12, 0)), 0.02, 14)
			b.cyl("trim:warm" if lit else m("glass"), 0.125, 0.25, KitMesh.xf(o + Vector3(0, 0.17, 0)), 0.03, 14)
			for k: int in 4:
				var a: float = TAU * k / 4.0 + 0.4
				var side := Vector3(cos(a), 0, sin(a)) * 0.165
				b.rod(m("steel"), o + side + Vector3(0, 0.13, 0), o + side + Vector3(0, 0.45, 0), 0.014, 5)
			b.cyl(m("red"), 0.2, 0.06, KitMesh.xf(o + Vector3(0, 0.42, 0)), 0.02, 14)
			b.cyl(m("dark"), 0.12, 0.08, KitMesh.xf(o + Vector3(0, 0.48, 0)), 0.03, 12)
			var pts := PackedVector3Array()
			for k: int in 9:
				var a: float = PI * k / 8.0
				pts.append(o + Vector3(cos(a) * 0.15, 0.5 + sin(a) * 0.2, 0))
			b.tube(m("steel"), pts, 0.013, 5)
		"bucket":
			for k: int in 14:
				var a: float = TAU * k / 14.0
				var out := Vector3(cos(a), 0, sin(a))
				var face := Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.16)
				b.box("paint:#3d6f8c", Vector3(0.145, 0.4, 0.02), Transform3D(face, out * 0.285 + Vector3(0, 0.2, 0)), 0.004)
			for y: float in [0.05, 0.39]:
				var pts := PackedVector3Array()
				for k: int in 17:
					pts.append(Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * (0.262 if y < 0.2 else 0.322) + Vector3(0, y, 0))
				b.tube(m("steel"), pts, 0.016, 5)
			b.cyl("paint:#8b7d68", 0.27, 0.16, KitMesh.xf(Vector3.ZERO), 0.02, 14)  # old road grit in it
		"cable":
			for k: int in 5:
				var pts := PackedVector3Array()
				for q: int in 21:
					var a: float = TAU * q / 20.0
					pts.append(Vector3(cos(a) * (0.36 - k * 0.012), 0.05 + k * 0.055, sin(a) * (0.33 + k * 0.01)))
				b.tube(m("orange") if k % 2 == 0 else "paint:#c9772e", pts, 0.032, 6)
		"beam":
			b.box(m("timber"), Vector3(4.3, 0.12, 0.44), KitMesh.xf(Vector3(0, 0.06, 0)), 0.02)
			for sd: float in [-1.0, 1.0]:
				b.box(m("orange"), Vector3(0.34, 0.14, 0.46), KitMesh.xf(Vector3(sd * 1.85, 0.06, 0)), 0.02)
				b.box(m("steel"), Vector3(0.09, 0.15, 0.47), KitMesh.xf(Vector3(sd * 1.05, 0.06, 0)), 0.01)
			b.rod(m("steel"), Vector3(0, 0.1, 0), Vector3(0, -0.13, 0), 0.02, 5)
		"sign":
			var up := Basis(Vector3.RIGHT, PI * 0.5)
			b.cyl("paint:#2f4a61", 0.62, 0.05, Transform3D(up, Vector3(0, 0.62, -0.03)), 0.015, 28)
			b.cyl(m("orange"), 0.66, 0.035, Transform3D(up, Vector3(0, 0.62, -0.045)), 0.01, 28)
			b.decal("arrow", Vector2(0.78, 0.78), Transform3D(Basis(), Vector3(0, 0.62, 0.022)))
			b.box(m("steel"), Vector3(0.1, 0.9, 0.04), KitMesh.xf(Vector3(0, 0.62, -0.075)), 0.01)
	shown(b, parent)


## How a find lies by the stand, half in the snow.
static func lying(kind: String) -> Transform3D:
	match kind:
		"bucket": return Transform3D(Basis(Vector3.BACK, 1.25), Vector3(0, 0.2, 0))
		"lamp": return Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, -0.05, 0))
		"sign": return Transform3D(Basis(Vector3.RIGHT, -1.15), Vector3(0, 0.02, 0.4))
		"beam": return Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.05), Vector3(0, 0.02, 0))
	return Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, -0.03, 0))


## The snow it lies in.
static func drift(k: int, parent: Node3D) -> void:
	var b: KitMesh.Builder = kit(20 + k)
	_lay(b, m("snow"), k, Vector3(-0.1, -0.05, -0.3), Vector3(0.9, 0.24, 0.55), 0.4)
	_lay(b, m("snow"), k + 1, Vector3(0.45, -0.06, 0.05), Vector3(0.5, 0.17, 0.42), 1.4)
	shown(b, parent, false)


# --- The marker ---------------------------------------------------------------------------------------

## The balls' places: one Transform3D each (scale = radius), in the order they go up.
static func seats(stand: Dictionary, up: Array, snow: Snow) -> Array[Transform3D]:
	var cols: Array = stand["cols"]
	var by: Array = Snow.columns(cols, up)
	var rings: Array[Vector2] = rings_of(stand)
	var out: Array[Transform3D] = []
	for k: int in up.size():
		var at: Array = Snow.next_place(cols, up.slice(0, k))
		var ring: Vector2 = rings[at[0]]
		var y: float = Snow.seats(by[at[0]])[at[1]]
		var tilt := Basis(Vector3.BACK, -LEAN if stand.has("lean") else 0.0)
		var turn := Basis(Vector3.UP, k * 1.9 + 0.6)
		var sway := Vector3(sin(k * 2.7), 0, cos(k * 3.9)) * 0.03 * float(at[1])
		out.append(Transform3D(tilt * turn * Basis.from_scale(Vector3(1.04, Snow.PRESSED, 1.04) * float(up[k])), Vector3(ring.x, snow.height(ring), ring.y) + tilt * Vector3(0, y, 0) + sway))
	return out


static func head(stand: Dictionary, up: Array, snow: Snow, col: int = 0) -> Vector3:
	var ring: Vector2 = rings_of(stand)[col]
	var h: float = Snow.top_of(Snow.columns(stand["cols"], up)[col])
	return Vector3(ring.x, snow.height(ring), ring.y) + Basis(Vector3.BACK, -LEAN if stand.has("lean") else 0.0) * Vector3(0, h, 0)


## Where the find goes on the marker.
static func worn(kind: String, stand: Dictionary, up: Array, snow: Snow) -> Transform3D:
	var top: Vector3 = head(stand, up, snow)
	match kind:
		"bucket":
			return Transform3D(Basis(Vector3.UP, 0.4), top - Vector3(0, 0.07, 0))
		"beam":
			var other: Vector3 = head(stand, up, snow, 1)
			var along: Vector3 = (other - top).normalized()
			var up_: Vector3 = Vector3.BACK.cross(along)
			return Transform3D(Basis(along, up_, Vector3.BACK), (top + other) * 0.5 - up_ * 0.05)
		"sign":
			var foot2: Vector2 = pole_foot(stand)
			var foot := Vector3(foot2.x, snow.height(foot2), foot2.y)
			return Transform3D(Basis(), foot.lerp(pole_top(stand, snow), 0.74) + Vector3(0, -0.62, 0.19))
		"lamp":
			if "bucket" in stand["finds"]:
				return Transform3D(Basis(Vector3.UP, 0.4), top + Vector3(0, 0.09, 0))
			if "beam" in stand["finds"]:
				var mid: Transform3D = worn("beam", stand, up, snow)
				return Transform3D(Basis(), mid * Vector3(0, -0.1, 0))
			return Transform3D(Basis(Vector3.UP, 0.3), top - Vector3(0, 0.035, 0))
	return Transform3D(Basis(), top)


## The leaning marker's cable: twice round under the top ball, then down to pegs on both sides.
static func stays(stand: Dictionary, up: Array, snow: Snow, parent: Node3D) -> void:
	var b: KitMesh.Builder = kit(9)
	var at: Array[Transform3D] = seats(stand, up, snow)
	var last: Vector3 = at[-1].origin
	var below: Vector3 = at[-2].origin
	var axis: Vector3 = (last - below).normalized()
	var x: Vector3 = axis.cross(Vector3.BACK).normalized()
	var z: Vector3 = x.cross(axis)
	var neck: Vector3 = below.lerp(last, 0.6)
	var r: float = float(up[-1]) * 0.86
	var pts := PackedVector3Array()
	for k: int in 45:
		var a: float = TAU * k / 20.0
		pts.append(neck + (x * cos(a) + z * sin(a)) * r + axis * (k * 0.0024 - 0.05))
	b.tube(m("orange"), pts, 0.028, 6)
	for peg: Vector2 in [Vector2(-2.3, 1.3), Vector2(-2.2, -1.5)]:
		var foot := Vector3(peg.x, snow.height(peg), peg.y)
		var out: Vector3 = (foot - neck).slide(axis).normalized()
		var from: Vector3 = neck + out * r
		var line := PackedVector3Array()
		for k: int in 9:
			var t: float = k / 8.0
			line.append(from.lerp(foot + Vector3(0.03, 0.26, 0), t) - Vector3(0, sin(t * PI) * 0.06, 0))
		b.tube(m("orange"), line, 0.02, 5)
		b.rod(m("steel"), foot + Vector3(0.1, -0.2, 0), foot + Vector3(-0.06, 0.34, 0), 0.035, 6)
		_lay(b, "paint:#6b747e", 2, foot + Vector3(0.12, 0.03, 0.12), Vector3(0.14, 0.1, 0.12))
	shown(b, parent)


static func glow() -> MeshInstance3D:
	if not _kept.has("glow"):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://planet/planets/rime/jobs/roadmen_glow.gdshader")
		_kept["glow"] = mat
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.0, 3.0)
	mi.mesh = q
	mi.material_override = _kept["glow"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 6.0
	return mi
