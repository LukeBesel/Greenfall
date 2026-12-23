extends RefCounted
## What belongs to carrying the flame before the big wind (wind_flame.gd): the covered storm hearth,
## the storm lamps, the taper Lumi carries, the windbreaks and the flame itself. y = 0 is the
## ground; a windbreak stands along X, square to the wind, which blows toward -Z: its lee is there.

const TideProps := preload("res://planet/planets/tidewell/tide_props.gd")
const TIMBER := "paint:#8f6a47"
const TIMBER_DARK := "paint:#664a33"
const WITHY := "paint:#9a7b52"
const WITHY_DARK := "paint:#77593a"
const ROPE := "paint:#a08a60"
const ENAMEL := "paint:#28544e"
const COPPER := "paint:#a8643c"
const CREAM := "paint:#cfc6ae"
const HULL := "paint:#3f5f70"
const HULL_WORN := "paint:#587383"

const STONE := Color(1.12, 1.07, 0.98)

const BREAK_W: float = 2.5
const BREAK_H: float = 1.3
const FOOT_R: float = 0.5        # a lamp's stone foot
const HEARTH_R: float = 0.55
const SECTIONS: int = 14         # of the old boat's planks
const LAMP_FLAME_Y: float = 1.84
const TAPER_M: float = 0.5       # from the hand up to the flame

## A flame: a quad that stands on its origin, turns to the camera and leans with `lean` (world,
## in flame heights). `stir` 0..1: how much it flickers.
const FLAME_CODE := "shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 lean = vec3(0.0);
uniform float stir = 0.2;
uniform float seed = 0.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	float tall = length(MODEL_MATRIX[1].xyz);
	vec3 side = normalize(cross(up, CAMERA_POSITION_WORLD - foot));
	float h = VERTEX.y;
	float sway = (noise(vec2(TIME * 1.7 + seed, h * 1.5)) - 0.5) * h * (0.12 + 0.3 * stir);
	vec3 at = foot + side * (VERTEX.x * length(MODEL_MATRIX[0].xyz) + sway * tall);
	at += up * h * tall * (1.0 - 0.45 * min(length(lean), 1.0)) + lean * pow(h, 1.35) * tall;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float h = 1.0 - UV.y;
	float n = noise(vec2(UV.x * 3.0 + seed, h * 2.6 - TIME * 2.1));
	float x = abs(UV.x - 0.5) * 2.0 + (n - 0.5) * 0.35 * h;
	float w = 1.32 * pow(h + 0.02, 0.45) * pow(max(1.0 - h, 0.0), 0.85);
	float body = 1.0 - smoothstep(w * 0.55, w, x);
	float core = 1.0 - smoothstep(0.0, w * 0.62, x + h * 0.35);
	vec3 tint = mix(vec3(1.0, 0.3, 0.03), vec3(1.0, 0.62, 0.16), body);
	tint = mix(tint, vec3(1.0, 0.9, 0.6), core);
	ALBEDO = mix(tint, vec3(0.35, 0.5, 0.9), (1.0 - smoothstep(0.0, 0.14, h)) * 0.45);
	ALPHA = body * smoothstep(0.0, 0.05, h) * 0.96;
}"

## Beach grass: every blade bends down the wind by what reaches it (UV2.x: 1 in the open, 0 in the
## lee), so the still air behind a windbreak shows.
const GRASS_CODE := "shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform float gust = 0.0;
uniform float moves = 1.0;

void vertex() {
	float h = UV.y;
	float wave = sin(TIME * 5.0 + VERTEX.x * 3.0 + VERTEX.z * 2.0) * 0.12 * moves;
	float bend = UV2.x * gust * (0.75 + wave) + sin(TIME * 1.3 + VERTEX.x * 4.0) * 0.03 * moves;
	VERTEX.z -= bend * h * h * 0.5;
	VERTEX.y -= bend * bend * h * h * 0.22;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
}"

