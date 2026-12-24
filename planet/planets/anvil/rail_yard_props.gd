extends RefCounted
## Everything that stands beside the rails of Engine Nine (engine_nine.gd), and the workshop the
## models of rail_props.gd are made with: worn paint, bent plate, planks, rope, brush strokes. Callers
## use rail_props.gd, which hands these functions on.
## y = 0 is the ground, rail tops are RAIL m over it, -Z runs along the track. Each function says which
## parts move and how.

const RAIL: float = 0.32          # rail top over the ground
const KINDS: Array[String] = ["soil", "water", "saplings", "glass", "pots"]
const SEE_M: float = 260.0        # yard things are drawn this far
const GLOW: Shader = preload("res://planet/planets/anvil/job_glow.gdshader")
const LAMP := Color(1.0, 0.76, 0.44)

const LEVER_RAD: float = 0.55     # a points lever leans this far to either side
const ARM_GO_RAD: float = -0.8    # the signal's arm at "go" (about Z); 0 is "stop"
const DOOR_RAD: float = 1.95      # shed doors wide open (about Y): DoorL plus, DoorR minus
const EDGE_M: float = 1.5         # from the middle of the track to a platform's edge
const PLATFORM_Y: float = 1.12    # a platform's top over the ground, just under the wagons' boards
const LOADER_REACH: float = 3.0   # from the loader's post to its hook
const LOADER_HOOK_Y: float = 3.5  # the hook drawn up, over the post's foot
const SPOUT_REACH: float = 2.6    # from the water crane's post to its mouth

## Colours as they look in daylight. The kit takes vertex colours as linear light, builder() converts.
const PAINT: Dictionary = {
	"green": "#426c53", "green_new": "#5c8a5e", "green_old": "#6b8268", "primer": "#8f8468", "oxide": "#8a4634",
	"black": "#45423f", "iron": "#57534e", "cream": "#c2b48f", "ochre": "#a77c34", "blue": "#33506a",
	"slate": "#525d5f", "leaf": "#4d7a35", "leaf_lit": "#6f9a45", "enamel": "#cdc5ab", "navy": "#1f3347",
	"earth": "#4a3222", "clayred": "#a9583a", "sky": "#3f86a8", "red": "#c03c2a", "bloom_a": "#d98a3a",
	"bloom_b": "#c9566a", "bloom_c": "#e8dfc6", "tin": "#aeb4b2", "slateboard": "#5d6a68", "ink": "#2a2622",
}
## How far the paint has gone, per thing. Only the kit's own surface parameters.
const WEAR: Dictionary = {
	"engine": {"edge_wear": 0.55, "patch_wear": 0.63, "rust": 0.12, "fade": 0.1, "grime": 0.5, "grime_height": 0.8, "dust": 0.16, "streaks": 0.55, "paint_roughness": 0.46},
	"wagon": {"edge_wear": 0.58, "patch_wear": 0.6, "rust": 0.12, "fade": 0.3, "grime": 0.6, "grime_height": 0.8, "dust": 0.35, "streaks": 0.7, "paint_roughness": 0.66},
	"yard": {"edge_wear": 0.55, "patch_wear": 0.58, "rust": 0.12, "fade": 0.25, "grime": 0.6, "grime_height": 0.6, "dust": 0.35, "streaks": 0.7, "paint_roughness": 0.7},
	"enamel": {"edge_wear": 0.5, "patch_wear": 0.3, "rust": 0.12, "fade": 0.0, "grime": 0.0, "dust": 0.0, "streaks": 0.25, "paint_roughness": 0.35},
	"drawn": {"edge_wear": 0.0, "patch_wear": 0.0, "rust": 0.0, "fade": 0.35, "grime": 0.0, "dust": 0.25, "streaks": 0.35, "paint_roughness": 0.85},
}

static var _mats: Dictionary = {}
static var _palette: Dictionary = {}


# --- Workshop --------------------------------------------------------------------------------

static func builder(seed_v: int) -> KitMesh.Builder:
	if _palette.is_empty():
		for k: String in PAINT:
			_palette[k] = Color.html(str(PAINT[k])).srgb_to_linear()
	return KitMesh.Builder.new(seed_v, _palette, "repaired")


static func x(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot_deg)


## Commits a builder under root in this file's materials. look: a key of WEAR.
static func node(b: KitMesh.Builder, root: Node3D, nm: String, look: String, see_m: float = SEE_M) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = b.commit()
	mi.visibility_range_end = see_m
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	for s: int in mesh.get_surface_count():
		mi.set_surface_override_material(s, mat(mesh.surface_get_name(s), look))
	root.add_child(mi)
	return mi


static func part(root: Node3D, nm: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = at
	root.add_child(n)
	return n


static func mat(key: String, look: String) -> Material:
	var id: String = key + ":" + look if key == "paint" else key
	if _mats.has(id):
		return _mats[id]
	var m: Material
	match key:
		"paint":
			m = _worn(KitMat.paint_vc("repaired"), WEAR[look], Color(0.62, 0.36, 0.26), 0.3)
		"steel":  # handled and oiled: rails' heads, pins, handles
			m = _worn(KitMat.steel("repaired"), {"rust": 0.25, "grime": 0.0, "dust": 0.1, "streaks": 0.1}, Color(1.15, 1.12, 1.08), 0.7)
		"dark_steel":  # forged and cast parts
			m = _worn(KitMat.steel("repaired", true), {"rust": 0.15, "grime": 0.35, "dust": 0.1, "streaks": 0.2}, Color(0.38, 0.33, 0.31), 0.39)
		"tread":  # chequered deck plate
			m = _worn(KitMat.steel("repaired", true), {"rust": 0.2, "grime": 0.35, "dust": 0.1, "streaks": 0.3}, Color(0.27, 0.24, 0.22), 0.42)
		"rusty":
			m = AnvilHubs.weathered("rusty", "broken", KitMat.rusty("broken"))
		"brick":
			m = AnvilHubs.mat("brick_soot")
		"oxide":
			m = AnvilHubs.mat("oxide_soot")
		"mud":
			m = AssetLib.pbr_material("mud_cracked_dry_03", 0.45, Color(0.27, 0.21, 0.185), true)
		"cobble":
			m = AnvilHubs.mat("cobble_soot")
		"roofing_soot", "cinder":
			m = AnvilHubs.mat(key)
		"ballast":
			m = AssetLib.pbr_material("rubble", 1.25, Color(0.42, 0.35, 0.32), true)
			(m as StandardMaterial3D).normal_scale = 1.8
		"soil":
			m = AssetLib.pbr_material("farm_soil", 0.6, Color(0.42, 0.31, 0.24), true)
		"concrete":
			m = KitMat.concrete("repaired", Color(0.95, 0.86, 0.77))
		"wood":
			m = _wood(Color(0.19, 0.145, 0.105), Color(0.46, 0.37, 0.275))
		"sleeper":
			m = _wood(Color(0.12, 0.09, 0.07), Color(0.29, 0.22, 0.17))
		"glow":
			var g := ShaderMaterial.new()
			g.shader = GLOW
			g.set_shader_parameter("energy", 1.5)
			m = g
		"trim":
			m = mat("glow", look)
		"glass":
			m = _glass(Color(0.62, 0.8, 0.8, 0.2), 0.04)
		"pane":  # the glass wagon's load and the greenhouse: enough green to read from afar
			m = _glass(Color(0.4, 0.54, 0.52, 0.36), 0.06)
		"water":
			m = _glass(Color(0.035, 0.11, 0.12, 0.9), 0.05)
		"falls":  # falling water, broken up and pale
			m = _glass(Color(0.5, 0.64, 0.66, 0.5), 0.1)
		"treeleaf":  # greener than the kit's bedding plants, which run to olive
			var leaf: StandardMaterial3D = KitMat.leaves("restored").duplicate()
			leaf.albedo_color = Color(0.5, 1.0, 0.42)
			m = leaf
		"rubber", "leaves", "decal":
			m = KitMat.for_key(key, "restored")
		_:
			m = _plain(key)
	_mats[id] = m
	return m


static func _worn(src: ShaderMaterial, set_: Dictionary, tint: Color, metal: float) -> ShaderMaterial:
	var m: ShaderMaterial = src.duplicate()
	for k: String in set_:
		m.set_shader_parameter(k, set_[k])
	if metal < 0.4:
		# Under the paint: brown iron, not the kit's pale plate
		m.set_shader_parameter("base_alb", AssetLib.tex("rusty_metal_03", "diff"))
		m.set_shader_parameter("base_nrm", AssetLib.tex("rusty_metal_03", "nor_gl"))
		m.set_shader_parameter("base_arm", AssetLib.tex("rusty_metal_03", "arm"))
	m.set_shader_parameter("base_tint", tint)
	m.set_shader_parameter("base_metallic", metal)
	return m


static func _glass(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = rough
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _noise(freq: float, dark: Color, light: Color) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = 9
	n.frequency = freq
	n.fractal_octaves = 4
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.2, 0.42, 0.8])
	ramp.colors = PackedColorArray([dark, dark.lerp(light, 0.55), light])
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.color_ramp = ramp
	return t


