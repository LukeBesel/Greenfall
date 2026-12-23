extends RefCounted
## What belongs to the lost ferry (lost_run.gd): the harbour master's desk, the three lookouts, the
## sea marks their bearings are taken on, the sounding gear and the ferry's bell. y = 0 is what a
## thing stands on (the ground, a deck or the sea), +Z its front.

const TIMBER := "paint:#8f6a47"
const TIMBER_DARK := "paint:#664a33"
const ROPE := "paint:#a08a60"
const CANVAS := "paint:#9c7f52"
const BLUE := "paint:#2f5f86"
const RED := "paint:#c8402f"
const CREAM := "paint:#f1e8d2"
const YELLOW := "paint:#f2b233"
const GREEN := "paint:#2f7d6b"
const TAR := "paint:#2c3a44"
const CORK := "paint:#c39a68"
const LEATHER := "paint:#4a2f22"
const FERRY_GREEN := "paint:#24513f"

const NEAR_M: float = 420.0
const MARK_M: float = 700.0
## The spyglass's eye point, in the lookout's own space.
const EYE := Vector3(0, 1.9, 0.26)
const DECK_M: float = 0.5
## Where the sounding line leaves the davit's block, in the space of mail_props.boat().
const DAVIT_HEAD := Vector3(-1.98, 2.12, -3.18)
## From the bell's lip to the pin it swings on.
const BELL_M: float = 0.55
const SHALLOW := Color("#1f4a7a")
const MIDWAY := Color("#2f8f86")
const DEEP := Color("#f2b233")

static var _made: Dictionary = {}


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = NEAR_M) -> MeshInstance3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	for i: int in mesh.mesh.get_surface_count():
		var own: Material = _material((mesh.mesh as ArrayMesh).surface_get_name(i))
		if own != null:
			mesh.set_surface_override_material(i, own)
	root.add_child(mesh)
	return mesh


## What the kit does not have: paint on wood, brass, brass from the sea floor, written paper, glass.
static func _material(key: String) -> Material:
	if _made.has(key):
		return _made[key]
	var out: Material = null
	match key:
		"paint":
			# The kit's paints lie on tread plate. These things are made of boards: no plate in the
			# paint, and bare wood where it has rubbed off.
			var m := KitMat.paint_vc("restored").duplicate() as ShaderMaterial
			m.set_shader_parameter("paint_normal_strength", 0.015)
			m.set_shader_parameter("base_normal_strength", 0.04)
			m.set_shader_parameter("base_metallic", 0.0)
			m.set_shader_parameter("base_tint", Color(0.95, 0.72, 0.5))
			m.set_shader_parameter("rust", 0.0)
			m.set_shader_parameter("paint_roughness", 0.62)
			m.set_shader_parameter("clearcoat_amt", 0.12)
			out = m
		"brass", "brass_old":
			var old: bool = key == "brass_old"
			var m := StandardMaterial3D.new()
			m.albedo_color = Color.WHITE if old else Color("#d9a850")
			m.metallic = 0.25 if old else 0.72
			m.roughness = 0.7 if old else 0.3
			if old:
				m.albedo_texture = _patina()
				m.uv1_triplanar = true
				m.uv1_scale = Vector3.ONE * 2.2
			out = m
		"lens":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("#14232c")
			m.roughness = 0.06
			m.metallic_specular = 0.8
			out = m
		"page":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color("#e6d7b2")
			m.albedo_texture = _writing()
			m.roughness = 0.95
			m.metallic_specular = 0.15
			out = m
		"pane":
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.8, 0.92, 0.95, 0.16)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.08
			m.metallic_specular = 0.7
			out = m
	_made[key] = out
	return out


## Bronze after years under water: brown metal, verdigris in fine clouds over it.
static func _patina() -> ImageTexture:
	const SIZE: int = 128
	var noise := FastNoiseLite.new()
	noise.seed = 5401
	noise.frequency = 0.035
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.62
	var img: Image = noise.get_seamless_image(SIZE, SIZE)
	img.convert(Image.FORMAT_RGB8)
	var metal := Color("#57422c")
	var green := Color("#4c7f6e")
	var chalk := Color("#86ab98")
	for y: int in SIZE:
		for x: int in SIZE:
			var f: float = img.get_pixel(x, y).r
			var c: Color = metal.lerp(green, smoothstep(0.36, 0.56, f))
			img.set_pixel(x, y, c.lerp(chalk, smoothstep(0.62, 0.86, f) * 0.7))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A page of the log: ruled lines, a date and a hand that was in no hurry. Grey only, the paper's
## colour comes from the material.
static func _writing() -> ImageTexture:
	const W: int = 256
	const H: int = 340
	var img := Image.create(W, H, false, Image.FORMAT_L8)
	img.fill(Color(0.98, 0.98, 0.98))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5400
	for line: int in 13:
		img.fill_rect(Rect2i(14, 44 + line * 22, W - 28, 1), Color(0.8, 0.8, 0.8))
	img.fill_rect(Rect2i(52, 12, 1, H - 24), Color(0.74, 0.74, 0.74))
	for line: int in 12:
		var x: float = 20.0
		var stop: float = rng.randf_range(150.0, 236.0)
		while x < stop:
			var word: float = rng.randf_range(14.0, 40.0) if x > 50.0 else 22.0
			var phase: float = rng.randf() * TAU
			var tall: float = 1.0
			for step: int in int(word * 3.0):
				if step % 14 == 0:
					tall = 2.3 if rng.randf() < 0.28 else rng.randf_range(0.7, 1.1)
				var y: float = 39.0 + line * 22 - absf(sin(phase + step * 0.23)) * 4.6 * tall
				img.fill_rect(Rect2i(int(x + step / 3.0 + sin(phase + step * 0.46) * 1.3), int(y), 1, 2), Color(0.22, 0.22, 0.22))
			x += word + 7.0
			if x > 40.0 and x < 58.0:
				x = 58.0
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A length of `line` (points in XY) along Z, `thick` deep: a page, a pennant, a strip of canvas.
## U runs along the line from left to right, V along +Z.
static func _strip(line: PackedVector2Array, wide: float, thick: float) -> Array:
	var out: Array = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array()]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var last: int = line.size() - 1
	for side: float in [1.0, -1.0]:
		var base: int = v.size()
		for i: int in line.size():
			var along: Vector2 = (line[mini(i + 1, last)] - line[maxi(i - 1, 0)]).normalized()
			var up := Vector3(-along.y, along.x, 0) * side
			for z: float in [-0.5, 0.5]:
				v.append(Vector3(line[i].x, line[i].y, z * wide) + up * thick * 0.5)
				n.append(up)
				c.append(Color(0, 1, 0.5))
				uv.append(Vector2(float(i) / last, z + 0.5))
		for i: int in last:
			var a: int = base + i * 2
			KitMesh._emit_tri(idx, a, a + 1, a + 2, v[a], v[a + 1], v[a + 2], n[a])
			KitMesh._emit_tri(idx, a + 1, a + 3, a + 2, v[a + 1], v[a + 3], v[a + 2], n[a])
	out[0] = v
	out[1] = n
	out[2] = c
	out[3] = uv
	out[4] = idx
	return out


## An open book lying at `at`, its lines running along +X, the reader at +Z.
static func _book(b: KitMesh.Builder, at: Transform3D, size: float = 1.0) -> void:
	b.box(FERRY_GREEN, Vector3(0.56, 0.016, 0.38) * size, at * KitMesh.xf(Vector3(0, 0.008 * size, 0)), 0.004)
	b.box("paint:#d8c9a4", Vector3(0.5, 0.022, 0.345) * size, at * KitMesh.xf(Vector3(0, 0.026 * size, 0)), 0.004)
	for s: float in [-1.0, 1.0]:
		var line := PackedVector2Array()
		for k: int in 8:
			var f: float = k / 7.0
			var u: float = f if s > 0.0 else 1.0 - f
			line.append(Vector2(s * 0.262 * u, 0.036 + 0.034 * sin(PI * pow(u, 0.45)) * (1.0 - 0.45 * u)) * size)
		b.add("page", _strip(line, 0.35 * size, 0.003), at)
	b.box(RED, Vector3(0.012, 0.003, 0.2) * size, at * KitMesh.xf(Vector3(0.03, 0.058, 0.13) * size, Vector3(6, 4, 0)), 0.001)


