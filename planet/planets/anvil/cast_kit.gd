extends RefCounted
## What the models of the casting yard are built with (cast_props.gd, cast_ring_props.gd): the paints, the
## yard's own materials ("cast:wood", "cast:brick", "cast:copper" ..), timber, bars and raised letters on the
## art kit's builder (art/kit/kit_mesh.gd), and hot metal that is turned up and down by one number.

const IRON := "paint:#4a4744"
const IRON_DARK := "paint:#33312f"
const OCHRE := "paint:#8e6f3a"         # the crane, long out in the sun
const GREEN := "paint:#41574a"         # machine green: blower, cab, gauge
const RED := "paint:#70382a"
const GREY := "paint:#7f868a"          # the mast
const CREAM := "paint:#cfc4a8"

const METALS: Array[String] = ["copper", "glass", "tin", "bronze", "cold", "steel"]   # as cast_sign.gdshader counts
const RING_KIND: Dictionary = {"copper": 1, "bronze": 3, "cold": 4, "steel": 5, "tin": 6, "rust": 7}
## What each metal looks like in a mould once it has set.
const SET_COL: Dictionary = {"copper": Color("#a5583a"), "glass": Color("#4f8a84"), "tin": Color("#a3a5a4"),
	"bronze": Color("#8a6a3a"), "cold": Color("#8495a6"), "steel": Color("#6e7a86")}
## What each ring gives back of the lamp's light: near white, so five of them make white.
const LIGHT_COL: Dictionary = {"copper": Color(1.0, 0.62, 0.42), "glass": Color(0.5, 0.92, 0.82), "tin": Color(0.9, 0.92, 0.92),
	"bronze": Color(1.0, 0.8, 0.46), "cold": Color(0.6, 0.8, 1.0), "steel": Color(0.86, 0.9, 1.0)}

const MELT: Shader = preload("res://planet/planets/anvil/cast_melt.gdshader")
const BRICK: Shader = preload("res://planet/planets/anvil/cast_brick.gdshader")
const WOOD: Shader = preload("res://planet/planets/anvil/cast_wood.gdshader")
const SIGN: Shader = preload("res://planet/planets/anvil/cast_sign.gdshader")
const RING: Shader = preload("res://planet/planets/anvil/cast_ring.gdshader")
const GLASS: Shader = preload("res://planet/planets/anvil/cast_glass.gdshader")
const GLOW: Shader = preload("res://planet/planets/anvil/job_glow.gdshader")
const FONT: Font = preload("res://ui/fonts/barlow/Barlow-Bold.ttf")

static var _mats: Dictionary = {}


static func at(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot_deg)


static func builder(seed_v: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_v, {}, "repaired")


## The builder's parts as one mesh `nm` under `root`.
static func commit(b: KitMesh.Builder, nm: String, root: Node3D) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b)
	mi.name = nm
	dress(mi)
	root.add_child(mi)
	return mi


## The yard's own materials on the surfaces that ask for them, and the kit's paint and steel over a plain
## scratched plate: the kit's own tread plate shows through every worn edge as brown and green spots.
static func dress(mi: MeshInstance3D) -> void:
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	for i: int in mesh.get_surface_count():
		var key: String = mesh.surface_get_name(i)
		if key.begins_with("cast:") or key in ["trim", "paint", "steel", "dark_steel"]:
			mi.set_surface_override_material(i, material(key))


static func override(mi: MeshInstance3D, key: String, m: Material) -> void:
	for i: int in mi.mesh.get_surface_count():
		if (mi.mesh as ArrayMesh).surface_get_name(i) == key:
			mi.set_surface_override_material(i, m)


