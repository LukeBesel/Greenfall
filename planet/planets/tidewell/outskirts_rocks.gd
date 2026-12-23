extends RefCounted
## [tw-sea] Tidewell's bare rock: sea stacks and an arch out on the water, low skerries, boulders on
## the land. Made in code (no scans): a tube of rings along a path, or a ball cut flat by a dozen
## planes, pushed in and out by noise, with hard edges kept hard. outskirts_rock.gdshader lays the
## stone on. y = 0 is the waterline or the sand; feet go 3 m (land 0.9 m) below it.

const STACKS: int = 6
const SKERRIES: int = 3
const BOULDERS: int = 4
const CREASE: float = 0.82  # cos: faces turned less than about 35 degrees shade as one

static var _mats: Dictionary = {}


## Triangles gathered with a shade per corner.
class Stone:
	var v := PackedVector3Array()
	var c := PackedColorArray()  # r worn, g open to the sky, b the block's own seed
	var idx := PackedInt32Array()

	func mesh(mat: Material) -> ArrayMesh:
		@warning_ignore("integer_division")
		var n_tri: int = idx.size() / 3
		var fn := PackedVector3Array()
		fn.resize(n_tri)
		var at: Array[PackedInt32Array] = []
		at.resize(v.size())
		for t: int in n_tri:
			var a: Vector3 = v[idx[t * 3]]
			fn[t] = (v[idx[t * 3 + 1]] - a).cross(v[idx[t * 3 + 2]] - a)
			for k: int in 3:
				at[idx[t * 3 + k]].append(t)
		var ov := PackedVector3Array()
		var on := PackedVector3Array()
		var oc := PackedColorArray()
		var oi := PackedInt32Array()
		for t: int in n_tri:
			if fn[t].length_squared() < 1e-9:
				continue
			var own: Vector3 = fn[t].normalized()
			for k: int in [0, 2, 1]:  # Godot draws clockwise faces
				var i: int = idx[t * 3 + k]
				var nrm := Vector3.ZERO
				for o: int in at[i]:
					if fn[o].length_squared() > 1e-9 and fn[o].normalized().dot(own) > CREASE:
						nrm += fn[o]
				ov.append(v[i])
				on.append(nrm.normalized())
				oc.append(c[i])
				oi.append(oi.size())
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = ov
		arrays[Mesh.ARRAY_NORMAL] = on
		arrays[Mesh.ARRAY_COLOR] = oc
		arrays[Mesh.ARRAY_INDEX] = oi
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		m.surface_set_material(0, mat)
		return m


static func stack(variant: int, restored: bool, far: bool) -> ArrayMesh:
	var s := Stone.new()
	var sd: int = 310 + variant * 17
	match variant % STACKS:
		0:  # an old man: a leaning column on a wide foot
			_column(s, [[-3.0, 6.0, 5.6, 0.0, 0.0], [-0.4, 5.6, 5.2, 0.0, 0.0], [1.2, 4.3, 4.0, 0.1, 0.0], [5.0, 4.6, 4.1, 0.3, 0.1], [11.0, 4.1, 3.5, 0.7, 0.2], [17.0, 3.7, 3.4, 1.1, 0.2], [22.0, 3.3, 2.9, 1.3, 0.1], [24.5, 2.3, 2.1, 1.3, 0.0]], sd, far, 0.85)
		1:  # a tall fin
			_column(s, [[-3.0, 6.0, 4.6, 0.0, 0.0], [-0.4, 5.7, 4.2, 0.0, 0.0], [1.3, 4.7, 3.1, 0.0, 0.0], [7.0, 4.7, 3.0, -0.4, 0.0], [15.0, 3.7, 2.5, -0.9, 0.1], [23.0, 2.5, 1.9, -1.0, 0.3], [29.0, 1.3, 1.1, -0.7, 0.3], [31.0, 0.5, 0.5, -0.6, 0.3]], sd, far, 0.8)
		2:  # a table with an overhanging top
			_column(s, [[-3.0, 5.9, 5.6, 0.0, 0.0], [-0.4, 5.7, 5.4, 0.0, 0.0], [1.4, 4.5, 4.3, 0.0, 0.0], [5.0, 5.0, 4.6, 0.1, 0.0], [10.0, 5.4, 5.0, 0.0, 0.2], [13.4, 5.5, 5.1, -0.1, 0.2], [14.6, 4.9, 4.5, -0.1, 0.2]], sd, far, 0.75)
		3:  # an arch over the middle of its hex: a boat goes through
			_arch(s, sd, far)
		4:  # two heads on one foot
			_column(s, [[-3.0, 5.0, 5.2, -1.4, 0.0], [-0.4, 4.7, 4.9, -1.4, 0.0], [1.3, 3.7, 3.9, -1.5, 0.0], [8.0, 3.4, 3.5, -1.6, 0.2], [15.0, 2.7, 2.8, -1.9, 0.3], [19.5, 1.6, 1.8, -2.0, 0.3]], sd, far, 0.75)
			_column(s, [[-3.0, 3.6, 3.8, 3.0, 0.8], [-0.4, 3.3, 3.5, 3.0, 0.8], [1.3, 2.5, 2.8, 2.9, 0.8], [6.0, 2.2, 2.4, 2.8, 0.9], [10.5, 1.3, 1.5, 2.7, 1.0]], sd + 5, far, 0.6)
		5:  # a broken stub with its fallen blocks
			_column(s, [[-3.0, 4.6, 4.2, 0.0, 0.0], [-0.4, 4.2, 3.9, 0.0, 0.0], [1.2, 3.3, 3.1, 0.0, 0.0], [5.0, 3.1, 2.8, 0.2, 0.0], [8.0, 2.4, 2.3, 0.4, 0.0], [9.2, 1.5, 1.4, 0.5, 0.0]], sd, far, 0.7)
			_block(s, Vector3(-3.6, -0.3, 2.6), Vector3(1.7, 1.6, 1.4), sd + 1, far)
			_block(s, Vector3(3.4, -0.5, -2.9), Vector3(1.9, 1.4, 1.6), sd + 2, far)
	return s.mesh(material(1.3, 0.75 if restored else 0.35, 1.0 if restored else 0.0, 6.0))