## A drawn-out brass spyglass: the eyepiece at the origin, looking along +Z. About 0.8 m at size 1.
static func _spyglass(b: KitMesh.Builder, at: Transform3D, size: float = 1.0) -> void:
	var t: Transform3D = at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3.ONE * size), Vector3.ZERO)
	var eye := PackedVector3Array([Vector3(0.018, 0.012, 0), Vector3(0.03, 0, 0), Vector3(0.042, 0.004, 0), Vector3(0.044, 0.014, 0), Vector3(0.034, 0.03, 0), Vector3(0.032, 0.05, 0), Vector3(0.032, 0.24, 0)])
	var mid := PackedVector3Array([Vector3(0.032, 0.21, 0), Vector3(0.047, 0.21, 0), Vector3(0.05, 0.217, 0), Vector3(0.05, 0.236, 0), Vector3(0.041, 0.245, 0), Vector3(0.041, 0.42, 0)])
	var front := PackedVector3Array([Vector3(0.041, 0.4, 0), Vector3(0.058, 0.4, 0), Vector3(0.062, 0.408, 0), Vector3(0.062, 0.432, 0), Vector3(0.054, 0.442, 0),
		Vector3(0.054, 0.73, 0), Vector3(0.063, 0.742, 0), Vector3(0.066, 0.79, 0), Vector3(0.063, 0.805, 0), Vector3(0.056, 0.805, 0), Vector3(0.054, 0.77, 0)])
	for part: PackedVector3Array in [eye, mid, front]:
		b.add("brass", KitMesh.lathe(part, 20), t)
	b.cyl(LEATHER, 0.0565, 0.27, t * KitMesh.xf(Vector3(0, 0.452, 0)), 0.003, 20)
	b.cyl("lens", 0.055, 0.01, t * KitMesh.xf(Vector3(0, 0.775, 0)), 0.003, 20)
	b.cyl("lens", 0.02, 0.006, t * KitMesh.xf(Vector3(0, 0.012, 0)), 0.002, 12)