static var _flame_shader: Shader
static var _grass_mat: ShaderMaterial
static var _dusty: StandardMaterial3D
static var _lit_glass: StandardMaterial3D
static var _shine: StandardMaterial3D


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = 260.0) -> MeshInstance3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	for i: int in mesh.mesh.get_surface_count():
		if (mesh.mesh as ArrayMesh).surface_get_name(i) == "concrete":  # field stone, paler than a foundation
			mesh.set_surface_override_material(i, KitMat.concrete(b.state, STONE))
	root.add_child(mesh)
	return mesh


# --- The flame ------------------------------------------------------------------------------------

static func flame(tall: float, seed_: float, wide: float = 0.6) -> MeshInstance3D:
	if _flame_shader == null:
		_flame_shader = Shader.new()
		_flame_shader.code = FLAME_CODE
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.center_offset = Vector3(0, 0.5, 0)
	quad.subdivide_depth = 7
	var mat := ShaderMaterial.new()
	mat.shader = _flame_shader
	mat.set_shader_parameter("seed", seed_)
	var out := MeshInstance3D.new()
	out.mesh = quad
	out.material_override = mat
	out.scale = Vector3(tall * wide, tall, tall * wide)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.extra_cull_margin = tall
	out.visibility_range_end = 160.0
	return out


static func light(energy: float, range_m: float) -> OmniLight3D:
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.68, 0.36)
	glow.light_energy = energy
	glow.omni_range = range_m
	glow.omni_attenuation = 1.3
	glow.shadow_enabled = false
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 70.0
	glow.distance_fade_length = 25.0
	return glow


# --- The taper ------------------------------------------------------------------------------------

## An ash stick with a waxed rope head in an iron cup. The hand is at y = 0.
static func taper() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5601, {}, "restored")
	b.rod(TIMBER, Vector3(0, -0.17, 0), Vector3(0, TAPER_M - 0.13, 0), 0.02, 6)
	b.cyl(ROPE, 0.027, 0.1, KitMesh.xf(Vector3(0, -0.05, 0)), 0.006, 8)
	var cup := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.024, 0, 0), Vector3(0.03, 0.02, 1), Vector3(0.046, 0.075, 1), Vector3(0.04, 0.078, 0), Vector3(0, 0.06, 0)])
	b.add("dark_steel", KitMesh.lathe(cup, 10), KitMesh.xf(Vector3(0, TAPER_M - 0.15, 0)))
	var head := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.036, 0, 0), Vector3(0.043, 0.03, 0), Vector3(0.036, 0.075, 0), Vector3(0.015, 0.1, 0), Vector3(0, 0.105, 0)])
	b.add("paint:#4b3b2b", KitMesh.lathe(head, 10), KitMesh.xf(Vector3(0, TAPER_M - 0.09, 0)))
	_done(root, b, 90.0)
	return root


# --- The hearth -----------------------------------------------------------------------------------

