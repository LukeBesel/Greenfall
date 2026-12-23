extends RefCounted
## What stands on the ice in "The long night": the old lantern, the lenses and the prism on their
## turntables, the frozen glass beds, the block of ice, the glasshouse, the light itself, and the gear
## round the edge. Every function gives a Node3D: foot at the origin, +Z forward, metres. Meshes and
## materials are made once and shared, so many copies are cheap.
##
## Names of children the play turns or shows:
##   lens, splitter   "Turn" (turn it about Y; the light leaves along its +Z), "Glow" (hidden)
##   bed              "Frost", "Plant", "Glow" (hidden), "Glass"
##   wall             "Ice"
## Things that change smoothly: set_beam(), set_lit(), set_melt(), set_bed(), set_lantern(),
## set_glasshouse(). Colliders: get_meta("solid") is an Array of [Transform3D, Vector3 size].
## The way out of the prism on its left (+X) is green, one bar; on its right (-X) violet, two bars:
## the same signs as on the beds.

const ICE := preload("res://planet/planets/rime/tales/night_ice.gdshader")
const BEAM := preload("res://planet/planets/rime/tales/night_beam.gdshader")
const GLOW := preload("res://planet/planets/rime/tales/night_glow.gdshader")
const GLASS := preload("res://planet/planets/rime/tales/night_glass.gdshader")
const BRASS := preload("res://planet/planets/rime/tales/night_brass.gdshader")
const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const LEAF := preload("res://planet/planets/rime/tales/night_leaf.gdshader")

const BEAM_Y: float = 1.0       # the height the light travels at
const NOTCHES: int = 8
const TINT: Dictionary = {
	"white": Color(1.0, 0.8, 0.52),
	"green": Color(0.24, 1.0, 0.46),
	"violet": Color(0.56, 0.36, 1.0),
}
const PALETTE: Dictionary = {"main": "#5f6a70", "crate": "#7a5a3c"}
const IRON := "paint:#48525a"
const OAK := "wood:#a17a56"
const PINE := "wood:#c4a67e"

static var _meshes: Dictionary = {}
static var _mats: Dictionary = {}


# --- Shapes ------------------------------------------------------------------------------------------

## Loose triangles in KitMesh's own form ([points, normals, colours, uvs, indices]).
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var i := PackedInt32Array()

	## `out`: roughly outwards. `m`: the edge mask of the three corners.
	func tri(a: Vector3, b: Vector3, d: Vector3, out: Vector3, m := Vector3.ZERO) -> void:
		var nrm: Vector3 = (b - a).cross(d - a)
		if nrm.length_squared() < 1e-14:
			return
		nrm = nrm.normalized()
		var flip: bool = nrm.dot(out) > 0.0  # front faces run clockwise
		if not flip:
			nrm = -nrm
		var at: int = v.size()
		v.append_array([a, b, d])
		n.append_array([nrm, nrm, nrm])
		for k: int in 3:
			c.append(Color(m[k], 1.0, 0.5))
		uv.append_array([Vector2(a.x + a.z, a.y), Vector2(b.x + b.z, b.y), Vector2(d.x + d.z, d.y)])
		i.append_array([at, at + 2, at + 1] if flip else [at, at + 1, at + 2])

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, out: Vector3, m := Vector4.ZERO) -> void:
		tri(a, b, d, out, Vector3(m.x, m.y, m.z))
		tri(a, d, e, out, Vector3(m.x, m.z, m.w))

	## Rounds what bends less than `deg`.
	func smooth(deg: float = 60.0) -> Geo:
		var at: Dictionary = {}
		for k: int in v.size():
			var key := Vector3i((v[k] * 2000.0).round())
			if not at.has(key):
				at[key] = []
			(at[key] as Array).append(k)
		var soft: PackedVector3Array = n.duplicate()
		var least: float = cos(deg_to_rad(deg))
		for same: Array in at.values():
			for k: int in same:
				var s := Vector3.ZERO
				for j: int in same:
					if n[j].dot(n[k]) > least:
						s += n[j]
				soft[k] = s.normalized()
		n = soft
		return self

	## Darker towards the foot, as things are that stand on something.
	func shade(foot: float = 0.55) -> Geo:
		var lo: float = INF
		var hi: float = -INF
		for p: Vector3 in v:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
		for k: int in v.size():
			c[k].g = lerpf(foot, 1.0, smoothstep(lo, lerpf(lo, hi, 0.6) + 0.001, v[k].y))
		return self

	func prim() -> Array:
		return [v, n, c, uv, i]


## A box with its edges taken off (44 triangles). `rough` moves each corner about: a hewn block.
static func _chunk(size: Vector3, cut: float = 0.012, rough: float = 0.0, seed_v: int = 0) -> Array:
	var g := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var h: Vector3 = size * 0.5
	var pts: Dictionary = {}
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			for sz: int in [-1, 1]:
				var s := Vector3(sx, sy, sz)
				var off := Vector3.ZERO
				var ct: float = cut
				if rough > 0.0:
					off = Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * rough
					ct = cut * rng.randf_range(0.4, 1.7)
				for ax: int in 3:
					var p: Vector3 = s * h
					for k: int in 3:
						if k != ax:
							p[k] -= s[k] * ct
					pts[[sx, sy, sz, ax]] = p + off
	var low: float = 0.25
	for ax: int in 3:
		var b: int = (ax + 1) % 3
		var d: int = (ax + 2) % 3
		for s: int in [-1, 1]:
			var ring: Array[Vector3] = []
			for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var k: Array = [0, 0, 0, ax]
				k[ax] = s
				k[b] = q[0]
				k[d] = q[1]
				ring.append(pts[k])
			var out := Vector3.ZERO
			out[ax] = s
			g.quad(ring[0], ring[1], ring[2], ring[3], out, Vector4(low, low, low, low))
		# the edges that run along ax
		for sb: int in [-1, 1]:
			for sd: int in [-1, 1]:
				var e: Array[Vector3] = []
				for q: Array in [[-1, b], [1, b], [1, d], [-1, d]]:
					var k: Array = [0, 0, 0, q[1]]
					k[ax] = q[0]
					k[b] = sb
					k[d] = sd
					e.append(pts[k])
				var out := Vector3.ZERO
				out[b] = sb
				out[d] = sd
				g.quad(e[0], e[1], e[2], e[3], out, Vector4.ONE)
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			for sz: int in [-1, 1]:
				g.tri(pts[[sx, sy, sz, 0]], pts[[sx, sy, sz, 1]], pts[[sx, sy, sz, 2]], Vector3(sx, sy, sz), Vector3.ONE)
	return g.shade(0.75).prim()


## Ice broken out of the lake: a block with uneven faces and blunt edges. `n`: how finely (faces along x, y, z).
static func _hewn(size: Vector3, n: Vector3i, rough: float, seed_v: int) -> Array:
	var g := Geo.new()
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 1.0
	var h: Vector3 = size * 0.5
	var place := func(q: Vector3) -> Vector3:  # q in -1..1
		var s: Vector3 = q.abs()
		var near: float = s.x + s.y + s.z - maxf(s.x, maxf(s.y, s.z)) - minf(s.x, minf(s.y, s.z))  # 1 on an edge
		var p: Vector3 = q * h
		var at: Vector3 = p * 2.1
		var off := Vector3(nz.get_noise_3dv(at), nz.get_noise_3dv(at + Vector3(9, 0, 0)), nz.get_noise_3dv(at + Vector3(0, 0, 17)))
		p += off * rough * 2.0
		return p - q * rough * (0.9 if near > 0.98 else 0.0) * (1.0 + off.x)
	for ax: int in 3:
		var b: int = (ax + 1) % 3
		var d: int = (ax + 2) % 3
		for sd: int in [-1, 1]:
			var out := Vector3.ZERO
			out[ax] = sd
			for i: int in n[b]:
				for j: int in n[d]:
					var c: Array[Vector3] = []
					var m := Vector4.ZERO
					for k: int in 4:
						var q := Vector3.ZERO
						q[ax] = sd
						q[b] = -1.0 + 2.0 * (i + (1 if k in [1, 2] else 0)) / n[b]
						q[d] = -1.0 + 2.0 * (j + (1 if k in [2, 3] else 0)) / n[d]
						m[k] = 0.85 if maxf(absf(q[b]), absf(q[d])) > 0.99 else 0.0
						c.append(place.call(q))
					g.quad(c[0], c[1], c[2], c[3], out, m)
	return g.smooth(14.0).prim()


## A plain box (12 triangles): bars and slats too thin for more.
static func _bar(size: Vector3) -> Array:
	var g := Geo.new()
	var h: Vector3 = size * 0.5
	for ax: int in 3:
		for s: int in [-1, 1]:
			var ring: Array[Vector3] = []
			for q: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[ax] = s * h[ax]
				p[(ax + 1) % 3] = q[0] * h[(ax + 1) % 3]
				p[(ax + 2) % 3] = q[1] * h[(ax + 2) % 3]
				ring.append(p)
			var out := Vector3.ZERO
			out[ax] = s
			g.quad(ring[0], ring[1], ring[2], ring[3], out, Vector4.ONE * 0.45)
	return g.prim()


## A bar from a to b, `w` wide across and `t` thick.
static func _strut(b: KitMesh.Builder, key: String, p: Vector3, q: Vector3, w: float, t: float) -> void:
	var y: Vector3 = (q - p).normalized()
	var ref: Vector3 = Vector3.RIGHT if absf(y.x) < 0.9 else Vector3.UP
	var z: Vector3 = ref.cross(y).normalized()
	b.add(key, _bar(Vector3(w, p.distance_to(q), t)), Transform3D(Basis(y.cross(z), y, z), (p + q) * 0.5))


## A flat plate cut to an outline (x, z), lying on y = 0, `t` thick.
static func _plate(outline: PackedVector2Array, t: float, cut: float = 0.0) -> Array:
	var g := Geo.new()
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	var top := PackedVector2Array()
	var count: int = outline.size()
	for k: int in count:
		var a: Vector2 = outline[(k + count - 1) % count]
		var b: Vector2 = outline[k]
		var d: Vector2 = outline[(k + 1) % count]
		var inward: Vector2 = -((b - a).normalized().orthogonal() + (d - b).normalized().orthogonal()).normalized()
		if Geometry2D.is_polygon_clockwise(outline):
			inward = -inward
		top.append(b + inward * cut)
	for k: int in range(0, tris.size(), 3):
		var p: Array[Vector3] = []
		for j: int in 3:
			p.append(Vector3(top[tris[k + j]].x, t, top[tris[k + j]].y))
		g.tri(p[0], p[1], p[2], Vector3.UP, Vector3.ONE * 0.3)
	for k: int in count:
		var a: Vector2 = outline[k]
		var b: Vector2 = outline[(k + 1) % count]
		var o: Vector2 = (b - a).orthogonal()
		var probe: Vector2 = (a + b) * 0.5 + o.normalized() * 0.002
		if Geometry2D.is_point_in_polygon(probe, outline):
			o = -o
		var ta: Vector2 = top[k]
		var tb: Vector2 = top[(k + 1) % count]
		g.quad(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y), Vector3(tb.x, t, tb.y), Vector3(ta.x, t, ta.y), Vector3(o.x, 0.0, o.y), Vector4(0.6, 0.6, 1, 1))
	return g.prim()