static func skerry(variant: int, restored: bool, far: bool) -> ArrayMesh:
	var s := Stone.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5200 + variant * 13
	var n: int = [5, 7, 4][variant % SKERRIES]
	for i: int in n:
		var a: float = TAU * i / n + rng.randf() * 0.7
		var d: float = 0.0 if i == 0 else rng.randf_range(2.0, 3.4)
		var r: float = rng.randf_range(2.2, 2.9) if i == 0 else rng.randf_range(0.9, 1.9)
		# The beds lie one way, so the blocks of a skerry lean together.
		_block(s, Vector3(cos(a) * d, -0.25 * r, sin(a) * d * 0.8), Vector3(r * 1.15, r * rng.randf_range(0.65, 0.95), r * 0.85), 700 + variant * 40 + i, far, Vector3(0.22, 0.0, 0.12))
	return s.mesh(material(0.8, 0.8 if restored else 0.4, 0.0, 6.0))


## A handful of boulders half sunk in the sand.
static func boulders(variant: int, restored: bool, far: bool) -> ArrayMesh:
	var s := Stone.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 6400 + variant * 19
	var n: int = [4, 6, 3, 7][variant % BOULDERS]
	var big: float = [1.7, 1.15, 2.3, 0.85][variant % BOULDERS]
	for i: int in n:
		var a: float = TAU * i / n + rng.randf() * 0.8
		var r: float = big * (1.0 if i == 0 else rng.randf_range(0.28, 0.62))
		var d: float = 0.0 if i == 0 else big * rng.randf_range(0.95, 1.35)
		_block(s, Vector3(cos(a) * d, -r * 0.08, sin(a) * d), Vector3(r * rng.randf_range(0.95, 1.2), r * rng.randf_range(0.7, 0.95), r), 900 + variant * 50 + i, far, Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2)), true)
	return s.mesh(material(0.0, 0.0, 0.5 if restored else 0.0, 0.9))


static func material(wet_m: float, lime: float, turf: float, turf_from: float) -> ShaderMaterial:
	var key: String = "%.1f %.1f %.1f %.1f" % [wet_m, lime, turf, turf_from]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://planet/planets/tidewell/outskirts_rock.gdshader")
	m.set_shader_parameter("rock_alb", KitMat._tex("quarry_wall", "diff"))
	m.set_shader_parameter("rock_nrm", KitMat._tex("quarry_wall", "nor_gl"))
	m.set_shader_parameter("rock_arm", KitMat._tex("quarry_wall", "arm"))
	m.set_shader_parameter("wet_m", wet_m)
	m.set_shader_parameter("lime", lime)
	m.set_shader_parameter("turf", turf)
	m.set_shader_parameter("turf_from", turf_from)
	if wet_m == 0.0:
		m.set_shader_parameter("bed_m", 0.8)
		m.set_shader_parameter("tex_scale", 0.4)
	_mats[key] = m
	return m