## An iron fire drum on a ring of stones. Its cowl turns its back to the wind; the fire shows in
## the lee. A can of tapers stands beside it.
static func hearth() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5602, {}, "restored")
	b.cyl("concrete", 0.66, 0.14, KitMesh.xf(Vector3(0, -0.05, 0)), 0.04, 9)
	for k: int in 9:
		var a: float = TAU * (k + 0.3 * b.rng.randf()) / 9.0
		_stone(b, Vector3(cos(a) * 0.6, 0.1, sin(a) * 0.6), Vector3(0.3, 0.17, 0.22), -rad_to_deg(a) + 90.0)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.5
		b.rod("dark_steel", Vector3(cos(a) * 0.42, 0.08, sin(a) * 0.42), Vector3(cos(a) * 0.3, 0.5, sin(a) * 0.3), 0.035, 6)
	# The bowl, with a rolled rim.
	var bowl := PackedVector3Array([Vector3(0, 0.36, 0), Vector3(0.2, 0.37, 0), Vector3(0.34, 0.46, 0), Vector3(0.4, 0.6, 0),
		Vector3(0.43, 0.62, 1), Vector3(0.43, 0.65, 1), Vector3(0.39, 0.66, 1), Vector3(0.36, 0.6, 0), Vector3(0, 0.55, 0)])
	b.add("dark_steel", KitMesh.lathe(bowl, 20), Transform3D.IDENTITY)
	for k: int in 7:
		var a: float = TAU * k / 7.0
		b.add("paint:#2a2422", KitMesh.pebble(k), Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * 0.1), Vector3(cos(a) * 0.2, 0.57, sin(a) * 0.2)))
	b.cyl("trim:#ff6a1c", 0.24, 0.05, KitMesh.xf(Vector3(0, 0.55, 0)), 0.02, 12)
	# The cowl: three quarters of a drum, open toward the lee (-Z), under a cone and a small cap.
	var wall := PackedVector3Array([Vector3(0.4, 0.64, 1), Vector3(0.4, 1.12, 1), Vector3(0.37, 1.12, 1), Vector3(0.37, 0.64, 1)])
	b.add("dark_steel", KitMesh.lathe(wall, 18, 230.0), KitMesh.xf(Vector3.ZERO, Vector3(0, 25, 0)))
	for s: float in [-1.0, 1.0]:
		var a: float = deg_to_rad(-90.0 + s * 65.0)
		b.rod("steel", Vector3(cos(a) * 0.385, 0.64, sin(a) * 0.385), Vector3(cos(a) * 0.385, 1.14, sin(a) * 0.385), 0.022, 6)
	var hood := PackedVector3Array([Vector3(0.36, 1.08, 0), Vector3(0.48, 1.08, 1), Vector3(0.48, 1.11, 1), Vector3(0.14, 1.33, 0), Vector3(0.12, 1.33, 1), Vector3(0.12, 1.5, 1), Vector3(0, 1.5, 0)])
	b.add("dark_steel", KitMesh.lathe(hood, 20), Transform3D.IDENTITY)
	b.cyl(COPPER, 0.19, 0.05, KitMesh.xf(Vector3(0, 1.54, 0)), 0.02, 14)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		b.rod("dark_steel", Vector3(cos(a) * 0.1, 1.46, sin(a) * 0.1), Vector3(cos(a) * 0.12, 1.56, sin(a) * 0.12), 0.012, 5)
	var band := PackedVector3Array([Vector3(0.485, 1.083, 0), Vector3(0.49, 1.083, 0), Vector3(0.49, 1.107, 0), Vector3(0.485, 1.107, 0)])
	b.add(COPPER, KitMesh.lathe(band, 20), Transform3D.IDENTITY)
	# The tapers.
	b.cyl(ENAMEL, 0.12, 0.3, KitMesh.xf(Vector3(0.82, 0.0, -0.28)), 0.02, 12)
	for k: int in 5:
		var a: float = TAU * k / 5.0
		var foot := Vector3(0.82 + cos(a) * 0.05, 0.1, -0.28 + sin(a) * 0.05)
		var tip: Vector3 = foot + Vector3(cos(a) * 0.09, 0.5, sin(a) * 0.09)
		b.rod(TIMBER, foot, tip, 0.016, 5)
		b.cyl("paint:#4b3b2b", 0.03, 0.09, KitMesh.look_y(tip - (tip - foot).normalized() * 0.02, tip - foot), 0.012, 7)
	_done(root, b)
	for k: int in 3:
		var fire: MeshInstance3D = flame([0.46, 0.34, 0.28][k], 3.7 * k, 0.85)
		fire.name = "Fire%d" % k
		fire.position = Vector3([-0.03, 0.13, -0.14][k], 0.55, [0.04, -0.02, -0.08][k])
		root.add_child(fire)
	var glow: OmniLight3D = light(1.5, 6.0)
	glow.position = Vector3(0, 0.95, -0.7)
	root.add_child(glow)
	root.add_child(_solid_round(HEARTH_R, 1.4))
	return root


# --- The lamp -------------------------------------------------------------------------------------