## A heap: half a ball pressed flat, uneven, its foot at y = 0.
static func _heap(rx: float, h: float, rz: float, seed_v: int, sides: int = 11, rings: int = 4, uneven: float = 0.22) -> Array:
	var g := Geo.new()
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 0.9
	var rows: Array[PackedVector3Array] = []
	for r: int in rings + 1:
		var row := PackedVector3Array()
		var lat: float = PI * 0.5 * r / rings
		for k: int in sides + 1:
			var a: float = TAU * (k % sides) / sides
			var d := Vector3(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat))
			var f: float = 1.0 + uneven * 2.0 * nz.get_noise_3dv(d * 1.4)
			row.append(Vector3(d.x * rx * f, pow(sin(lat), 1.25) * h * f, d.z * rz * f))
		rows.append(row)
	for r: int in rings:
		for k: int in sides:
			var out: Vector3 = rows[r][k] + Vector3(0, 0.1, 0)
			g.quad(rows[r][k], rows[r][k + 1], rows[r + 1][k + 1], rows[r + 1][k], out)
	return g.smooth(80.0).shade(0.7).prim()


## A splinter of ice standing up.
static func _shard(r: float, h: float, seed_v: int, sides: int = 5) -> Array:
	var g := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var lean := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22)) * h
	var rows: Array[PackedVector3Array] = []
	for lv: Array in [[-0.05, 1.0], [0.42, 0.86], [0.76, 0.5]]:
		var row := PackedVector3Array()
		for k: int in sides:
			var a: float = TAU * (k + rng.randf_range(-0.2, 0.2)) / sides
			row.append(Vector3(cos(a) * r, 0, sin(a) * r) * float(lv[1]) * rng.randf_range(0.75, 1.15) + lean * float(lv[0]) + Vector3(0, h * float(lv[0]) * rng.randf_range(0.9, 1.1), 0))
		rows.append(row)
	var tip: Vector3 = Vector3(rng.randf_range(-0.2, 0.2) * r, h, rng.randf_range(-0.2, 0.2) * r) + lean
	for l: int in 2:
		for k: int in sides:
			var j: int = (k + 1) % sides
			var out: Vector3 = (rows[l][k] + rows[l][j]) * 0.5 - lean * 0.3
			out.y = 0.02
			g.quad(rows[l][k], rows[l][j], rows[l + 1][j], rows[l + 1][k], out, Vector4(0.15, 0.55, 0.55, 0.15))
	for k: int in sides:
		var j: int = (k + 1) % sides
		var o: Vector3 = (rows[2][k] + rows[2][j]) * 0.5 - lean
		o.y = 0.3 * r
		g.tri(rows[2][k], rows[2][j], tip, o, Vector3(0.2, 0.4, 0.9))
	return g.prim()


static func _at(p: Vector3, rot_deg := Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(p, rot_deg)


# --- Materials ---------------------------------------------------------------------------------------

static func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	var head: String = key.get_slice(":", 0)
	var arg: String = key.get_slice(":", 1) if ":" in key else ""
	match head:
		"brass":
			m = _shader(BRASS, {})
		"paint":  # the kit's worn paint and timber, without the grime that climbs from the ground: this is ice
			m = _clean(KitMat.for_key(key, "repaired", false), {"grime": 0.15, "grime_height": 0.2, "dust": 0.0, "rust": 0.3, "edge_wear": 0.24, "patch_wear": 0.0})
		"steel":
			m = _clean(KitMat.for_key(key, "repaired", false), {"grime": 0.0, "dust": 0.0, "rust": 0.12, "base_metallic": 0.35, "base_tint": Color(1.7, 1.75, 1.85)})
		"snow":
			var s: StandardMaterial3D = Ice.snow().duplicate()  # the bank's own snow, for shapes without a flat map
			s.uv1_triplanar = true
			s.uv1_scale = Vector3.ONE * 0.5
			m = s
		"ice":  # cut clear ice: lenses, prisms
			m = _ice({"thick": 0.34, "grain": 3.6, "fracture": 0.9, "gather": 1.0})
		"block":
			m = _ice({"thick": 1.1, "grain": 1.5, "fracture": 1.0, "core_r": 0.8, "melt_span": Vector2(0.0, 2.05), "snow_top": 0.8, "rough": 0.14})
		"crust":
			m = _ice({"thick": 0.2, "grain": 5.0, "fracture": 1.0, "frosted": 0.42, "melt_span": Vector2(0.28, 1.2), "snow_top": 0.75, "rough": 0.24})
		"roof":  # the same on the glasshouse
			m = _clean(_mat("crust"), {"melt_span": Vector2(1.4, 3.4)})
		"fire":  # the lantern's ribbed glass
			m = _ice({"thick": 0.1, "grain": 9.0, "fracture": 0.3, "core": Vector3(0, 1.0, 0.36), "core_r": 0.16, "deep": Color(0.12, 0.07, 0.03), "body": Color(0.3, 0.2, 0.11), "pale": Color(0.62, 0.5, 0.36)})
		"glass":
			m = _shader(GLASS, {})
			(m as ShaderMaterial).render_priority = -1  # behind the beams
		"leaf":
			m = _shader(LEAF, {})
		"enamel":
			m = _flat(Color(0.8, 0.78, 0.7), 0.4, 0.1)
		"sign":
			m = _flat(TINT[arg], 0.4, 0.85)
		"lamp":
			m = _flat(Color(1.0, 0.74, 0.4), 0.4, 3.0)
		"cloth":
			var s: StandardMaterial3D = _flat(Color(0.78, 0.26, 0.1), 0.9, 0.05)
			s.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = s
		"rope":
			m = _flat(Color(0.5, 0.42, 0.3), 0.95, 0.0)
		"soil":
			m = _flat(Color(0.12, 0.085, 0.06), 0.95, 0.0)
		"beam":
			var p: Dictionary = {"tint": TINT[arg], "power": 0.72}
			if arg == "violet":
				p["beads"] = 1.0
				p["power"] = 0.8
			m = _shader(BEAM, p)
		"pool":  # light lying on the ice
			m = _shader(GLOW, {"tint": TINT[arg], "power": 0.24})
		"foot":  # the soft light round a lens's foot: the hint
			m = _shader(GLOW, {"tint": Color(0.55, 0.85, 1.0), "power": 0.5, "hole": 0.6, "breathe": 0.45})
		"bloom":
			m = _shader(GLOW, {"tint": TINT["white"], "power": 0.55, "face_eye": true})
		_:
			m = KitMat.for_key(key, "repaired", false)
	_mats[key] = m
	return m


static func _shader(s: Shader, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


static func _clean(m: Material, params: Dictionary) -> ShaderMaterial:
	var own: ShaderMaterial = m.duplicate()
	for k: String in params:
		own.set_shader_parameter(k, params[k])
	return own


static func _ice(params: Dictionary) -> ShaderMaterial:
	return _shader(ICE, params)


static func _flat(col: Color, rough: float, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m


## A mesh made once: `build` fills a KitMesh.Builder; surfaces take the material of their name.
static func _mesh(key: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var b := KitMesh.Builder.new(hash(key) & 0xffff, PALETTE, "repaired")
		build.call(b)
		var m: ArrayMesh = b.commit()
		for s: int in m.get_surface_count():
			m.surface_set_material(s, _mat(m.surface_get_name(s)))
		_meshes[key] = m
	return _meshes[key]


static func _put(host: Node3D, nm: String, mesh: Mesh, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(mi)
	return mi


## A square of light: flat on the ice, or facing the eye.
static func _light_quad(host: Node3D, nm: String, mat: String, size: Vector2, p: Vector3) -> MeshInstance3D:
	var flat: bool = mat != "bloom"
	var key: String = "quad_flat" if flat else "quad_eye"
	if not _meshes.has(key):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		if flat:
			q.orientation = PlaneMesh.FACE_Y
		_meshes[key] = q
	var mi: MeshInstance3D = _put(host, nm, _meshes[key], false)
	mi.material_override = _mat(mat)
	mi.position = p
	mi.scale = Vector3(size.x, 1.0, size.y) if flat else Vector3(size.x, size.y, 1.0)
	return mi


static func _omni(host: Node3D, p: Vector3, reach: float, energy: float, col: Color = Color(1.0, 0.72, 0.42)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "Light"
	l.light_color = col
	l.light_energy = energy
	l.light_specular = 0.0  # no hard spot of it on the ice
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.shadow_enabled = false
	l.position = p
	host.add_child(l)
	return l


static func _solid(n: Node3D, boxes: Array) -> void:
	var out: Array = []
	for b: Array in boxes:
		out.append([Transform3D(Basis(), b[0]) if b[0] is Vector3 else b[0], b[1]])
	n.set_meta("solid", out)


# --- The lantern -------------------------------------------------------------------------------------

static func lantern(lit: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "Lantern"
	_put(n, "Body", _mesh("lantern", _build_lantern))
	var glow := Node3D.new()
	glow.name = "Glow"
	n.add_child(glow)
	_light_quad(glow, "Bloom", "bloom", Vector2(1.5, 1.5), Vector3(0, BEAM_Y, 0.42))
	_light_quad(glow, "Pool", "pool:white", Vector2(4.6, 4.6), Vector3(0, 0.024, 0.5))
	_omni(glow, Vector3(0, 1.25, 0.75), 6.0, 1.5)
	_solid(n, [[Vector3(0, 0.8, 0), Vector3(0.8, 1.6, 0.8)]])
	set_lantern(n, 1.0 if lit else 0.0)
	return n


## 0 dark .. 1 burning.
static func set_lantern(node: Node3D, lit: float) -> void:
	(node.get_node("Body") as MeshInstance3D).set_instance_shader_parameter("lit", lit * 2.6)
	var glow: Node3D = node.get_node("Glow")
	glow.visible = lit > 0.01
	(glow.get_node("Light") as OmniLight3D).light_energy = 1.5 * lit
	for nm: String in ["Bloom", "Pool"]:
		(glow.get_node(nm) as MeshInstance3D).set_instance_shader_parameter("fade", lit)


static func _build_lantern(b: KitMesh.Builder) -> void:
	# three legs, a brace between them, plates on the ice
	for k: int in 3:
		var a: float = TAU * k / 3.0 + PI / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		_strut(b, IRON, out * 0.42 + Vector3(0, 0.02, 0), out * 0.09 + Vector3(0, 0.8, 0), 0.045, 0.03)
		b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.075, 0, 1), Vector3(0.06, 0.03, 1), Vector3(0, 0.035, 0)]), 8), _at(out * 0.42))
		var a2: float = a + TAU / 3.0
		_strut(b, IRON, out * 0.29 + Vector3(0, 0.32, 0), Vector3(cos(a2), 0, sin(a2)) * 0.29 + Vector3(0, 0.32, 0), 0.016, 0.03)
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0, 0.74, 0), Vector3(0.13, 0.76, 1), Vector3(0.2, 0.79, 1), Vector3(0.2, 0.83, 1), Vector3(0, 0.83, 0)]), 16))
	# the housing: a drum with brass hoops, a vented cap, a bail to carry it by
	b.add("paint:#39443f", KitMesh.lathe(PackedVector3Array([Vector3(0.165, 0.83, 0.4), Vector3(0.165, 1.2, 0.4)]), 16))
	for y: float in [0.83, 1.17]:
		b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.165, y, 0), Vector3(0.182, y + 0.006, 1), Vector3(0.182, y + 0.032, 1), Vector3(0.165, y + 0.04, 0)]), 16))
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.21, 1.2, 1), Vector3(0.2, 1.225, 1), Vector3(0.09, 1.31, 0.5), Vector3(0.09, 1.37, 0.5), Vector3(0.125, 1.375, 1), Vector3(0.115, 1.4, 1), Vector3(0, 1.45, 0.4)]), 16))
	b.add("brass", KitMesh.sweep(PackedVector3Array([Vector3(-0.2, 1.16, 0), Vector3(-0.23, 1.36, 0), Vector3(-0.15, 1.53, 0), Vector3(0, 1.6, 0), Vector3(0.15, 1.53, 0), Vector3(0.23, 1.36, 0), Vector3(0.2, 1.16, 0)]), 0.011, 5))
	b.add(OAK, _chunk(Vector3(0.16, 0.035, 0.035), 0.01), _at(Vector3(0, 1.6, 0)))
	# the barrel and its ribbed glass, looking along +Z
	var ahead := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, BEAM_Y, 0))
	b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.12, 0.1, 0), Vector3(0.13, 0.22, 0.4), Vector3(0.17, 0.27, 0.6), Vector3(0.17, 0.35, 0.6), Vector3(0.19, 0.355, 1), Vector3(0.19, 0.385, 1), Vector3(0.158, 0.39, 1), Vector3(0.15, 0.35, 0.5)]), 18), ahead)
	b.add("fire", KitMesh.lathe(PackedVector3Array([Vector3(0.156, 0.35, 0.1), Vector3(0.14, 0.375, 1), Vector3(0.115, 0.365, 0.2), Vector3(0.1, 0.392, 1), Vector3(0.075, 0.382, 0.3), Vector3(0.055, 0.405, 1), Vector3(0, 0.41, 1)]), 18), ahead)
	# small amber panes at the sides, the oil tank and the wick's key behind
	for sd: float in [-1.0, 1.0]:
		b.add("brass", _chunk(Vector3(0.02, 0.17, 0.12), 0.008), _at(Vector3(sd * 0.166, 1.0, 0)))
		b.add("fire", _bar(Vector3(0.01, 0.12, 0.075)), _at(Vector3(sd * 0.177, 1.0, 0)))
	b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.0, 0.86, 0), Vector3(0.075, 0.865, 1), Vector3(0.075, 1.02, 0.4), Vector3(0.05, 1.05, 1), Vector3(0.02, 1.055, 0), Vector3(0.02, 1.09, 1), Vector3(0, 1.09, 0)]), 10), _at(Vector3(0, 0, -0.22)))