## Boards: plank() lays UVs along each board, the noise is drawn out into grain.
static func _wood(dark: Color, light: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _noise(0.03, dark, light)
	m.uv1_scale = Vector3(4.2, 0.2, 1.0)
	m.roughness = 0.88
	m.metallic_specular = 0.25
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## Things with a grain but no wear: clay, rope, cloth, brass, enamelled tin.
static func _plain(key: String) -> StandardMaterial3D:
	var c: Color = {"clay": Color("#a4583a"), "clay_dark": Color("#80432d"), "rope": Color("#a58c5f"), "canvas": Color("#7d6f52"),
		"leather": Color("#5a3826"), "brass": Color("#a98442"), "tinware": Color("#5f7073"), "bark": Color("#5a4433"), "lilac": Color("#a78bb5"),
		"petal": Color("#d9813a"), "white": Color("#ddd8c8"), "paper": Color("#ab9c78"), "net": Color("#56614a"), "lettering": Color("#d9cba3")}.get(key, Color("#807a70"))
	var m := StandardMaterial3D.new()
	m.albedo_texture = _noise(0.02 if key != "canvas" else 0.05, Color(0.78, 0.76, 0.74), Color(1.0, 1.0, 1.0))
	m.albedo_color = c
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 1.7
	m.roughness = 0.34 if key == "brass" else (0.55 if key == "tinware" else 0.86)
	m.metallic = 0.8 if key == "brass" else 0.0
	if key in ["net", "petal", "lilac"]:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func light(root: Node3D, at: Vector3, range_m: float, energy: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = at
	o.light_color = LAMP
	o.omni_range = range_m
	o.light_energy = energy
	o.shadow_enabled = false
	o.distance_fade_enabled = true
	o.distance_fade_begin = 90.0
	o.distance_fade_length = 30.0
	root.add_child(o)
	return o


## A bent plate `thick` m through the points rows[i][j]. inner: any point on its back side. Smooth
## over the bends, worn along its rims; wear(i / last, j / last) -> 0..1 adds wear elsewhere.
static func sheet(rows: Array[PackedVector3Array], thick: float, inner: Vector3, wear: Callable = Callable()) -> Array:
	var g: Array[PackedVector3Array] = []
	for r: PackedVector3Array in rows:
		var row := PackedVector3Array(r)
		row.insert(1, r[0].move_toward(r[1], minf(0.04, r[0].distance_to(r[1]) * 0.4)))
		var e: int = r.size() - 1
		row.insert(row.size() - 1, r[e].move_toward(r[e - 1], minf(0.04, r[e].distance_to(r[e - 1]) * 0.4)))
		g.append(row)
	for end: int in 2:
		var at: int = 0 if end == 0 else g.size() - 1
		var next: int = 1 if end == 0 else at - 1
		var row := PackedVector3Array()
		for j: int in g[0].size():
			row.append(g[at][j].move_toward(g[next][j], minf(0.04, g[at][j].distance_to(g[next][j]) * 0.4)))
		g.insert(1 if end == 0 else at, row)
	var ni: int = g.size()
	var nj: int = g[0].size()
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var norm := PackedVector3Array()
	for i: int in ni:
		for j: int in nj:
			var di: Vector3 = g[mini(i + 1, ni - 1)][j] - g[maxi(i - 1, 0)][j]
			var dj: Vector3 = g[i][mini(j + 1, nj - 1)] - g[i][maxi(j - 1, 0)]
			norm.append(di.cross(dj).normalized())
	@warning_ignore("integer_division")
	var mid: int = (ni / 2) * nj + nj / 2
	@warning_ignore("integer_division")
	var flip: float = 1.0 if norm[mid].dot(g[ni / 2][nj / 2] - inner) > 0.0 else -1.0
	var lo: float = INF
	for r: PackedVector3Array in g:
		for p: Vector3 in r:
			lo = minf(lo, p.y)
	for side: int in 2:
		for i: int in ni:
			var u: float = 0.0
			for j: int in nj:
				var p: Vector3 = g[i][j]
				var n: Vector3 = norm[i * nj + j] * flip
				if j > 0:
					u += p.distance_to(g[i][j - 1])
				v.append(p - n * (thick * side))
				nn.append(n if side == 0 else -n)
				var rim: float = 1.0 if i == 0 or j == 0 or i == ni - 1 or j == nj - 1 else 0.0
				if wear.is_valid():
					rim = maxf(rim, float(wear.call(float(i) / (ni - 1), float(j) / (nj - 1))))
				cc.append(Color(rim, lerpf(0.6, 1.0, clampf(p.y - lo, 0.0, 1.0)), 0.5))
				uv.append(Vector2(u, p.z))
		var base: int = side * ni * nj
		for i: int in ni - 1:
			for j: int in nj - 1:
				var a: int = base + i * nj + j
				var q: Vector3 = (nn[a] + nn[a + nj + 1]).normalized()
				KitMesh._emit_tri(idx, a, a + 1, a + nj + 1, v[a], v[a + 1], v[a + nj + 1], q)
				KitMesh._emit_tri(idx, a, a + nj + 1, a + nj, v[a], v[a + nj + 1], v[a + nj], q)
	var rims: Array = []
	for i: int in ni - 1:
		rims.append([i * nj, (i + 1) * nj, 1])
		rims.append([i * nj + nj - 1, (i + 1) * nj + nj - 1, -1])
	for j: int in nj - 1:
		rims.append([j, j + 1, nj])
		rims.append([(ni - 1) * nj + j, (ni - 1) * nj + j + 1, -nj])
	for r: Array in rims:
		var a: int = r[0]
		var c: int = r[1]
		var out: Vector3 = (v[a] - v[a + int(r[2])]).normalized()
		var b0: int = v.size()
		for k: int in [a, c, c + ni * nj, a + ni * nj]:
			v.append(v[k])
			nn.append(out)
			cc.append(Color(1.0, cc[k].g, 0.5))
			uv.append(uv[k])
		KitMesh._emit_tri(idx, b0, b0 + 1, b0 + 2, v[b0], v[b0 + 1], v[b0 + 2], out)
		KitMesh._emit_tri(idx, b0, b0 + 2, b0 + 3, v[b0], v[b0 + 2], v[b0 + 3], out)
	return [v, nn, cc, uv, idx]


## A box with its edges planed off: 44 triangles where the kit's bevelled box has 108 to 300. Thin or
## barely bevelled ones are plain (12).
static func box(b: KitMesh.Builder, key: String, size: Vector3, t: Transform3D = Transform3D.IDENTITY, bevel: float = 0.01) -> void:
	b.add(key, slab(size, bevel), t)


## A round bar from a to c: 4 triangles a side, whatever its thickness.
static func bar(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, r: float, sides: int = 6) -> void:
	b.add(key, AnvilOutskirts.plain_cyl(r, a.distance_to(c), sides), KitMesh.look_y(a, c - a))


static func slab(size: Vector3, bevel: float) -> Array:
	var least: float = minf(size.x, minf(size.y, size.z))
	if bevel < 0.0065 or least < 0.022:
		return AnvilOutskirts.plain_box(size)
	return KitMesh._prim("railslab:%.3f,%.3f,%.3f:%.3f" % [size.x, size.y, size.z, bevel], func() -> Array: return _slab(size * 0.5, minf(bevel, least * 0.4)))


static func _slab(h: Vector3, r: float) -> Array:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var face := func(pts: Array, n: Vector3, edge: float) -> void:
		var base: int = v.size()
		for p: Vector3 in pts:
			v.append(p)
			nn.append(n)
			cc.append(Color(edge, lerpf(0.6, 1.0, clampf((p.y + h.y) / minf(h.y * 2.0, 1.2), 0.0, 1.0)), 0.5))
			uv.append(Vector2(p.x + p.z, p.y))
		for k: int in range(1, pts.size() - 1):
			KitMesh._emit_tri(idx, base, base + k, base + k + 1, v[base], v[base + k], v[base + k + 1], n)
	for a: int in 3:
		var u: int = (a + 1) % 3
		var w: int = (a + 2) % 3
		for s: float in [-1.0, 1.0]:
			var pts: Array = []
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p := Vector3.ZERO
				p[a] = h[a] * s
				p[u] = (h[u] - r) * q.x
				p[w] = (h[w] - r) * q.y
				pts.append(p)
			var n := Vector3.ZERO
			n[a] = s
			face.call(pts, n, 0.0)
			# The edge between this face (axis a) and the next one (axis u), along w
			for s2: float in [-1.0, 1.0]:
				var strip: Array = []
				for q: Vector2 in [Vector2(0, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0, 1)]:
					var p := Vector3.ZERO
					p[a] = (h[a] - r * q.x) * s
					p[u] = (h[u] - r * (1.0 - q.x)) * s2
					p[w] = (h[w] - r) * q.y
					strip.append(p)
				var n2 := Vector3.ZERO
				n2[a] = s
				n2[u] = s2
				face.call(strip, n2.normalized(), 1.0)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var c := Vector3(sx, sy, sz)
				var i: Vector3 = (h - Vector3.ONE * r) * c
				face.call([Vector3(h.x * sx, i.y, i.z), Vector3(i.x, h.y * sy, i.z), Vector3(i.x, i.y, h.z * sz)], c.normalized(), 1.0)
	return [v, nn, cc, uv, idx]


## A board with its grain along its longest side, no two alike.
static func plank(b: KitMesh.Builder, size: Vector3, t: Transform3D, key: String = "wood", bevel: float = 0.008) -> void:
	var src: Array = slab(size, bevel)
	var pts: PackedVector3Array = src[0]
	var uv := PackedVector2Array()
	uv.resize(pts.size())
	var l: int = size.max_axis_index()
	var off := Vector2(b.rng.randf() * 3.0, b.rng.randf() * 9.0)
	for i: int in pts.size():
		var p: Vector3 = pts[i]
		uv[i] = off + Vector2(p[(l + 1) % 3] + p[(l + 2) % 3], p[l])
	b.add(key, [src[0], src[1], src[2], uv, src[4]], t)


## A row of rivets from a to c on a face looking along n.
static func rivets(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, n: Vector3, step: float = 0.13, r: float = 0.017) -> void:
	var head: Array = KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r * 0.72, r * 0.62, 1), Vector3(0, r * 0.8, 1)]), 5)
	var count: int = maxi(1, roundi(a.distance_to(c) / step))
	for k: int in count + 1:
		b.add(key, head, KitMesh.look_y(a.lerp(c, float(k) / count), n), -1.0, 0.0)


static func spring(b: KitMesh.Builder, key: String, foot: Vector3, h: float, r: float, wire: float, turns: float = 4.5, sides: int = 5) -> void:
	var p := PackedVector3Array()
	var n: int = int(turns * (9.0 if sides > 4 else 6.0))
	for k: int in n + 1:
		var f: float = float(k) / n
		var a: float = f * turns * TAU
		p.append(foot + Vector3(cos(a) * r, wire + f * (h - wire * 2.0), sin(a) * r))
	b.tube(key, p, wire, sides)


## A brush stroke on the +Z face of t: a flat ribbon whose edges wander like a hand's.
static func brush(b: KitMesh.Builder, key: String, t: Transform3D, pts: PackedVector2Array, width: float) -> void:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var n: int = pts.size()
	for i: int in n:
		var d: Vector2 = (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := Vector2(-d.y, d.x)
		var end: float = 0.55 if i == 0 or i == n - 1 else 1.0
		var w: float = width * 0.5 * end * b.rng.randf_range(0.86, 1.1)
		var shift: Vector2 = d * (width * 0.22 * (-1.0 if i == 0 else 1.0)) if end < 1.0 else Vector2.ZERO
		for s: float in [-1.0, 1.0]:
			var q: Vector2 = pts[i] + side * w * s + shift
			v.append(Vector3(q.x, q.y, 0.006))
	for i: int in n - 1:
		var a: int = i * 2
		KitMesh._emit_tri(idx, a, a + 1, a + 3, v[a], v[a + 1], v[a + 3], Vector3.BACK)
		KitMesh._emit_tri(idx, a, a + 3, a + 2, v[a], v[a + 3], v[a + 2], Vector3.BACK)
	b.add(key, _flat(v, idx), t, -1.0, 0.0)


## A flat shape on the +Z face of t. poly: seen as a fan from its first point.
static func shape(b: KitMesh.Builder, key: String, t: Transform3D, poly: PackedVector2Array, lift: float = 0.004) -> void:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for p: Vector2 in poly:
		v.append(Vector3(p.x, p.y, lift))
	for k: int in range(1, poly.size() - 1):
		KitMesh._emit_tri(idx, 0, k, k + 1, v[0], v[k], v[k + 1], Vector3.BACK)
	b.add(key, _flat(v, idx), t, 0.5, 0.0)


static func _flat(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	for p: Vector3 in v:
		nn.append(Vector3.BACK)
		cc.append(Color(0.0, 1.0, 0.5))
		uv.append(Vector2(p.x, p.y))
	return [v, nn, cc, uv, idx]


static func oval(c: Vector2, r: Vector2, a0: float = 0.0, a1: float = 360.0, steps: int = 16) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in steps + 1:
		var a: float = deg_to_rad(lerpf(a0, a1, float(k) / steps))
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


## The 9 the driver painted: one loop and a tail, `h` m tall, on the +Z face of t.
static func nine(b: KitMesh.Builder, t: Transform3D, h: float, key: String = "lettering") -> void:
	var p: PackedVector2Array = oval(Vector2(-0.01, 0.2) * h, Vector2(0.215, 0.23) * h, 12.0, 372.0, 18)
	p.append_array(PackedVector2Array([Vector2(0.2, 0.08) * h, Vector2(0.165, -0.1) * h, Vector2(0.09, -0.27) * h, Vector2(-0.02, -0.4) * h, Vector2(-0.13, -0.47) * h]))
	brush(b, key, t, p, h * 0.15)


## A tree or shrub crown of leaf clusters round `at`.
static func crown(b: KitMesh.Builder, at: Vector3, r: float, n: int) -> void:
	for k: int in n:
		var a: float = k * 2.4 + b.rng.randf()
		var y: float = lerpf(-0.45, 0.75, float(k) / maxi(n - 1, 1)) * r
		var out: float = r * 0.62 * sqrt(maxf(0.0, 1.0 - absf(y / r)))
		var s: float = r * b.rng.randf_range(0.62, 0.82)
		b.add("treeleaf", KitMesh._prim("rail_leaves:%d" % (k % 3), _leaf_ball.bind(k % 3)), Transform3D(Basis(Vector3.UP, a * 1.7).scaled(Vector3(s, s * 0.85, s)), at + Vector3(cos(a) * out, y, sin(a) * out)), b.rng.randf_range(0.2, 0.5))


## A twig's worth of broad leaves round a point, about 1 m across: 26 leaves, 4 triangles each.
static func _leaf_ball(variant: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 50 + variant
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for k: int in 26:
		var y: float = 1.0 - 2.0 * (k + 0.5) / 26.0
		var a: float = k * 2.399963
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var foot: Vector3 = d * rng.randf_range(0.35, 0.72)
		var along: Vector3 = (d + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.75, 0.25), rng.randf_range(-0.7, 0.7))).normalized()
		var side: Vector3 = along.cross(d + Vector3(0.02, 0.05, 0.01)).normalized()
		var up: Vector3 = side.cross(along).normalized()
		if up.y < 0.0:
			up = -up
		var l: float = rng.randf_range(0.42, 0.56)
		var w: float = l * 0.29
		var base: int = v.size()
		v.append_array(PackedVector3Array([foot, foot + along * l * 0.45 + side * w + up * 0.03, foot + along * l * 0.5, foot + along * l * 0.45 - side * w + up * 0.03, foot + along * l - up * 0.05]))
		var tone: float = 0.36 + 0.3 * clampf(foot.y + 0.5, 0.0, 1.0) + rng.randf() * 0.16
		for q: int in 5:
			nn.append((up * 0.6 + d * 0.7).normalized())
			cc.append(Color(tone, tone * (0.72 if q == 0 or q == 2 else 1.0), 0.4))
			uv.append(Vector2.ZERO)
		for q: int in [0, 1, 2, 0, 2, 3, 1, 4, 2, 2, 4, 3]:
			idx.append(base + q)
	return [v, nn, cc, uv, idx]


## A clay pot, `r` m wide at the rim and 1.25 r tall, standing on t; soil in it, a plant when `grown`.
static func pot(b: KitMesh.Builder, t: Transform3D, r: float, grown: float = 0.0, key: String = "clay") -> void:
	var s := Transform3D(Basis().scaled(Vector3.ONE * r), Vector3.ZERO)
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.6, 0, 1), Vector3(0.86, 0.98, 0), Vector3(0.97, 0.98, 1), Vector3(1.0, 1.25, 1), Vector3(0.86, 1.25, 1), Vector3(0.82, 1.08, 0)]), 12), t * s)
	b.add("soil", KitMesh.lathe(PackedVector3Array([Vector3(0.84, 1.08, 0), Vector3(0.4, 1.16, 0), Vector3(0, 1.17, 0)]), 10), t * s)
	if grown > 0.0:
		KitProps.bush(b, t * x(Vector3(0, 1.05 * r, 0)), grown)