# --- Shapes --------------------------------------------------------------------------------

static func _noise(seed_: int, metres: float) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0 / metres
	n.fractal_octaves = 3
	return n


## An upright rock. keys: [y, half width x, half width z, middle x, middle z], bottom to top.
static func _column(s: Stone, keys: Array, seed_: int, far: bool, rough: float) -> void:
	var path: Array = []
	var top: float = keys[-1][0]
	var step: float = 1.9 if far else 0.72
	var y: float = keys[0][0]
	while y < top + step * 0.5:
		var yy: float = minf(y, top)
		var k: int = 0
		while k < keys.size() - 2 and float(keys[k + 1][0]) < yy:
			k += 1
		var f: float = clampf((yy - float(keys[k][0])) / (float(keys[k + 1][0]) - float(keys[k][0])), 0.0, 1.0)
		var e: Array = []
		for j: int in 5:
			e.append(lerpf(keys[k][j], keys[k + 1][j], f))
		path.append([Vector3(e[3], yy, e[4]), Vector3.UP, float(e[1]), float(e[2])])
		y += step
	_loft(s, path, 12 if far else 26, seed_, rough)


static func _arch(s: Stone, seed_: int, far: bool) -> void:
	var pts: Array[Vector3] = [Vector3(-9.2, -3, 0), Vector3(-9.0, -0.4, 0), Vector3(-8.7, 1.4, 0), Vector3(-8.3, 6.0, 0), Vector3(-6.4, 11.0, 0.2), Vector3(-2.6, 13.7, 0.4), Vector3(2.2, 13.6, 0.4), Vector3(6.4, 11.2, 0.2), Vector3(8.6, 6.4, 0), Vector3(9.2, 1.4, 0), Vector3(9.5, -0.4, 0), Vector3(9.7, -3, 0)]
	var wide: Array[Vector2] = [Vector2(4.4, 5.2), Vector2(4.1, 4.9), Vector2(3.0, 3.8), Vector2(3.0, 3.6), Vector2(3.1, 3.3), Vector2(2.5, 2.8), Vector2(2.4, 2.7), Vector2(2.9, 3.0), Vector2(2.7, 3.2), Vector2(2.5, 3.2), Vector2(3.5, 4.2), Vector2(3.8, 4.5)]
	var path: Array = []
	var per: int = 2 if far else 5
	for i: int in pts.size() - 1:
		for k: int in per:
			var f: float = float(k) / per
			var p: Vector3 = pts[i].cubic_interpolate(pts[i + 1], pts[maxi(i - 1, 0)], pts[mini(i + 2, pts.size() - 1)], f)
			var r: Vector2 = wide[i].lerp(wide[i + 1], f)
			path.append([p, Vector3.ZERO, r.x, r.y])
	path.append([pts[-1], Vector3.ZERO, wide[-1].x, wide[-1].y])
	for i: int in path.size():
		path[i][1] = ((path[mini(i + 1, path.size() - 1)][0] as Vector3) - (path[maxi(i - 1, 0)][0] as Vector3)).normalized()
	_loft(s, path, 11 if far else 22, seed_, 0.7, 15.4)