# --- Turntables, lenses, the prism ---------------------------------------------------------------------

static func turntable() -> Node3D:
	var n := Node3D.new()
	n.name = "Turntable"
	_put(n, "Stand", _mesh("stand", _build_stand))
	_solid(n, [[Vector3(0, 0.16, 0), Vector3(1.15, 0.32, 1.15)]])
	return n


static func lens() -> Node3D:
	return _on_stand("Lens", _build_lens)


static func splitter() -> Node3D:
	return _on_stand("Splitter", _build_splitter)


static func _on_stand(nm: String, build: Callable) -> Node3D:
	var n: Node3D = turntable()
	n.name = nm
	var turn := Node3D.new()
	turn.name = "Turn"
	n.add_child(turn)
	_put(turn, "Body", _mesh(nm.to_lower(), build))
	var glow: MeshInstance3D = _light_quad(n, "Glow", "foot", Vector2(3.4, 3.4), Vector3(0, 0.026, 0))
	glow.visible = false
	_solid(n, [[Vector3(0, 0.16, 0), Vector3(1.15, 0.32, 1.15)], [Vector3(0, 0.95, 0), Vector3(0.95, 1.4, 0.95)]])
	return n


## Light goes through a lens, a prism or a block: `kind` as in beam(), `much` 0..1.
static func set_lit(node: Node3D, kind: String, much: float) -> void:
	for path: String in ["Turn/Body", "Ice"]:
		var mi: MeshInstance3D = node.get_node_or_null(path)
		if mi != null:
			mi.set_instance_shader_parameter("lit", much)
			mi.set_instance_shader_parameter("lit_col", TINT.get(kind, TINT["white"]))


## The stand: an iron foot frozen into the ice, a brass dial with eight notches.
static func _build_stand(b: KitMesh.Builder) -> void:
	b.add("snow", _heap(0.7, 0.07, 0.68, 5, 24, 2, 0.09))
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.56, 0.0, 0.3), Vector3(0.56, 0.1, 1), Vector3(0.5, 0.13, 1), Vector3(0.34, 0.16, 0.4), Vector3(0.32, 0.24, 0.4), Vector3(0.5, 0.265, 0.6)]), 16))
	for k: int in 4:
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.035, 0, 1), Vector3(0.03, 0.025, 1), Vector3(0, 0.03, 0.5)]), 6), _at(Vector3(cos(TAU * (k + 0.5) / 4.0) * 0.46, 0.13, sin(TAU * (k + 0.5) / 4.0) * 0.46)))
	var o := PackedVector2Array()
	for k: int in NOTCHES:
		var a: float = TAU * k / NOTCHES
		for q: Array in [[-0.085, 0.6], [-0.05, 0.52], [0.05, 0.52], [0.085, 0.6], [PI / NOTCHES, 0.6]]:
			o.append(Vector2(cos(a + float(q[0])), sin(a + float(q[0]))) * float(q[1]))
	b.add("brass", _plate(o, 0.05, 0.008), _at(Vector3(0, 0.262, 0)))
	# the seat a lens stands in: a raised iron ring, dark in the middle
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.42, 0.31, 0.4), Vector3(0.42, 0.345, 1), Vector3(0.39, 0.352, 1), Vector3(0.24, 0.352, 0.8), Vector3(0.22, 0.33, 0.6)]), 16))
	b.add("soil", KitMesh.lathe(PackedVector3Array([Vector3(0.225, 0.331, 0), Vector3(0.0, 0.325, 0)]), 12))


## What the two on their stands share: a round iron table that turns, with the way out in brass.
static func _pointer(b: KitMesh.Builder, turn: float, bars: int, sign_mat: String) -> void:
	var t := Transform3D(Basis(Vector3.UP, turn), Vector3(0, 0.318, 0))
	var arrow := PackedVector2Array([Vector2(-0.07, 0.36), Vector2(-0.085, 0.74), Vector2(-0.24, 0.71), Vector2(0.0, 1.12), Vector2(0.24, 0.71), Vector2(0.085, 0.74), Vector2(0.07, 0.36)])
	b.add("brass", _plate(arrow, 0.032, 0.01), t)
	# the inlay that can be read from afar
	if bars == 0:
		b.add(sign_mat, _plate(PackedVector2Array([Vector2(-0.038, 0.42), Vector2(-0.038, 0.785), Vector2(-0.15, 0.765), Vector2(0.0, 1.03), Vector2(0.15, 0.765), Vector2(0.038, 0.785), Vector2(0.038, 0.42)]), 0.01), t * _at(Vector3(0, 0.032, 0)))
	elif bars == 1:
		b.add(sign_mat, _plate(_leaf(0.06, 0.36), 0.01), t * _at(Vector3(0, 0.032, 0.68)))
	else:
		for x: float in [-0.036, 0.036]:
			b.add(sign_mat, _plate(PackedVector2Array([Vector2(x - 0.02, 0.48), Vector2(x - 0.02, 0.84), Vector2(x + 0.02, 0.84), Vector2(x + 0.02, 0.48)]), 0.01), t * _at(Vector3(0, 0.032, 0)))