## A hurricane lantern on an oak post with a stone foot.
static func lamp(lit: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5603, {}, "restored" if lit else "repaired")
	b.cyl("concrete", FOOT_R + 0.06, 0.3, KitMesh.xf(Vector3(0, -0.14, 0), Vector3(0, 22.5, 0)), 0.035, 8)
	b.cyl("concrete", FOOT_R - 0.08, 0.2, KitMesh.xf(Vector3(0, 0.15, 0), Vector3(0, 22.5, 0)), 0.035, 8)
	b.cyl("concrete", 0.26, 0.14, KitMesh.xf(Vector3(0, 0.34, 0), Vector3(0, 22.5, 0)), 0.03, 8)
	b.box(TIMBER_DARK, Vector3(0.15, 1.06, 0.15), KitMesh.xf(Vector3(0, 0.95, 0)), 0.02)
	for y: float in [0.52, 1.36]:
		b.box("dark_steel", Vector3(0.175, 0.07, 0.175), KitMesh.xf(Vector3(0, y, 0)), 0.012)
	# Four iron brackets carry the shelf the lantern stands on.
	for k: int in 4:
		var turn := Basis(Vector3.UP, TAU * k / 4.0)
		b.tube("dark_steel", PackedVector3Array([turn * Vector3(0.08, 1.2, 0), turn * Vector3(0.13, 1.33, 0), turn * Vector3(0.23, 1.38, 0), turn * Vector3(0.24, 1.47, 0)]), 0.014, 6, 0.06)
	b.cyl("dark_steel", 0.27, 0.04, KitMesh.xf(Vector3(0, 1.47, 0)), 0.012, 16)
	# The oil font, the burner, the two air pipes and the chimney.
	var font := PackedVector3Array([Vector3(0, 1.51, 0), Vector3(0.2, 1.51, 1), Vector3(0.215, 1.53, 1), Vector3(0.215, 1.6, 0), Vector3(0.18, 1.655, 0), Vector3(0.12, 1.675, 0), Vector3(0.115, 1.71, 1), Vector3(0.13, 1.72, 1), Vector3(0.13, 1.735, 1), Vector3(0, 1.735, 0)])
	b.add(ENAMEL, KitMesh.lathe(font, 20), Transform3D.IDENTITY)
	b.cyl(COPPER, 0.035, 0.03, KitMesh.xf(Vector3(0.0, 1.62, 0.17), Vector3(35, 0, 0)), 0.008, 10)
	var top := PackedVector3Array([Vector3(0, 2.07, 0), Vector3(0.13, 2.07, 1), Vector3(0.135, 2.1, 1), Vector3(0.21, 2.12, 1), Vector3(0.21, 2.14, 1), Vector3(0.1, 2.22, 0), Vector3(0.095, 2.3, 0), Vector3(0.13, 2.31, 1), Vector3(0.13, 2.33, 1), Vector3(0.05, 2.38, 0), Vector3(0, 2.385, 0)])
	b.add(ENAMEL, KitMesh.lathe(top, 20), Transform3D.IDENTITY)
	for s: float in [-1.0, 1.0]:
		b.tube(ENAMEL, PackedVector3Array([Vector3(s * 0.17, 1.6, 0), Vector3(s * 0.26, 1.68, 0), Vector3(s * 0.26, 2.08, 0), Vector3(s * 0.16, 2.17, 0), Vector3(s * 0.08, 2.2, 0)]), 0.022, 7, 0.09)
	# Its wire guard and the bail.
	for y: float in [1.82, 1.96]:
		b.tube("steel", _ring(0.168, y), 0.007, 5, 0.0)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		b.tube("steel", PackedVector3Array([out * 0.12 + Vector3(0, 1.73, 0), out * 0.17 + Vector3(0, 1.82, 0), out * 0.17 + Vector3(0, 1.96, 0), out * 0.12 + Vector3(0, 2.08, 0)]), 0.007, 5, 0.04)
	b.tube("steel", PackedVector3Array([Vector3(-0.21, 2.1, 0), Vector3(-0.19, 2.4, 0), Vector3(0, 2.52, 0), Vector3(0.19, 2.4, 0), Vector3(0.21, 2.1, 0)]), 0.009, 5, 0.1)
	b.cyl(COPPER, 0.05, 0.035, KitMesh.xf(Vector3(0, 1.735, 0)), 0.01, 10)
	_done(root, b, 420.0)
	root.add_child(_glass(lit))
	if lit:
		var fire: MeshInstance3D = flame(0.24, 1.3)
		fire.name = "Fire0"
		fire.position = Vector3(0, 1.765, 0)
		root.add_child(fire)
		root.add_child(_halo())
		var glow: OmniLight3D = light(1.8, 10.0)
		glow.position = Vector3(0, LAMP_FLAME_Y + 0.05, 0)
		root.add_child(glow)
	root.add_child(_solid_round(FOOT_R - 0.04, 2.2))
	return root