static func shader_mat(shader: Shader, values: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


static func material(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	var what: String = key.trim_prefix("cast:")
	match what:
		"trim":
			m = shader_mat(GLOW)
		"paint":
			m = _plate({"paint_from_vertex": true, "paint_amount": 1.0, "rust": 0.42, "edge_wear": 0.46, "patch_wear": 0.12})
		"steel":
			m = _plate({"paint_amount": 0.0, "base_tint": Color(1.12, 1.12, 1.14), "base_metallic": 0.55, "rust": 0.2})
		"dark_steel":
			m = _plate({"paint_amount": 0.0, "base_tint": Color(0.62, 0.6, 0.59), "base_metallic": 0.4, "rust": 0.34})
		"tread":
			m = _plate({"paint_amount": 0.0, "base_tint": Color(0.72, 0.69, 0.67), "base_metallic": 0.45, "rust": 0.3,
				"base_nrm": AssetLib.tex("metal_plate", "nor_gl"), "base_normal_strength": 1.3})
		"wood":
			m = shader_mat(WOOD)
		"brick":
			m = brick(0.6, 1.2, 4.5)
		"brick_stack":
			m = brick(0.9, 6.0, 14.0)
		"sign":
			m = shader_mat(SIGN)
		"sand":
			m = _sand()
		"coke":
			m = _coke()
		_:
			m = metal(what, 0.0)
	_mats[key] = m
	return m


## Brickwork, sooted from `from` to `to` metres above the model's foot.
static func brick(soot: float, from: float, to: float) -> ShaderMaterial:
	return shader_mat(BRICK, {"brick_alb": AssetLib.tex("red_brick", "diff"), "brick_arm": AssetLib.tex("red_brick", "arm"),
		"soot": soot, "soot_from": from, "soot_to": to})


## One of the six metals, its own copy: each ring is lit and hot by itself. ring_r 0 = scrap.
static func metal(what: String, ring_r: float) -> ShaderMaterial:
	var m: ShaderMaterial = shader_mat(GLASS if what == "glass" else RING, {"ring_r": ring_r, "light_col": LIGHT_COL.get(what, Color.WHITE)})
	if what != "glass":
		m.set_shader_parameter("kind", int(RING_KIND.get(what, 5)))
	return m


static func melt(what: String, values: Dictionary = {}) -> ShaderMaterial:
	var m: ShaderMaterial = shader_mat(MELT)
	tone_melt(m, what)
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


static func tone_melt(m: ShaderMaterial, what: String) -> void:
	m.set_shader_parameter("cold_col", SET_COL.get(what, SET_COL["steel"]))
	m.set_shader_parameter("cold_metal", 0.0 if what == "glass" else 0.6)
	m.set_shader_parameter("tint", Vector3(1.0, 1.12, 1.1) if what == "glass" else Vector3.ONE)


static func _plate(values: Dictionary) -> ShaderMaterial:
	var m: ShaderMaterial = shader_mat(KitMat.SHADER, {"base_alb": AssetLib.tex("concrete_floor_worn_001", "diff"), "base_nrm": AssetLib.tex("concrete_floor_worn_001", "nor_gl"),
		"base_arm": AssetLib.tex("metal_plate", "arm"), "rust_alb": AssetLib.tex("rusty_metal_03", "diff"), "rust_arm": AssetLib.tex("rusty_metal_02", "arm"),
		"fade": 0.3, "grime": 0.55, "dust": 0.3, "streaks": 0.5})
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


static func _sand() -> ShaderMaterial:
	return _ground("damp_sand", Color(0.5, 0.42, 0.36), 0.9)


static func _coke() -> ShaderMaterial:
	return _ground("rubble", Color(0.2, 0.19, 0.19), 1.4)


static func _ground(tex: String, tint: Color, bumps: float) -> ShaderMaterial:
	return shader_mat(KitMat.SHADER, {"base_alb": AssetLib.tex(tex, "diff"), "base_nrm": AssetLib.tex(tex, "nor_gl"),
		"base_arm": AssetLib.tex(tex, "arm"), "rust_alb": AssetLib.tex("rusty_metal_02", "diff"), "rust_arm": AssetLib.tex("rusty_metal_02", "arm"),
		"paint_amount": 0.0, "base_metallic": 0.0, "rust": 0.0, "grime": 0.0, "dust": 0.0, "streaks": 0.0,
		"base_tint": tint, "base_normal_strength": bumps, "tex_scale": 0.9})


# --- Parts -----------------------------------------------------------------------------------------------

## The art kit's bevelled box at a third of its triangles (44): flat faces, one chamfer whose light runs
## round the corner. A yard of girders and planks is made of little else.
static func chamfered(size: Vector3, bevel: float) -> Array:
	return KitMesh._prim("chamfered:%.3f,%.3f,%.3f:%.3f" % [size.x, size.y, size.z, bevel], func() -> Array: return _chamfered(size, bevel))


static func _chamfered(size: Vector3, bevel: float) -> Array:
	var h: Vector3 = size * 0.5
	var c: float = clampf(bevel, 0.0005, minf(h.x, minf(h.y, h.z)) * 0.9)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	# Each corner three times (once on each face), for the faces and again for the worn chamfers.
	for worn: int in 2:
		for corner: int in 8:
			var s := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
			for axis: int in 3:
				var p: Vector3 = s * (h - Vector3(c, c, c))
				p[axis] = s[axis] * h[axis]
				var out := Vector3.ZERO
				out[axis] = s[axis]
				v.append(p)
				n.append(out)
				col.append(Color(worn, lerpf(0.5, 1.0, clampf((p.y + h.y) / minf(size.y, 1.2), 0.0, 1.0)), 0.5, 1.0))
				uv.append(Vector2(p.x if axis != 0 else p.z, p.y if axis != 1 else p.z))
	var tri := func(a: int, b: int, d: int) -> void:
		KitMesh._emit_tri(idx, a, b, d, v[a], v[b], v[d], n[a] + n[b] + n[d])
	for axis: int in 3:
		var u: int = 1 << ((axis + 1) % 3)
		var w: int = 1 << ((axis + 2) % 3)
		for side: int in 2:   # the face
			var o: int = side << axis
			tri.call(o * 3 + axis, (o | u) * 3 + axis, (o | u | w) * 3 + axis)
			tri.call(o * 3 + axis, (o | u | w) * 3 + axis, (o | w) * 3 + axis)
		for e: int in 4:      # the four edges along this axis
			var o: int = (u if e & 1 else 0) | (w if e & 2 else 0)
			var a: int = 24 + o * 3
			var b: int = 24 + (o | (1 << axis)) * 3
			tri.call(a + (axis + 1) % 3, b + (axis + 1) % 3, b + (axis + 2) % 3)
			tri.call(a + (axis + 1) % 3, b + (axis + 2) % 3, a + (axis + 2) % 3)
	for corner: int in 8:
		tri.call(24 + corner * 3, 25 + corner * 3, 26 + corner * 3)
	return [v, n, col, uv, idx]


static func box(b: KitMesh.Builder, key: String, size: Vector3, t: Transform3D = Transform3D.IDENTITY, bevel: float = -1.0) -> void:
	b.add(key, chamfered(size, bevel if bevel >= 0.0 else KitMesh.auto_bevel(size)), t)


## The art kit's lathe, but worn only where there is an edge: a band broader than 5 cm between two sharp
## rims keeps its paint, or the bare plate would show all over it.
static func lathe(profile: PackedVector3Array, sides: int = 16, arc_deg: float = 360.0) -> Array:
	return KitMesh._prim("cast_lathe:%d:%.1f:%s" % [sides, arc_deg, str(profile).hash()], func() -> Array:
		var a: Array = KitMesh.lathe(profile, sides, arc_deg).duplicate(true)
		var col: PackedColorArray = a[KitMesh.ARR_C]
		var row: int = (sides + 1) * 2
		var at_: int = 0
		for s: int in profile.size() - 1:
			if absf(profile[s].x) < 0.00001 and absf(profile[s + 1].x) < 0.00001:
				continue   # the lathe leaves these out
			var wide: float = Vector2(profile[s].x, profile[s].y).distance_to(Vector2(profile[s + 1].x, profile[s + 1].y))
			if wide > 0.05:
				for i: int in row:
					col[at_ + i].r *= 0.4
			at_ += row
		a[KitMesh.ARR_C] = col
		return a)


## A timber: the grain follows its longest side (cast_wood.gdshader reads that from the part's seed).
static func board(b: KitMesh.Builder, size: Vector3, t: Transform3D) -> void:
	var along: Vector3 = t.basis.x if size.x >= size.y and size.x >= size.z else (t.basis.y if size.y >= size.z else t.basis.z)
	b.add("cast:wood", chamfered(size, minf(0.014, minf(size.x, minf(size.y, size.z)) * 0.3)), t,
		(float(along.abs().max_axis_index()) + 0.02 + b.rng.randf() * 0.96) / 3.0)


## A flat or square bar from a to c, w wide and h deep.
static func bar(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, w: float, h: float) -> void:
	var l: float = a.distance_to(c)
	box(b, key, Vector3(w, l, h), KitMesh.look_y(a, c - a) * at(Vector3(0, l * 0.5, 0)), minf(w, h) * 0.12)


## An angle iron from a to c: two thin leaves.
static func angle_iron(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, w: float) -> void:
	var l: float = a.distance_to(c)
	var t: Transform3D = KitMesh.look_y(a, c - a)
	box(b, key, Vector3(w, l, 0.022), t * at(Vector3(0, l * 0.5, w * 0.5)), 0.005)
	box(b, key, Vector3(0.022, l, w), t * at(Vector3(w * 0.5, l * 0.5, 0)), 0.005)


static func rivet(b: KitMesh.Builder, pos: Vector3, out: Vector3, r: float = 0.022) -> void:
	b.add("dark_steel", lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r * 0.72, r * 0.7, 1), Vector3(0, r * 0.95, 1)]), 6), KitMesh.look_y(pos, out), -1.0, 0.0)