## Rings along a path [middle, way, half width across, half width along z], skinned. Every bed
## of stone juts out or stands back a little; noise does the rest. flat_y: nothing rises past it.
static func _loft(s: Stone, path: Array, sides: int, seed_: int, rough: float, flat_y: float = INF) -> void:
	var big: FastNoiseLite = _noise(seed_, 6.5)
	var small: FastNoiseLite = _noise(seed_ + 1, 1.9)
	var base: int = s.v.size()
	var sd: float = fmod(seed_ * 0.137, 1.0)
	for r: Array in path:
		var mid: Vector3 = r[0]
		var ax: Vector3 = (r[1] as Vector3).cross(Vector3.BACK).normalized()
		for k: int in sides:
			var a: float = TAU * k / sides
			# Squarer than a circle: joints split this stone into faces.
			var ca: float = cos(a)
			var sa: float = sin(a)
			var sq: float = 1.0 / pow(pow(absf(ca), 3.2) + pow(absf(sa), 3.2), 1.0 / 3.2)
			sq = lerpf(1.0, sq, 0.75)
			var out: Vector3 = ax * (ca * float(r[2])) + Vector3.BACK * (sa * float(r[3]))
			var p: Vector3 = mid + out * sq
			var lie: float = (p.y + p.x * 0.12 - p.z * 0.07) / 1.7 + sd * 5.0
			lie += big.get_noise_3dv(p * 1.6) * 0.9  # as outskirts_rock.gdshader's beds: uneven, never a grid
			var bed: float = fposmod(sin(floorf(lie) * 12.9898) * 43758.5453, 1.0) - 0.5
			var push: float = big.get_noise_3dv(p) * 1.9 - absf(small.get_noise_3dv(p * 0.6)) * 1.5 + 0.25 + small.get_noise_3dv(p) * 0.5 + bed * 0.7
			p += out.normalized() * (push * rough)
			p.y += small.get_noise_3dv(p + Vector3(40, 0, 0)) * 0.35 * rough
			if p.y > flat_y:
				p.y = flat_y + (p.y - flat_y) * 0.12
			s.v.append(p)
			s.c.append(Color(clampf(push * 0.8, 0.0, 1.0), clampf(0.72 + push * 0.6, 0.15, 1.0), sd))
	var rings: int = path.size()
	for j: int in rings - 1:
		for k: int in sides:
			var k2: int = (k + 1) % sides
			var a0: int = base + j * sides + k
			var a1: int = base + j * sides + k2
			var b0: int = a0 + sides
			var b1: int = a1 + sides
			if (j + k) % 2 == 0:
				s.idx.append_array([a0, b0, b1, a0, b1, a1])
			else:
				s.idx.append_array([a0, b0, a1, a1, b0, b1])
	# The top: a low crown.
	var cap: int = s.v.size()
	var c := Vector3.ZERO
	for k: int in sides:
		c += s.v[base + (rings - 1) * sides + k]
	c /= sides
	s.v.append(c + (path[-1][1] as Vector3) * 0.25)
	s.c.append(Color(0.3, 1.0, sd))
	for k: int in sides:
		s.idx.append_array([base + (rings - 1) * sides + k, cap, base + (rings - 1) * sides + (k + 1) % sides])


## A block of stone: a ball cut by flat joints, its corners a little worn.
static func _block(s: Stone, at: Vector3, size: Vector3, seed_: int, far: bool, tip: Vector3 = Vector3.ZERO, bedded: bool = false) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 7 + 3
	var planes: Array[Vector3] = []
	var cut: PackedFloat32Array = []
	for i: int in 11:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 1), rng.randf_range(-1, 1)).normalized()
		planes.append(d)
		cut.append(rng.randf_range(0.6, 0.86))
	var n: FastNoiseLite = _noise(seed_, 0.9)
	var lat: int = 6 if far else 13
	var lon: int = 8 if far else 18
	var bs: Basis = Basis.from_euler(tip + Vector3(0, rng.randf() * TAU, 0))
	var base: int = s.v.size()
	var sd: float = rng.randf()
	for j: int in lat + 1:
		var th: float = PI * j / lat
		for k: int in lon:
			var a: float = TAU * k / lon
			var p := Vector3(sin(th) * cos(a), cos(th), sin(th) * sin(a))
			for i: int in planes.size():
				var over: float = p.dot(planes[i]) - cut[i]
				if over > 0.0:
					p -= planes[i] * over
			var nz: float = n.get_noise_3dv(p * 1.4)
			p *= 1.0 + nz * 0.09
			if bedded and p.y < 0.0:  # lies IN the sand: no underside to look under
				var wide: float = 1.0 - p.y * 0.55
				p = Vector3(p.x * wide, p.y, p.z * wide)
			var w: Vector3 = at + bs * (p * size)
			s.v.append(w)
			s.c.append(Color(clampf(p.length() * 1.6 - 1.1 + nz, 0.0, 1.0), clampf(0.45 + (w.y - at.y) / size.y * 0.5 + 0.3, 0.2, 1.0), sd))
	for j: int in lat:
		for k: int in lon:
			var a0: int = base + j * lon + k
			var a1: int = base + j * lon + (k + 1) % lon
			s.idx.append_array([a0, a1, a1 + lon, a0, a1 + lon, a0 + lon])