static func _solid(size: Vector3, at: Transform3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = at
	body.add_child(shape)
	return body


static func _sag(a: Vector3, c: Vector3, drop: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in 9:
		out.append(a.lerp(c, k / 8.0) - Vector3(0, drop * sin(PI * k / 8.0), 0))
	return out


static func _ring(mid: Vector3, r: float, steps: int = 16) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in steps + 1:
		out.append(mid + Vector3(cos(TAU * k / steps) * r, 0, sin(TAU * k / steps) * r))
	return out


static func _label(text: String, tall: float, at: Transform3D, ink: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.face("bold", 1)
	l.font_size = 96
	l.pixel_size = tall / 70.0  # a capital is about 70 of the 96 pixels
	l.outline_size = 0
	l.modulate = ink
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.visibility_range_end = 160.0
	l.transform = at
	return l


# ---- the harbour master's desk ---------------------------------------------------------------

## A standing desk whose lid keeps the rain off the ferry log. Lumi reads from +Z.
static func dock_desk(taken: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5401, {}, "restored")
	for x: float in [-0.48, 0.48]:
		for z: float in [-0.24, 0.24]:
			b.box(TIMBER_DARK, Vector3(0.08, 0.74, 0.08), KitMesh.xf(Vector3(x, 0.37, z)), 0.012)
		b.box(TIMBER_DARK, Vector3(0.05, 0.07, 0.42), KitMesh.xf(Vector3(x, 0.2, 0)), 0.01)
	b.box(TIMBER, Vector3(0.92, 0.04, 0.4), KitMesh.xf(Vector3(0, 0.25, 0)), 0.01)
	# What stands on the lower shelf: a coil of line and two older logs.
	for k: int in 4:
		b.tube(ROPE, _ring(Vector3(-0.22, 0.295 + 0.036 * k, 0.0), 0.13 - 0.006 * (k % 2)), 0.02, 6, 0.0)
	b.box(BLUE, Vector3(0.3, 0.05, 0.24), KitMesh.xf(Vector3(0.22, 0.297, 0.01), Vector3(0, 8, 0)), 0.008)
	b.box(RED, Vector3(0.28, 0.045, 0.22), KitMesh.xf(Vector3(0.23, 0.345, 0.0), Vector3(0, -6, 0)), 0.008)
	# The case, its sloped top and the ledge the spyglass lies on.
	b.box(BLUE, Vector3(1.12, 0.2, 0.6), KitMesh.xf(Vector3(0, 0.79, 0)), 0.02)
	var slope: Transform3D = KitMesh.xf(Vector3(0, 0.945, 0.09), Vector3(14, 0, 0))
	b.box(TIMBER, Vector3(1.04, 0.03, 0.44), slope, 0.008)
	b.box(TIMBER_DARK, Vector3(1.04, 0.045, 0.03), slope * KitMesh.xf(Vector3(0, 0.022, 0.215)), 0.008)
	b.box(TIMBER_DARK, Vector3(1.06, 0.14, 0.18), KitMesh.xf(Vector3(0, 0.945, -0.21)), 0.012)
	for x: float in [-0.545, 0.545]:
		b.box(BLUE, Vector3(0.035, 0.16, 0.6), KitMesh.xf(Vector3(x, 0.93, 0)), 0.01)
	for x: float in [-0.35, 0.35]:
		b.cyl("brass", 0.02, 0.02, KitMesh.xf(Vector3(x, 0.8, 0.3), Vector3(90, 0, 0)), 0.006, 10)
	_book(b, slope * KitMesh.xf(Vector3(-0.12, 0.015, 0.0)), 0.98)
	# A pencil on its string, and the lamp-black ink nobody closes.
	b.rod(YELLOW, slope * Vector3(0.24, 0.025, 0.12), slope * Vector3(0.38, 0.025, -0.02), 0.008, 6)
	b.cyl("lens", 0.035, 0.05, slope * KitMesh.xf(Vector3(0.44, 0.015, -0.1)), 0.01, 12)
	b.cyl("brass", 0.022, 0.018, slope * KitMesh.xf(Vector3(0.44, 0.064, -0.1)), 0.004, 12)
	# The lid stands open behind, with the timetable pinned inside.
	var lid: Transform3D = KitMesh.xf(Vector3(0, 1.0, -0.32), Vector3(-12, 0, 0))
	b.box(BLUE, Vector3(1.16, 0.62, 0.035), lid * KitMesh.xf(Vector3(0, 0.31, 0)), 0.012)
	for x: float in [-0.52, 0.52]:
		b.box(TIMBER_DARK, Vector3(0.07, 0.58, 0.02), lid * KitMesh.xf(Vector3(x, 0.31, 0.022)), 0.005)
	b.box(CREAM, Vector3(0.84, 0.46, 0.006), lid * KitMesh.xf(Vector3(0, 0.33, 0.02)), 0.002)
	b.add("page", KitMesh.quad(Vector2(0.3, 0.32)), lid * KitMesh.xf(Vector3(-0.2, 0.29, 0.026)))
	# The strait, as the ferry sailed it.
	for isle: Array in [[0.12, 0.38, 0.055], [0.32, 0.25, 0.07], [0.2, 0.18, 0.035]]:
		b.cyl("paint:#8fae7a", isle[2], 0.004, lid * KitMesh.xf(Vector3(isle[0], isle[1], 0.024), Vector3(90, 0, 0)) * Transform3D(Basis().scaled(Vector3(1.25, 1, 0.8)), Vector3.ZERO), 0.001, 24)
	b.tube(RED, PackedVector3Array([lid * Vector3(0.13, 0.36, 0.03), lid * Vector3(0.21, 0.33, 0.03), lid * Vector3(0.3, 0.27, 0.03)]), 0.004, 4, 0.1)
	for x: float in [-0.4, 0.4]:
		b.cyl("brass", 0.012, 0.012, lid * KitMesh.xf(Vector3(x, 0.535, 0.022), Vector3(90, 0, 0)), 0.004, 8)
	for x: float in [-0.56, 0.56]:  # the stays that hold it
		b.rod("brass", Vector3(x, 0.98, 0.02), lid * Vector3(x, 0.32, 0.0), 0.009, 6)
	for x: float in [-0.2, 0.2]:
		for s: float in [-1.0, 1.0]:
			b.box(TIMBER, Vector3(0.035, 0.065, 0.035), KitMesh.xf(Vector3(x, 1.036, -0.21 + s * 0.05), Vector3(s * 24, 0, 0)), 0.006)
		b.box("paint:#6d2f33", Vector3(0.052, 0.012, 0.075), KitMesh.xf(Vector3(x, 1.022, -0.21)), 0.003)
	if not taken:
		_spyglass(b, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.38, 1.083, -0.21)), 0.95)
	_done(root, b)
	root.add_child(_label(_t("FERRY"), 0.036, lid * KitMesh.xf(Vector3(-0.2, 0.495, 0.026)), Color("#24513f")))
	root.add_child(_solid(Vector3(1.16, 1.05, 0.66), KitMesh.xf(Vector3(0, 0.52, 0))))
	return root


# ---- the lookouts ----------------------------------------------------------------------------

## A timber platform with a spyglass over the sea. Lumi rolls up the ramp at -Z. `taken`: his
## bearing from here is in the book, and the lookout's pennant flies again.
static func lookout(index: int, taken: bool) -> Node3D:
	var root := Node3D.new()
	var kind: int = posmod(index, 3)
	var b := KitMesh.Builder.new(5410 + kind, {}, "restored")
	var col: String = [RED, BLUE, GREEN][kind]
	# Legs go well into the ground: the shore slopes.
	for x: float in [-0.98, 0.98]:
		for z: float in [-0.98, 0.0, 0.98]:
			b.cyl(TIMBER_DARK, 0.09, 1.95, KitMesh.xf(Vector3(x, -1.55, z)), 0.02, 9)
		b.box(TIMBER_DARK, Vector3(0.1, 0.14, 2.2), KitMesh.xf(Vector3(x, 0.38, 0)), 0.015)
		b.rod(TIMBER_DARK, Vector3(x, -0.35, -0.98), Vector3(x, 0.34, -0.06), 0.045, 6)
		b.rod(TIMBER_DARK, Vector3(x, -0.35, 0.98), Vector3(x, 0.34, 0.06), 0.045, 6)
	for k: int in 9:
		b.box(TIMBER if (k + kind) % 4 != 1 else "paint:#7d5b3c", Vector3(2.24 + 0.03 * ((k * 5) % 3), 0.05, 0.236), KitMesh.xf(Vector3(0.01 * ((k * 7) % 3 - 1), DECK_M - 0.025, -0.984 + k * 0.246)), 0.008)
	# The ramp, with cleats across it.
	var from := Vector3(0, DECK_M - 0.03, -1.08)
	var to := Vector3(0, -0.22, -3.0)
	var long: float = from.distance_to(to)
	var ramp: Transform3D = KitMesh.xf((from + to) * 0.5, Vector3(-rad_to_deg(atan2(from.y - to.y, from.z - to.z)), 0, 0))
	for x: float in [-0.36, 0.0, 0.36]:
		b.box(TIMBER, Vector3(0.345, 0.05, long), ramp * KitMesh.xf(Vector3(x, 0, 0)), 0.01)
	for k: int in 6:
		b.box(TIMBER_DARK, Vector3(1.06, 0.03, 0.05), ramp * KitMesh.xf(Vector3(0, 0.035, long * (k / 6.0 - 0.36))), 0.008)
	for x: float in [-0.5, 0.5]:
		b.box(TIMBER_DARK, Vector3(0.07, 0.13, long), ramp * KitMesh.xf(Vector3(x, -0.05, 0)), 0.012)
	# Open rail: painted posts, a cap, a rope below it. Its back stays open for the ramp.
	var rail: float = DECK_M + 0.86
	for p: Vector2 in [Vector2(-1.04, -1.04), Vector2(-1.04, 0.0), Vector2(-1.04, 1.04), Vector2(1.04, -1.04), Vector2(1.04, 0.0), Vector2(1.04, 1.04)]:
		b.box(col, Vector3(0.09, rail - DECK_M + 0.03, 0.09), KitMesh.xf(Vector3(p.x, (DECK_M + rail) * 0.5, p.y)), 0.014)
	for x: float in [-1.04, 1.04]:
		b.box(CREAM, Vector3(0.12, 0.05, 2.26), KitMesh.xf(Vector3(x, rail + 0.035, 0)), 0.014)
		for z: float in [-1.0, 0.04]:
			b.tube(ROPE, _sag(Vector3(x, rail - 0.3, z), Vector3(x, rail - 0.3, z + 0.96), 0.09), 0.021, 6, 0.0)
			b.tube(ROPE, _sag(Vector3(x, rail - 0.58, z), Vector3(x, rail - 0.58, z + 0.96), 0.07), 0.021, 6, 0.0)
	b.box(CREAM, Vector3(1.96, 0.05, 0.12), KitMesh.xf(Vector3(0, rail + 0.035, 1.04)), 0.014)
	for s: float in [-1.0, 1.0]:
		b.tube(ROPE, _sag(Vector3(s * 1.0, rail - 0.3, 1.04), Vector3(s * 0.12, rail - 0.3, 0.98), 0.08), 0.021, 6, 0.0)
		b.tube(ROPE, _sag(Vector3(s * 1.0, rail - 0.58, 1.04), Vector3(s * 0.12, rail - 0.58, 0.98), 0.06), 0.021, 6, 0.0)
	_mount(b, col)
	_log_table(b, col)
	_vane(b, kind, col, taken)
	match kind:
		0: _lifebuoy(b, KitMesh.xf(Vector3(-1.12, rail - 0.3, -0.5), Vector3(0, 0, 90)))
		1: _windbreak(b, rail)
		2: _stool(b, root)
	_done(root, b)
	root.add_child(_solid(Vector3(2.24, 0.8, 2.22), KitMesh.xf(Vector3(0, DECK_M - 0.4, 0))))
	root.add_child(_solid(Vector3(1.06, 0.12, long), ramp * KitMesh.xf(Vector3(0, -0.035, 0))))
	for x: float in [-1.06, 1.06]:
		root.add_child(_solid(Vector3(0.12, 0.95, 2.24), KitMesh.xf(Vector3(x, DECK_M + 0.47, 0))))
	root.add_child(_solid(Vector3(2.0, 0.95, 0.5), KitMesh.xf(Vector3(0, DECK_M + 0.47, 0.88))))
	return root


## The stout post, and the brass fork that carries the spyglass at its balance.
static func _mount(b: KitMesh.Builder, col: String) -> void:
	var z: float = EYE.z + 0.6
	b.cyl(TIMBER_DARK, 0.115, 1.12, KitMesh.xf(Vector3(0, DECK_M, z)), 0.02, 10)
	b.cyl(col, 0.122, 0.14, KitMesh.xf(Vector3(0, DECK_M + 0.86, z)), 0.01, 12)
	b.cyl("brass", 0.13, 0.03, KitMesh.xf(Vector3(0, DECK_M + 1.115, z)), 0.008, 18)
	b.cyl("brass", 0.045, 0.14, KitMesh.xf(Vector3(0, DECK_M + 1.14, z)), 0.01, 14)
	var fork := PackedVector3Array()
	for k: int in 11:
		var a: float = PI + PI * k / 10.0
		fork.append(Vector3(cos(a) * 0.095, EYE.y - 0.03 + sin(a) * 0.09, z))
	fork.insert(0, Vector3(-0.095, EYE.y + 0.03, z))
	fork.append(Vector3(0.095, EYE.y + 0.03, z))
	b.tube("brass", fork, 0.016, 8, 0.0)
	b.rod("brass", Vector3(-0.125, EYE.y, z), Vector3(0.125, EYE.y, z), 0.014, 6)
	for s: float in [-1.0, 1.0]:
		b.cyl("brass", 0.028, 0.02, KitMesh.xf(Vector3(s * 0.125 + 0.01, EYE.y, z), Vector3(0, 0, 90)), 0.006, 12)
	b.cyl("brass", 0.068, 0.05, KitMesh.xf(Vector3(0, EYE.y, z - 0.025), Vector3(90, 0, 0)), 0.006, 20)
	_spyglass(b, Transform3D(Basis(), EYE), 1.12)


## The logbook under its glass lid, sloped for someone who looks out to sea.
static func _log_table(b: KitMesh.Builder, col: String) -> void:
	var at := Vector3(-0.66, DECK_M, 0.72)
	for x: float in [-0.24, 0.24]:
		for z: float in [-0.15, 0.15]:
			b.box(TIMBER_DARK, Vector3(0.05, 0.62, 0.05), KitMesh.xf(at + Vector3(x, 0.31, z)), 0.008)
	b.box(TIMBER_DARK, Vector3(0.52, 0.04, 0.34), KitMesh.xf(at + Vector3(0, 0.2, 0)), 0.008)
	var top: Transform3D = KitMesh.xf(at + Vector3(0, 0.67, 0), Vector3(0, 180, 0)) * KitMesh.xf(Vector3.ZERO, Vector3(18, 0, 0))
	b.box(TIMBER, Vector3(0.62, 0.03, 0.46), top, 0.008)
	for s: float in [-1.0, 1.0]:
		b.box(col, Vector3(0.03, 0.1, 0.46), top * KitMesh.xf(Vector3(s * 0.3, 0.05, 0)), 0.006)
		b.box(col, Vector3(0.62, 0.1, 0.03), top * KitMesh.xf(Vector3(0, 0.05, s * 0.215)), 0.006)
	_book(b, top * KitMesh.xf(Vector3(0, 0.015, 0)), 0.94)
	b.add("pane", KitMesh.bevel_box(Vector3(0.56, 0.006, 0.4), 0.002), top * KitMesh.xf(Vector3(0, 0.094, 0)))
	for s: float in [-1.0, 1.0]:
		b.box("brass", Vector3(0.62, 0.012, 0.022), top * KitMesh.xf(Vector3(0, 0.104, s * 0.215)), 0.003)
		b.box("brass", Vector3(0.022, 0.012, 0.43), top * KitMesh.xf(Vector3(s * 0.3, 0.104, 0)), 0.003)
		b.cyl("brass", 0.014, 0.08, top * KitMesh.xf(Vector3(s * 0.18 - 0.04 * s, 0.104, -0.228), Vector3(0, 0, 90)), 0.003, 8)
	b.cyl("brass", 0.016, 0.02, top * KitMesh.xf(Vector3(0, 0.106, 0.19)), 0.006, 10)


## The staff in the front corner: what turns on top is each lookout's own, and below it the pennant,
## rolled up until the bearing is taken.
static func _vane(b: KitMesh.Builder, kind: int, col: String, taken: bool) -> void:
	var foot := Vector3(1.04, 0.2, 1.17)
	var top: Vector3 = foot + Vector3(0, 3.7, 0)
	b.cyl(CREAM, 0.04, top.y - foot.y, KitMesh.xf(foot), 0.006, 10)
	for y: float in [0.45, 1.05]:
		b.box("dark_steel", Vector3(0.12, 0.03, 0.14), KitMesh.xf(foot + Vector3(0, y, -0.04)), 0.005)
	b.add("brass", KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3.ONE * 0.05), top + Vector3(0, 0.03, 0)))
	b.rod("dark_steel", top, top + Vector3(0, 0.42, 0), 0.012, 6)
	for a: float in [0.0, PI * 0.5]:  # the four winds
		var d := Vector3(cos(a), 0, sin(a)) * 0.2
		b.rod("dark_steel", top + Vector3(0, 0.12, 0) - d, top + Vector3(0, 0.12, 0) + d, 0.008, 5)
		for s: float in [-1.0, 1.0]:
			b.box("brass", Vector3(0.035, 0.035, 0.035), KitMesh.xf(top + Vector3(0, 0.12, 0) + d * s), 0.006)
	var shape: Array[Vector2] = []
	match kind:
		0:  # a fish
			shape = [Vector2(-0.34, 0.1), Vector2(-0.24, 0.0), Vector2(-0.34, -0.1), Vector2(-0.3, -0.1), Vector2(-0.16, -0.03), Vector2(0.0, -0.1), Vector2(0.18, -0.09), Vector2(0.34, 0.0), Vector2(0.18, 0.09), Vector2(0.02, 0.11), Vector2(-0.04, 0.17), Vector2(-0.08, 0.09), Vector2(-0.16, 0.03), Vector2(-0.3, 0.1)]
		1:  # a gull
			shape = [Vector2(-0.3, -0.02), Vector2(-0.12, -0.06), Vector2(0.06, -0.07), Vector2(0.2, 0.0), Vector2(0.34, 0.0), Vector2(0.22, 0.07), Vector2(0.12, 0.05), Vector2(0.0, 0.26), Vector2(-0.16, 0.34), Vector2(-0.12, 0.16), Vector2(-0.12, 0.04)]
		2:  # a ferry
			shape = [Vector2(-0.3, -0.07), Vector2(0.26, -0.07), Vector2(0.36, 0.05), Vector2(0.16, 0.05), Vector2(0.16, 0.13), Vector2(0.05, 0.13), Vector2(0.05, 0.24), Vector2(-0.04, 0.24), Vector2(-0.04, 0.13), Vector2(-0.2, 0.13), Vector2(-0.2, 0.05), Vector2(-0.32, 0.05)]
	var on: Transform3D = KitMesh.xf(top + Vector3(0, 0.44, 0), Vector3(0, [28.0, -20.0, 12.0][kind], 0))
	b.add("brass", _plate(PackedVector2Array(shape), 0.016), on)
	b.rod("dark_steel", on * Vector3(-0.4, -0.12, 0), on * Vector3(0.44, -0.12, 0), 0.008, 5)
	b.add("brass", _plate(PackedVector2Array([Vector2(0.42, -0.17), Vector2(0.54, -0.12), Vector2(0.42, -0.07)]), 0.014), on)
	# The halyard and the pennant.
	b.rod(ROPE, foot + Vector3(-0.05, 1.3, 0), top + Vector3(-0.05, -0.05, 0), 0.007, 4)
	b.box("dark_steel", Vector3(0.1, 0.02, 0.02), KitMesh.xf(foot + Vector3(-0.05, 1.35, 0)), 0.004)
	if not taken:
		b.cyl(YELLOW, 0.05, 0.34, KitMesh.xf(foot + Vector3(-0.085, 1.5, 0)), 0.02, 9)
		for y: float in [1.58, 1.74]:
			b.cyl(ROPE, 0.056, 0.025, KitMesh.xf(foot + Vector3(-0.085, y, 0)), 0.006, 9)
		return
	var fly: Transform3D = KitMesh.xf(top + Vector3(-0.05, -0.32, 0), Vector3(0, 180.0 - 18.0 * kind, 0))
	for part: int in 9:  # narrower and further out of line toward its end
		var p: Array[Vector3] = []
		for q: int in 2:
			var f: float = (part + q) / 9.0
			p.append(Vector3(f * 1.15, -0.09 * f, 0.1 * f * sin(f * 9.0)))
		var line := PackedVector2Array([Vector2.ZERO, Vector2(p[0].distance_to(p[1]) + 0.004, 0)])
		var x: Vector3 = (p[1] - p[0]).normalized()
		var z: Vector3 = -(Vector3.UP - x * x.y).normalized()
		b.add(YELLOW if part % 3 != 1 else col, _strip(line, 0.4 * (1.0 - 0.75 * (part + 0.5) / 9.0), 0.008), fly * Transform3D(Basis(x, z.cross(x), z), p[0]))


