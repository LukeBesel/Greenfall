extends RefCounted
## What Anvil's marks, the gate of Cinder Gate (gate_mark.gd), are built from: iron, brick, cinders, steel leaves and
## the note an iron bar gives. All in code, few triangles, metres, Y up.

const GLOW: Shader = preload("res://planet/planets/anvil/job_glow.gdshader")

const IRON := "paint:#4a4744"
const DARK := "paint:#2f2d2c"
const RUST := "paint:#7d4630"
const COPPER := "paint:#b0713f"
const BRASS := "paint:#c79a45"
const CREAM := "paint:#e9dfc6"
const RED := "paint:#b8402c"
const SOIL := "paint:#3a2a20"
const BARK := "paint:#6b4a33"
const TIMBER := "wood:#8a6a48"
const APPLE := "paint:#d0392b"
const LEAF: Array[String] = ["paint:#7c9a86", "paint:#93a9a2", "paint:#a8895c"]  # steel that went green, plain, and copper
const BLOOM: Array[String] = ["paint:#f2e6b8", "paint:#e8894a", "paint:#c96a8a"]
const EMBER := "trim:#ff6a1e"
const LAMP := "trim:#ffc27a"
const WARM := Color(1.0, 0.76, 0.46)
const FIRE := Color(1.0, 0.5, 0.2)
const VOICE: String = "an_gate_bar"
const SEE_M: float = 260.0       # as far as a mark is put up
const OWN: Array[String] = ["brick", "cobble", "cinder", "iron", "oxide", "slate"]  # AnvilHubs.mat

static var _glow_mat: ShaderMaterial


static func builder(n: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(8700 + n * 7, {}, "repaired")


static func mesh(b: KitMesh.Builder, under: Node3D, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mi.visibility_range_end = SEE_M
	if not shadow:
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


## The note of an iron bar, made once.
static func voice() -> String:
	if not Audio.has_sound(VOICE):
		var b: PackedFloat32Array = Audio._buf(1.6)
		Audio._strike(b, 0.002, [Vector3(440.0, 1.0, 2.8), Vector3(441.3, 0.3, 3.0), Vector3(1212.6, 0.32, 6.0), Vector3(2377.8, 0.1, 12.0)], 0.002)
		Audio.override(VOICE, [Audio._wav(Audio._fit(b, -9.0, 0.3))])
	return VOICE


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
	l.visibility_range_end = 60.0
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
	b.add(key, KitMesh.lathe(KitMesh.arc(Vector2.ZERO, r, -90.0, 90.0, 6, 0.0), sides), KitMesh.xf(pos))


## A heap of cinders, r metres wide to each side.
static func heap(b: KitMesh.Builder, pos: Vector3, r: float, high: float, k: int = 0) -> void:
	b.add("cinder", AnvilOutskirts.heap_prim(k % 4), Transform3D(Basis(Vector3.UP, k * 1.7).scaled(Vector3(r, high / 0.9, r)), pos))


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
	for i: int in 25:
		rim.append(Vector3(cos(TAU * i / 24.0) * r, sin(TAU * i / 24.0) * r, 0.0))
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
	ball_mesh.radial_segments = 24
	ball_mesh.rings = 10
	var mi := MeshInstance3D.new()
	mi.mesh = ball_mesh
	mi.material_override = skin
	mi.scale = Vector3(1.0, 1.0, 0.24)
	mi.visibility_range_end = SEE_M
	under.add_child(mi)
	return mi