## The soft shine round a lit lamp: it carries further than the light on the ground.
static func _halo() -> MeshInstance3D:
	if _shine == null:
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
		fade.colors = PackedColorArray([Color(1.0, 0.72, 0.36, 0.8), Color(1.0, 0.6, 0.24, 0.4), Color(1.0, 0.5, 0.16, 0.1), Color(1.0, 0.45, 0.1, 0.0)])
		var disc := GradientTexture2D.new()
		disc.gradient = fade
		disc.fill = GradientTexture2D.FILL_RADIAL
		disc.fill_from = Vector2(0.5, 0.5)
		disc.fill_to = Vector2(0.5, 0.0)
		_shine = StandardMaterial3D.new()
		_shine.albedo_texture = disc
		_shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shine.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shine.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_shine.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_shine.disable_receive_shadows = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 1.5
	quad.material = _shine
	var out := MeshInstance3D.new()
	out.mesh = quad
	out.position = Vector3(0, LAMP_FLAME_Y + 0.04, 0)
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.visibility_range_end = 420.0
	return out


static func _ring(r: float, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in 17:
		out.append(Vector3(cos(TAU * k / 16.0) * r, y, sin(TAU * k / 16.0) * r))
	return out


static func _glass(lit: bool) -> MeshInstance3D:
	var chimney := PackedVector3Array([Vector3(0.095, 1.735, 0), Vector3(0.14, 1.79, 0), Vector3(0.155, 1.86, 0), Vector3(0.15, 1.94, 0), Vector3(0.12, 2.02, 0), Vector3(0.105, 2.08, 0)])
	var b := KitMesh.Builder.new(5604, {}, "restored")
	b.add("glass", KitMesh.lathe(chimney, 18), Transform3D.IDENTITY)
	var out := MeshInstance3D.new()
	out.mesh = b.commit()
	if _dusty == null:
		_dusty = StandardMaterial3D.new()
		_dusty.albedo_color = Color(0.47, 0.45, 0.38, 0.86)
		_dusty.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dusty.roughness = 0.75
		_lit_glass = StandardMaterial3D.new()
		_lit_glass.albedo_color = Color(1.0, 0.52, 0.16, 0.38)
		_lit_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lit_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # its own lamp inside would burn it out to white
	out.material_override = _lit_glass if lit else _dusty
	out.visibility_range_end = 420.0
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


# --- The windbreaks -------------------------------------------------------------------------------

static func windbreak(kind: int, seed_: int = 0) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5610 + kind * 20 + seed_, {}, "repaired")
	match kind % 3:
		0: _wattle(b)
		1: _boat(b)
		_: _wall(b)
	_done(root, b)
	root.add_child(_grass(5700 + seed_ * 3 + kind))
	TideProps.solid_box(root, Vector3.ZERO, Basis.IDENTITY, Vector3(0, BREAK_H * 0.5, 0), Vector3(BREAK_W, BREAK_H, 0.4))
	return root


## Hazel rods woven between six stakes, with two props in the lee.
static func _wattle(b: KitMesh.Builder) -> void:
	var stakes: int = 6
	var gap: float = (BREAK_W - 0.1) / (stakes - 1)
	for k: int in stakes:
		var x: float = -BREAK_W * 0.5 + 0.05 + gap * k
		b.rod(TIMBER_DARK, Vector3(x, -0.35, 0), Vector3(x + b.rng.randf_range(-0.03, 0.03), BREAK_H + b.rng.randf_range(0.04, 0.16), 0), 0.036, 6)
	for r: int in 21:
		var y: float = 0.05 + r * 0.06
		var pts := PackedVector3Array()
		for k: int in stakes * 2 - 1:
			var on: bool = k % 2 == 0
			@warning_ignore("integer_division")
			var side: float = 1.0 if (k / 2 + r) % 2 == 0 else -1.0
			pts.append(Vector3(-BREAK_W * 0.5 + 0.05 + gap * 0.5 * k, y + b.rng.randf_range(-0.012, 0.012), side * 0.058 if on else 0.0))
		var over: float = b.rng.randf_range(0.03, 0.13)
		pts.insert(0, pts[0] + Vector3(-over, 0.01, 0))
		pts.append(pts[pts.size() - 1] + Vector3(over, 0.01, 0))
		b.tube(WITHY if r % 3 != 1 else WITHY_DARK, pts, b.rng.randf_range(0.031, 0.037), 5, 0.0)
	for x: float in [-0.72, 0.72]:
		b.rod(TIMBER, Vector3(x, 1.02, -0.05), Vector3(x * 1.05, -0.1, -0.68), 0.034, 6)