## A flat shape in XY cut out of sheet, seen from both sides.
static func _plate(shape: PackedVector2Array, thick: float) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(shape)
	for side: float in [1.0, -1.0]:
		var base: int = v.size()
		for p: Vector2 in shape:
			v.append(Vector3(p.x, p.y, side * thick * 0.5))
			n.append(Vector3(0, 0, side))
			c.append(Color(0, 1, 0.5))
			uv.append(p)
		for k: int in range(0, tris.size(), 3):
			var a: int = base + tris[k]
			var d: int = base + tris[k + 1]
			var e: int = base + tris[k + 2]
			KitMesh._emit_tri(idx, a, d, e, v[a], v[d], v[e], Vector3(0, 0, side))
	var turn: float = -1.0 if Geometry2D.is_polygon_clockwise(shape) else 1.0
	for i: int in shape.size():
		var p: Vector2 = shape[i]
		var q: Vector2 = shape[(i + 1) % shape.size()]
		var out := Vector3(q.y - p.y, p.x - q.x, 0).normalized() * turn
		var base: int = v.size()
		for e: Vector2 in [p, q]:
			for z: float in [-0.5, 0.5]:
				v.append(Vector3(e.x, e.y, z * thick))
				n.append(out)
				c.append(Color(1, 1, 0.5))
				uv.append(e)
		KitMesh._emit_tri(idx, base, base + 1, base + 2, v[base], v[base + 1], v[base + 2], out)
		KitMesh._emit_tri(idx, base + 1, base + 3, base + 2, v[base + 1], v[base + 3], v[base + 2], out)
	return [v, n, c, uv, idx]


static func _lifebuoy(b: KitMesh.Builder, at: Transform3D) -> void:
	for k: int in 8:
		var part := PackedVector3Array()
		for q: int in 4:
			var a: float = TAU * (k + q / 3.0) / 8.0
			part.append(at * Vector3(cos(a) * 0.25, 0, sin(a) * 0.25))
		b.tube(CREAM if k % 2 == 0 else RED, part, 0.062, 8, 0.0)
	b.tube(ROPE, _ring(Vector3.ZERO, 0.325, 12) * at.affine_inverse(), 0.01, 5, 0.0)


## Canvas laced to the weather side.
static func _windbreak(b: KitMesh.Builder, rail: float) -> void:
	var line := PackedVector2Array()
	for k: int in 13:
		line.append(Vector2(-0.98 + 1.96 * k / 12.0, 0.028 * sin(k * 1.1)))
	var at := Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(1.12, (DECK_M + rail) * 0.5 + 0.03, 0))
	b.add("paint:#cdbb94", _strip(line, rail - DECK_M - 0.12, 0.012), at)
	for k: int in 9:
		var z: float = -0.94 + 1.88 * k / 8.0
		b.tube(ROPE, PackedVector3Array([Vector3(1.135, rail - 0.05, z), Vector3(1.12, rail + 0.07, z + 0.03), Vector3(1.03, rail + 0.075, z + 0.06)]), 0.008, 4, 0.0)