## n rivets round a drum of radius r at height y; from/to in radians, from +X towards +Z.
static func rivets_round(b: KitMesh.Builder, t: Transform3D, r: float, y: float, n: int, from: float = 0.0, to: float = TAU) -> void:
	for k: int in n:
		var a: float = lerpf(from, to, (float(k) + 0.5) / n)
		var out := Vector3(cos(a), 0, sin(a))
		rivet(b, t * (out * r + Vector3(0, y, 0)), t.basis * out)


## A handwheel lying in the XY plane, its hub at t.
static func handwheel(b: KitMesh.Builder, key: String, t: Transform3D, r: float, spokes: int = 5) -> void:
	var rim := PackedVector3Array()
	for k: int in 25:
		var a: float = TAU * k / 24.0
		rim.append(t * Vector3(cos(a) * r, sin(a) * r, 0))
	b.tube(key, rim, r * 0.085, 7)
	for k: int in spokes:
		var a: float = TAU * k / spokes
		b.rod(key, t * Vector3.ZERO, t * Vector3(cos(a) * r, sin(a) * r, 0), r * 0.05, 6)
	b.cyl("steel", r * 0.18, r * 0.3, t * at(Vector3(0, 0, -r * 0.15), Vector3(90, 0, 0)), 0.01, 10)