## An old clinker rowing boat on its side, keel to the wind, tied to two posts. Its stem is to +X.
static func _boat(b: KitMesh.Builder) -> void:
	var strakes: int = 9
	for i: int in strakes:
		var key: String = CREAM if i == 0 or i == strakes - 1 else HULL if i % 3 != 1 else HULL_WORN
		var edges: Array[PackedVector3Array] = []
		for e: Array in [[i, 0.0], [i + 1, 0.0], [i + 1, 0.022], [i, 0.022]]:
			var line := PackedVector3Array()
			# Toward the keel each plank lies over the one before it.
			var lap: float = 0.014 * absf(int(e[0]) - strakes * 0.5) / strakes
			var over: float = 0.012 if absf(int(e[0]) - strakes * 0.5) < absf(2 * i + 1 - int(e[0]) - strakes * 0.5) else -0.006
			for k: int in SECTIONS + 1:
				line.append(_hull_at(float(k) / SECTIONS, PI * int(e[0]) / strakes, -float(e[1]) + over + lap))
			edges.append(line)
		_plank(b, key, edges)
	for f: float in [0.0, PI]:  # the rails
		var rail := PackedVector3Array()
		for k: int in SECTIONS + 1:
			rail.append(_hull_at(float(k) / SECTIONS, f, 0.004))
		b.tube(TIMBER, rail, 0.03, 6, 0.0)
	var keel := PackedVector3Array()
	for k: int in SECTIONS + 1:
		keel.append(_hull_at(float(k) / SECTIONS, PI * 0.5, 0.022))
	b.tube(TIMBER_DARK, keel, 0.034, 6, 0.0)
	b.rod(TIMBER_DARK, _hull_at(1.0, PI * 0.5, 0.03), Vector3(BREAK_W * 0.5 + 0.01, 0.655, -0.25), 0.04, 6)  # the stem
	for t: float in [0.0, 0.24, 0.48, 0.7]:  # the transom and the ribs, seen from the lee
		var arch := PackedVector3Array()
		for k: int in 13:
			arch.append(_hull_at(t, PI * k / 12.0, -0.04))
		b.tube(TIMBER, arch, 0.024, 5, 0.0)
	var boards: int = 5
	for k: int in boards:  # the transom's boards lie across it
		var z0: float = _hull_at(0.0, PI * 0.5, -0.02).z
		var z: float = lerpf(-0.17, z0, (k + 0.5) / boards)
		var half: float = 0.0
		for q: int in 40:
			var at: Vector3 = _hull_at(0.0, PI * 0.5 * q / 39.0, -0.02)
			if at.z <= z + 0.03:
				half = at.y - _hull_at(0.0, PI * 0.5, 0.0).y
		b.box(HULL_WORN if k % 2 == 0 else HULL, Vector3(0.035, half * 2.0, (z0 + 0.17) / boards - 0.004), KitMesh.xf(Vector3(-BREAK_W * 0.5 + 0.03, _hull_at(0.0, PI * 0.5, 0.0).y, z)), 0.006)
	for t: float in [0.3, 0.6]:  # the thwarts
		var top: Vector3 = _hull_at(t, 0.35, -0.03)
		var low: Vector3 = _hull_at(t, PI - 0.35, -0.03)
		b.box(TIMBER, Vector3(0.2, top.y - low.y, 0.03), KitMesh.xf(Vector3(top.x, (top.y + low.y) * 0.5, top.z)), 0.008)
	b.box(TIMBER_DARK, Vector3(0.12, 0.12, 0.2), KitMesh.xf(Vector3(BREAK_W * 0.5 - 0.06, 0.655, -0.05), Vector3(0, 0, 45)), 0.03)  # inside the stem
	for x: float in [-0.86, 0.42]:
		b.rod(TIMBER_DARK, Vector3(x, -0.3, -0.27), Vector3(x + 0.03, 1.5, -0.25), 0.05, 8)
		b.tube(ROPE, PackedVector3Array([Vector3(x - 0.05, 1.2, -0.33), Vector3(x + 0.07, 1.21, -0.33), Vector3(x + 0.08, 1.31, -0.08), Vector3(x - 0.05, 1.3, -0.08), Vector3(x - 0.05, 1.2, -0.33)]), 0.016, 5, 0.03)