## Somebody sat here through the foggy nights: a crate, a cushion, a lantern.
static func _stool(b: KitMesh.Builder, root: Node3D) -> void:
	var at: Transform3D = KitMesh.xf(Vector3(0.76, DECK_M, -0.66), Vector3(0, -8, 0))
	for k: int in 3:
		for s: float in [-1.0, 1.0]:
			b.box(TIMBER, Vector3(0.44, 0.1, 0.02), at * KitMesh.xf(Vector3(0, 0.06 + 0.12 * k, s * 0.2)), 0.005)
			b.box(TIMBER, Vector3(0.02, 0.1, 0.38), at * KitMesh.xf(Vector3(s * 0.21, 0.06 + 0.12 * k, 0)), 0.005)
	b.box(TIMBER_DARK, Vector3(0.46, 0.025, 0.44), at * KitMesh.xf(Vector3(0, 0.37, 0)), 0.006)
	b.box(CANVAS, Vector3(0.4, 0.07, 0.38), at * KitMesh.xf(Vector3(0, 0.415, 0)), 0.03, 2)
	var hang := Vector3(1.04, DECK_M + 0.945, -1.04)
	b.cyl("brass", 0.07, 0.03, KitMesh.xf(hang), 0.01, 12)
	b.cyl("trim:warm", 0.045, 0.13, KitMesh.xf(hang + Vector3(0, 0.03, 0)), 0.02, 12)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		b.rod("brass", hang + Vector3(cos(a) * 0.06, 0.03, sin(a) * 0.06), hang + Vector3(cos(a) * 0.06, 0.17, sin(a) * 0.06), 0.006, 4)
	b.cyl("brass", 0.075, 0.05, KitMesh.xf(hang + Vector3(0, 0.165, 0)), 0.022, 12)
	b.tube("brass", PackedVector3Array([hang + Vector3(-0.06, 0.19, 0), hang + Vector3(-0.05, 0.29, 0), hang + Vector3(0.05, 0.29, 0), hang + Vector3(0.06, 0.19, 0)]), 0.006, 5, 0.04)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.72, 0.4)
	glow.light_energy = 0.8
	glow.omni_range = 3.0
	glow.position = hang + Vector3(-0.15, 0.25, 0.15)
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 50.0
	root.add_child(glow)


# ---- the sea marks ---------------------------------------------------------------------------

## A tall mark standing in the sea, read by its outline from 200 m. "lean_mast" and "cross" are
## flat: turn their +Z to the lookout. No colliders.
static func sea_mark(kind: String) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5440 + absi(kind.hash()) % 50, {}, "restored")
	match kind:
		"red_ball":
			_pile(b, 0.62)
			for k: int in 7:
				b.cyl(RED if k % 2 == 0 else CREAM, 0.44, 1.6, KitMesh.xf(Vector3(0, 0.9 + 1.6 * k, 0)), 0.03, 16)
			b.rod("dark_steel", Vector3(0, 12.0, 0), Vector3(0, 12.6, 0), 0.16, 8)
			b.add(RED, _ball(1.45), KitMesh.xf(Vector3(0, 13.8, 0)))
			b.tube(CREAM, _ring(Vector3(0, 13.8, 0), 1.46, 24), 0.07, 6, 0.0)
			_rungs(b, 0.44, 1.2, 11.6)
		"red_plain":
			_pile(b, 0.68)
			b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0.56, 0.8, 0), Vector3(0.44, 11.9, 0), Vector3(0.4, 12.0, 1), Vector3(0, 12.05, 0)]), 18))
			for y: float in [4.4, 8.2]:  # where its lengths are joined
				b.cyl("paint:#9d3225", 0.55 - y * 0.0095, 0.16, KitMesh.xf(Vector3(0, y, 0)), 0.03, 18)
			_rungs(b, 0.5, 1.2, 11.6)
		"green_cone":
			_lattice(b)
		"white_post":
			_stone_post(b, "paint:#f4f1e6")
		"black_post":
			_stone_post(b, "paint:#14171a")
		"lean_mast":
			_mast(b)
		"barrel":
			_pile(b, 0.5)
			b.cyl(TIMBER_DARK, 0.32, 9.8, KitMesh.xf(Vector3(0, 0.8, 0)), 0.04, 12)
			for k: int in 4:
				var a: float = TAU * (k + 0.5) / 4.0
				b.rod(TIMBER_DARK, Vector3(cos(a) * 0.3, 8.9, sin(a) * 0.3), Vector3(cos(a) * 1.1, 10.4, sin(a) * 1.1), 0.09, 7)
			b.cyl(TIMBER_DARK, 1.3, 0.16, KitMesh.xf(Vector3(0, 10.4, 0)), 0.03, 18)
			_barrel(b, KitMesh.xf(Vector3(0, 10.56, 0)))
			_rungs(b, 0.32, 1.2, 10.2)
		"cross":
			_pile(b, 0.55)
			b.cyl(TAR, 0.36, 11.4, KitMesh.xf(Vector3(0, 0.8, 0)), 0.04, 14)
			b.cyl(YELLOW, 0.42, 1.0, KitMesh.xf(Vector3(0, 6.2, 0)), 0.03, 14)
			for s: float in [-1.0, 1.0]:
				b.box(YELLOW, Vector3(0.62, 6.2, 0.16), KitMesh.xf(Vector3(0, 11.4, 0.42 + s * 0.085), Vector3(0, 0, s * 45.0)), 0.03)
				b.box(TAR, Vector3(0.5, 0.14, 0.7), KitMesh.xf(Vector3(0, 11.4 + s * 0.5, 0.1)), 0.02)
			b.cyl("dark_steel", 0.13, 0.12, KitMesh.xf(Vector3(0, 11.4, 0.6), Vector3(90, 0, 0)), 0.03, 10)
			_rungs(b, 0.36, 1.2, 9.0)
	_done(root, b, MARK_M)
	return root


static func _ball(r: float) -> Array:
	var line := PackedVector3Array()
	for k: int in 15:
		var a: float = -PI * 0.5 + PI * k / 14.0
		line.append(Vector3(maxf(cos(a) * r, 0.0), sin(a) * r, 0))
	return KitMesh.lathe(line, 24)


## What most of them stand on: a weedy sleeve at the tide line, and four piles tied around it.
static func _pile(b: KitMesh.Builder, r: float) -> void:
	b.cyl("paint:#3b4636", r, 5.0, KitMesh.xf(Vector3(0, -4.4, 0)), 0.05, 14)
	b.cyl("paint:#8d8a7c", r + 0.05, 0.34, KitMesh.xf(Vector3(0, 0.56, 0)), 0.05, 14)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		b.rod(TIMBER_DARK, d * (r + 0.95) + Vector3(0, -4.0, 0), d * (r + 0.24) + Vector3(0, 1.5 + 0.12 * (k % 3), 0), 0.17, 9)
	for y: float in [1.02, 1.12]:
		b.tube(ROPE, _ring(Vector3(0, y, 0), r + 0.4, 8), 0.05, 6, 0.0)


## Iron rungs up the back, for whoever paints it.
static func _rungs(b: KitMesh.Builder, r: float, from: float, to: float) -> void:
	for k: int in int((to - from) / 0.45):
		var y: float = from + k * 0.45
		b.tube("dark_steel", PackedVector3Array([Vector3(-0.17, y, -r * 0.85), Vector3(-0.17, y, -r - 0.16), Vector3(0.17, y, -r - 0.16), Vector3(0.17, y, -r * 0.85)]), 0.02, 4, 0.0)


static func _lattice(b: KitMesh.Builder) -> void:
	var half := func(y: float) -> float: return lerpf(1.75, 0.62, y / 9.6)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var d := Vector3(signf(cos(a)), 0, signf(sin(a)))
		b.cyl("paint:#8d8a7c", 0.42, 4.6, KitMesh.xf(d * 1.85 + Vector3(0, -4.1, 0)), 0.06, 10)
		b.rod(GREEN, d * float(half.call(0.4)) + Vector3(0, 0.4, 0), d * float(half.call(9.6)) + Vector3(0, 9.6, 0), 0.15, 8)
	var levels: Array[float] = [0.9, 3.5, 5.8, 7.8, 9.5]
	for i: int in levels.size():
		var r: float = half.call(levels[i])
		for k: int in 4:
			var a: float = TAU * (k + 0.5) / 4.0
			var here := Vector3(signf(cos(a)), 0, signf(sin(a)))
			var next := Vector3(-here.z, 0, here.x)
			b.rod(GREEN, here * r + Vector3(0, levels[i], 0), next * r + Vector3(0, levels[i], 0), 0.09, 7)
			if i == levels.size() - 1:
				continue
			var up: float = half.call(levels[i + 1])
			b.rod(GREEN, here * r + Vector3(0, levels[i], 0), next * up + Vector3(0, levels[i + 1], 0), 0.065, 6)
			b.rod(GREEN, next * r + Vector3(0, levels[i], 0), here * up + Vector3(0, levels[i + 1], 0), 0.065, 6)
	b.box(TIMBER_DARK, Vector3(2.3, 0.14, 2.3), KitMesh.xf(Vector3(0, 9.68, 0)), 0.03)
	b.add(GREEN, KitMesh.lathe(PackedVector3Array([Vector3(0, 9.95, 0), Vector3(1.75, 9.95, 1), Vector3(1.8, 10.05, 1), Vector3(0.06, 13.6, 0), Vector3(0, 13.65, 0)]), 22))
	b.cyl(CREAM, 1.5, 0.22, KitMesh.xf(Vector3(0, 9.74, 0)), 0.04, 20)
	for s: float in [-1.0, 1.0]:  # a ladder up one side
		b.rod("dark_steel", Vector3(s * 0.2, 0.6, -1.85), Vector3(s * 0.2, 9.6, -0.78), 0.03, 5)
	for k: int in 20:
		var f: float = k / 20.0
		b.rod("dark_steel", Vector3(-0.2, 0.7 + 8.9 * f, -1.84 + 1.06 * f), Vector3(0.2, 0.7 + 8.9 * f, -1.84 + 1.06 * f), 0.018, 4)