## A leaf's outline round the origin, `h` long in z.
static func _leaf(w: float, h: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for k: int in 5:
		o.append(Vector2(sin(PI * k / 5.0) * w, -h * 0.5 + h * k / 5.0))
	for k: int in 5:
		o.append(Vector2(-sin(PI * k / 5.0) * w, h * 0.5 - h * k / 5.0))
	return o


static func _build_lens(b: KitMesh.Builder) -> void:
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.2, 0.33, 0.5), Vector3(0.2, 0.375, 1), Vector3(0.17, 0.39, 1), Vector3(0.0, 0.39, 0.2)]), 12))
	_pointer(b, 0.0, 0, "enamel")
	# the fork that holds the ring, with its two pivots
	for sd: float in [-1.0, 1.0]:
		_strut(b, IRON, Vector3(sd * 0.1, 0.375, 0), Vector3(sd * 0.67, 0.5, 0), 0.05, 0.09)
		_strut(b, IRON, Vector3(sd * 0.665, 0.49, 0), Vector3(sd * 0.665, 1.08, 0), 0.035, 0.085)
		b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.05, -0.05, 0), Vector3(0.05, 0.04, 1), Vector3(0.03, 0.07, 1), Vector3(0, 0.07, 0)]), 8), Transform3D(Basis(Vector3.BACK, -sd * PI * 0.5), Vector3(sd * 0.67, BEAM_Y, 0)))
	var ahead := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, BEAM_Y, 0))
	b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.545, -0.045, 1), Vector3(0.61, -0.045, 1), Vector3(0.62, 0.0, 0.4), Vector3(0.61, 0.05, 1), Vector3(0.545, 0.05, 1), Vector3(0.545, -0.045, 0.5)]), 26), ahead)
	# a brass hood over the front, open behind: from above it shows which way the light leaves
	var g := Geo.new()
	const STEPS := 10
	for k: int in STEPS:
		var a0: float = lerpf(0.62, PI - 0.62, float(k) / STEPS)
		var a1: float = lerpf(0.62, PI - 0.62, float(k + 1) / STEPS)
		var d0 := Vector3(cos(a0), sin(a0), 0)
		var d1 := Vector3(cos(a1), sin(a1), 0)
		var z0: float = 0.12 + 0.24 * sin(PI * float(k) / STEPS)
		var z1: float = 0.12 + 0.24 * sin(PI * float(k + 1) / STEPS)
		for sd: float in [1.0, -1.0]:
			var r: float = 0.612 if sd > 0.0 else 0.6
			g.quad(d0 * r + Vector3(0, 0, 0.03), d1 * r + Vector3(0, 0, 0.03), d1 * (r + 0.05) + Vector3(0, 0, z1), d0 * (r + 0.05) + Vector3(0, 0, z0), (d0 + d1) * sd, Vector4(0.2, 0.2, 1, 1))
		g.quad(d0 * 0.65 + Vector3(0, 0, z0), d1 * 0.65 + Vector3(0, 0, z1), d1 * 0.662 + Vector3(0, 0, z1), d0 * 0.662 + Vector3(0, 0, z0), Vector3(0, 0, 1), Vector4.ONE)
	b.add("brass", g.smooth(40.0).prim(), _at(Vector3(0, BEAM_Y, 0)))
	b.add("ice", _disc(), _at(Vector3(0, BEAM_Y, 0)))


## The cut disc: two shallow domes and a rim of flats.
static func _disc() -> Array:
	var g := Geo.new()
	const SIDES := 18
	var prof: Array = [[0.0, 0.13, 0.0], [0.2, 0.118, 0.0], [0.38, 0.082, 0.05], [0.47, 0.055, 0.9], [0.552, 0.03, 1.0], [0.552, -0.03, 1.0], [0.47, -0.055, 0.9], [0.38, -0.082, 0.05], [0.2, -0.118, 0.0], [0.0, -0.13, 0.0]]
	for l: int in prof.size() - 1:
		for k: int in SIDES:
			var a0: float = TAU * k / SIDES
			var a1: float = TAU * (k + 1) / SIDES
			var p: Array = prof[l]
			var q: Array = prof[l + 1]
			var d0 := Vector3(cos(a0), sin(a0), 0)
			var d1 := Vector3(cos(a1), sin(a1), 0)
			var out: Vector3 = (d0 + d1) * absf(float(q[1]) + float(p[1])) * 0.2 + Vector3(0, 0, float(p[1]) + float(q[1]))
			if l == 4:
				out = d0 + d1
			g.quad(d0 * float(p[0]) + Vector3(0, 0, p[1]), d1 * float(p[0]) + Vector3(0, 0, p[1]), d1 * float(q[0]) + Vector3(0, 0, q[1]), d0 * float(q[0]) + Vector3(0, 0, q[1]), out, Vector4(p[2], p[2], q[2], q[2]))
	return g.smooth(16.0).prim()


## The prism: a right angle points along +Z, so its two faces look out at 45 degrees left and right.
static func _build_splitter(b: KitMesh.Builder) -> void:
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.2, 0.33, 0.5), Vector3(0.2, 0.375, 1), Vector3(0.17, 0.39, 1), Vector3(0.0, 0.39, 0.2)]), 12))
	_pointer(b, PI * 0.25, 1, "sign:green")
	_pointer(b, -PI * 0.25, 2, "sign:violet")
	var o: Array[Vector2] = [Vector2(-0.5, -0.24), Vector2(0.5, -0.24), Vector2(0.0, 0.26)]
	for y: float in [0.36, 1.46]:  # brass shoes below and above
		var p := PackedVector2Array()
		for q: Vector2 in o:
			p.append(q * 1.16)
		b.add("brass", _plate(p, 0.05, 0.012), _at(Vector3(0, y, 0)))
	for q: Vector2 in o:
		_strut(b, IRON, Vector3(q.x * 1.1, 0.4, q.y * 1.1), Vector3(q.x * 1.1, 1.48, q.y * 1.1), 0.03, 0.03)
	b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.07, 0, 1), Vector3(0.05, 0.04, 1), Vector3(0.02, 0.06, 0), Vector3(0.035, 0.09, 1), Vector3(0, 0.12, 1)]), 10), _at(Vector3(0, 1.51, -0.06)))
	var g := Geo.new()
	const CUT := 0.05
	var ring: Array[Vector2] = []
	for k: int in 3:
		var p: Vector2 = o[k]
		ring.append(p + (o[(k + 2) % 3] - p).normalized() * CUT)
		ring.append(p + (o[(k + 1) % 3] - p).normalized() * CUT)
	for k: int in 6:
		var p: Vector2 = ring[k]
		var q: Vector2 = ring[(k + 1) % 6]
		var out := Vector3(p.x + q.x, 0, p.y + q.y)
		var m: float = 1.0 if k % 2 == 0 else 0.0
		var rows: Array = [[0.41, 0.8], [0.47, m], [0.94, m], [1.4, m], [1.46, 0.8]]
		for r: int in 4:
			var y0: float = rows[r][0]
			var y1: float = rows[r + 1][0]
			g.quad(Vector3(p.x, y0, p.y), Vector3(q.x, y0, q.y), Vector3(q.x, y1, q.y), Vector3(p.x, y1, p.y), out, Vector4(rows[r][1], rows[r][1], rows[r + 1][1], rows[r + 1][1]))
	b.add("ice", g.prim())


# --- The glass beds ------------------------------------------------------------------------------------

const BED_X: float = 0.8
const BED_Z: float = 0.55
const SILL: float = 0.34
const EAVE: float = 0.74
const RIDGE: float = 1.14