## A young tree with its root ball in sacking, `h` m tall.
static func sapling(b: KitMesh.Builder, t: Transform3D, h: float, ball: bool = true, leaves: int = 5) -> void:
	if ball:
		b.add("canvas", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.17, 0.0, 0), Vector3(0.24, 0.14, 0), Vector3(0.19, 0.3, 0), Vector3(0.06, 0.36, 0), Vector3(0.09, 0.42, 1), Vector3(0, 0.38, 0)]), 7), t)
		b.add("rope", KitMesh.lathe(PackedVector3Array([Vector3(0.06, 0.34, 0), Vector3(0.085, 0.36, 0), Vector3(0.06, 0.385, 0)]), 6), t)
	var lean := Vector3(b.rng.randf_range(-0.05, 0.05), 0, b.rng.randf_range(-0.05, 0.05)) * h
	b.tube("bark", PackedVector3Array([t * Vector3(0, 0.2 if ball else -0.05, 0), t * (lean * 0.3 + Vector3(0, h * 0.4, 0)), t * (lean + Vector3(0, h * 0.8, 0))]), 0.022, 5)
	for k: int in 3:
		var a: float = k * 2.1 + b.rng.randf()
		bar(b, "bark", t * (lean * 0.5 + Vector3(0, h * (0.42 + 0.1 * k), 0)), t * (lean * 0.6 + Vector3(cos(a) * h * 0.13, h * (0.56 + 0.1 * k), sin(a) * h * 0.13)), 0.011, 4)
	crown(b, t * (lean * 0.8 + Vector3(0, h * 0.7, 0)), h * 0.27, leaves)


## A coil of line round a post: `n` turns of rope of radius r about the upright axis through at.
static func lashing(b: KitMesh.Builder, at: Vector3, r: Vector2, n: int, wire: float = 0.009) -> void:
	for k: int in n:
		var ring := PackedVector3Array()
		for q: int in 11:
			var a: float = TAU * q / 10.0
			ring.append(at + Vector3(cos(a) * r.x, k * wire * 2.1 + 0.004 * sin(a * 2.0 + k), sin(a) * r.y))
		b.tube("rope", ring, wire, 5)


## A dome-shaped lens (part of a ball) looking along +Y, radius r.
static func lens(r: float, bulge: float) -> Array:
	return KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 0), Vector3(r * 0.8, bulge * 0.4, 0), Vector3(r * 0.45, bulge * 0.82, 0), Vector3(0, bulge, 0)]), 16)


# --- The little enamel plates ----------------------------------------------------------------

## A drawn picture on a square of enamel, 0.5 m, in the middle at the origin, facing +Z.
static func enamel_sign(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Sign_" + kind
	var b: KitMesh.Builder = builder(300 + KINDS.find(kind))
	plate(b, kind, Transform3D.IDENTITY)
	node(b, root, "Plate", "enamel", 140.0)
	return root


static func plate(b: KitMesh.Builder, kind: String, t: Transform3D) -> void:
	box(b, "paint:navy", Vector3(0.5, 0.5, 0.018), t * x(Vector3(0, 0, -0.009)), 0.008)
	box(b, "paint:enamel", Vector3(0.44, 0.44, 0.01), t * x(Vector3(0, 0, 0.001)), 0.004)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		b.add("steel", KitMesh.bolt(0.014, 0.012), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(c.x * 0.2, c.y * 0.2, 0.006)))
	var f: Transform3D = t * x(Vector3(0, 0, 0.005))
	match kind:
		"soil":
			shape(b, "paint:earth", f, PackedVector2Array([Vector2(0, -0.13), Vector2(0.17, -0.13), Vector2(0.13, -0.05), Vector2(0.06, 0.02), Vector2(-0.02, 0.04), Vector2(-0.1, -0.01), Vector2(-0.17, -0.13)]))
			brush(b, "paint:ink", f * x(Vector3(0, 0, 0.002)), PackedVector2Array([Vector2(0.02, 0.0), Vector2(0.07, 0.09), Vector2(0.12, 0.17)]), 0.022)
			shape(b, "paint:iron", f * x(Vector3(0, 0, 0.003)), PackedVector2Array([Vector2(-0.03, -0.09), Vector2(0.04, -0.05), Vector2(0.06, 0.02), Vector2(0.0, 0.05), Vector2(-0.05, 0.0)]))
		"water":
			var d := PackedVector2Array([Vector2(0, 0.17)])
			d.append_array(oval(Vector2(0, -0.045), Vector2(0.105, 0.105), 25.0, -205.0, 14))
			shape(b, "paint:sky", f, d)
			brush(b, "paint:enamel", f, oval(Vector2(0, -0.045), Vector2(0.066, 0.066), 190.0, 265.0, 5), 0.02)
		"saplings":
			brush(b, "paint:leaf", f, PackedVector2Array([Vector2(0.0, -0.17), Vector2(0.01, -0.07), Vector2(-0.01, 0.06)]), 0.026)
			for s: float in [-1.0, 1.0]:
				var up: float = 0.05 if s > 0.0 else 0.0
				shape(b, "paint:leaf", f, PackedVector2Array([Vector2(0, -0.05 + up), Vector2(0.05 * s, 0.04 + up), Vector2(0.12 * s, 0.09 + up), Vector2(0.17 * s, 0.1 + up), Vector2(0.16 * s, 0.03 + up), Vector2(0.11 * s, -0.03 + up)]))
				brush(b, "paint:enamel", f, PackedVector2Array([Vector2(0.03 * s, -0.02 + up), Vector2(0.08 * s, 0.03 + up), Vector2(0.13 * s, 0.07 + up)]), 0.009)
		"glass":
			box(b, "paint:navy", Vector3(0.3, 0.32, 0.006), f, 0.002)
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				box(b, "paint:sky", Vector3(0.125, 0.135, 0.006), f * x(Vector3(q.x * 0.071, q.y * 0.076, 0.003)), 0.002)
				brush(b, "paint:enamel", f * x(Vector3(0, 0, 0.004)), PackedVector2Array([Vector2(q.x * 0.071 - 0.03, q.y * 0.076 - 0.03), Vector2(q.x * 0.071 + 0.03, q.y * 0.076 + 0.035)]), 0.012)
		"pots":
			shape(b, "paint:clayred", f, PackedVector2Array([Vector2(-0.07, -0.16), Vector2(0.07, -0.16), Vector2(0.11, 0.0), Vector2(-0.11, 0.0)]))
			shape(b, "paint:clayred", f, PackedVector2Array([Vector2(-0.13, 0.01), Vector2(0.13, 0.01), Vector2(0.13, 0.055), Vector2(-0.13, 0.055)]))
			brush(b, "paint:leaf", f, PackedVector2Array([Vector2(0.0, 0.06), Vector2(0.0, 0.17)]), 0.018)
			for s: float in [-1.0, 1.0]:
				brush(b, "paint:leaf", f, PackedVector2Array([Vector2(0.0, 0.07), Vector2(0.04 * s, 0.12), Vector2(0.09 * s, 0.14)]), 0.024)


# --- Points, stops, signals -------------------------------------------------------------------

## Beside the points. "Lever" leans about Z, "Arrow" turns about Y and shows the way chosen;
## set_switch() moves both. Its rod reaches 1 m towards -X, to the rails.
static func switch_stand() -> Node3D:
	var root := Node3D.new()
	root.name = "SwitchStand"
	var b: KitMesh.Builder = builder(201)
	for z: float in [-0.34, 0.34]:
		plank(b, Vector3(1.9, 0.16, 0.24), x(Vector3(-0.35, 0.1, z)), "sleeper", 0.012)
	box(b, "paint:iron", Vector3(0.62, 0.05, 0.94), x(Vector3(0, 0.2, 0)), 0.01)
	for z: float in [-0.1, 0.1]:
		b.add("paint:iron", AnvilHubs.prism(PackedVector2Array([Vector2(-0.26, 0.2), Vector2(0.26, 0.2), Vector2(0.12, 0.5), Vector2(-0.12, 0.5)]), 0.03), x(Vector3(0, 0, z)))
	bar(b, "steel", Vector3(0, 0.4, -0.15), Vector3(0, 0.4, 0.15), 0.035, 8)
	box(b, "steel", Vector3(1.1, 0.03, 0.06), x(Vector3(-0.6, 0.24, 0.0)), 0.004)
	bar(b, "paint:iron", Vector3(0.0, 0.2, -0.38), Vector3(0.0, 1.62, -0.38), 0.035, 8)
	for q: Vector2 in [Vector2(-0.25, 0.4), Vector2(0.25, 0.4), Vector2(-0.25, -0.4), Vector2(0.25, -0.4)]:
		b.add("steel", KitMesh.bolt(0.026, 0.028), x(Vector3(q.x, 0.225, q.y)))
	node(b, root, "Frame", "yard")
	var l: KitMesh.Builder = builder(202)
	bar(l, "steel", Vector3(0, -0.12, 0), Vector3(0, 1.12, 0), 0.026, 7)
	bar(l, "paint:cream", Vector3(0, 0.86, 0), Vector3(0, 1.16, 0), 0.036, 8)
	l.add("paint:black", KitMesh.bevel_cylinder(0.17, 0.1, 0.03, 12), x(Vector3(0, 0.3, -0.05), Vector3(90, 0, 0)))  # its weight
	node(l, part(root, "Lever", Vector3(0, 0.4, 0)), "Bar", "yard")
	var a: KitMesh.Builder = builder(203)
	var arrow := PackedVector2Array([Vector2(0.42, 0), Vector2(0.14, 0.2), Vector2(0.14, 0.08), Vector2(-0.4, 0.08), Vector2(-0.4, -0.08), Vector2(0.14, -0.08), Vector2(0.14, -0.2)])
	box(a, "paint:black", Vector3(0.92, 0.46, 0.022), Transform3D.IDENTITY, 0.008)
	for s: float in [0.0, 180.0]:
		# The arrow points the same way seen from either side
		var pts := PackedVector2Array()
		for p: Vector2 in arrow:
			pts.append(p if s == 0.0 else Vector2(-p.x, p.y))
		shape(a, "paint:cream", x(Vector3.ZERO, Vector3(0, s, 0)) * x(Vector3(0, 0, 0.011)), pts, 0.004)
	bar(a, "paint:black", Vector3(0, -0.26, 0), Vector3(0, 0.27, 0), 0.028, 8)
	node(a, part(root, "Arrow", Vector3(0, 1.86, -0.38)), "Plate", "enamel")
	set_switch(root, 1.0)
	return root


## way: -1 the arrow points along -X, +1 along +X, anything between while it is thrown.
static func set_switch(stand: Node3D, way: float) -> void:
	(stand.get_node("Lever") as Node3D).rotation.z = -way * LEVER_RAD
	(stand.get_node("Arrow") as Node3D).rotation.y = (1.0 - way) * PI * 0.5


## The end of a track. Its pads are at z = 0 and look along +Z: put the origin where the couplers stop.
static func buffer_stop() -> Node3D:
	var root := Node3D.new()
	root.name = "BufferStop"
	var b: KitMesh.Builder = builder(204)
	for s: float in [-1.0, 1.0]:
		var px: float = s * 0.755
		b.tube("rusty", PackedVector3Array([Vector3(px, 0.24, 0.5), Vector3(px, 0.3, -0.1), Vector3(px, 1.0, -0.42), Vector3(px, 1.42, -0.46)]), 0.055, 6, 0.3)
		bar(b, "rusty", Vector3(px, 1.2, -0.46), Vector3(px, 0.1, -1.9), 0.055, 6)
		bar(b, "paint:black", Vector3(s * 0.8, 1.12, -0.36), Vector3(s * 0.8, 1.12, -0.04), 0.09, 12)
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 0), Vector3(0.2, 0.02, 1), Vector3(0.2, 0.04, 1), Vector3(0, 0.06, 0)]), 16), x(Vector3(s * 0.8, 1.12, -0.06), Vector3(90, 0, 0)))
		box(b, "dark_steel", Vector3(0.16, 0.36, 0.03), x(Vector3(px, 1.12, -0.2)), 0.008)
		for y: float in [1.0, 1.24]:
			b.add("steel", KitMesh.bolt(0.026, 0.024), x(Vector3(px, y, -0.185), Vector3(90, 0, 0)))
	plank(b, Vector3(2.5, 0.34, 0.2), x(Vector3(0, 1.12, -0.32)), "sleeper", 0.02)
	for k: int in 5:
		var pts := PackedVector2Array([Vector2(-0.06, -0.12), Vector2(0.1, -0.11), Vector2(0.16, 0.12), Vector2(0.0, 0.12)])
		if k != 1 and k != 3:
			shape(b, "paint:cream" if k != 2 else "paint:red", x(Vector3(-1.0 + k * 0.48, 1.12, -0.22)), pts)
	for z: float in [-0.6, -1.3, -1.9]:
		plank(b, Vector3(2.3, 0.15, 0.24), x(Vector3(0, 0.1, z), Vector3(0, z * 2.0, 0)), "sleeper", 0.012)
	b.add("ballast", KitMesh.pebble(3), Transform3D(Basis.from_scale(Vector3(1.5, 0.6, 0.9)), Vector3(0, -0.06, -1.35)))
	KitProps.bush(b, x(Vector3(0.9, 0.12, -0.9)), 0.2)
	node(b, root, "Stop", "yard")
	return root