## Thick and plain: courses of dressed stone, painted, on a wider foot.
static func _stone_post(b: KitMesh.Builder, face: String) -> void:
	b.cyl("concrete", 1.85, 5.2, KitMesh.xf(Vector3(0, -4.5, 0)), 0.12, 18)
	b.cyl("paint:#3b4636", 1.88, 0.5, KitMesh.xf(Vector3(0, -0.2, 0)), 0.06, 18)
	var wall := PackedVector3Array([Vector3(1.25, 0.6, 0)])
	for k: int in 9:  # shallow joints: from afar it is one plain post
		var y: float = 0.7 + k
		wall.append_array([Vector3(1.25, y + 0.95, 0), Vector3(1.22, y + 0.965, 0), Vector3(1.22, y + 0.985, 0), Vector3(1.25, y + 1.0, 0)])
	wall.append_array([Vector3(1.3, 9.8, 1), Vector3(1.3, 10.0, 1), Vector3(0.9, 10.2, 0), Vector3(0, 10.3, 0)])
	b.add(face, KitMesh.lathe(wall, 24))
	_rungs(b, 1.22, 1.1, 9.5)


## What is left of an old sailing ship: her mast with one yard, out of the straight for good.
static func _mast(b: KitMesh.Builder) -> void:
	var t: Transform3D = KitMesh.xf(Vector3.ZERO, Vector3(0, 0, -14.0))
	b.add("paint:#6f5a45", KitMesh.lathe(PackedVector3Array([Vector3(0.46, -5.0, 0), Vector3(0.43, 1.0, 0), Vector3(0.32, 10.0, 0), Vector3(0.3, 10.4, 0)]), 14), t)
	b.add("paint:#6f5a45", KitMesh.lathe(PackedVector3Array([Vector3(0.22, 9.4, 0), Vector3(0.2, 12.0, 0), Vector3(0.12, 15.6, 0), Vector3(0, 15.65, 0)]), 10), t * KitMesh.xf(Vector3(0, 0, 0.36)))
	b.cyl("paint:#3b4636", 0.47, 1.2, t * KitMesh.xf(Vector3(0, -0.7, 0)), 0.05, 14)
	for y: float in [2.4, 4.6, 6.8, 9.0]:  # iron bands
		b.cyl("dark_steel", lerpf(0.44, 0.35, y / 10.0), 0.12, t * KitMesh.xf(Vector3(0, y, 0)), 0.02, 14)
	b.box(TIMBER_DARK, Vector3(2.0, 0.16, 1.4), t * KitMesh.xf(Vector3(0, 9.7, 0.1)), 0.03)
	b.box("dark_steel", Vector3(0.6, 0.2, 0.95), t * KitMesh.xf(Vector3(0, 10.3, 0.15)), 0.03)
	# The yard hangs a little further down on one side, a roll of old sail still tied to it.
	var yard: Transform3D = t * KitMesh.xf(Vector3(0, 8.3, 0.5), Vector3(0, 0, -5.0))
	for s: float in [-1.0, 1.0]:
		b.add(TIMBER_DARK, KitMesh.lathe(PackedVector3Array([Vector3(0.23, 0, 0), Vector3(0.2, 2.4, 0), Vector3(0.11, 4.5, 0), Vector3(0, 4.55, 0)]), 10), yard * KitMesh.xf(Vector3.ZERO, Vector3(0, 0, -90.0 * s)))
		b.tube(ROPE, PackedVector3Array([yard * Vector3(s * 4.2, 0.1, 0), t * Vector3(0, 11.8, 0.36)]), 0.045, 5, 0.0)
		b.tube(ROPE, PackedVector3Array([t * Vector3(s * 0.95, 9.7, 0.1), t * Vector3(0, 14.2, 0.36)]), 0.04, 5, 0.0)
	for k: int in 8:
		var x: float = -3.2 + k * 0.8
		if k == 5:
			continue  # the wind had this one
		b.cyl("paint:#b9ab8a", 0.3 - 0.03 * (k % 3), 0.74, yard * KitMesh.xf(Vector3(x - 0.37, -0.3, 0.05), Vector3(0, 0, -90 + 3 * (k % 2))), 0.12, 9)
		b.cyl(ROPE, 0.31, 0.07, yard * KitMesh.xf(Vector3(x + 0.38, -0.24, 0.05), Vector3(0, 0, -90)), 0.02, 9)
	b.tube(ROPE, PackedVector3Array([yard * Vector3(3.9, -0.1, 0), yard * Vector3(3.95, -1.8, 0.05), yard * Vector3(3.6, -3.0, 0.0)]), 0.04, 5, 0.5)


static func _barrel(b: KitMesh.Builder, at: Transform3D) -> void:
	const TALL: float = 3.0
	var girth := func(f: float) -> float: return 0.95 + 0.34 * sin(PI * f)
	var line := PackedVector3Array([Vector3(0, 0.1, 0), Vector3(0.86, 0.1, 0), Vector3(0.88, 0, 1)])
	for k: int in 11:
		line.append(Vector3(float(girth.call(k / 10.0)), TALL * k / 10.0, 0))
	line.append_array([Vector3(0.86, TALL, 1), Vector3(0.84, TALL - 0.1, 0), Vector3(0, TALL - 0.1, 0)])
	b.add("paint:#c47a34", KitMesh.lathe(line, 20), at)
	for f: float in [0.06, 0.26, 0.74, 0.94]:
		b.cyl(TAR, float(girth.call(f)) + 0.035, 0.2, at * KitMesh.xf(Vector3(0, TALL * f - 0.1, 0)), 0.03, 20)


# ---- the sounding ----------------------------------------------------------------------------

## The colour of a cast: deep blue far from the wreck, warm yellow right over it.
static func near_color(near: float) -> Color:
	var f: float = clampf(near, 0.0, 1.0) * 2.0
	return SHALLOW.lerp(MIDWAY, f) if f < 1.0 else MIDWAY.lerp(DEEP, f - 1.0)


## A cork left where Lumi sounded, with the depth on its board.
static func sounding_flag(depth_m: int, near: float) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5500, {}, "restored")
	var col: Color = near_color(near)
	var board: String = "paint:#" + col.to_html(false)
	b.cyl(CORK, 0.36, 0.34, KitMesh.xf(Vector3(0, -0.14, 0)), 0.09, 16)
	b.cyl(board, 0.367, 0.09, KitMesh.xf(Vector3(0, 0.01, 0)), 0.02, 16)
	b.cyl(TIMBER_DARK, 0.09, 0.05, KitMesh.xf(Vector3(0, 0.19, 0)), 0.01, 10)
	b.cyl(TIMBER, 0.034, 1.5, KitMesh.xf(Vector3(0, -0.5, 0)), 0.005, 8)
	b.box("dark_steel", Vector3(0.12, 0.24, 0.12), KitMesh.xf(Vector3(0, -0.6, 0)), 0.03)
	b.box(CREAM, Vector3(0.94, 0.66, 0.035), KitMesh.xf(Vector3(0, 1.3, 0)), 0.012)
	b.box(board, Vector3(0.86, 0.58, 0.05), KitMesh.xf(Vector3(0, 1.3, 0)), 0.012)
	b.tube(ROPE, _sag(Vector3(0.03, 0.9, 0), Vector3(0.3, 0.2, 0), 0.12), 0.012, 5, 0.0)
	_done(root, b)
	var ink: Color = Color("#22303a") if col.get_luminance() > 0.52 else Color("#fbf3de")
	for turn: float in [0.0, 180.0]:
		root.add_child(_label(str(depth_m), 0.4, KitMesh.xf(Vector3(0, 1.3, 0), Vector3(0, turn, 0)) * KitMesh.xf(Vector3(0, 0, 0.028)), ink))
	return root


