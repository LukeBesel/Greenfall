extends RefCounted
## What Anvil's marks, the gate of Cinder Gate (gate_mark.gd), are built from: iron, brick, cinders, steel leaves and
## the tools that hang on them. All in code, few triangles, metres, Y up.

const GLOW: Shader = preload("res://planet/planets/anvil/job_glow.gdshader")

const IRON := "paint:#4a4744"
const DARK := "paint:#2f2d2c"
const RUST := "paint:#7d4630"
const COPPER := "paint:#b0713f"
const BRASS := "paint:#c79a45"
const CREAM := "paint:#e9dfc6"
const RED := "paint:#b8402c"
const SOIL := "dirt"
const TREE_Z: float = -5.8
## The fruit hangs on the same branches even if the two marks stream in separately.
const BOUGHS: Array[Vector3] = [
	Vector3(-1.02, 2.34, 0.12), Vector3(0.92, 2.48, 0.28),
	Vector3(-0.19, 2.6, -0.76), Vector3(0.14, 2.78, 0.74), Vector3(-0.14, 3.28, -0.03)
]
const BARK := "wood:#6b4a33"
const TIMBER := "wood:#8a6a48"
const APPLE := "paint:#d0392b"
const LEAF: Array[String] = ["paint:#7c9a86", "paint:#93a9a2", "paint:#a8895c"]  # steel that went green, plain, and copper
const BLOOM: Array[String] = ["paint:#f2e6b8", "paint:#e8894a", "paint:#c96a8a"]
const EMBER := "trim:#ff6a1e"
const FIRE := Color(1.0, 0.5, 0.2)
const SEE_M: float = 160.0
const OWN: Array[String] = ["brick", "cobble", "cinder", "iron"]  # AnvilHubs.mat

static var _glow_mat: ShaderMaterial


## Keep the same silhouettes and joints on Low. The fine bevels and rounded bends
## are only visible up close. KitMesh.commit also schedules AutoLod on larger surfaces.
class LightBuilder extends KitMesh.Builder:
	func box(key: String, size: Vector3, t: Transform3D = Transform3D.IDENTITY, _bevel: float = -1.0, _seg: int = 1) -> void:
		add(key, AnvilOutskirts.plain_box(size), t)

	func cyl(key: String, radius: float, height: float, t: Transform3D = Transform3D.IDENTITY, _bevel: float = -1.0, sides: int = 16) -> void:
		add(key, AnvilOutskirts.plain_cyl(radius, height, clampi(roundi(sides * 0.55), 5, 10)), t)

	func rod(key: String, a: Vector3, b: Vector3, radius: float, sides: int = 8) -> void:
		var d: Vector3 = b - a
		if d.length() > 0.0001:
			add(key, AnvilOutskirts.plain_cyl(radius, d.length(), mini(sides, 5)), KitMesh.look_y(a, d))

	func tube(key: String, pts: PackedVector3Array, radius: float, sides: int = 8, _bend: float = 0.0) -> void:
		add(key, KitMesh.sweep(pts, radius, mini(sides, 5)))


static func low() -> bool:
	return Settings.quality == Settings.Quality.LOW


static func builder(n: int) -> KitMesh.Builder:
	if low():
		var b := LightBuilder.new()
		b.rng.seed = 8700 + n * 7
		return b
	return KitMesh.Builder.new(8700 + n * 7, {}, "repaired")