## A semaphore, 5 m, read by a driver coming along -Z. "Arm" reaches out along -X, to the track when
## the post stands on its right; "Lamp" has "Red" and "Green", one of them shown by set_signal().
static func signal_post() -> Node3D:
	var root := Node3D.new()
	root.name = "Signal"
	var b: KitMesh.Builder = builder(205)
	box(b, "concrete", Vector3(0.8, 0.5, 0.8), x(Vector3(0, 0.05, 0)), 0.03)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		bar(b, "paint:cream", Vector3(q.x * 0.2, 0.28, q.y * 0.2), Vector3(q.x * 0.09, 5.0, q.y * 0.09), 0.026, 5)
	for k: int in 9:
		var r0: float = lerpf(0.2, 0.09, k / 9.0)
		var r1: float = lerpf(0.2, 0.09, (k + 1) / 9.0)
		var y: float = 0.3 + k * 0.52
		var s: float = 1.0 if k % 2 == 0 else -1.0
		for side: float in [-1.0, 1.0]:
			bar(b, "paint:cream", Vector3(-r0 * s, y, r0 * side), Vector3(r1 * s, y + 0.52, r1 * side), 0.014, 4)
			bar(b, "paint:cream", Vector3(r0 * side, y, -r0 * s), Vector3(r1 * side, y + 0.52, r1 * s), 0.014, 4)
	b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(0.15, 0, 1), Vector3(0.15, 0.05, 1), Vector3(0.05, 0.12, 0), Vector3(0.07, 0.22, 0), Vector3(0, 0.36, 0)]), 10), x(Vector3(0, 5.0, 0)))
	KitProps.ladder(b, x(Vector3(0, 0.2, -0.34)), 4.3, "paint:iron")
	bar(b, "steel", Vector3(0.13, 0.5, 0.1), Vector3(0.13, 4.5, 0.1), 0.012, 5)
	box(b, "paint:black", Vector3(0.3, 0.05, 0.34), x(Vector3(0.24, 4.1, 0.0)), 0.01)
	b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(0.1, 0, 1), Vector3(0.1, 0.24, 0), Vector3(0.06, 0.3, 0), Vector3(0.07, 0.35, 1), Vector3(0, 0.36, 0)]), 12), x(Vector3(0.26, 4.12, 0)))
	node(b, root, "Post", "yard")
	var a: KitMesh.Builder = builder(206)
	box(a, "paint:red", Vector3(1.25, 0.26, 0.025), x(Vector3(-0.72, 0, 0)), 0.008)
	shape(a, "paint:cream", x(Vector3(0, 0, 0.0125)), PackedVector2Array([Vector2(-1.2, -0.125), Vector2(-1.1, -0.125), Vector2(-1.1, 0.125), Vector2(-1.2, 0.125)]))
	shape(a, "paint:cream", x(Vector3(0, 0, -0.0125), Vector3(0, 180, 0)), PackedVector2Array([Vector2(1.1, -0.12), Vector2(1.2, -0.12), Vector2(1.2, 0.12), Vector2(1.1, 0.12)]))
	bar(a, "steel", Vector3(0, 0, -0.16), Vector3(0, 0, 0.05), 0.04, 9)
	box(a, "paint:black", Vector3(0.36, 0.1, 0.03), x(Vector3(0.02, 0, 0)), 0.008)
	node(a, part(root, "Arm", Vector3(0, 4.6, 0.14)), "Blade", "enamel")
	var lamp: Node3D = part(root, "Lamp", Vector3(0.26, 4.27, 0.1))
	for c: String in ["Red", "Green"]:
		var l: KitMesh.Builder = builder(207)
		l.add("trim:#ff1808" if c == "Red" else "trim:#25f060", lens(0.065, 0.03), x(Vector3.ZERO, Vector3(90, 0, 0)))
		node(l, lamp, c, "yard")
	set_signal(root, 0.0)
	return root


## k: 0 stop, 1 go, between while the arm swings.
static func set_signal(post: Node3D, k: float) -> void:
	(post.get_node("Arm") as Node3D).rotation.z = ARM_GO_RAD * k
	(post.get_node("Lamp/Red") as Node3D).visible = k < 0.5
	(post.get_node("Lamp/Green") as Node3D).visible = k >= 0.5


# --- The engine's home -----------------------------------------------------------------------

## Engine Nine's shed: 6.2 wide, 11.6 long, open to -Z. The track runs in along x = 0. Doors turn about
## Y: DoorL (at -X) to +DOOR_RAD, DoorR to -DOOR_RAD.
static func shed() -> Node3D:
	var root := Node3D.new()
	root.name = "Shed"
	var b: KitMesh.Builder = builder(210)
	var hw: float = 3.1
	var hl: float = 5.8
	var h: float = 4.25
	# Brick to the knee, posts, old sheet above, no two alike
	for s: float in [-1.0, 1.0]:
		box(b, "brick", Vector3(0.26, 1.5, hl * 2.0), x(Vector3(s * hw, 0.45, 0)), 0.02)
		box(b, "concrete", Vector3(0.34, 0.07, hl * 2.0), x(Vector3(s * hw, 1.22, 0)), 0.012)
		for k: int in 6:
			plank(b, Vector3(0.18, h - 1.2, 0.18), x(Vector3(s * (hw - 0.02), 1.25 + (h - 1.25) * 0.5, -hl + 0.12 + k * (hl * 2.0 - 0.24) / 5.0)), "sleeper", 0.014)
		for k: int in 10:
			var z: float = -hl + 0.6 + k * 1.155
			if k in ([3, 6] if s < 0.0 else [2, 5, 7]):
				_shed_window(b, x(Vector3(s * (hw + 0.02), 2.5, z), Vector3(0, 90.0 * s, 0)))
				continue
			var low: float = 1.2 + b.rng.randf_range(-0.04, 0.03)
			_iron_sheet(b, x(Vector3(s * (hw + 0.07 + 0.02 * (k % 2)), low, z), Vector3(0, 90.0 * s, b.rng.randf_range(-0.8, 0.8))), Vector2(1.24, h - low + 0.05), "paint:slate" if k == 8 else ("roofing_soot" if k % 3 != 1 else "paint:green_old"))
	box(b, "brick", Vector3(hw * 2.0, 1.5, 0.26), x(Vector3(0, 0.45, hl)), 0.02)
	for k: int in 5:
		_iron_sheet(b, x(Vector3(-2.44 + k * 1.22, 1.2, hl + 0.07 + 0.02 * (k % 2))), Vector2(1.26, h - 1.15), "roofing_soot" if k != 3 else "paint:oxide")
	# Front: brick piers either side of the way in, a timber lintel
	for s: float in [-1.0, 1.0]:
		box(b, "brick", Vector3(1.1, h + 0.3, 0.34), x(Vector3(s * 2.5, h * 0.5 - 0.15, -hl)), 0.02)
		box(b, "concrete", Vector3(0.24, 0.3, 0.44), x(Vector3(s * 1.98, 0.75, -hl)), 0.03)
	plank(b, Vector3(4.3, 0.32, 0.36), x(Vector3(0, h + 0.02, -hl)), "sleeper", 0.02)
	# Gables and roof trusses
	var rise: float = 1.75
	var gable := PackedVector2Array([Vector2(-hw, h + 0.12), Vector2(hw, h + 0.12), Vector2(0, h + rise)])
	b.add("roofing_soot", AnvilHubs.prism(gable, 0.06), x(Vector3(0, 0, hl + 0.05)))
	for k: int in 14:
		var px: float = -hw + 0.22 + k * 0.436
		var top: float = h + 0.06 + rise * (1.0 - (absf(px) + 0.21) / hw)
		if top < h + 0.24:
			continue
		plank(b, Vector3(0.42, top - h - 0.1, 0.035), x(Vector3(px, (top + h + 0.14) * 0.5, -hl - 0.05)), "wood", 0.0)
	for s: float in [-1.0, 1.0]:
		# Barge boards over the ragged board ends
		plank(b, Vector3(3.95, 0.3, 0.05), x(Vector3(s * 1.72, h + rise * 0.5 - 0.02, -hl - 0.1), Vector3(0, 0, -s * rad_to_deg(atan2(rise, hw)))), "sleeper")
	for k: int in 5:
		var z: float = -hl + 0.12 + k * (hl * 2.0 - 0.24) / 4.0
		plank(b, Vector3(hw * 2.0, 0.16, 0.12), x(Vector3(0, h + 0.05, z)), "sleeper", 0.01)
		plank(b, Vector3(0.12, rise - 0.1, 0.1), x(Vector3(0, h + rise * 0.5, z)), "sleeper", 0.01)
		for s: float in [-1.0, 1.0]:
			bar(b, "sleeper", Vector3(s * hw, h + 0.06, z), Vector3(0, h + rise, z), 0.075, 5)
	var slope: float = rad_to_deg(atan2(rise, hw))
	var run: float = sqrt(hw * hw + rise * rise) + 0.4
	for s: float in [-1.0, 1.0]:
		for k: int in 10:
			var z: float = -hl + 0.42 + k * 1.2
			var t: Transform3D = Transform3D(Basis(Vector3.BACK, -s * deg_to_rad(slope)), Vector3(0, h + rise + 0.14, z))
			if k in [3, 6] and s > 0.0:
				# Panes let into the roof over the workbench
				box(b, "pane", Vector3(run, 0.02, 1.16), t * x(Vector3(s * run * 0.5, 0, 0)), 0.004)
				for q: float in [-0.56, 0.0, 0.56]:
					plank(b, Vector3(run, 0.05, 0.05), t * x(Vector3(s * run * 0.5, 0.01, q)), "wood", 0.0)
				continue
			_roof_sheet(b, t * x(Vector3(0, 0.02 * (k % 2), 0)), s, run, "roofing_soot" if (k + int(s)) % 4 != 2 else "paint:oxide")
	bar(b, "rusty", Vector3(0, h + rise + 0.16, -hl - 0.2), Vector3(0, h + rise + 0.16, hl + 0.2), 0.11, 7)
	b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(0.13, -0.6, 0), Vector3(0.12, 1.1, 0), Vector3(0.2, 1.12, 1), Vector3(0.0, 1.36, 0)]), 10), x(Vector3(-1.5, h + 1.3, 3.6)))
	_shed_inside(b, hw, hl)
	node(b, root, "House", "yard")
	light(root, Vector3(0.9, 3.5, -0.6), 9.0, 0.9)
	for s: float in [-1.0, 1.0]:
		var d: KitMesh.Builder = builder(211 + int(s))
		for k: int in 6:
			plank(d, Vector3(0.315, 3.92 - 0.03 * (k % 3), 0.045), x(Vector3(-s * (0.17 + k * 0.322), 2.06, 0)), "wood" if k != 3 or s < 0.0 else "sleeper", 0.0)
		for y: float in [0.5, 2.1, 3.7]:
			plank(d, Vector3(1.9, 0.17, 0.05), x(Vector3(-s * 0.98, y, 0.045)), "wood", 0.0)
			box(d, "dark_steel", Vector3(1.2, 0.07, 0.012), x(Vector3(-s * 0.6, y, -0.03)), 0.003)
			for q: int in 4:
				d.add("steel", KitMesh.bolt(0.018, 0.016), x(Vector3(-s * (0.15 + q * 0.3), y, -0.036), Vector3(-90, 0, 0)))
		for y: float in [1.3, 2.9]:
			plank(d, Vector3(2.2, 0.15, 0.04), x(Vector3(-s * 0.98, y, 0.045), Vector3(0, 0, s * 35.0)), "wood", 0.0)
		d.tube("steel", PackedVector3Array([Vector3(-s * 1.78, 1.25, -0.02), Vector3(-s * 1.78, 1.25, -0.1), Vector3(-s * 1.78, 1.6, -0.1), Vector3(-s * 1.78, 1.6, -0.02)]), 0.016, 6, 0.04)
		if s < 0.0:
			nine(d, x(Vector3(1.0, 2.75, -0.024), Vector3(0, 180, 0)), 0.75)
		node(d, part(root, "DoorL" if s < 0.0 else "DoorR", Vector3(s * 1.95, 0, -hl - 0.2)), "Leaf", "yard")
	return root


static func _shed_window(b: KitMesh.Builder, t: Transform3D) -> void:
	box(b, "roofing_soot", Vector3(1.24, 0.75, 0.03), t * x(Vector3(0, -0.92, 0.02)), 0.004)
	box(b, "roofing_soot", Vector3(1.24, 0.84, 0.03), t * x(Vector3(0, 1.36, 0.02)), 0.004)
	box(b, "glass", Vector3(1.1, 1.44, 0.01), t * x(Vector3(0, 0.2, 0)), 0.002)
	for q: float in [-0.57, 0.0, 0.57]:
		plank(b, Vector3(0.07, 1.5, 0.08), t * x(Vector3(q, 0.2, 0.02)), "wood", 0.0)
	for q: float in [-0.52, 0.2, 0.92]:
		plank(b, Vector3(1.2, 0.07, 0.08), t * x(Vector3(0, q, 0.02)), "wood", 0.0)