static func bed(want: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Bed"
	n.set_meta("want", want)
	_put(n, "Frame", _mesh("bed_" + want, _build_bed.bind(want)))
	var plant: MeshInstance3D = _put(n, "Plant", _mesh("plants_" + want, _build_seedlings.bind(want)))
	plant.position.y = SILL - 0.05
	plant.scale = Vector3.ONE * 0.3
	var glass: MeshInstance3D = _put(n, "Glass", _mesh("bed_glass", _build_bed_glass), false)
	glass.set_instance_shader_parameter("lit", 0.6)
	_put(n, "Frost", _mesh("bed_frost", _build_bed_frost))
	var glow := Node3D.new()
	glow.name = "Glow"
	n.add_child(glow)
	_light_quad(glow, "Pool", "pool:white", Vector2(3.8, 3.3), Vector3(0, 0.024, 0))
	_light_quad(glow, "Bloom", "bloom", Vector2(1.7, 1.4), Vector3(0, 0.62, 0))
	_omni(glow, Vector3(0, 0.95, 0), 2.6, 1.1)
	glow.visible = false
	_solid(n, [[Vector3(0, 0.56, 0), Vector3(1.7, 1.12, 1.2)]])
	return n


## A bed from frozen (0) to thawed, lit and grown (1), all its parts together.
static func set_bed(node: Node3D, lit: float) -> void:
	set_melt(node, smoothstep(0.0, 0.6, lit))
	(node.get_node("Glass") as MeshInstance3D).set_instance_shader_parameter("lit", lerpf(0.6, 1.0, lit))
	var plant: Node3D = node.get_node("Plant")
	var s: float = lerpf(0.3, 1.0, smoothstep(0.35, 1.0, lit))
	plant.scale = Vector3(lerpf(0.75, 1.0, s), s, lerpf(0.75, 1.0, s))
	var glow: Node3D = node.get_node("Glow")
	var g: float = smoothstep(0.1, 0.8, lit)
	glow.visible = g > 0.01
	(glow.get_node("Light") as OmniLight3D).light_energy = 1.1 * g
	for nm: String in ["Pool", "Bloom"]:
		(glow.get_node(nm) as MeshInstance3D).set_instance_shader_parameter("fade", g * (0.4 if nm == "Bloom" else 0.7))


## Ice on a bed ("Frost") or across the way ("Ice") is eaten away: 0 whole .. 1 gone.
static func set_melt(node: Node3D, much: float) -> void:
	for nm: String in ["Frost", "Ice"]:
		var mi: MeshInstance3D = node.get_node_or_null(nm)
		if mi != null:
			mi.set_instance_shader_parameter("melt", much)
			mi.visible = much < 0.995


static func _build_bed(b: KitMesh.Builder, want: String) -> void:
	b.add("snow", _heap(0.98, 0.09, 0.75, 8, 24, 2, 0.09))
	# two boards high all round, corner posts, iron angles
	for y: float in [0.1, 0.255]:
		for sd: float in [-1.0, 1.0]:
			b.add(OAK, _chunk(Vector3(BED_X * 2.0, 0.145, 0.05), 0.01), _at(Vector3(0, y, sd * BED_Z)))
			b.add(OAK, _bar(Vector3(0.05, 0.145, BED_Z * 2.0 - 0.05)), _at(Vector3(sd * (BED_X - 0.025), y, 0)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.add(IRON, _bar(Vector3(0.075, 0.34, 0.075)), _at(Vector3(sx * (BED_X - 0.015), 0.17, sz * (BED_Z + 0.005))))
	b.add("soil", _heap(BED_X * 1.02, 0.07, BED_Z * 1.02, 3, 12, 3, 0.1), _at(Vector3(0, SILL - 0.11, 0)))
	# the iron frame of a little glasshouse
	const T := 0.03
	for x: float in [-BED_X, 0.0, BED_X]:
		for sz: float in [-1.0, 1.0]:
			_strut(b, IRON, Vector3(x, SILL, sz * BED_Z), Vector3(x, EAVE, sz * BED_Z), T, T)
			_strut(b, IRON, Vector3(x, EAVE, sz * BED_Z), Vector3(x, RIDGE, 0), T, T)
	for sz: float in [-1.0, 1.0]:
		b.add(IRON, _bar(Vector3(BED_X * 2.0 + 0.06, T, 0.05)), _at(Vector3(0, SILL, sz * BED_Z)))
		b.add(IRON, _bar(Vector3(BED_X * 2.0 + 0.06, 0.035, 0.045)), _at(Vector3(0, EAVE, sz * BED_Z)))
	for sx: float in [-1.0, 1.0]:
		b.add(IRON, _bar(Vector3(0.05, T, BED_Z * 2.0)), _at(Vector3(sx * BED_X, SILL, 0)))
		b.add(IRON, _bar(Vector3(0.03, T, BED_Z * 2.0)), _at(Vector3(sx * BED_X, EAVE, 0)))
	b.add("brass", _chunk(Vector3(BED_X * 2.0 + 0.14, 0.05, 0.06), 0.014), _at(Vector3(0, RIDGE + 0.01, 0)))
	# the plate that says which light it wants, before and behind
	for sd: float in [1.0, -1.0]:
		var t := Transform3D(Basis(Vector3.UP, 0.0 if sd > 0.0 else PI), Vector3.ZERO) * _at(Vector3(0, 0.3, BED_Z + 0.12), Vector3(52, 0, 0))
		var o := PackedVector2Array()
		for q: Vector2 in [Vector2(-0.3, -0.2), Vector2(0.3, -0.2), Vector2(0.34, -0.16), Vector2(0.34, 0.16), Vector2(0.3, 0.2), Vector2(-0.3, 0.2), Vector2(-0.34, 0.16), Vector2(-0.34, -0.16)]:
			o.append(q)
		b.add("brass", _plate(o, 0.03, 0.01), t)
		var o2 := PackedVector2Array()
		for q: Vector2 in o:
			o2.append(q * Vector2(0.9, 0.84))
		b.add("paint:#1f2a33", _plate(o2, 0.006), t * _at(Vector3(0, 0.03, 0)))
		_shape(b, want, t * _at(Vector3(0, 0.036, 0)))


## The three signs, about 0.3 m: a disc, a leaf, two bars.
static func _shape(b: KitMesh.Builder, want: String, t: Transform3D) -> void:
	var key: String = "sign:" + want
	match want:
		"green":
			b.add(key, _plate(_leaf(0.085, 0.46), 0.014, 0.006), t * _at(Vector3.ZERO, Vector3(0, 90, 0)))
		"violet":
			for z: float in [-0.065, 0.065]:
				b.add(key, _plate(PackedVector2Array([Vector2(-0.2, z - 0.035), Vector2(0.2, z - 0.035), Vector2(0.2, z + 0.035), Vector2(-0.2, z + 0.035)]), 0.014, 0.006), t)
		_:
			var o := PackedVector2Array()
			for k: int in 16:
				o.append(Vector2(cos(TAU * k / 16.0), sin(TAU * k / 16.0)) * 0.12)
			b.add(key, _plate(o, 0.014, 0.006), t)


static func _pane(g: Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var at: int = g.uv.size()
	g.quad(a, b, c, d, out)
	var uvs: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]
	for k: int in g.uv.size() - at:
		g.uv[at + k] = uvs[k]


static func _build_bed_glass(b: KitMesh.Builder) -> void:
	var g := Geo.new()
	for x: float in [-BED_X, 0.0]:
		for sz: float in [-1.0, 1.0]:
			var z: float = sz * BED_Z
			_pane(g, Vector3(x, SILL, z), Vector3(x + BED_X, SILL, z), Vector3(x + BED_X, EAVE, z), Vector3(x, EAVE, z), Vector3(0, 0, sz))
			_pane(g, Vector3(x, EAVE, z), Vector3(x + BED_X, EAVE, z), Vector3(x + BED_X, RIDGE, 0), Vector3(x, RIDGE, 0), Vector3(0, 1, sz))
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * BED_X
		_pane(g, Vector3(x, SILL, -BED_Z), Vector3(x, SILL, BED_Z), Vector3(x, EAVE, BED_Z), Vector3(x, EAVE, -BED_Z), Vector3(sx, 0, 0))
		g.tri(Vector3(x, EAVE, -BED_Z), Vector3(x, EAVE, BED_Z), Vector3(x, RIDGE, 0), Vector3(sx, 0, 0))
	b.add("glass", g.prim())


## Ice grown over the glass: thick on the roof, hanging from the eaves.
static func _build_bed_frost(b: KitMesh.Builder) -> void:
	b.add("crust", _shell(BED_X, BED_Z, SILL - 0.04, EAVE, RIDGE, 0.045, 9, 21))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for sz: float in [-1.0, 1.0]:
		for k: int in 9:
			var x: float = lerpf(-BED_X, BED_X, (k + rng.randf_range(0.15, 0.85)) / 9.0)
			b.add("crust", KitMesh.lathe(PackedVector3Array([Vector3(0, -rng.randf_range(0.12, 0.3), 1), Vector3(rng.randf_range(0.02, 0.036), 0.03, 0.2)]), 4), _at(Vector3(x, EAVE - 0.01, sz * (BED_Z + 0.05))))


## A gabled crust `grow` outside a house, uneven.
static func _shell(hx: float, hz: float, foot: float, eave: float, ridge: float, grow: float, cols: int, seed_v: int) -> Array:
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 2.3
	var line: Array[Vector2] = [Vector2(hz, foot), Vector2(hz, (foot + eave) * 0.5), Vector2(hz + 0.03, eave), Vector2(hz * 0.52, lerpf(eave, ridge, 0.5)), Vector2(0, ridge + 0.03)]
	var full: Array[Vector2] = line.duplicate()
	for k: int in range(line.size() - 2, -1, -1):
		full.append(Vector2(-line[k].x, line[k].y))
	var g := Geo.new()
	var mid := Vector2(0, (foot + eave) * 0.5)
	var rows: Array[PackedVector3Array] = []
	for c: int in cols + 1:
		var row := PackedVector3Array()
		var x: float = lerpf(-hx - grow, hx + grow, float(c) / cols)
		for q: Vector2 in full:
			var out: Vector2 = (q - mid).normalized()
			var f: float = grow * (1.0 + 1.9 * nz.get_noise_3d(x, q.y * 1.3, q.x))
			row.append(Vector3(x, q.y + out.y * f, q.x + out.x * f))
		rows.append(row)
	for c: int in cols:
		for k: int in full.size() - 1:
			var p: Vector3 = (rows[c][k] + rows[c + 1][k + 1]) * 0.5
			g.quad(rows[c][k], rows[c + 1][k], rows[c + 1][k + 1], rows[c][k + 1], Vector3(0, p.y - mid.y, p.z))
	for c: int in [0, cols]:
		var row: PackedVector3Array = rows[c]
		var hub := Vector3(row[0].x + (0.02 if c > 0 else -0.02), mid.y + 0.1, 0)
		for k: int in full.size() - 1:
			g.tri(row[k], row[k + 1], hub, Vector3(1 if c > 0 else -1, 0, 0), Vector3(0.6, 0.6, 0))
	return g.smooth(50.0).prim()


## One young plant into `g`: a bent stem, pairs of leaves, and its flower.
static func _seedling(g: Geo, at: Vector3, h: float, want: String, rng: RandomNumberGenerator) -> void:
	var stem := Color(0.2, 0.42, 0.16)
	var leaf := Color(0.16, 0.5, 0.17).lerp(Color(0.38, 0.64, 0.2), rng.randf())
	var yaw: float = rng.randf() * TAU
	var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12)) * h
	var pts: Array[Vector3] = [at, at + Vector3(0, h * 0.5, 0) + lean * 0.3, at + Vector3(0, h, 0) + lean]
	for s: int in 2:
		for k: int in 3:
			var a0: float = TAU * k / 3.0
			var a1: float = TAU * (k + 1) / 3.0
			var w0: float = 0.011 - s * 0.003
			var w1: float = 0.008 - s * 0.003
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			_soft(g, [pts[s] + d0 * w0, pts[s] + d1 * w0, pts[s + 1] + d1 * w1, pts[s + 1] + d0 * w1], d0 + d1, stem, 0.4 * s, 0.4 * (s + 1), 0.0)
	var pairs: int = 3
	for l: int in pairs:
		var f: float = 0.22 + 0.6 * l / pairs
		var from: Vector3 = pts[0].lerp(pts[1], f * 2.0) if f < 0.5 else pts[1].lerp(pts[2], f * 2.0 - 1.0)
		for sd: int in 2:
			var a: float = yaw + l * 1.35 + sd * PI
			var d := Vector3(cos(a), 0, sin(a))
			var ln: float = h * lerpf(0.5, 0.24, float(l) / pairs)
			_blade(g, from, d, ln, ln * 0.23, 0.55, leaf.darkened(0.12 * (pairs - l) / pairs), 0.5, 0.0)
	match want:
		"violet":  # bells hanging from the bent top
			for k: int in 3:
				var a: float = yaw + k * 2.1
				var d := Vector3(cos(a), 0, sin(a))
				_bell(g, pts[2] + d * h * 0.11 + Vector3(0, -0.02 - k * h * 0.07, 0), h * 0.085, Color(0.6, 0.42, 0.98))
		"green":  # a fern: fronds only, with pale tips
			for k: int in 5:
				var a: float = yaw + TAU * k / 5.0
				_blade(g, pts[2], Vector3(cos(a), 0, sin(a)), h * 0.32, h * 0.05, 1.0, Color(0.5, 0.95, 0.5), 0.9, 0.35)
		_:  # a white star with six petals
			for k: int in 6:
				var a: float = yaw + TAU * k / 6.0
				_blade(g, pts[2], Vector3(cos(a), 0, sin(a)), h * 0.17, h * 0.05, 0.75, Color(0.96, 0.92, 0.82), 0.9, 0.6)
			_blade(g, pts[2], Vector3(cos(yaw), 0, sin(yaw)), 0.02, 0.012, 1.4, Color(1.0, 0.75, 0.25), 0.9, 1.0)


static func _soft(g: Geo, q: Array, out: Vector3, col: Color, a0: float, a1: float, glow: float) -> void:
	var at: int = g.c.size()
	g.quad(q[0], q[1], q[2], q[3], out)
	for k: int in range(at, g.c.size()):
		var top: bool = (k - at) in [2, 4, 5]
		g.c[k] = Color(col.r, col.g, col.b, a1 if top else a0)
		g.uv[k] = Vector2(glow, 0)


## A leaf or petal: folded along its middle, rising by `up` and bending over.
static func _blade(g: Geo, from: Vector3, d: Vector3, ln: float, w: float, up: float, col: Color, sway: float, glow: float) -> void:
	var side: Vector3 = d.cross(Vector3.UP).normalized()
	var mid: Vector3 = from + d * ln * 0.5 + Vector3(0, ln * 0.5 * up, 0)
	var tip: Vector3 = from + d * ln + Vector3(0, ln * 0.55 * up, 0)
	for sd: float in [-1.0, 1.0]:
		var e: Vector3 = mid + side * sd * w + Vector3(0, w * 0.4, 0)
		var at: int = g.c.size()
		g.tri(from, mid, e, Vector3.UP)
		g.tri(mid, tip, e, Vector3.UP)
		for k: int in range(at, g.c.size()):
			var lit: float = 1.0 if k - at in [2, 4, 5] else 0.78
			g.c[k] = Color(col.r * lit, col.g * lit, col.b * lit, sway)
			g.uv[k] = Vector2(glow, 0)


static func _bell(g: Geo, p: Vector3, r: float, col: Color) -> void:
	for k: int in 5:
		var a0: float = TAU * k / 5.0
		var a1: float = TAU * (k + 1) / 5.0
		var d0 := Vector3(cos(a0), 0, sin(a0))
		var d1 := Vector3(cos(a1), 0, sin(a1))
		_soft(g, [p + d0 * r * 0.55 - Vector3(0, r * 0.6, 0), p + d1 * r * 0.55 - Vector3(0, r * 0.6, 0), p + d1 * r * 0.16 + Vector3(0, r * 0.4, 0), p + d0 * r * 0.16 + Vector3(0, r * 0.4, 0)], d0 + d1, col, 0.9, 0.9, 0.6)
		g.tri(p + d0 * r * 0.55 - Vector3(0, r * 0.6, 0), p + d1 * r * 0.55 - Vector3(0, r * 0.6, 0), p + (d0 + d1) * r * 0.42 - Vector3(0, r * 1.15, 0), d0 + d1)
		for j: int in range(g.c.size() - 3, g.c.size()):
			g.c[j] = Color(col.r, col.g, col.b, 0.9)
			g.uv[j] = Vector2(0.8, 0)


static func _build_seedlings(b: KitMesh.Builder, want: String) -> void:
	var g := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31 + want.length()
	for k: int in 7:
		var p := Vector3(lerpf(-0.6, 0.6, (k % 4 + (0.5 if k > 3 else 0.0)) / 3.0), 0, -0.2 if k < 4 else 0.2) + Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06))
		_seedling(g, p, rng.randf_range(0.36, 0.56), want, rng)
	_leafs(b, g)