## A point of the hull: t 0 transom .. 1 stem, f 0 the upper rail .. PI the lower one, `out` metres off
## the planks. The open side looks to -Z.
static func _hull_at(t: float, f: float, out: float) -> Vector3:
	var beam: float = 0.64 * (0.8 + 0.2 * sin(PI * minf(t / 0.9, 1.0))) * pow(maxf(1.0 - pow(t, 3.4), 0.0), 0.62) + 0.012
	var deep: float = 0.46 - 0.05 * t
	var round_ := Vector2(signf(cos(f)) * pow(absf(cos(f)), 0.72), pow(maxf(sin(f), 0.0), 0.8))
	var at := Vector3(lerpf(-BREAK_W * 0.5, BREAK_W * 0.5 + 0.12 * sin(f), t), 0.655 + round_.x * beam, -0.17 + round_.y * deep)
	return at + Vector3(0, cos(f), sin(f)) * out


## A plank between four long edges, going round.
static func _plank(b: KitMesh.Builder, key: String, edges: Array[PackedVector3Array]) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for e: int in 4:
		var one: PackedVector3Array = edges[e]
		var two: PackedVector3Array = edges[(e + 1) % 4]
		var far: PackedVector3Array = edges[(e + 2) % 4]
		var base: int = v.size()
		for k: int in one.size():
			var along: Vector3 = one[mini(k + 1, one.size() - 1)] - one[maxi(k - 1, 0)]
			var nrm: Vector3 = along.cross(two[k] - one[k]).normalized()
			if nrm.dot(far[k] - two[k]) > 0.0:
				nrm = -nrm
			for p: Vector3 in [one[k], two[k]]:
				v.append(p)
				n.append(nrm)
				c.append(Color(0.35 if e % 2 == 1 else 0.0, 0.75 + 0.25 * clampf(p.y, 0.0, 1.0), 0.5))
				uv.append(Vector2(p.x, p.y + p.z))
			if k > 0:
				var q: int = base + k * 2
				KitMesh._emit_tri(idx, q - 2, q - 1, q, v[q - 2], v[q - 1], v[q], nrm)
				KitMesh._emit_tri(idx, q - 1, q + 1, q, v[q - 1], v[q + 1], v[q], nrm)
	b.add(key, [v, n, c, uv, idx])


## A dry stone wall: courses of field stones, flat ones set on edge along the top.
static func _wall(b: KitMesh.Builder) -> void:
	var y: float = -0.06
	for course: int in 6:
		var tall: float = 0.235 - course * 0.016
		var deep: float = 0.5 - course * 0.03
		var x: float = -BREAK_W * 0.5 + absf(b.rng.randf_range(0.0, 0.05))
		while x < BREAK_W * 0.5 - 0.06:
			var w: float = minf(b.rng.randf_range(0.24, 0.46), BREAK_W * 0.5 - x)
			_stone(b, Vector3(x + w * 0.5, y + tall * 0.5, b.rng.randf_range(-0.02, 0.02)), Vector3(w * 1.04, tall * 1.07, deep), 0.0)
			x += w
		y += tall
	var x: float = -BREAK_W * 0.5 + 0.07
	while x < BREAK_W * 0.5 - 0.04:
		var w: float = b.rng.randf_range(0.1, 0.16)
		b.box("concrete", Vector3(w, b.rng.randf_range(0.2, 0.27), 0.36), KitMesh.xf(Vector3(x, y + 0.09, 0), Vector3(0, b.rng.randf_range(-6, 6), 7)), 0.03)
		x += w + 0.008