## Corrugated sheet standing on t, size.x wide: real waves, so that its edge and its light are right.
static func _iron_sheet(b: KitMesh.Builder, t: Transform3D, size: Vector2, key: String) -> void:
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	var n: int = 14
	for k: int in n + 1:
		var px: float = -size.x * 0.5 + size.x * k / n
		var pz: float = 0.022 * (1.0 if k % 2 == 0 else -1.0)
		low.append(Vector3(px, 0, pz))
		high.append(Vector3(px, size.y, pz))
	b.add(key, sheet([low, high] as Array[PackedVector3Array], 0.006, Vector3(0, size.y * 0.5, -5.0)), t)


static func _roof_sheet(b: KitMesh.Builder, t: Transform3D, s: float, run: float, key: String) -> void:
	var near := PackedVector3Array()
	var far := PackedVector3Array()
	for k: int in 13:
		var pz: float = -0.62 + k * 1.24 / 12.0
		var py: float = 0.022 * (1.0 if k % 2 == 0 else -1.0)
		near.append(Vector3(0, py, pz))
		far.append(Vector3(s * run, py, pz))
	b.add(key, sheet([near, far] as Array[PackedVector3Array], 0.006, Vector3(s * run * 0.5, -5.0, 0)), t)


## Where somebody spent his evenings: a bench, tools on the wall, seedlings under the panes.
static func _shed_inside(b: KitMesh.Builder, hw: float, hl: float) -> void:
	box(b, "cinder", Vector3(hw * 2.0 - 0.2, 0.1, hl * 2.0 - 0.1), x(Vector3(0, 0.05, 0)), 0.004)
	var t: Transform3D = x(Vector3(hw - 0.5, 0.1, -0.4), Vector3(0, -90, 0))  # +Z looks into the shed
	for k: int in 3:
		plank(b, Vector3(3.4, 0.05, 0.21), t * x(Vector3(0, 0.88, -0.22 + k * 0.215)))
	for px: float in [-1.6, 1.6]:
		for z: float in [-0.22, 0.24]:
			plank(b, Vector3(0.1, 0.86, 0.1), t * x(Vector3(px, 0.43, z)))
	plank(b, Vector3(3.3, 0.04, 0.5), t * x(Vector3(0, 0.3, 0)), "wood", 0.0)
	box(b, "paint:iron", Vector3(0.14, 0.16, 0.26), t * x(Vector3(-1.3, 0.98, 0.26)), 0.02)
	bar(b, "steel", t * Vector3(-1.45, 0.95, 0.44), t * Vector3(-1.15, 0.95, 0.44), 0.012, 5)
	for k: int in 7:
		pot(b, t * x(Vector3(-0.8 + k * 0.33, 0.905, -0.16 + 0.12 * (k % 2))), 0.1, 0.12 if k != 4 else 0.0, "clay" if k % 3 != 1 else "clay_dark")
	for k: int in 4:
		pot(b, t * x(Vector3(-1.2 + k * 0.62, 0.32, 0.0)), 0.16 + 0.03 * (k % 2))
	# Tools on two rails: spanners, a saw, a coil of rope
	for z: float in [2.4, 3.0, 3.6, 4.2]:
		var s: Transform3D = x(Vector3(hw - 0.17, 2.0, z), Vector3(0, -90, _tilt(z)))
		box(b, "steel", Vector3(0.05, 0.5, 0.018), s, 0.004)
		b.add("steel", AnvilOutskirts._ring(0.055, 0.018, 8), s * x(Vector3(0, 0.28, 0), Vector3(90, 0, 0)))
	plank(b, Vector3(0.03, 0.12, 2.4), x(Vector3(hw - 0.15, 2.3, 3.3)), "wood", 0.0)
	for k: int in 3:
		b.add("rope", AnvilOutskirts._ring(0.2 - k * 0.012, 0.018, 12), x(Vector3(-hw + 0.2 + k * 0.03, 1.9, 3.2), Vector3(0, 0, 90)))
	KitProps.barrel(b, x(Vector3(-hw + 0.6, 0.1, 4.8)), "paint:blue")
	# A spare wheel against the wall, a stool, the lamp over the engine
	b.add("rusty", AnvilHubs.ring(0.34, 0.45, 0, 0.12, 20), x(Vector3(-hw + 0.42, 0.55, 1.4), Vector3(0, 0, 76)))
	b.add("wood", KitMesh.bevel_cylinder(0.19, 0.05, 0.012, 14), x(Vector3(hw - 1.4, 0.56, -0.9)))
	for k: int in 3:
		var a: float = TAU * k / 3.0
		bar(b, "wood", Vector3(hw - 1.4 + cos(a) * 0.12, 0.57, -0.9 + sin(a) * 0.12), Vector3(hw - 1.4 + cos(a) * 0.2, 0.1, -0.9 + sin(a) * 0.2), 0.02, 5)
	bar(b, "rubber", Vector3(0.9, 4.3, -0.6), Vector3(0.9, 3.9, -0.6), 0.01, 4)
	b.add("tinware", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 1), Vector3(0.2, 0.06, 0), Vector3(0.06, 0.16, 0), Vector3(0, 0.2, 0)]), 14), x(Vector3(0.9, 3.74, -0.6)))
	b.add("trim:#ffcf85", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.03, 0), Vector3(0.045, 0.0, 0), Vector3(0.04, 0.06, 0), Vector3(0, 0.09, 0)]), 9), x(Vector3(0.9, 3.73, -0.6)))


static func _tilt(z: float) -> float:
	return 5.0 * sin(z * 7.0)


## A switch box on a post, front +Z, its middle 1.35 m up. "Fuse" is shown once it is in, "Door" turns
## about Y (0 shut, about -2 open).
static func fuse_box() -> Node3D:
	var root := Node3D.new()
	root.name = "FuseBox"
	var b: KitMesh.Builder = builder(220)
	plank(b, Vector3(0.14, 2.2, 0.12), x(Vector3(0, 0.75, -0.14)), "sleeper", 0.012)
	box(b, "paint:green_old", Vector3(0.6, 0.76, 0.03), x(Vector3(0, 1.35, -0.06)), 0.008)
	for s: float in [-1.0, 1.0]:
		box(b, "paint:green_old", Vector3(0.03, 0.76, 0.22), x(Vector3(s * 0.285, 1.35, 0.04)), 0.008)
		box(b, "paint:green_old", Vector3(0.6, 0.03, 0.22), x(Vector3(0, 1.35 + s * 0.365, 0.04)), 0.008)
		# Porcelain bases with brass jaws, where the fuse goes
		box(b, "white", Vector3(0.18, 0.12, 0.08), x(Vector3(0.0, 1.35 + s * 0.17, 0.0)), 0.014)
		for q: float in [-1.0, 1.0]:
			box(b, "brass", Vector3(0.012, 0.09, 0.09), x(Vector3(q * 0.045, 1.35 + s * 0.17, 0.07)), 0.003)
		b.tube("rubber", PackedVector3Array([Vector3(s * 0.12, 1.35 + s * 0.2, 0.0), Vector3(s * 0.2, 1.35 + s * 0.2, 0.02), Vector3(s * 0.2, 1.35 - s * 0.05, 0.0), Vector3(0.16 + s * 0.03, 0.98, 0.0), Vector3(0.16 + s * 0.03, 0.0, -0.02)]), 0.014, 5, 0.05)
	node(b, root, "Box", "yard", 80.0)
	var f: KitMesh.Builder = builder(221)
	f.add("white", KitMesh.bevel_cylinder(0.05, 0.24, 0.012, 14), x(Vector3(0, -0.12, 0)))
	for s: float in [-1.0, 1.0]:
		f.add("brass", KitMesh.bevel_cylinder(0.041, 0.1, 0.008, 12), x(Vector3(0, s * 0.17 - 0.05, 0)))
	f.tube("leather", PackedVector3Array([Vector3(0, 0.09, 0.045), Vector3(0, 0.09, 0.12), Vector3(0, -0.09, 0.12), Vector3(0, -0.09, 0.045)]), 0.014, 6, 0.04)
	node(f, part(root, "Fuse", Vector3(0, 1.35, 0.08)), "Cartridge", "yard", 80.0)
	var d: KitMesh.Builder = builder(222)
	box(d, "paint:green_old", Vector3(0.6, 0.76, 0.022), x(Vector3(0.3, 0, 0)), 0.008)
	shape(d, "paint:cream", x(Vector3(0.3, 0.06, 0.011)), PackedVector2Array([Vector2(0.03, 0.17), Vector2(-0.08, -0.02), Vector2(-0.005, -0.015), Vector2(-0.035, -0.17), Vector2(0.08, 0.035), Vector2(0.005, 0.03)]))
	box(d, "steel", Vector3(0.03, 0.12, 0.03), x(Vector3(0.55, 0, 0.022)), 0.008)
	node(d, part(root, "Door", Vector3(-0.3, 1.35, 0.165)), "Leaf", "yard", 80.0)
	return root


## The hand brake: "Wheel", 1 m up, turns about Y.
static func brake_wheel() -> Node3D:
	var root := Node3D.new()
	root.name = "BrakeWheel"
	var b: KitMesh.Builder = builder(223)
	b.add("paint:iron", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 1), Vector3(0.24, 0.05, 1), Vector3(0.09, 0.12, 0), Vector3(0.065, 0.8, 0), Vector3(0.09, 0.84, 1), Vector3(0.09, 0.9, 1), Vector3(0, 0.92, 0)]), 14))
	b.add("steel", AnvilHubs.ring(0.07, 0.13, 0.76, 0.79, 12))
	for k: int in 5:
		b.add("steel", KitMesh.bolt(0.022, 0.022), x(Vector3(cos(k * TAU / 5.0) * 0.19, 0.055, sin(k * TAU / 5.0) * 0.19)))
	node(b, root, "Column", "yard", 80.0)
	var w: KitMesh.Builder = builder(224)
	w.add("paint:red", AnvilOutskirts._ring(0.27, 0.022, 22))
	for k: int in 5:
		var a: float = TAU * k / 5.0
		bar(w, "paint:red", Vector3(cos(a) * 0.04, -0.03, sin(a) * 0.04), Vector3(cos(a) * 0.27, 0, sin(a) * 0.27), 0.014, 6)
	w.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.05, -0.09, 0), Vector3(0.05, 0.0, 1), Vector3(0, 0.03, 0)]), 10))
	bar(w, "wood", Vector3(0.25, 0.01, 0), Vector3(0.25, 0.15, 0), 0.02, 7)
	node(w, part(root, "Wheel", Vector3(0, 1.0, 0)), "Rim", "yard", 80.0)
	return root


## The waybill: a painted engine and four hooks behind it, front +Z. "Slots" holds Slot0 (next to the
## engine) to Slot3; put sign(kind) under one.
static func waybill_board() -> Node3D:
	var root := Node3D.new()
	root.name = "WaybillBoard"
	var b: KitMesh.Builder = builder(225)
	for s: float in [-1.0, 1.0]:
		plank(b, Vector3(0.13, 3.0, 0.13), x(Vector3(s * 1.72, 1.0, -0.08)), "sleeper", 0.014)
	for k: int in 5:
		plank(b, Vector3(3.6, 0.235, 0.045), x(Vector3(0, 1.12 + k * 0.24, 0)), "wood", 0.008)
	plank(b, Vector3(3.9, 0.05, 0.46), x(Vector3(0, 2.44, 0.06), Vector3(14, 0, 0)), "wood", 0.008)
	var d: KitMesh.Builder = builder(226)
	box(d, "paint:slateboard", Vector3(3.4, 0.9, 0.012), x(Vector3(0, 1.6, 0.028)), 0.003)
	# Chalked rail, and the engine drawn at its left end
	var f: Transform3D = x(Vector3(0, 0, 0.034))
	brush(d, "paint:enamel", f, PackedVector2Array([Vector2(-1.62, 1.24), Vector2(-0.8, 1.235), Vector2(0.3, 1.245), Vector2(1.62, 1.24)]), 0.02)
	shape(d, "paint:green_new", f, PackedVector2Array([Vector2(-1.52, 1.36), Vector2(-0.92, 1.36), Vector2(-0.92, 1.62), Vector2(-1.2, 1.62), Vector2(-1.48, 1.6), Vector2(-1.52, 1.55)]))
	shape(d, "paint:green_new", f, PackedVector2Array([Vector2(-1.16, 1.6), Vector2(-0.94, 1.6), Vector2(-0.94, 1.86), Vector2(-1.16, 1.86)]))
	shape(d, "paint:slate", f * x(Vector3(0, 0, 0.002)), PackedVector2Array([Vector2(-1.12, 1.66), Vector2(-0.98, 1.66), Vector2(-0.98, 1.82), Vector2(-1.12, 1.82)]))
	shape(d, "paint:green_new", f, PackedVector2Array([Vector2(-1.2, 1.85), Vector2(-0.9, 1.85), Vector2(-0.9, 1.9), Vector2(-1.2, 1.9)]))
	nine(d, f * x(Vector3(-1.32, 1.48, 0.0)), 0.18)
	for px: float in [-1.4, -1.04]:
		shape(d, "paint:enamel", f, oval(Vector2(px, 1.31), Vector2(0.07, 0.07), 0, 360, 12))
	for k: int in 4:
		var px: float = -0.56 + k * 0.6
		shape(d, "paint:black", f, PackedVector2Array([Vector2(px - 0.27, 1.33), Vector2(px + 0.27, 1.33), Vector2(px + 0.27, 1.87), Vector2(px - 0.27, 1.87)]), 0.002)
		b.tube("steel", PackedVector3Array([Vector3(px, 1.9, 0.03), Vector3(px, 1.895, 0.075), Vector3(px, 1.93, 0.08)]), 0.008, 5)
		brush(d, "paint:enamel", f, PackedVector2Array([Vector2(px - 0.33, 1.42), Vector2(px - 0.27, 1.42)]), 0.018)
	node(d, root, "Drawing", "drawn", 140.0)
	node(b, root, "Board", "yard", 140.0)
	var slots: Node3D = part(root, "Slots")
	for k: int in 4:
		part(slots, "Slot%d" % k, Vector3(-0.56 + k * 0.6, 1.6, 0.062))
	return root