## Into the builder without its own colours over them.
static func _leafs(b: KitMesh.Builder, g: Geo) -> void:
	var at: int = b.surf["leaf"][0].size() if b.surf.has("leaf") else 0
	b.add("leaf", g.prim())
	var cols: PackedColorArray = b.surf["leaf"][2]
	for k: int in g.c.size():
		cols[at + k] = g.c[k]
	b.surf["leaf"][2] = cols


# --- The block across the way ---------------------------------------------------------------------------

static func wall() -> Node3D:
	var n := Node3D.new()
	n.name = "Wall"
	_put(n, "Foot", _mesh("wall_foot", _build_wall_foot))
	_put(n, "Ice", _mesh("wall", _build_wall))
	_solid(n, [[Vector3(0, 1.0, 0), Vector3(2.6, 2.0, 1.0)]])
	return n


static func _build_wall(b: KitMesh.Builder) -> void:
	for q: Array in [[-0.84, 0.02, 0.96, 1.72, 0.9, 5.0, 1, -3.0], [0.06, 0.05, 1.02, 2.06, 1.0, -4.0, 2, 1.5], [0.9, -0.03, 0.88, 1.5, 0.84, -9.0, 3, 4.0]]:
		b.add("block", _hewn(Vector3(q[2], q[3], q[4]), Vector3i(3, 5, 3), 0.06, q[6]), _at(Vector3(q[0], float(q[3]) * 0.5 - 0.06, q[1]), Vector3(0, q[5], q[7])))
	for q: Array in [[-1.05, 0.58, 0.46, 0.36, 0.42, 24.0, 4], [0.52, 0.64, 0.62, 0.44, 0.38, -14.0, 5], [0.7, -0.58, 0.52, 0.38, 0.44, 31.0, 6], [-0.35, -0.6, 0.38, 0.28, 0.36, 8.0, 7]]:
		b.add("block", _hewn(Vector3(q[2], q[3], q[4]), Vector3i(2, 2, 2), 0.04, q[6]), _at(Vector3(q[0], float(q[3]) * 0.5 - 0.04, q[1]), Vector3(8, q[5], 7)))


static func _build_wall_foot(b: KitMesh.Builder) -> void:
	b.add("snow", _heap(1.0, 0.2, 0.42, 3, 12, 3), _at(Vector3(-0.5, 0, 0.42)))
	b.add("snow", _heap(0.8, 0.16, 0.4, 7, 12, 3), _at(Vector3(0.75, 0, 0.4)))
	b.add("snow", _heap(1.35, 0.17, 0.42, 9, 14, 3), _at(Vector3(0.1, 0, -0.42)))


# --- The light --------------------------------------------------------------------------------------------

## Light along +Z at 1 m height, with what it lets fall on the ice. `kind`: "white", "green", "violet".
static func beam(kind: String, length: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Beam"
	if not _meshes.has("beam"):
		_meshes["beam"] = _build_beam()
	var mi: MeshInstance3D = _put(n, "Light", _meshes["beam"], false)
	mi.material_override = _mat("beam:" + (kind if TINT.has(kind) else "white"))
	set_beam(n, length)
	return n


static func set_beam(node: Node3D, length: float, fade: float = 1.0) -> void:
	var mi: MeshInstance3D = node.get_node("Light")
	mi.visible = length > 0.05 and fade > 0.004
	mi.scale = Vector3(1.0, 1.0, maxf(length, 0.05))
	mi.set_instance_shader_parameter("fade", fade)


static func _build_beam() -> ArrayMesh:
	const STEPS := 14
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for part: int in 2:
		var at: int = v.size()
		for k: int in STEPS + 1:
			for x: float in [0.0, 1.0]:
				v.append(Vector3(0, 0.022 if part == 0 else BEAM_Y, float(k) / STEPS))
				c.append(Color(1.0 - part, 0, 0))
				uv.append(Vector2(x, float(k) / STEPS))
		for k: int in STEPS:
			var q: int = at + k * 2
			idx.append_array([q, q + 1, q + 3, q, q + 3, q + 2])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.custom_aabb = AABB(Vector3(-1.1, 0, 0), Vector3(2.2, 1.5, 1.0))
	return m


# --- The glasshouse ----------------------------------------------------------------------------------------

const GH_X: float = 2.1
const GH_Z: float = 3.0
const GH_SILL: float = 0.62
const GH_EAVE: float = 1.95
const GH_RIDGE: float = 3.25
const GH_BAYS: int = 5

static func glasshouse(lit: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Glasshouse"
	_put(n, "Frame", _mesh("gh_frame", _build_gh_frame))
	_put(n, "Snow", _mesh("gh_snow", _build_gh_snow))
	var green: MeshInstance3D = _put(n, "Green", _mesh("gh_green", _build_gh_green))
	green.position.y = 0.66
	_put(n, "Panes", _mesh("gh_panes", _build_gh_panes), false)
	var glow := Node3D.new()
	glow.name = "Glow"
	n.add_child(glow)
	_light_quad(glow, "Pool", "pool:white", Vector2(10.5, 12.5), Vector3(0, 0.024, 0))
	_put(glow, "Lamps", _mesh("gh_lamps", _build_gh_lamps), false)
	_omni(glow, Vector3(0, 2.1, 0), 8.0, 4.6)
	_solid(n, [[Vector3(0, 1.6, 0), Vector3(GH_X * 2.0 + 0.3, 3.2, GH_Z * 2.0 + 0.3)]])
	set_glasshouse(n, lit)
	return n


## 0 frozen and dark .. 1 thawed, warm and green inside.
static func set_glasshouse(node: Node3D, lit: float) -> void:
	lit = clampf(lit, 0.0, 1.0)
	(node.get_node("Panes") as MeshInstance3D).set_instance_shader_parameter("lit", lit)
	var snow: Node3D = node.get_node("Snow")
	snow.visible = lit < 0.98
	snow.scale = Vector3(1.0, 1.0 - 0.02 * lit, 1.0)
	(snow as MeshInstance3D).set_instance_shader_parameter("melt", lit)
	var g: float = smoothstep(0.35, 1.0, lit)
	(node.get_node("Green") as Node3D).scale = Vector3(1.0, lerpf(0.12, 1.0, g), 1.0)
	var glow: Node3D = node.get_node("Glow")
	glow.visible = lit > 0.02
	(glow.get_node("Light") as OmniLight3D).light_energy = 4.6 * lit
	(glow.get_node("Pool") as MeshInstance3D).set_instance_shader_parameter("fade", lit * 0.8)


static func _build_gh_frame(b: KitMesh.Builder) -> void:
	const WHITE := "paint:#c9cfcb"
	b.add("paint:#8d969c", _chunk(Vector3(GH_X * 2.0 + 0.3, 0.16, GH_Z * 2.0 + 0.3), 0.03), _at(Vector3(0, 0.06, 0)))
	# a low wall of cut stone, a doorway in front
	for sx: float in [-1.0, 1.0]:
		for k: int in 3:
			b.add("paint:#8d969c", _chunk(Vector3(0.25, 0.24, 1.98), 0.025), _at(Vector3(sx * GH_X, 0.26, -GH_Z + 1.0 + k * 2.0)))
		for k: int in 2:
			b.add("paint:#8d969c", _chunk(Vector3(0.23, 0.24, 2.97), 0.025), _at(Vector3(sx * GH_X, 0.5, -GH_Z + 1.5 + k * 3.0)))
		b.add("paint:#8d969c", _chunk(Vector3(1.5, 0.48, 0.22), 0.022), _at(Vector3(sx * 1.35, 0.38, GH_Z)))
	b.add("paint:#8d969c", _chunk(Vector3(GH_X * 2.0, 0.48, 0.22), 0.022), _at(Vector3(0, 0.38, -GH_Z)))
	const T := 0.05
	for k: int in GH_BAYS + 1:
		var z: float = lerpf(-GH_Z, GH_Z, float(k) / GH_BAYS)
		var w: float = 0.08 if k in [0, GH_BAYS] else T
		for sx: float in [-1.0, 1.0]:
			_strut(b, WHITE, Vector3(sx * GH_X, GH_SILL, z), Vector3(sx * GH_X, GH_EAVE, z), w, w)
			_strut(b, WHITE, Vector3(sx * GH_X, GH_EAVE, z), Vector3(0, GH_RIDGE, z), w, w)
	for sx: float in [-1.0, 1.0]:
		for q: Array in [[GH_X, GH_SILL, 0.12, 0.06], [GH_X, GH_EAVE, 0.1, 0.09], [GH_X * 0.5, (GH_EAVE + GH_RIDGE) * 0.5, 0.05, 0.05]]:
			b.add(WHITE, _bar(Vector3(q[2], q[3], GH_Z * 2.0 + 0.1)), _at(Vector3(sx * float(q[0]), q[1], 0)))
	b.add(WHITE, _chunk(Vector3(0.12, 0.12, GH_Z * 2.0 + 0.2), 0.02), _at(Vector3(0, GH_RIDGE + 0.02, 0)))
	for z: float in [-GH_Z, GH_Z]:
		b.add(WHITE, _bar(Vector3(GH_X * 2.0, 0.08, 0.08)), _at(Vector3(0, GH_EAVE, z)))
		for x: float in [-0.6, 0.6]:
			_strut(b, WHITE, Vector3(x, 0.14 if z > 0.0 else GH_SILL, z), Vector3(x, lerpf(GH_RIDGE, GH_EAVE, 0.6 / GH_X), z), 0.07, 0.07)
		b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 1), Vector3(0.02, 0.06, 0), Vector3(0.05, 0.13, 1), Vector3(0.0, 0.32, 1)]), 8), _at(Vector3(0, GH_RIDGE + 0.06, z)))
	# the door: two leaves shut, a brass handle
	b.add(OAK, _chunk(Vector3(1.08, 0.5, 0.06), 0.015), _at(Vector3(0, 0.4, GH_Z)))
	b.add(WHITE, _bar(Vector3(0.06, 1.35, 0.06)), _at(Vector3(0, 1.3, GH_Z)))
	b.add("brass", _chunk(Vector3(0.05, 0.2, 0.05), 0.012), _at(Vector3(0.09, 1.02, GH_Z + 0.05)))
	# beds along both walls, a stove pipe
	for sx: float in [-1.0, 1.0]:
		b.add(PINE, _chunk(Vector3(0.05, 0.5, GH_Z * 2.0 - 0.6), 0.012), _at(Vector3(sx * 0.62, 0.38, 0)))
		b.add("soil", _chunk(Vector3(1.3, 0.1, GH_Z * 2.0 - 0.6), 0.02), _at(Vector3(sx * 1.28, 0.6, 0)))
	b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.09, 0.1, 0.3), Vector3(0.09, 3.6, 1), Vector3(0.17, 3.62, 1), Vector3(0.0, 3.8, 1)]), 10), _at(Vector3(-1.45, 0, -GH_Z - 0.28)))