## Raised letters in the XY plane, centred on t; `round_r` wraps them round an upright drum of that radius
## (t then is the drum's middle, the words face +Z).
static func letters(b: KitMesh.Builder, key: String, words: String, high: float, deep: float, t: Transform3D, round_r: float = 0.0) -> void:
	var glyphs := TextMesh.new()
	glyphs.font = FONT
	glyphs.font_size = 32
	glyphs.pixel_size = high / 23.0
	glyphs.curve_step = 3.0
	glyphs.depth = deep
	glyphs.text = words
	var a: Array = glyphs.get_mesh_arrays()
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	if v.is_empty():
		return
	var mid: Vector3 = glyphs.get_aabb().get_center()
	var col := PackedColorArray()
	for i: int in v.size():
		var p: Vector3 = v[i] - Vector3(mid.x, mid.y, 0)
		if round_r > 0.0:
			var turn := Basis(Vector3.UP, p.x / round_r)
			n[i] = turn * n[i]
			p = turn * Vector3(0, p.y, round_r + p.z)
		v[i] = p
		col.append(Color(0.3 if key.begins_with("paint") else 1.0, 1, 0.5, 1))
	b.add(key, [v, n, col, a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_INDEX]], t, 0.5, 0.0)


## A loose heap: size = its radii and height.
static func heap(b: KitMesh.Builder, key: String, o: Vector3, size: Vector3, seed_v: int) -> void:
	var line := PackedVector3Array([Vector3(1.0, 0, 0), Vector3(0.95, 0.07, 0), Vector3(0.84, 0.2, 0), Vector3(0.7, 0.38, 0), Vector3(0.54, 0.58, 0), Vector3(0.38, 0.76, 0), Vector3(0.22, 0.91, 0), Vector3(0.09, 0.98, 0), Vector3(0, 1.0, 0)])
	var a: Array = lathe(line, 26).duplicate(true)
	var v: PackedVector3Array = a[KitMesh.ARR_V]
	var n: PackedVector3Array = a[KitMesh.ARR_N]
	for i: int in v.size():
		var ang: float = atan2(v[i].z, v[i].x)
		var dent: float = sin(ang * 5.0 + v[i].y * 9.0 + seed_v) * sin(v[i].y * 13.0 + ang * 2.0)
		var k: float = 1.0 + 0.1 * sin(ang * 3.0 + seed_v) + 0.06 * sin(ang * 7.0 + v[i].y * 5.0) + 0.035 * dent
		v[i] = Vector3(v[i].x * k, v[i].y * (1.0 + 0.1 * sin(ang * 2.0 + seed_v)) + 0.03 * dent * (1.0 - v[i].y), v[i].z * k)
		n[i] = (n[i] + Vector3(sin(ang * 5.0 + v[i].y * 9.0), 0, cos(ang * 4.0 - v[i].y * 11.0)) * 0.22).normalized()
	a[KitMesh.ARR_V] = v
	a[KitMesh.ARR_N] = n
	b.add(key, a, Transform3D(Basis.from_scale(size), o), 0.5, 0.0)
	var lumps: int = int(size.x * 34.0) if key == "cast:coke" else int(size.x * 9.0)
	for i: int in lumps:
		var ang: float = i * 2.4
		var out: float = sqrt((i + 0.5) / lumps) * 1.02
		var up: float = clampf(1.12 - 1.17 * out, 0.0, 0.99)
		var s: float = (0.05 + 0.06 * b.rng.randf()) * (1.3 if key == "cast:coke" else 0.7)
		b.add(key, KitMesh.pebble(i % 4), Transform3D(Basis(Vector3.UP, i * 1.3) * Basis(Vector3.RIGHT, i * 0.7), o + Vector3(cos(ang) * out * size.x, up * size.y - s * 0.3, sin(ang) * out * size.z)) * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), b.rng.randf(), 0.3)