static func mesh(b: KitMesh.Builder, under: Node3D, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mi.visibility_range_end = 90.0 if low() else SEE_M
	if low() or not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var made := mi.mesh as ArrayMesh
	for i: int in made.get_surface_count():
		var key: String = made.surface_get_name(i)
		if key in OWN:
			mi.set_surface_override_material(i, AnvilHubs.mat(key))
		elif key == "trim":
			mi.set_surface_override_material(i, glow())
	under.add_child(mi)
	return mi


static func glow() -> ShaderMaterial:
	if _glow_mat == null:
		_glow_mat = ShaderMaterial.new()
		_glow_mat.shader = GLOW
	return _glow_mat


## A glow of its own, to be turned up and down ("energy").
static func own_glow(mi: MeshInstance3D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.set_shader_parameter("energy", 1.1)
	for i: int in mi.mesh.get_surface_count():
		if (mi.mesh as ArrayMesh).surface_get_name(i) == "trim":
			mi.set_surface_override_material(i, m)
	return m


## A small lamp without shadows, gone when Lumi is far.
static func lamp(color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 20.0
	return l


## Words on something, facing +Z: at most `high` metres a line and `wide` metres long. `text` is through tr().
static func words(text: String, under: Node3D, pos: Vector3, high: float, wide: float, ink: Color, rot: Vector3 = Vector3.ZERO) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.font = UITheme.face("bold", 1)
	l.font_size = 64
	l.outline_size = 0
	l.modulate = ink
	l.double_sided = false
	l.shaded = true
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.visibility_range_end = 32.0 if low() else 60.0
	var long: float = 1.0
	for line: String in text.split("\n"):
		long = maxf(long, l.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x)
	l.pixel_size = minf(high / 64.0, wide / long)
	l.position = pos
	l.rotation = rot
	under.add_child(l)
	return l


# --- Shapes ------------------------------------------------------------------------------------------------

static func ball(b: KitMesh.Builder, key: String, pos: Vector3, r: float, sides: int = 12) -> void:
	var steps: int = 3 if low() else 6
	b.add(key, KitMesh.lathe(KitMesh.arc(Vector2.ZERO, r, -90.0, 90.0, steps, 0.0), mini(6, sides) if low() else sides), KitMesh.xf(pos))


## A heap of cinders, r metres wide to each side.
static func heap(b: KitMesh.Builder, pos: Vector3, r: float, high: float, k: int = 0) -> void:
	# Full slag hills are 1,456 triangles each. These little heaps settle almost flat.
	var lobes: int = 1 if low() else 4
	for i: int in lobes:
		var angle: float = k * 1.7 + i * TAU / 3.0
		var offset := Vector3(cos(angle), 0, sin(angle)) * (0.0 if i == 0 else r * 0.56)
		var shape := Vector3(r, high * 1.55, r) * (1.0 if i == 0 else 0.53)
		b.add("cinder", KitMesh.pebble((k + i) % 5), Transform3D(Basis(Vector3.UP, angle).scaled(shape), pos + offset))


static func stones(b: KitMesh.Builder, key: String, spots: Array[Vector3], size: float) -> void:
	for k: int in spots.size():
		b.add(key, KitMesh.pebble(k % 5), Transform3D(Basis(Vector3.UP, k * 2.1).scaled(Vector3.ONE * size * (0.75 + 0.2 * (k % 3))), spots[k]))


## A leaf cut from sheet steel: a thin diamond, `size` metres long, its stalk at `t`'s origin, its tip along +Y.
static func leaf(b: KitMesh.Builder, key: String, t: Transform3D, size: float) -> void:
	b.add(key, AnvilOutskirts.plain_box(Vector3(0.7, 0.7, 0.03)), t * Transform3D(Basis(Vector3.BACK, PI * 0.25).scaled(Vector3(size * 0.62, size, size)), Vector3(0.0, size * 0.5, 0.0)))


## One post of the gate: brick on a stone foot, a cap, a ball of black slag glass. Its foot is y = 0. `inner`: +1 when
## the gate hangs on its +X side, -1 on its -X side.
static func post(b: KitMesh.Builder, inner: float) -> void:
	b.box_on("concrete", Vector3(1.04, 0.9, 1.04), Vector3(0, -0.6, 0))
	b.box("brick", Vector3(0.84, 1.9, 0.84), KitMesh.xf(Vector3(0, 1.25, 0)), 0.02)
	b.box_on("concrete", Vector3(1.0, 0.14, 1.0), Vector3(0, 2.2, 0))
	b.box_on("concrete", Vector3(0.7, 0.1, 0.7), Vector3(0, 2.34, 0))
	ball(b, "paint:#24222c", Vector3(0, 2.68, 0), 0.27)
	for y: float in [0.5, 1.62]:  # what the gate hung on
		b.box("steel", Vector3(0.12, 0.1, 0.14), KitMesh.xf(Vector3(inner * 0.44, y, 0)), 0.01)
		b.cyl("steel", 0.022, 0.2, KitMesh.xf(Vector3(inner * 0.48, y, 0)), 0.004, 8)


## What is left of the garden wall beside a post: it steps down, away from the gate (`out`: +1 or -1).
static func wall_stub(b: KitMesh.Builder, out: float) -> void:
	for k: int in 3:
		var h: float = [1.5, 1.05, 0.5][k]
		b.box("brick", Vector3(0.62, h + 0.4, 0.44), KitMesh.xf(Vector3(out * (0.72 + 0.6 * k), h * 0.5 - 0.2, 0)), 0.02)
	b.box("brick", Vector3(0.24, 0.12, 0.12), KitMesh.xf(Vector3(out * 2.35, 0.06, 0.35), Vector3(0, 35, 0)), 0.01)
	b.box("brick", Vector3(0.24, 0.12, 0.12), KitMesh.xf(Vector3(out * 2.1, 0.06, -0.42), Vector3(0, -20, 0)), 0.01)


## A leafy bush: the kit's rosettes.
static func bush(b: KitMesh.Builder, pos: Vector3, r: float) -> void:
	KitProps.bush(b, KitMesh.xf(pos), r)


# --- The glass from Blackglass Cut (glass_eye.gd, and in the gate) -------------------------------------------

## The iron ring round a glass, r metres, facing +Z.
static func eye_ring(b: KitMesh.Builder, r: float) -> void:
	var rim := PackedVector3Array()
	var sides: int = 12 if low() else 24
	for i: int in sides + 1:
		var a: float = TAU * i / sides
		rim.append(Vector3(cos(a) * r, sin(a) * r, 0.0))
	b.tube(IRON, rim, r * 0.085, 7)


## Green slag glass: its own material, so that it can be dull first.
static func glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.12, 0.62, 0.36)
	m.roughness = 0.07
	m.metallic_specular = 0.7
	m.emission_enabled = true
	m.emission = Color(0.1, 0.55, 0.3)
	m.emission_energy_multiplier = 0.35
	return m


## A round glass, thicker in the middle, facing +Z and -Z.
static func lens(under: Node3D, r: float, skin: Material) -> MeshInstance3D:
	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = r
	ball_mesh.height = r * 2.0
	ball_mesh.radial_segments = 12 if low() else 24
	ball_mesh.rings = 5 if low() else 10
	var mi := MeshInstance3D.new()
	mi.mesh = ball_mesh
	mi.material_override = skin
	mi.scale = Vector3(1.0, 1.0, 0.24)
	mi.visibility_range_end = 90.0 if low() else SEE_M
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under.add_child(mi)
	return mi