static func _build_gh_panes(b: KitMesh.Builder) -> void:
	var g := Geo.new()
	for k: int in GH_BAYS:
		var z0: float = lerpf(-GH_Z, GH_Z, float(k) / GH_BAYS)
		var z1: float = lerpf(-GH_Z, GH_Z, float(k + 1) / GH_BAYS)
		for sx: float in [-1.0, 1.0]:
			var x: float = sx * GH_X
			var mid := Vector2(x * 0.5, (GH_EAVE + GH_RIDGE) * 0.5)
			_pane(g, Vector3(x, GH_SILL, z0), Vector3(x, GH_SILL, z1), Vector3(x, GH_EAVE, z1), Vector3(x, GH_EAVE, z0), Vector3(sx, 0, 0))
			_pane(g, Vector3(x, GH_EAVE, z0), Vector3(x, GH_EAVE, z1), Vector3(mid.x, mid.y, z1), Vector3(mid.x, mid.y, z0), Vector3(sx, 1, 0))
			_pane(g, Vector3(mid.x, mid.y, z0), Vector3(mid.x, mid.y, z1), Vector3(0, GH_RIDGE, z1), Vector3(0, GH_RIDGE, z0), Vector3(sx, 1, 0))
	var slope: float = lerpf(GH_RIDGE, GH_EAVE, 0.6 / GH_X)
	for sz: float in [-1.0, 1.0]:
		var z: float = sz * GH_Z
		var out := Vector3(0, 0, sz)
		for sx: float in [-1.0, 1.0]:
			_pane(g, Vector3(sx * 0.6, GH_SILL, z), Vector3(sx * GH_X, GH_SILL, z), Vector3(sx * GH_X, GH_EAVE, z), Vector3(sx * 0.6, GH_EAVE, z), out)
			_pane(g, Vector3(0, GH_SILL, z), Vector3(sx * 0.6, GH_SILL, z), Vector3(sx * 0.6, GH_EAVE, z), Vector3(0, GH_EAVE, z), out)
			_pane(g, Vector3(0, GH_EAVE, z), Vector3(sx * 0.6, GH_EAVE, z), Vector3(sx * 0.6, slope, z), Vector3(0, GH_RIDGE, z), out)
			g.tri(Vector3(sx * 0.6, GH_EAVE, z), Vector3(sx * GH_X, GH_EAVE, z), Vector3(sx * 0.6, slope, z), out)
	b.add("glass", g.prim())


## Snow on the roof and ice along the eaves; gone when it is warm.
static func _build_gh_snow(b: KitMesh.Builder) -> void:
	var slope: float = atan2(GH_RIDGE - GH_EAVE, GH_X)
	for q: Array in [[1.0, 0.45, 1.7, 0.55, 1.2, 1], [1.0, 1.5, -1.0, 0.7, 1.5, 2], [-1.0, 0.6, -1.6, 0.6, 1.25, 3], [-1.0, 1.55, 1.1, 0.6, 1.6, 4]]:
		var x: float = float(q[0]) * float(q[1])
		var y: float = lerpf(GH_RIDGE, GH_EAVE, float(q[1]) / GH_X)
		b.add("roof", _heap(q[3], 0.14, q[4], q[5], 12, 3), Transform3D(Basis(Vector3.BACK, -float(q[0]) * slope), Vector3(x, y + 0.02, q[2])))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for sx: float in [-1.0, 1.0]:
		for k: int in 11:
			b.add("roof", KitMesh.lathe(PackedVector3Array([Vector3(0, -rng.randf_range(0.14, 0.5), 1), Vector3(rng.randf_range(0.02, 0.045), 0.04, 0.2)]), 5), _at(Vector3(sx * (GH_X + 0.05), GH_EAVE - 0.03, lerpf(-GH_Z, GH_Z, (k + rng.randf_range(0.1, 0.9)) / 11.0))))


static func _build_gh_lamps(b: KitMesh.Builder) -> void:
	for z: float in [-1.5, 1.5]:
		b.add("lamp", KitMesh.lathe(PackedVector3Array([Vector3(0, 2.2, 0), Vector3(0.09, 2.26, 0), Vector3(0.09, 2.38, 0), Vector3(0, 2.42, 0)]), 8), _at(Vector3(0, 0, z)))


static func _build_gh_green(b: KitMesh.Builder) -> void:
	var g := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for sx: float in [-1.0, 1.0]:
		for k: int in 8:
			var p := Vector3(sx * (1.05 if k % 2 == 0 else 1.5), 0, lerpf(-2.4, 2.4, k / 7.0))
			_seedling(g, p, rng.randf_range(0.7, 1.15), ["white", "green", "violet"][(k + int(sx > 0.0)) % 3], rng)
	_leafs(b, g)


# --- Round the edge -----------------------------------------------------------------------------------------