static func _stone(b: KitMesh.Builder, at: Vector3, size: Vector3, yaw: float) -> void:
	b.box("concrete", size, KitMesh.xf(at, Vector3(b.rng.randf_range(-3, 3), yaw + b.rng.randf_range(-3, 3), b.rng.randf_range(-3, 3))), minf(size.y, size.z) * 0.24, 2)


## Beach grass round a windbreak: thick and upright in the lee, thin where the wind gets at it.
static func _grass(seed_: int) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 34:
		var lee: bool = k < 14
		var at := Vector3(rng.randf_range(-1.15, 1.15), 0, rng.randf_range(-0.75, -0.28))
		if not lee:
			at = Vector3(rng.randf_range(-1.9, 1.9), 0, rng.randf_range(0.4, 1.3))
			if k % 3 == 0:
				at = Vector3((1.0 if k % 2 == 0 else -1.0) * rng.randf_range(1.45, 2.2), 0, rng.randf_range(-1.6, 0.6))
		for q: int in 8:
			_blade(st, at + Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.07, 0.07)), rng, 0.0 if lee else 1.0)
	if _grass_mat == null:
		var shader := Shader.new()
		shader.code = GRASS_CODE
		_grass_mat = ShaderMaterial.new()
		_grass_mat.shader = shader
	var out := MeshInstance3D.new()
	out.mesh = st.commit()
	out.material_override = _grass_mat
	out.visibility_range_end = 70.0
	out.extra_cull_margin = 0.5
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out


static func _blade(st: SurfaceTool, foot: Vector3, rng: RandomNumberGenerator, open: float) -> void:
	var tall: float = rng.randf_range(0.22, 0.48)
	var a: float = rng.randf() * TAU
	var wide: Vector3 = Vector3(cos(a), 0, sin(a)) * 0.011
	var out: Vector3 = Vector3(-sin(a), 0, cos(a)) * tall * rng.randf_range(-0.3, 0.3)
	var tone: Color = Color(0.36, 0.42, 0.2).lerp(Color(0.68, 0.62, 0.36), rng.randf())
	var pts: Array[Vector3] = [foot - wide - Vector3(0, 0.05, 0), foot + wide - Vector3(0, 0.05, 0), foot + out * 0.4 - wide * 0.8 + Vector3(0, tall * 0.6, 0), foot + out * 0.4 + wide * 0.8 + Vector3(0, tall * 0.6, 0), foot + out + Vector3(0, tall, 0)]
	var high: PackedFloat32Array = [0.0, 0.0, 0.6, 0.6, 1.0]
	for i: int in [0, 1, 2, 1, 3, 2, 2, 3, 4]:
		st.set_color(tone.darkened(0.45 * (1.0 - high[i])))
		st.set_uv(Vector2(0, high[i]))
		st.set_uv2(Vector2(open, 0))
		st.add_vertex(pts[i])


## How hard it blows now, for all the grass.
static func set_gust(gust: float) -> void:
	if _grass_mat != null:
		_grass_mat.set_shader_parameter("gust", gust)
		_grass_mat.set_shader_parameter("moves", 0.3 if Settings.reduced_motion else 1.0)


static func _solid_round(r: float, tall: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var drum := CylinderShape3D.new()
	drum.radius = r
	drum.height = tall
	shape.shape = drum
	shape.position = Vector3(0, tall * 0.5, 0)
	body.add_child(shape)
	return body


# --- For the bench --------------------------------------------------------------------------------

## A taper with its flame, upright or leaning in a gust.
static func taper_lit(gust: float) -> Node3D:
	var root: Node3D = taper()
	var fire: MeshInstance3D = flame(0.26, 0.4)
	fire.position = Vector3(0, TAPER_M - 0.02, 0)
	(fire.material_override as ShaderMaterial).set_shader_parameter("lean", Vector3(0.9, 0, 0) * gust)
	(fire.material_override as ShaderMaterial).set_shader_parameter("stir", 0.2 + 0.8 * gust)
	root.add_child(fire)
	return root