## The lead on its line: the origin is the eye it hangs from, the weight below it.
static func sounding_lead() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5510, {}, "restored")
	var lead := PackedVector3Array([Vector3(0, -0.37, 0), Vector3(0.03, -0.372, 0), Vector3(0.036, -0.4, 1), Vector3(0.058, -0.4, 1), Vector3(0.066, -0.385, 1), Vector3(0.058, -0.24, 0), Vector3(0.042, -0.1, 0), Vector3(0.03, -0.07, 1), Vector3(0.018, -0.06, 0), Vector3(0, -0.058, 0)])
	b.add("paint:#6f767d", KitMesh.lathe(lead, 8))
	b.cyl("paint:#d9c78f", 0.032, 0.02, KitMesh.xf(Vector3(0, -0.392, 0)), 0.004, 10)  # tallow: it brings up sand
	var eye := PackedVector3Array()
	for k: int in 13:
		eye.append(Vector3(cos(TAU * k / 12.0) * 0.026, -0.038 + sin(TAU * k / 12.0) * 0.026, 0))
	b.tube("dark_steel", eye, 0.009, 6, 0.0)
	b.tube(ROPE, PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0, -0.016, 0.016), Vector3(0, -0.03, 0), Vector3(0, -0.016, -0.016), Vector3(0, 0.0, 0)]), 0.009, 6, 0.0)
	b.cyl(ROPE, 0.016, 0.07, KitMesh.xf(Vector3(0, -0.004, 0)), 0.004, 8)
	b.box(RED, Vector3(0.05, 0.03, 0.006), KitMesh.xf(Vector3(0.03, 0.05, 0), Vector3(0, 0, -20)), 0.001)
	_done(root, b)
	return root


## The small white corks along the edge of the search ring.
static func ring_float_mesh() -> Mesh:
	var b := KitMesh.Builder.new(5520, {}, "restored")
	b.cyl("paint:#f4f1e6", 0.24, 0.32, KitMesh.xf(Vector3(0, -0.1, 0)), 0.1, 12)
	b.cyl(BLUE, 0.246, 0.06, KitMesh.xf(Vector3(0, 0.03, 0)), 0.012, 12)
	b.cyl(TIMBER_DARK, 0.06, 0.08, KitMesh.xf(Vector3(0, 0.21, 0)), 0.02, 8)
	b.tube(ROPE, PackedVector3Array([Vector3(-0.05, 0.27, 0), Vector3(-0.04, 0.36, 0), Vector3(0.04, 0.36, 0), Vector3(0.05, 0.27, 0)]), 0.014, 5, 0.04)
	var root := Node3D.new()
	var made: MeshInstance3D = _done(root, b)
	for k: int in made.mesh.get_surface_count():
		made.mesh.surface_set_material(k, made.get_active_material(k))
	var mesh: Mesh = made.mesh
	root.free()
	return mesh


# ---- aboard ----------------------------------------------------------------------------------

## What stands on the mail boat's deck: the winch aft to starboard, and what has been raised. In the
## space of mail_props.boat(); clear of the wheel, Lumi's place behind it and the sacks.
static func boat_kit(bell_aboard: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5530, {}, "restored")
	const DECK: float = 0.69
	var foot := Vector3(-0.98, DECK, -3.18)
	b.cyl("dark_steel", 0.15, 0.05, KitMesh.xf(foot), 0.015, 12)
	b.cyl(YELLOW, 0.085, 0.5, KitMesh.xf(foot), 0.02, 12)
	var arm := PackedVector3Array([foot + Vector3(0, 0.4, 0)])
	for k: int in 9:
		var a: float = PI * 0.5 * k / 8.0
		arm.append(foot + Vector3(-0.92 + cos(a) * 0.92, 1.05 + sin(a) * 0.55, 0))
	arm.append(foot + Vector3(-1.02, 1.6, 0))
	b.tube(YELLOW, arm, 0.052, 10, 0.0)
	b.tube("dark_steel", PackedVector3Array([foot + Vector3(0, 0.95, 0), foot + Vector3(-0.42, 1.32, 0)]), 0.022, 6, 0.0)
	# The block at its head.
	var head: Vector3 = foot + Vector3(-0.98, 1.6, 0)
	b.rod("dark_steel", head, head + Vector3(0, -0.1, 0), 0.02, 6)
	for s: float in [-1.0, 1.0]:
		b.box(TIMBER_DARK, Vector3(0.13, 0.17, 0.018), KitMesh.xf(head + Vector3(0, -0.15, s * 0.032)), 0.008)
	b.cyl("brass", 0.05, 0.04, KitMesh.xf(head + Vector3(0, -0.15, -0.02), Vector3(90, 0, 0)), 0.008, 14)
	# The drum with its crank on the inboard side, and the line up along the arm.
	var drum: Vector3 = foot + Vector3(0.13, 0.62, 0)
	b.box("dark_steel", Vector3(0.16, 0.05, 0.2), KitMesh.xf(foot + Vector3(0.07, 0.48, 0)), 0.01)
	for s: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(0.12, 0.26, 0.02), KitMesh.xf(drum + Vector3(-0.01, -0.04, s * 0.11)), 0.008)
		b.cyl("brass", 0.105, 0.014, KitMesh.xf(drum + Vector3(0, 0, s * 0.088 - 0.007), Vector3(90, 0, 0)), 0.004, 18)
	b.cyl(ROPE, 0.08, 0.16, KitMesh.xf(drum + Vector3(0, 0, -0.08), Vector3(90, 0, 0)), 0.01, 14)
	for k: int in 6:
		b.cyl("paint:#8a7550", 0.083, 0.008, KitMesh.xf(drum + Vector3(0, 0, -0.066 + 0.025 * k), Vector3(90, 0, 0)), 0.002, 14)
	b.rod("dark_steel", drum + Vector3(0, 0, 0.11), drum + Vector3(0, 0, 0.18), 0.016, 6)
	b.rod("dark_steel", drum + Vector3(0, 0, 0.18), drum + Vector3(0.13, 0.13, 0.18), 0.013, 6)
	b.cyl(TIMBER, 0.02, 0.1, KitMesh.xf(drum + Vector3(0.13, 0.13, 0.18), Vector3(90, 0, 0)), 0.006, 8)
	var line := PackedVector3Array([drum + Vector3(-0.02, 0.08, 0)])
	for k: int in range(2, 10):
		line.append(arm[k] + (arm[k] - (foot + Vector3(-0.92, 1.05, 0))).normalized() * 0.075)
	line.append_array([head + Vector3(-0.02, -0.09, 0), head + Vector3(-0.05, -0.15, 0), head + Vector3(-0.05, -0.42, 0)])
	b.tube(ROPE, line, 0.014, 6, 0.0)
	b.tube("brass", PackedVector3Array([head + Vector3(-0.05, -0.4, 0), head + Vector3(-0.05, -0.48, 0), head + Vector3(-0.02, -0.54, 0), head + Vector3(0.03, -0.51, 0), head + Vector3(0.025, -0.47, 0)]), 0.011, 6, 0.02)
	# A coil of spare line on the other side.
	for k: int in 4:
		b.tube(ROPE, _ring(Vector3(0.78, DECK + 0.025 + 0.042 * k, -3.2), 0.17 - 0.012 * (k % 2), 14), 0.024, 6, 0.0)
	if bell_aboard:
		_tin_box(b, KitMesh.xf(Vector3(-0.42, DECK, -3.14), Vector3(0, 172, 0)))
		# A folded cloth under the bell: it has been knocked about enough.
		b.box(CANVAS, Vector3(0.62, 0.05, 0.5), KitMesh.xf(Vector3(0.2, DECK + 0.025, -3.13), Vector3(0, 6, 0)), 0.02, 2)
		var bell: Node3D = ferry_bell(false)
		bell.transform = KitMesh.xf(Vector3(0.2, DECK + 0.05, -3.13), Vector3(0, 172, 0))
		root.add_child(bell)
	_done(root, b)
	return root


## The purser's box: black tin with brass corners, still locked, still dry.
static func _tin_box(b: KitMesh.Builder, at: Transform3D) -> void:
	b.box("paint:#26332f", Vector3(0.42, 0.2, 0.28), at * KitMesh.xf(Vector3(0, 0.1, 0)), 0.014)
	b.box("paint:#31423c", Vector3(0.435, 0.06, 0.295), at * KitMesh.xf(Vector3(0, 0.22, 0)), 0.016)
	b.box(YELLOW, Vector3(0.3, 0.008, 0.004), at * KitMesh.xf(Vector3(0, 0.15, 0.141)), 0.001)
	b.box(YELLOW, Vector3(0.3, 0.008, 0.004), at * KitMesh.xf(Vector3(0, 0.05, 0.141)), 0.001)
	for x: float in [-0.19, 0.19]:
		for z: float in [-0.12, 0.12]:
			b.box("brass", Vector3(0.05, 0.05, 0.05), at * KitMesh.xf(Vector3(x * 1.02, 0.025, z * 1.02)), 0.01)
			b.box("brass", Vector3(0.05, 0.04, 0.05), at * KitMesh.xf(Vector3(x * 1.045, 0.235, z * 1.06)), 0.01)
	b.box("brass", Vector3(0.07, 0.09, 0.014), at * KitMesh.xf(Vector3(0, 0.185, 0.149)), 0.005)
	b.cyl("dark_steel", 0.009, 0.006, at * KitMesh.xf(Vector3(0, 0.17, 0.154), Vector3(90, 0, 0)), 0.002, 8)
	b.tube("brass", PackedVector3Array([at * Vector3(-0.09, 0.25, 0), at * Vector3(-0.08, 0.3, 0), at * Vector3(0.08, 0.3, 0), at * Vector3(0.09, 0.25, 0)]), 0.01, 6, 0.03)