## What the ice cutters left round a sheet of `ice_radius`: nothing nearer the middle than ice_radius - 2.5.
static func dress(ice_radius: float, seed: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Dress"
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var solid: Array = []
	var turn: float = rng.randf() * TAU
	# [what, share of the circle, metres outside the ice's edge, turned from "looking in"]
	var things: Array = [
		["sledge", 0.0, -0.9, PI * 0.5 + 0.12], ["rope", 0.028, -0.75, 0.6], ["rack", 0.32, -0.7, 0.1], ["blocks", 0.355, -0.9, 0.5],
		["shards", 0.14, -0.2, 0.0], ["shards", 0.55, -0.15, 2.0], ["shards", 0.79, -0.25, 4.0],
		["heap", 0.06, 0.35, 0.3], ["heap", 0.24, 0.5, 1.0], ["heap", 0.4, 0.3, 2.0], ["heap", 0.63, 0.45, 0.0], ["heap", 0.88, 0.4, 1.5],
	]
	for k: int in 6:
		things.append(["pole", (k + 0.5) / 6.0 - 0.02, 0.25, rng.randf_range(-0.5, 0.5)])
	for q: Array in things:
		var a: float = turn + TAU * (float(q[1]) + rng.randf_range(-0.008, 0.008))
		var out := Vector3(cos(a), 0, sin(a))
		var kind: String = q[0]
		var v: int = rng.randi() % 3 if kind in ["shards", "heap"] else 0
		var mi: MeshInstance3D = _put(n, kind.capitalize(), _mesh("%s%d" % [kind, v], _dress_build(kind, v)), kind in ["sledge", "rack", "blocks", "shards"])
		mi.transform = Transform3D(Basis(Vector3.UP, atan2(-out.x, -out.z) + float(q[3])), out * (ice_radius + float(q[2])))
		if kind == "pole":  # it stands in the bank
			mi.rotate_object_local(Vector3.RIGHT, rng.randf_range(-0.07, 0.07))
		for box: Array in DRESS_SOLID.get(kind, []):
			solid.append([mi.transform * Transform3D(Basis(), box[0]), box[1]])
	n.set_meta("solid", solid)
	return n


const DRESS_SOLID: Dictionary = {
	"sledge": [[Vector3(0, 0.5, 0), Vector3(1.05, 1.0, 2.5)]],
	"rack": [[Vector3(0, 0.8, 0), Vector3(1.9, 1.6, 0.5)]],
	"blocks": [[Vector3(0, 0.35, 0), Vector3(1.1, 0.7, 0.8)]],
	"shards": [[Vector3(0, 0.45, 0), Vector3(0.9, 0.9, 0.8)]],
	"pole": [[Vector3(0, 0.9, 0), Vector3(0.12, 1.8, 0.12)]],
}


static func _dress_build(kind: String, v: int) -> Callable:
	match kind:
		"sledge": return _build_sledge
		"rope": return _build_rope
		"rack": return _build_rack
		"blocks": return _build_blocks
		"shards": return _build_shards.bind(v)
		"pole": return _build_pole
	return _build_heap.bind(v)


static func _build_sledge(b: KitMesh.Builder) -> void:
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * 0.4
		b.add(OAK, _chunk(Vector3(0.055, 0.09, 2.1), 0.012), _at(Vector3(x, 0.06, -0.1)))
		_strut(b, OAK, Vector3(x, 0.05, 0.92), Vector3(x, 0.22, 1.16), 0.055, 0.075)
		_strut(b, OAK, Vector3(x, 0.2, 1.13), Vector3(x, 0.5, 1.24), 0.05, 0.06)
		b.add("steel", _bar(Vector3(0.04, 0.014, 2.1)), _at(Vector3(x, 0.01, -0.1)))
		for z: float in [-0.95, -0.2, 0.6]:
			b.add(OAK, _bar(Vector3(0.05, 0.2, 0.07)), _at(Vector3(x, 0.18, z)))
		b.add(OAK, _bar(Vector3(0.05, 0.05, 2.15)), _at(Vector3(x, 0.29, -0.08)))
	for k: int in 7:
		b.add(PINE, _chunk(Vector3(0.95, 0.03, 0.2), 0.008), _at(Vector3(0, 0.33, -1.0 + k * 0.29), Vector3(0, b.rng.randf_range(-1.5, 1.5), 0)))
	b.add(OAK, _bar(Vector3(0.9, 0.05, 0.05)), _at(Vector3(0, 0.48, 1.235)))
	_crate(b, _at(Vector3(-0.02, 0.35, -0.72), Vector3(0, 4, 0)), Vector3(0.74, 0.46, 0.56))
	_crate(b, _at(Vector3(0.12, 0.35, -0.04), Vector3(0, -6, 0)), Vector3(0.56, 0.36, 0.5))
	_crate(b, _at(Vector3(0.0, 0.81, -0.7), Vector3(0, 13, 0)), Vector3(0.5, 0.28, 0.4))
	b.add("ice", _hewn(Vector3(0.5, 0.3, 0.4), Vector3i(2, 2, 2), 0.02, 8), _at(Vector3(-0.06, 0.5, 0.5), Vector3(0, 9, 0)))
	b.add("snow", _heap(0.3, 0.05, 0.24, 2, 9, 2), _at(Vector3(0.12, 0.71, -0.04)))
	b.add("rope", KitMesh.sweep(PackedVector3Array([Vector3(-0.4, 0.45, 1.22), Vector3(-0.3, 0.12, 1.5), Vector3(0.05, 0.03, 1.72), Vector3(0.32, 0.1, 1.5), Vector3(0.4, 0.45, 1.22)]), 0.014, 5, 0.12))


static func _crate(b: KitMesh.Builder, t: Transform3D, s: Vector3) -> void:
	b.add("wood:#b8946a", _chunk(s - Vector3(0.03, 0.0, 0.03), 0.008), t * _at(Vector3(0, s.y * 0.5, 0)))
	for y: float in [0.05, s.y - 0.05]:
		for sz: float in [-1.0, 1.0]:
			b.add(OAK, _bar(Vector3(s.x, 0.07, 0.02)), t * _at(Vector3(0, y, sz * (s.z * 0.5 - 0.006))))
			b.add(OAK, _bar(Vector3(0.02, 0.07, s.z)), t * _at(Vector3(sz * (s.x * 0.5 - 0.006), y, 0)))
	b.add(IRON, _bar(Vector3(0.06, s.y + 0.012, s.z + 0.022)), t * _at(Vector3(s.x * 0.3, s.y * 0.5, 0)))
	b.add(IRON, _bar(Vector3(0.06, s.y + 0.012, s.z + 0.022)), t * _at(Vector3(-s.x * 0.3, s.y * 0.5, 0)))


static func _build_rope(b: KitMesh.Builder) -> void:
	var pts := PackedVector3Array()
	for k: int in 40:
		var a: float = TAU * k / 11.0
		var r: float = 0.26 - 0.012 * (k % 7) * 0.5
		pts.append(Vector3(cos(a) * r, 0.03 + 0.036 * k / 11.0, sin(a) * r))
	pts.append(Vector3(0.45, 0.03, 0.2))
	pts.append(Vector3(0.62, 0.02, 0.05))
	b.add("rope", KitMesh.sweep(pts, 0.021, 5))


static func _build_rack(b: KitMesh.Builder) -> void:
	for sx: float in [-1.0, 1.0]:
		_strut(b, OAK, Vector3(sx * 0.8, 0, -0.26), Vector3(sx * 0.8, 1.5, 0), 0.07, 0.06)
		_strut(b, OAK, Vector3(sx * 0.8, 0, 0.26), Vector3(sx * 0.8, 1.5, 0), 0.07, 0.06)
	b.add(OAK, _chunk(Vector3(1.85, 0.09, 0.09), 0.014), _at(Vector3(0, 1.46, 0)))
	b.add(OAK, _chunk(Vector3(1.7, 0.06, 0.05), 0.01), _at(Vector3(0, 0.5, 0.2)))
	b.add("snow", _heap(0.85, 0.045, 0.06, 4, 10, 2), _at(Vector3(0, 1.5, 0)))
	# two ice saws: long toothed blades with a cross handle
	for q: Array in [[-0.5, 1.12], [-0.18, 1.02]]:
		var x: float = q[0]
		var ln: float = q[1]
		var o := PackedVector2Array([Vector2(-0.045, 0.0), Vector2(0.03, 0.0)])
		for k: int in 9:
			o.append(Vector2(0.075 - k * 0.003, ln * (k + 0.55) / 9.5))
			o.append(Vector2(0.045 - k * 0.003, ln * (k + 1.0) / 9.5))
		o.append(Vector2(-0.02, ln))
		b.add("steel", _plate(o, 0.008), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(96.0)), Vector3(x, 1.32, 0.09)))
		_strut(b, OAK, Vector3(x, 1.3, 0.088), Vector3(x, 1.56, 0.11), 0.035, 0.03)
		b.add(OAK, _chunk(Vector3(0.3, 0.04, 0.04), 0.01), _at(Vector3(x, 1.57, 0.11)))
	# a pike and a shovel leaning beside them
	_strut(b, PINE, Vector3(0.2, 0.02, 0.42), Vector3(0.24, 1.75, 0.06), 0.032, 0.032)
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.024, 0, 1), Vector3(0.0, 0.24, 1)]), 6), KitMesh.look_y(Vector3(0.24, 1.74, 0.06), Vector3(0.02, 1.0, -0.2)))
	_strut(b, PINE, Vector3(0.55, 0.36, 0.33), Vector3(0.56, 1.5, 0.1), 0.034, 0.034)
	b.add("paint:#7c3424", _plate(PackedVector2Array([Vector2(-0.13, -0.17), Vector2(0.13, -0.17), Vector2(0.14, 0.12), Vector2(0.06, 0.2), Vector2(-0.06, 0.2), Vector2(-0.14, 0.12)]), 0.012), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(101.0)), Vector3(0.55, 0.22, 0.37)))


static func _build_blocks(b: KitMesh.Builder) -> void:
	b.add("block", _hewn(Vector3(0.62, 0.34, 0.5), Vector3i(2, 2, 2), 0.022, 1), _at(Vector3(-0.22, 0.16, 0), Vector3(0, 7, 0)))
	b.add("block", _hewn(Vector3(0.52, 0.34, 0.46), Vector3i(2, 2, 2), 0.022, 2), _at(Vector3(0.36, 0.16, 0.08), Vector3(0, -12, 0)))
	b.add("block", _hewn(Vector3(0.56, 0.32, 0.46), Vector3i(2, 2, 2), 0.022, 3), _at(Vector3(0.02, 0.49, 0.02), Vector3(0, 16, 0)))


static func _build_shards(b: KitMesh.Builder, v: int) -> void:
	for q: Array in [[0.0, 0.0, 0.26, 1.05], [0.32, 0.12, 0.17, 0.62], [-0.27, 0.16, 0.14, 0.46]]:
		b.add("block", _shard(float(q[2]), float(q[3]) * (0.85 + v * 0.15), 11 + v * 7 + int(float(q[0]) * 10.0)), _at(Vector3(q[0], 0, q[1])))
	b.add("snow", _heap(0.66, 0.14, 0.54, v, 11, 2))


static func _build_heap(b: KitMesh.Builder, v: int) -> void:
	b.add("snow", _heap([1.5, 1.1, 1.8][v], [0.62, 0.5, 0.45][v], [0.9, 0.85, 1.0][v], 20 + v, 14, 5, 0.3))
	b.add("snow", _heap(0.7, 0.34, 0.6, 30 + v, 11, 4, 0.3), _at(Vector3([1.1, -0.9, 1.3][v], 0, 0.2)))


static func _build_pole(b: KitMesh.Builder) -> void:
	b.add("paint:#b2462a", KitMesh.lathe(PackedVector3Array([Vector3(0.026, -0.3, 0), Vector3(0.022, 1.9, 1), Vector3(0, 1.92, 1)]), 6))
	b.add("paint:#d8dcd8", KitMesh.lathe(PackedVector3Array([Vector3(0.029, 1.15, 1), Vector3(0.028, 1.4, 1)]), 6))
	b.add("snow", _heap(0.24, 0.12, 0.24, 1, 9, 3))
	var g := Geo.new()
	for k: int in 4:
		var f0: float = k / 4.0
		var f1: float = (k + 1) / 4.0
		var z0: float = sin(f0 * 5.0) * 0.045 * f0
		var z1: float = sin(f1 * 5.0) * 0.045 * f1
		g.quad(Vector3(f0 * 0.42, 1.56 + f0 * 0.09, z0), Vector3(f1 * 0.42, 1.56 + f1 * 0.09, z1), Vector3(f1 * 0.42, 1.84 - f1 * 0.13, z1), Vector3(f0 * 0.42, 1.84 - f0 * 0.13, z0), Vector3(0, 0, 1))
	b.add("cloth", g.smooth(60.0).prim())


## For the preview: how many triangles a prop draws.
static func triangles(n: Node) -> int:
	var sum: int = 0
	if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
		var m: ArrayMesh = (n as MeshInstance3D).mesh
		for s: int in m.get_surface_count():
			@warning_ignore("integer_division")
			sum += m.surface_get_array_index_len(s) / 3
	for c: Node in n.get_children():
		sum += triangles(c)
	return sum