# --- Kiln Street and the way on ---------------------------------------------------------------

## A loading platform, `length` m along Z. Its edge is the line x = 0, EDGE_M from the middle of the
## track, which lies on its -X side; steps lead up at the +Z end. The top is PLATFORM_Y up.
static func platform(length: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Platform"
	var b: KitMesh.Builder = builder(230)
	var w: float = 3.4
	box(b, "brick", Vector3(w - 0.24, PLATFORM_Y + 0.4, length - 0.2), x(Vector3(w * 0.5 + 0.02, (PLATFORM_Y - 0.12 - 0.4) * 0.5 - 0.0, 0)), 0.02)
	var n: int = maxi(2, roundi(length / 1.5))
	for k: int in n:
		var z: float = -length * 0.5 + (k + 0.5) * length / n
		box(b, "concrete", Vector3(0.5, 0.14, length / n - 0.015), x(Vector3(0.25, PLATFORM_Y - 0.07 + b.rng.randf_range(-0.008, 0.0), z), Vector3(0, 0, b.rng.randf_range(-0.6, 0.6))), 0.025)
		box(b, "paint:cream", Vector3(0.09, 0.006, length / n - 0.1), x(Vector3(0.12, PLATFORM_Y + 0.001, z)), 0.001)
	var boards: int = roundi(length / 0.27)
	for k: int in boards:
		plank(b, Vector3(w - 0.52, 0.07, length / boards - 0.014), x(Vector3(0.5 + (w - 0.52) * 0.5, PLATFORM_Y - 0.035 + b.rng.randf_range(-0.007, 0.003), -length * 0.5 + (k + 0.5) * length / boards)), "wood", 0.0)
	for k: int in 4:
		box(b, "concrete", Vector3(1.7, PLATFORM_Y * (k + 1) / 5.0 + 0.3, 0.34), x(Vector3(1.8, PLATFORM_Y * (k + 1) / 10.0 - 0.15, length * 0.5 + 1.3 - k * 0.34)), 0.02)
	for z: float in [-length * 0.5 + 0.2, length * 0.5 - 0.2]:
		KitProps.railing(b, Transform3D.IDENTITY, Vector3(w - 0.1, PLATFORM_Y, z), Vector3(w - 0.1, PLATFORM_Y, z * 0.35), 0.95, "paint:iron", "repaired")
	# Pots waiting along the back
	for k: int in 7:
		var z: float = lerpf(-length * 0.42, length * 0.36, k / 6.0)
		pot(b, x(Vector3(w - 0.62 + 0.14 * sin(k * 2.0), PLATFORM_Y, z), Vector3(0, k * 40.0, 0)), 0.24 + 0.09 * (k % 3), 0.3 if k == 3 else 0.0, "clay" if k % 2 == 0 else "clay_dark")
	for q: float in [0.0, 0.2]:
		plank(b, Vector3(0.17, 0.045, 1.7), x(Vector3(w - 0.95 + q, PLATFORM_Y + 0.45, -length * 0.22)))
	plank(b, Vector3(0.04, 0.2, 1.7), x(Vector3(w - 0.62, PLATFORM_Y + 0.78, -length * 0.22), Vector3(0, 0, -8)))
	for q: float in [-0.7, 0.7]:
		box(b, "paint:iron", Vector3(0.38, 0.43, 0.05), x(Vector3(w - 0.85, PLATFORM_Y + 0.215, -length * 0.22 + q)), 0.008)
		box(b, "paint:iron", Vector3(0.05, 0.5, 0.05), x(Vector3(w - 0.63, PLATFORM_Y + 0.65, -length * 0.22 + q), Vector3(0, 0, -8)), 0.008)
	var lp := Vector3(w - 0.35, PLATFORM_Y, length * 0.44)
	bar(b, "paint:iron", lp, lp + Vector3(0, 2.9, 0), 0.045, 8)
	b.tube("paint:iron", PackedVector3Array([lp + Vector3(0, 2.7, 0), lp + Vector3(0, 3.15, 0), lp + Vector3(-0.6, 3.15, 0), lp + Vector3(-0.6, 3.0, 0)]), 0.026, 6, 0.2)
	b.add("tinware", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 1), Vector3(0.2, 0.06, 0), Vector3(0.05, 0.16, 0), Vector3(0, 0.18, 0)]), 14), Transform3D(Basis(), lp + Vector3(-0.6, 2.84, 0)))
	b.add("trim:#ffcf85", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.02, 0), Vector3(0.06, 0.02, 0), Vector3(0.04, 0.08, 0)]), 9), Transform3D(Basis(), lp + Vector3(-0.6, 2.82, 0)))
	node(b, root, "Deck", "yard")
	light(root, lp + Vector3(-0.6, 2.7, 0), 8.0, 1.0)
	return root


## The potters' jib crane. "Arm" turns about Y and points along -X at 0; "Arm/Hook" hangs LOADER_REACH
## out, set_hook() lowers it. "Arm/Hook/Pots" (hidden) is the load on its rope.
static func loader() -> Node3D:
	var root := Node3D.new()
	root.name = "Loader"
	var b: KitMesh.Builder = builder(231)
	b.add("paint:iron", KitMesh.lathe(PackedVector3Array([Vector3(0.46, 0, 1), Vector3(0.46, 0.06, 1), Vector3(0.2, 0.2, 0), Vector3(0.15, 0.5, 0), Vector3(0.13, 3.9, 0), Vector3(0.17, 3.95, 1), Vector3(0.17, 4.05, 1), Vector3(0, 4.08, 0)]), 14))
	for k: int in 6:
		b.add("steel", KitMesh.bolt(0.032, 0.035), x(Vector3(cos(k * TAU / 6.0) * 0.37, 0.06, sin(k * TAU / 6.0) * 0.37)))
	node(b, root, "Post", "yard")
	var arm: Node3D = part(root, "Arm")
	var a: KitMesh.Builder = builder(232)
	var tip := Vector3(-LOADER_REACH, 4.35, 0)
	for y: float in [0.75, 3.55]:
		a.add("paint:ochre", AnvilHubs.ring(0.15, 0.23, y, y + 0.16, 14))
	for z: float in [-0.11, 0.11]:
		bar(a, "paint:ochre", Vector3(-0.2, 0.86, z), tip + Vector3(0.12, -0.02, 0), 0.045, 7)
		bar(a, "paint:ochre", Vector3(-0.14, 3.63, z), tip + Vector3(0.12, 0.05, 0), 0.03, 6)
	for k: int in 4:
		var f: float = 0.22 + k * 0.19
		var low: Vector3 = Vector3(-0.2, 0.86, 0).lerp(tip, f)
		var high: Vector3 = Vector3(-0.14, 3.63, 0).lerp(tip, f)
		bar(a, "paint:ochre", low, high, 0.02, 5)
		bar(a, "paint:ochre", low - Vector3(0, 0, 0.11 * (1.0 - f)), low + Vector3(0, 0, 0.11 * (1.0 - f)), 0.018, 5)
	a.add("dark_steel", AnvilHubs.ring(0.1, 0.16, -0.035, 0.035, 14), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), tip))
	bar(a, "steel", tip - Vector3(0, 0, 0.1), tip + Vector3(0, 0, 0.1), 0.03, 7)
	# Winch behind the post, its line over the jib
	a.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.2, 0, 1), Vector3(0.2, 0.03, 1), Vector3(0.1, 0.04, 0), Vector3(0.1, 0.3, 0), Vector3(0.2, 0.31, 1), Vector3(0.2, 0.34, 1), Vector3(0, 0.34, 0)]), 14), x(Vector3(0.36, 1.2, -0.17), Vector3(90, 0, 0)))
	a.add("rope", AnvilHubs.ring(0.09, 0.14, 0.05, 0.29, 14), x(Vector3(0.36, 1.2, -0.17), Vector3(90, 0, 0)))
	box(a, "paint:ochre", Vector3(0.36, 0.1, 0.44), x(Vector3(0.24, 0.96, 0)), 0.015)
	for z: float in [-0.21, 0.21]:
		box(a, "paint:ochre", Vector3(0.1, 0.34, 0.03), x(Vector3(0.36, 1.12, z)), 0.008)
	a.tube("steel", PackedVector3Array([Vector3(0.36, 1.2, 0.2), Vector3(0.36, 1.2, 0.32), Vector3(0.36, 1.48, 0.32), Vector3(0.36, 1.48, 0.48)]), 0.015, 6, 0.03)
	bar(a, "rope", Vector3(0.3, 1.3, 0), Vector3(0.0, 4.2, 0), 0.012, 4)
	bar(a, "rope", Vector3(0.0, 4.2, 0), tip + Vector3(0, 0.15, 0), 0.012, 4)
	node(a, arm, "Jib", "yard")
	var line: KitMesh.Builder = builder(233)
	bar(line, "rope", Vector3.ZERO, Vector3(0, -1, 0), 0.012, 5)
	var rope: Node3D = part(arm, "Rope", tip + Vector3(-0.15, 0, 0))
	node(line, rope, "Line", "yard")
	var hook: Node3D = part(arm, "Hook")
	var h: KitMesh.Builder = builder(234)
	h.add("paint:ochre", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0.09, 0.04, 1), Vector3(0.09, 0.18, 1), Vector3(0.02, 0.26, 0)]), 10))
	h.tube("steel", PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, -0.08, 0), Vector3(0.07, -0.13, 0), Vector3(0.06, -0.22, 0), Vector3(-0.02, -0.25, 0), Vector3(-0.08, -0.19, 0)]), 0.02, 7)
	node(h, hook, "Iron", "yard")
	set_hook(root, 0.0)
	return root


## Lowers the loader's hook by `down` m from LOADER_HOOK_Y and pays out its rope.
static func set_hook(crane: Node3D, down: float) -> void:
	var hook: Node3D = crane.get_node("Arm/Hook")
	hook.position = Vector3(-LOADER_REACH - 0.15, LOADER_HOOK_Y - down, 0)
	(crane.get_node("Arm/Rope") as Node3D).scale.y = 4.35 - (hook.position.y + 0.24)