static func node(nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	return n


static func marker(nm: String, pos: Vector3, root: Node3D, turn: Basis = Basis.IDENTITY) -> Marker3D:
	var m := Marker3D.new()
	m.name = nm
	m.transform = Transform3D(turn, pos)
	root.add_child(m)
	return m


static func frame(nm: String, pos: Vector3, root: Node3D) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	root.add_child(n)
	return n


## A lamp without shadows that is not seen from afar.
static func light(nm: String, pos: Vector3, color: Color, energy: float, reach: float, root: Node3D) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = nm
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 80.0
	l.distance_fade_length = 30.0
	root.add_child(l)
	return l


# --- Heat ------------------------------------------------------------------------------------------------

## `mi` belongs to what set_heat(root) turns up. The mesh is kept and not its material: a machine may give
## it a copy of its own (cast_furnace.gd tell()).
static func hot(root: Node3D, mi: MeshInstance3D) -> void:
	var all: Array = root.get_meta("hot", [])
	all.append(mi)
	root.set_meta("hot", all)


static func _hot_mats(root: Node3D) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for mi: MeshInstance3D in root.get_meta("hot", []):
		if mi.material_override is ShaderMaterial:
			out.append(mi.material_override)
			continue
		for i: int in mi.mesh.get_surface_count():
			var m: ShaderMaterial = mi.get_surface_override_material(i) as ShaderMaterial
			if m != null and m.shader in [MELT, RING, GLASS, BRICK]:
				out.append(m)
	return out


static func set_heat(root: Node3D, k: float) -> void:
	for m: ShaderMaterial in _hot_mats(root):
		m.set_shader_parameter("heat", clampf(k, 0.0, 1.2))
	var lamp: OmniLight3D = root.get_node_or_null("HotLight")
	if lamp != null:
		lamp.light_energy = float(lamp.get_meta("full")) * clampf(k, 0.0, 1.2)


static func set_metal(root: Node3D, what: String) -> void:
	for m: ShaderMaterial in _hot_mats(root):
		if m.shader == MELT and not m.has_meta("own_look"):
			tone_melt(m, what)


static func hot_light(root: Node3D, pos: Vector3, energy: float, reach: float) -> void:
	light("HotLight", pos, Color(1.0, 0.45, 0.16), 0.0, reach, root).set_meta("full", energy)