# ---- the bell --------------------------------------------------------------------------------

## The Marigold's bell, standing on its lip at y = 0. "Swing" turns about the pin at its top.
static func ferry_bell(clean: bool) -> Node3D:
	var root := Node3D.new()
	var swing := Node3D.new()
	swing.name = "Swing"
	swing.position.y = BELL_M
	root.add_child(swing)
	var b := KitMesh.Builder.new(5540, {}, "restored")
	var key: String = "brass" if clean else "brass_old"
	var t := Transform3D(Basis(), Vector3(0, -BELL_M, 0))
	# One outline: up the inside, over the lip, up the outside.
	var wall := PackedVector3Array([Vector3(0, 0.385, 0), Vector3(0.1, 0.375, 0), Vector3(0.125, 0.32, 0), Vector3(0.14, 0.2, 0), Vector3(0.165, 0.1, 0), Vector3(0.21, 0.02, 0), Vector3(0.232, 0.002, 0),
		Vector3(0.248, 0.0, 0), Vector3(0.256, 0.01, 0), Vector3(0.252, 0.028, 0), Vector3(0.222, 0.066, 0), Vector3(0.196, 0.115, 0), Vector3(0.18, 0.18, 0), Vector3(0.17, 0.25, 0), Vector3(0.162, 0.32, 0), Vector3(0.15, 0.37, 0), Vector3(0.122, 0.405, 0), Vector3(0.07, 0.425, 0), Vector3(0, 0.43, 0)])
	b.add(key, KitMesh.lathe(wall, 32), t)
	for ring: Array in [[0.2, 0.118], [0.187, 0.155], [0.166, 0.322], [0.16, 0.345]]:
		b.tube(key, t * _ring(Vector3(0, ring[1], 0), ring[0], 32), 0.006, 6, 0.0)
	# The crown it hangs by.
	b.cyl(key, 0.05, 0.03, t * KitMesh.xf(Vector3(0, 0.42, 0)), 0.008, 16)
	var crown := PackedVector3Array()
	for k: int in 11:
		var a: float = PI * k / 10.0
		crown.append(t * Vector3(cos(a) * 0.042, 0.45 + sin(a) * 0.1, 0))
	b.tube(key, crown, 0.016, 8, 0.0)
	# The clapper and its lanyard.
	b.rod("dark_steel", t * Vector3(0, 0.38, 0), t * Vector3(0, 0.07, 0), 0.012, 6)
	b.add("dark_steel", _ball(0.042), t * KitMesh.xf(Vector3(0, 0.06, 0)))
	if clean:
		b.tube(CREAM, PackedVector3Array([t * Vector3(0, 0.03, 0), t * Vector3(0, -0.13, 0)]), 0.012, 6, 0.0)
		for y: float in [-0.02, -0.08, -0.14]:
			b.add(CREAM, _ball(0.022), t * KitMesh.xf(Vector3(0, y, 0)))
	b.add("paint:#3a2a18" if clean else "paint:#1b2f2a", _bell_name(), t)
	_done(swing, b)
	return root


## "MARIGOLD" bent around the bell's waist: letters in the metal, not a label in front of it.
static func _bell_name() -> Array:
	if _made.has("name"):
		return _made["name"]
	var glyph := TextMesh.new()
	glyph.text = "MARIGOLD"
	glyph.font = UITheme.face("bold", 1)
	glyph.font_size = 48
	glyph.pixel_size = 0.05 / 35.0
	glyph.depth = 0.01
	glyph.curve_step = 2.0
	var arrays: Array = glyph.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var c := PackedColorArray()
	for i: int in v.size():
		var y: float = 0.238 + v[i].y
		var a: float = v[i].x / 0.172
		var r: float = lerpf(0.18, 0.162, (y - 0.18) / 0.14) + v[i].z - 0.0015
		v[i] = Vector3(sin(a) * r, y, cos(a) * r)
		n[i] = n[i].rotated(Vector3.UP, a)
		c.append(Color(0, 1, 0.5))
	_made["name"] = [v, n, c, arrays[Mesh.ARRAY_TEX_UV], arrays[Mesh.ARRAY_INDEX]]
	return _made["name"]


## Where the bell comes home to: a roofed frame for the dock's deck, with the passenger list below it.
static func bell_frame(hung: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5550, {}, "restored")
	for x: float in [-0.66, 0.66]:
		b.box(TIMBER_DARK, Vector3(0.14, 0.1, 0.8), KitMesh.xf(Vector3(x, 0.05, 0)), 0.015)
		b.box(TIMBER, Vector3(0.12, 2.2, 0.12), KitMesh.xf(Vector3(x, 1.15, 0)), 0.018)
		for s: float in [-1.0, 1.0]:
			b.rod(TIMBER, Vector3(x, 0.1, s * 0.34), Vector3(x, 0.6, s * 0.04), 0.035, 6)
		var brace: float = signf(x)
		b.rod(TIMBER, Vector3(x - brace * 0.04, 1.72, 0), Vector3(x - brace * 0.34, 2.02, 0), 0.035, 6)
	b.box(TIMBER, Vector3(1.6, 0.13, 0.13), KitMesh.xf(Vector3(0, 2.08, 0)), 0.018)
	# A small roof in the ferry's colours.
	for s: float in [-1.0, 1.0]:
		for row: int in 3:
			b.box(FERRY_GREEN if row != 1 else "paint:#2b5f4a", Vector3(1.78, 0.03, 0.2), KitMesh.xf(Vector3(0, 2.42 - 0.085 * row, s * (0.08 + 0.15 * row)), Vector3(s * 30, 0, 0)), 0.008)
	b.box(CREAM, Vector3(1.82, 0.05, 0.09), KitMesh.xf(Vector3(0, 2.475, 0)), 0.014)
	for x: float in [-0.66, 0.66]:
		b.add(CREAM, _plate(PackedVector2Array([Vector2(-0.3, 0), Vector2(0.3, 0), Vector2(0, 0.24)]), 0.05), KitMesh.xf(Vector3(x, 2.16, 0), Vector3(0, 90, 0)))
	# The hook, and the board.
	b.cyl("brass", 0.045, 0.02, KitMesh.xf(Vector3(0, 1.995, 0)), 0.006, 14)
	b.tube("brass", PackedVector3Array([Vector3(0, 2.0, 0), Vector3(0, 1.95, 0), Vector3(0, 1.915, 0.03), Vector3(0, 1.88, 0.0), Vector3(0, 1.9, -0.03)]), 0.012, 7, 0.02)
	b.box(TIMBER_DARK, Vector3(1.22, 0.72, 0.05), KitMesh.xf(Vector3(0, 0.82, 0.0)), 0.012)
	b.box("paint:#b98f5c", Vector3(1.1, 0.6, 0.02), KitMesh.xf(Vector3(0, 0.82, 0.024)), 0.006)
	for s: float in [-1.0, 1.0]:
		b.box(FERRY_GREEN, Vector3(1.24, 0.06, 0.05), KitMesh.xf(Vector3(0, 0.82 + s * 0.335, 0.025)), 0.01)
		b.box(FERRY_GREEN, Vector3(0.06, 0.73, 0.05), KitMesh.xf(Vector3(s * 0.59, 0.82, 0.025)), 0.01)
	if hung:
		for s: float in [-1.0, 1.0]:
			var sheet: Transform3D = KitMesh.xf(Vector3(s * 0.235, 0.795, 0.037), Vector3(0, 0, s * -0.8))
			b.box("paint:#e9dcba", Vector3(0.4, 0.5, 0.004), sheet, 0.001)
			b.add("page", KitMesh.quad(Vector2(0.38, 0.48)), sheet * KitMesh.xf(Vector3(0, 0, 0.004)))
			b.cyl("brass", 0.013, 0.014, sheet * KitMesh.xf(Vector3(0, 0.232, 0.002), Vector3(90, 0, 0)), 0.004, 10)
	else:
		for x: float in [-0.235, 0.235]:
			b.cyl("brass", 0.013, 0.014, KitMesh.xf(Vector3(x, 1.03, 0.034), Vector3(90, 0, 0)), 0.004, 10)
	_done(root, b)
	if hung:
		var bell: Node3D = ferry_bell(true)
		bell.position.y = 1.9 - BELL_M
		root.add_child(bell)
	root.add_child(_solid(Vector3(1.5, 2.2, 0.36), KitMesh.xf(Vector3(0, 1.1, 0))))
	return root