## A water crane for engines. "Spout" turns about Y: 0 is out along -X, over a track on that side;
## PI / 2 or -PI / 2 is parked, along the track. "Spout/Stream" (hidden) falls 0.75 m from its mouth, 4.0 m up, into a tank's dome.
static func water_crane() -> Node3D:
	var root := Node3D.new()
	root.name = "WaterCrane"
	var b: KitMesh.Builder = builder(240)
	b.add("paint:blue", KitMesh.lathe(PackedVector3Array([Vector3(0.5, 0, 1), Vector3(0.5, 0.08, 1), Vector3(0.3, 0.14, 0), Vector3(0.24, 0.5, 0), Vector3(0.2, 0.55, 1), Vector3(0.18, 3.7, 0), Vector3(0.26, 3.76, 1), Vector3(0.26, 3.9, 1), Vector3(0, 3.92, 0)]), 16))
	for y: float in [1.4, 2.6]:
		b.add("paint:blue", AnvilHubs.ring(0.17, 0.27, y, y + 0.09, 16))
		for k: int in 8:
			b.add("steel", KitMesh.bolt(0.02, 0.02), x(Vector3(cos(k * TAU / 8.0) * 0.235, y + 0.09, sin(k * TAU / 8.0) * 0.235)))
	b.add("paint:red", AnvilOutskirts._ring(0.2, 0.018, 16), x(Vector3(0.42, 1.15, 0), Vector3(0, 0, 90)))
	bar(b, "steel", Vector3(0.18, 1.15, 0), Vector3(0.45, 1.15, 0), 0.025, 7)
	for k: int in 2:
		var d := Vector3(0, cos(k * PI * 0.5), sin(k * PI * 0.5)) * 0.2
		bar(b, "paint:red", Vector3(0.42, 1.15, 0) - d, Vector3(0.42, 1.15, 0) + d, 0.012, 5)
	b.add("cobble", KitMesh.bevel_cylinder(0.95, 0.14, 0.04, 14), x(Vector3(0, -0.04, 0)))
	# What it has dripped on for years has grown
	for k: int in 7:
		KitProps.bush(b, x(Vector3(cos(k * 0.9) * 0.82, 0.08, sin(k * 0.9) * 0.82)), 0.16 + 0.05 * (k % 3))
	node(b, root, "Post", "yard")
	var s: KitMesh.Builder = builder(241)
	var spout: Node3D = part(root, "Spout")
	s.tube("paint:blue", PackedVector3Array([Vector3(0, 3.86, 0), Vector3(0, 4.42, 0), Vector3(-SPOUT_REACH, 4.62, 0), Vector3(-SPOUT_REACH, 4.35, 0)]), 0.13, 12, 0.34)
	s.add("steel", AnvilHubs.ring(0.12, 0.2, 3.9, 3.98, 14))
	s.add("dark_steel", AnvilHubs.ring(0.12, 0.17, 4.33, 4.4, 14), x(Vector3(-SPOUT_REACH, 0, 0)))
	s.add("canvas", KitMesh.lathe(PackedVector3Array([Vector3(0.11, 4.0, 1), Vector3(0.12, 4.06, 0), Vector3(0.105, 4.14, 0), Vector3(0.135, 4.22, 0), Vector3(0.12, 4.3, 0), Vector3(0.145, 4.36, 0)]), 12), x(Vector3(-SPOUT_REACH, 0, 0)))
	bar(s, "steel", Vector3(0, 4.4, 0), Vector3(0.02, 5.1, 0), 0.03, 7)
	bar(s, "steel", Vector3(0.02, 5.08, 0), Vector3(-1.9, 4.66, 0), 0.014, 5)
	s.tube("dark_steel", PackedVector3Array([Vector3(-SPOUT_REACH + 0.18, 4.45, 0.0), Vector3(-SPOUT_REACH + 0.2, 3.6, 0.0), Vector3(-SPOUT_REACH + 0.19, 2.9, 0.02)]), 0.008, 4)
	s.add("steel", AnvilOutskirts._ring(0.06, 0.01, 10), x(Vector3(-SPOUT_REACH + 0.19, 2.84, 0.02), Vector3(90, 0, 0)))
	node(s, spout, "Pipe", "yard")
	var w: KitMesh.Builder = builder(242)
	w.add("falls", KitMesh.lathe(PackedVector3Array([Vector3(0.09, -0.78, 0), Vector3(0.075, -0.4, 0), Vector3(0.085, -0.1, 0), Vector3(0.1, 0.03, 0)]), 12))
	for k: int in 5:
		bar(w, "falls", Vector3(cos(k * 1.3) * 0.085, 0.0, sin(k * 1.3) * 0.085), Vector3(cos(k * 1.3 + 0.5) * 0.1, -0.76, sin(k * 1.3 + 0.5) * 0.1), 0.018, 5)
	var stream: Node3D = part(spout, "Stream", Vector3(-SPOUT_REACH, 4.0, 0))
	node(w, stream, "Water", "yard")
	stream.visible = false
	return root


## A turntable for tracks arriving at RAIL. "Deck" turns about Y; at 0 its rails lie along Z.
static func turntable(diameter: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Turntable"
	var r: float = diameter * 0.5
	var b: KitMesh.Builder = builder(250)
	b.add("cinder", KitMesh.lathe(PackedVector3Array([Vector3(r + 0.1, 0.03, 0), Vector3(0, 0.05, 0)]), 40))
	b.add("cobble", KitMesh.lathe(PackedVector3Array([Vector3(r + 1.7, -0.5, 0), Vector3(r + 1.0, 0.08, 0), Vector3(r + 0.5, 0.165, 0)]), 44))
	b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(r + 0.52, 0.16, 1), Vector3(r + 0.5, 0.172, 1), Vector3(r + 0.1, 0.172, 1), Vector3(r + 0.08, 0.16, 1), Vector3(r + 0.08, 0.0, 0)]), 44))
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(r - 0.4, 0.03, 0), Vector3(r - 0.4, 0.085, 1), Vector3(r - 0.47, 0.085, 1), Vector3(r - 0.47, 0.03, 0)]), 44))
	node(b, root, "Pit", "yard")
	var d: KitMesh.Builder = builder(251)
	var deck: Node3D = part(root, "Deck")
	var l: float = diameter - 0.06
	for s: float in [-1.0, 1.0]:
		var px: float = s * 0.755
		box(d, "paint:iron", Vector3(0.14, 0.025, l), x(Vector3(px, 0.187, 0)), 0.004)
		box(d, "rusty", Vector3(0.028, 0.08, l), x(Vector3(px, 0.24, 0)), 0.004)
		box(d, "steel", Vector3(0.07, 0.042, l), x(Vector3(px, 0.299, 0)), 0.007)
		box(d, "paint:ochre", Vector3(0.08, 0.13, l - 0.5), x(Vector3(s * 1.62, 0.11, 0)), 0.012)
		rivets(d, "paint:ochre", Vector3(s * 1.66, 0.11, -l * 0.5 + 0.5), Vector3(s * 1.66, 0.11, l * 0.5 - 0.5), Vector3(s, 0, 0), 0.4, 0.018)
		for z: float in [-r + 0.44, r - 0.44]:
			d.add("dark_steel", KitMesh.bevel_cylinder(0.075, 0.09, 0.012, 12), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(s * 1.1 + 0.045, 0.1, z)))
		KitProps.railing(d, Transform3D.IDENTITY, Vector3(s * 1.62, 0.18, -l * 0.36), Vector3(s * 1.62, 0.18, l * 0.36), 0.95, "paint:ochre", "repaired")
		# The bar he leans on to push it round
		bar(d, "wood", Vector3(s * 1.3, 0.55, s * (r - 0.1)), Vector3(s * 1.3, 0.95, s * (r + 1.3)), 0.05, 7)
		box(d, "paint:iron", Vector3(0.16, 0.42, 0.1), x(Vector3(s * 1.3, 0.36, s * (r - 0.12))), 0.015)
	var n: int = roundi(l / 0.3)
	for k: int in n:
		var z: float = -l * 0.5 + (k + 0.5) * l / n
		var half: float = minf(1.66, sqrt(maxf(0.0, r * r - (absf(z) + 0.15) * (absf(z) + 0.15))))
		plank(d, Vector3(half * 2.0, 0.05, l / n - 0.02), x(Vector3(0, 0.152, z)), "wood", 0.0)
	node(d, deck, "Bridge", "yard")
	return root


## A pipe fallen across the rails, along X. "Hook" is the ring at coupler height, on the +Z side.
static func fallen_pipe() -> Node3D:
	var root := Node3D.new()
	root.name = "FallenPipe"
	var b: KitMesh.Builder = builder(252)
	var r: float = 0.34
	var t: Transform3D = Transform3D(Basis(Vector3.UP, 0.14) * Basis(Vector3.BACK, PI * 0.5 + 0.035), Vector3(3.6, RAIL + r - 0.09, 0.5))
	b.add("oxide", KitMesh.lathe(PackedVector3Array([Vector3(r - 0.05, 0.3, 0), Vector3(r - 0.05, 0.0, 1), Vector3(r + 0.1, 0.0, 1), Vector3(r + 0.1, 0.07, 1), Vector3(r, 0.08, 0), Vector3(r, 3.5, 0), Vector3(r + 0.03, 3.52, 1), Vector3(r + 0.03, 3.7, 1), Vector3(r, 3.72, 0), Vector3(r, 7.1, 0), Vector3(r + 0.1, 7.11, 1), Vector3(r + 0.1, 7.18, 1), Vector3(r - 0.05, 7.18, 1), Vector3(r - 0.05, 6.8, 0)]), 20), t)
	b.add("paint:ink", KitMesh.lathe(PackedVector3Array([Vector3(r - 0.05, 0.3, 0), Vector3(0, 0.3, 0)]), 16), t)
	b.add("paint:ink", KitMesh.lathe(PackedVector3Array([Vector3(0, 6.8, 0), Vector3(r - 0.05, 6.8, 0)]), 16), t)
	for k: int in 10:
		var a: float = TAU * k / 10.0
		for y: float in [0.07, 7.11]:
			b.add("rusty", KitMesh.bolt(0.026, 0.03), t * Transform3D(Basis(Vector3.RIGHT, 0.0 if y < 1.0 else PI), Vector3(cos(a) * (r + 0.065), y, sin(a) * (r + 0.065))))
	# A band somebody put round it once, to drag it: a ring stands up at coupler height
	var at := Vector3(0, RAIL + r - 0.09 + 0.13, 0.0)
	b.add("steel", AnvilHubs.ring(r + 0.002, r + 0.022, -0.06, 0.06, 18), t * x(Vector3(0, 3.0, 0)))
	var c: Vector3 = t * Vector3(0, 3.0, 0)
	var eye := Vector3(0, 1.04, c.z + 0.42)
	b.tube("steel", PackedVector3Array([c + Vector3(0, 0.36, 0.0), c + Vector3(0, 0.4, 0.14), eye - Vector3(0, 0, 0.14)]), 0.026, 6)
	b.add("steel", AnvilOutskirts._ring(0.085, 0.02, 12), Transform3D(Basis(), eye - Vector3(0, 0, 0.06)))
	at.y = c.y
	for k: int in 5:
		b.add("rusty", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.2).scaled(Vector3(0.12, 0.04, 0.16)), Vector3(-2.6 + k * 1.2, 0.04, at.z - 0.7 - 0.1 * k)))
	node(b, root, "Pipe", "yard")
	part(root, "Hook", eye)
	return root


## The driver's book, lying on its back cover, 0.2 x 0.27 m; its spine is at -X.
static func book() -> Node3D:
	var root := Node3D.new()
	root.name = "Book"
	var b: KitMesh.Builder = builder(260)
	for y: float in [0.004, 0.044]:
		box(b, "leather", Vector3(0.2, 0.007, 0.27), x(Vector3(0, y, 0)), 0.002)
	b.add("leather", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.0235, 0, 1), Vector3(0.0235, 0.27, 1), Vector3(0, 0.27, 0)]), 10), x(Vector3(-0.097, 0.024, -0.135), Vector3(90, 0, 0)))
	for k: int in 4:
		box(b, "paper", Vector3(0.184 - 0.003 * (k % 2), 0.0088, 0.256 - 0.004 * (k % 3)), x(Vector3(-0.004, 0.0122 + k * 0.0088, 0), Vector3(0, 0.8 * sin(k * 2.0), 0)), 0.001)
	box(b, "canvas", Vector3(0.026, 0.003, 0.276), x(Vector3(0.052, 0.049, 0)), 0.0005)
	box(b, "paper", Vector3(0.09, 0.002, 0.055), x(Vector3(-0.026, 0.0488, -0.05)), 0.0004)
	nine(b, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(-0.026, 0.0445, -0.05)), 0.045, "paint:ink")
	# A leaf he pressed looks out between the pages
	for k: int in 3:
		b.add("leaves", KitMesh.pebble(k), Transform3D(Basis(Vector3.UP, 0.4 * k).scaled(Vector3(0.018, 0.002, 0.01)), Vector3(0.1 + 0.008 * k, 0.029, 0.05 + 0.014 * k)))
	node(b, root, "Cover", "yard", 40.0)
	return root


# --- The five gardens ------------------------------------------------------------------------

## A garden plot at the quarry, about 6 x 4.4 m, front +Z. "Before" is the pegged-out plot, "After" what
## the wagon's load made of it; "After/Light" is its lantern.
static func garden_bed(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Garden_" + kind
	var before: Node3D = part(root, "Before")
	var after: Node3D = part(root, "After")
	var b: KitMesh.Builder = builder(270)
	_plot(b, false)
	for q: Vector2 in [Vector2(-2.7, -1.9), Vector2(2.7, -1.9), Vector2(2.7, 1.9), Vector2(-2.7, 1.9)]:
		plank(b, Vector3(0.05, 0.6, 0.05), x(Vector3(q.x, 0.24, q.y), Vector3(4, 20, -5)), "wood", 0.0)
	for e: Array in [[Vector3(-2.7, 0.42, -1.9), Vector3(2.7, 0.42, -1.9)], [Vector3(2.7, 0.42, -1.9), Vector3(2.7, 0.42, 1.9)], [Vector3(-2.7, 0.42, 1.9), Vector3(-2.7, 0.42, -1.9)]]:
		KitProps.cable(b, Transform3D.IDENTITY, e[0], e[1], 0.08, 0.008)
	for k: int in 6:
		var a: float = k * 1.9
		bar(b, "bark", Vector3(-2.0 + k * 0.8, 0.05, sin(a) * 1.2), Vector3(-1.95 + k * 0.8 + cos(a) * 0.12, 0.34, sin(a) * 1.2 + 0.1), 0.012, 4)
	node(b, before, "Plot", "yard")
	var g: KitMesh.Builder = builder(271 + KINDS.find(kind))
	_plot(g, true)
	match kind:
		"soil":
			_garden_soil(g)
		"water":
			_garden_water(g)
		"saplings":
			for k: int in 6:
				var at := Vector3(-2.0 + (k % 3) * 2.0, 0.1, -1.0 + floorf(k / 3.0) * 1.9 + 0.2 * (k % 2))
				g.add("soil", KitMesh.lathe(PackedVector3Array([Vector3(0.66, -0.06, 0), Vector3(0.5, 0.07, 0), Vector3(0.2, 0.13, 0), Vector3(0, 0.1, 0)]), 11), Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.86)), at))
				sapling(g, Transform3D(Basis(Vector3.UP, k * 1.3), at), 2.3 + 0.35 * sin(k * 2.0), false)
				bar(g, "wood", at + Vector3(0.2, 0, 0), at + Vector3(0.22, 1.35, 0), 0.026, 5)
				lashing(g, at + Vector3(0.11, 0.98, 0), Vector2(0.15, 0.04), 2, 0.008)
		"glass":
			_greenhouse(g)
		"pots":
			for row: int in 3:
				plank(g, Vector3(4.8, 0.05, 0.42), x(Vector3(0, 0.32 + row * 0.36, 0.7 - row * 0.62)))
				for s: float in [-2.2, 0.0, 2.2]:
					plank(g, Vector3(0.1, 0.32 + row * 0.36, 0.34), x(Vector3(s, 0.15 + row * 0.18, 0.7 - row * 0.62)), "wood", 0.0)
				for k: int in 8:
					var at := Vector3(-2.1 + k * 0.6 + 0.12 * (row % 2), 0.345 + row * 0.36, 0.7 - row * 0.62)
					pot(g, x(at, Vector3(0, k * 50.0, 0)), 0.17 + 0.035 * ((k + row) % 3), 0.24 + 0.05 * (k % 3), "clay" if (k + row) % 3 != 0 else "clay_dark")
					_blooms(g, at + Vector3(0, 0.36, 0), 0.14, 3, (k + row) % 3)
	var lamp := Vector3(2.55, 0.0, 1.75)
	plank(g, Vector3(0.08, 1.5, 0.08), x(lamp + Vector3(0, 0.7, 0)), "sleeper", 0.008)
	g.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.09, 0, 1), Vector3(0.09, 0.03, 1), Vector3(0.0, 0.03, 0)]), 10), x(lamp + Vector3(0, 1.45, 0)))
	g.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.1, 0.2, 1), Vector3(0.04, 0.28, 0), Vector3(0, 0.31, 0)]), 10), x(lamp + Vector3(0, 1.45, 0)))
	g.add("glass", KitMesh.lathe(PackedVector3Array([Vector3(0.07, 0.03, 0), Vector3(0.08, 0.12, 0), Vector3(0.07, 0.2, 0)]), 10), x(lamp + Vector3(0, 1.45, 0)))
	node(g, after, "Garden", "yard")
	var l: KitMesh.Builder = builder(279)
	l.add("trim:#ffcf85", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.04, 0), Vector3(0.035, 0.08, 0), Vector3(0.02, 0.15, 0), Vector3(0, 0.18, 0)]), 8), x(lamp + Vector3(0, 1.45, 0)))
	var glow: Node3D = part(after, "Light")
	node(l, glow, "Flame", "yard")
	light(glow, lamp + Vector3(-0.3, 1.7, 0.2) if kind != "glass" else Vector3(0, 1.7, 0), 7.0, 1.3)
	after.visible = false
	return root


## The ground of a plot: raked, dark once it has soil, with slag stones laid round it.
static func _plot(b: KitMesh.Builder, made: bool) -> void:
	var rows: Array[PackedVector3Array] = []
	for i: int in 13:
		var row := PackedVector3Array()
		for k: int in 5:
			var rim: bool = i == 0 or i == 12 or k == 0 or k == 4
			row.append(Vector3(-2.9 + i * 0.4833, -0.12 if rim else 0.05 + 0.03 * (i % 2), -2.1 + k * 1.05))
		rows.append(row)
	b.add("soil" if made else "mud", sheet(rows, 0.02, Vector3(0, -4, 0)))
	for k: int in 34:
		var f: float = fposmod(k / 34.0 * 20.0, 20.0)
		var at := Vector3(-2.9 + f, 0, 2.1) if f < 5.8 else (Vector3(2.9, 0, 2.1 - (f - 5.8)) if f < 10.0 else (Vector3(2.9 - (f - 10.0), 0, -2.1) if f < 15.8 else Vector3(-2.9, 0, -2.1 + (f - 15.8))))
		b.add("cobble", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.7).scaled(Vector3(0.24, 0.17, 0.2) * b.rng.randf_range(0.8, 1.2)), at))


static func _blooms(b: KitMesh.Builder, at: Vector3, r: float, n: int, tone: int) -> void:
	for k: int in n:
		var a: float = k * 2.4 + at.x * 3.0
		var tip: Vector3 = at + Vector3(cos(a) * r, 0.04 * k, sin(a) * r)
		bar(b, "bark", tip - Vector3(cos(a) * r * 0.6, 0.2, sin(a) * r * 0.6), tip, 0.006, 3)
		b.add(["petal", "lilac", "white"][tone], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.05, 0.034, 0.05)), tip))


static func _garden_soil(b: KitMesh.Builder) -> void:
	for row: int in 3:
		var z: float = -1.35 + row * 1.3
		for s: float in [-1.0, 1.0]:
			plank(b, Vector3(4.6, 0.3, 0.045), x(Vector3(0, 0.2, z + s * 0.45)))
			plank(b, Vector3(0.045, 0.3, 0.9), x(Vector3(s * 2.3, 0.2, z)))
		var top: Array[PackedVector3Array] = []
		for i: int in 9:
			top.append(PackedVector3Array([Vector3(-2.27 + i * 0.5675, 0.27, z - 0.42), Vector3(-2.27 + i * 0.5675, 0.36 + 0.03 * (i % 2), z), Vector3(-2.27 + i * 0.5675, 0.27, z + 0.42)]))
		b.add("soil", sheet(top, 0.02, Vector3(0, -4, z)))
		for k: int in 8:
			var at := Vector3(-1.95 + k * 0.56, 0.34, z + 0.12 * (1.0 if k % 2 == 0 else -1.0))
			if row == 0:
				# Beans up their poles
				bar(b, "wood", at, at + Vector3(0.02, 1.5, 0.0), 0.014, 5)
				for q: int in 3:
					KitProps.bush(b, x(at + Vector3(0, 0.1 + q * 0.42, 0)), 0.2 - q * 0.03)
			else:
				KitProps.bush(b, x(at), 0.26 if row == 1 else 0.2)
				if row == 2:
					_blooms(b, at + Vector3(0, 0.22, 0), 0.08, 2, 0)


static func _garden_water(b: KitMesh.Builder) -> void:
	var t: Transform3D = Transform3D(Basis.from_scale(Vector3(1.25, 1.0, 0.86)), Vector3(-0.3, 0, 0.1))
	b.add("cobble", KitMesh.lathe(PackedVector3Array([Vector3(1.95, 0.0, 0), Vector3(1.9, 0.42, 1), Vector3(1.84, 0.47, 1), Vector3(1.62, 0.47, 1), Vector3(1.56, 0.42, 1), Vector3(1.5, 0.1, 0)]), 26), t)
	b.add("water", KitMesh.lathe(PackedVector3Array([Vector3(1.57, 0.36, 0), Vector3(0, 0.36, 0)]), 26), t)
	b.add("soil", KitMesh.lathe(PackedVector3Array([Vector3(1.55, 0.14, 0), Vector3(0, 0.1, 0)]), 18), t)
	for k: int in 14:
		var a: float = 2.3 + k * 0.13
		var at: Vector3 = t * Vector3(cos(a) * (1.3 + 0.12 * (k % 2)), 0.2, sin(a) * (1.3 + 0.12 * (k % 2)))
		var tip: Vector3 = at + Vector3(0.05 * sin(k * 2.0), 0.95 + 0.25 * sin(k * 3.1), 0.05)
		bar(b, "leaves", at, tip, 0.014, 4)
		if k % 3 == 0:
			bar(b, "leather", tip - Vector3(0, 0.02, 0), tip + Vector3(0, 0.17, 0), 0.026, 6)
	for k: int in 6:
		b.add("leaves", KitMesh.lathe(PackedVector3Array([Vector3(1, 0, 0.6), Vector3(0, 0.05, 0.6)]), 9, 325.0), Transform3D(Basis(Vector3.UP, k * 1.4).scaled(Vector3(0.17, 0.2, 0.17)), t * Vector3(cos(k * 1.1) * 0.85, 0.366, sin(k * 1.1) * 0.8)))
	# A standpipe feeds it over a tin gutter
	bar(b, "paint:blue", Vector3(1.9, 0, -1.5), Vector3(1.9, 1.3, -1.5), 0.05, 8)
	b.tube("paint:blue", PackedVector3Array([Vector3(1.9, 1.25, -1.5), Vector3(1.9, 1.42, -1.5), Vector3(1.4, 1.4, -1.15), Vector3(1.4, 1.2, -1.15)]), 0.04, 8, 0.12)
	bar(b, "falls", Vector3(1.4, 1.2, -1.15), Vector3(1.36, 0.37, -1.02), 0.022, 6)
	for k: int in 8:
		var a: float = k * TAU / 8.0 + 0.3
		KitProps.bush(b, x(t * Vector3(cos(a) * 2.12, 0.05, sin(a) * 2.08)), 0.24 + 0.06 * (k % 3))


static func _greenhouse(b: KitMesh.Builder) -> void:
	var hw: float = 2.1
	var hd: float = 1.25
	var h: float = 1.75
	var rise: float = 0.85
	box(b, "brick", Vector3(hw * 2.0 + 0.16, 0.5, 0.16), x(Vector3(0, 0.15, -hd)), 0.015)
	for s: float in [-1.0, 1.0]:
		box(b, "brick", Vector3(0.16, 0.5, hd * 2.0), x(Vector3(s * hw, 0.15, 0)), 0.015)
		box(b, "brick", Vector3(1.5, 0.5, 0.16), x(Vector3(s * (hw - 0.67), 0.15, hd)), 0.015)
	for k: int in 7:
		var px: float = -hw + k * hw / 3.0
		for s: float in [-1.0, 1.0]:
			plank(b, Vector3(0.055, h - 0.4, 0.055), x(Vector3(px, 0.4 + (h - 0.4) * 0.5, s * hd)), "wood", 0.0)
			bar(b, "wood", Vector3(px, h, s * hd), Vector3(px, h + rise, 0), 0.03, 4)
	for s: float in [-1.0, 1.0]:
		plank(b, Vector3(hw * 2.0 + 0.1, 0.07, 0.07), x(Vector3(0, h, s * hd)), "wood", 0.0)
		plank(b, Vector3(0.07, 0.07, hd * 2.0), x(Vector3(s * hw, h, 0)), "wood", 0.0)
		plank(b, Vector3(0.055, h + rise - 0.4, 0.055), x(Vector3(s * hw, (h + rise + 0.4) * 0.5, 0)), "wood", 0.0)
		var tilt: float = rad_to_deg(atan2(rise, hd))
		for k: int in 6:
			var px: float = -hw + (k + 0.5) * hw / 3.0
			box(b, "pane", Vector3(hw / 3.0 - 0.05, 0.012, sqrt(hd * hd + rise * rise)), x(Vector3(px, h + rise * 0.5 + 0.02, s * hd * 0.5), Vector3(s * tilt, 0, 0)), 0.002)
			if s < 0.0 or k not in [2, 3]:
				box(b, "pane", Vector3(hw / 3.0 - 0.05, h - 0.44, 0.012), x(Vector3(px, 0.4 + (h - 0.4) * 0.5, s * hd)), 0.002)
		box(b, "pane", Vector3(0.012, h - 0.44, hd * 2.0 - 0.1), x(Vector3(s * hw, 0.4 + (h - 0.4) * 0.5, 0)), 0.002)
	plank(b, Vector3(hw * 2.0 + 0.2, 0.07, 0.1), x(Vector3(0, h + rise + 0.02, 0)), "wood", 0.0)
	for s: float in [-1.0, 1.0]:
		plank(b, Vector3(3.8, 0.04, 0.5) if s < 0.0 else Vector3(1.3, 0.04, 0.5), x(Vector3(0.0 if s < 0.0 else -1.35, 0.72, s * 0.9)), "wood", 0.0)
	for k: int in 8:
		pot(b, x(Vector3(-1.75 + k * 0.5, 0.74, -0.9), Vector3(0, k * 60.0, 0)), 0.14, 0.25 + 0.05 * (k % 3), "clay" if k % 3 != 1 else "clay_dark")
		if k % 2 == 0:
			_blooms(b, Vector3(-1.75 + k * 0.5, 1.1, -0.9), 0.12, 3, k % 3)
	for k: int in 3:
		pot(b, x(Vector3(-1.75 + k * 0.42, 0.74, 0.9)), 0.13, 0.22)
	pot(b, x(Vector3(1.4, 0.06, 0.5)), 0.3, 0.55)
	pot(b, x(Vector3(-0.85, 0.06, 1.75)), 0.24, 0.32)
