extends RefCounted
## What B shift left at its camps (ochre_moment_camps.gd), built with the art kit. Every frame: +Z to
## the road, the foot on the ground; posts and slabs go on below it, for ground that slopes.

const TIMBER: String = "paint:#6b5138"
const WOOD: String = "paint:#7c5330"
const STEEL: String = "dark_steel"
const HOOKS: int = 5
const HOOK_M: float = 1.8
const LAMPS: int = 6
const LAMP_COLS: Array[Color] = [Color(0.95, 0.16, 0.1), Color(1.0, 0.55, 0.08), Color(0.45, 0.85, 0.2),
	Color(0.1, 0.8, 0.72), Color(0.2, 0.42, 1.0), Color(0.72, 0.3, 0.95)]
const LAMP_X: float = 4.4
const SWITCH_X: Array[float] = [-3.6, -1.2, 1.2, 3.6]
const FLAG_LOW: float = 2.75
const FLAG_TOP: float = 7.35


static func X(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


## A round thing that can light: emission is what tells on from off.
static func bulb(r: float, col: Color, on: bool) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.roughness = 0.12
	m.emission_enabled = true
	m.emission = col
	m.albedo_color = col.darkened(0.72)
	m.emission_energy_multiplier = glow_of(on)
	var ball := SphereMesh.new()
	ball.radius = r
	ball.height = r * 2.0
	ball.radial_segments = 16
	ball.rings = 8
	ball.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = ball
	return mi


static func glow_of(on: bool) -> float:
	return 1.15 if on else 0.02


static func bulb_mat(mi: MeshInstance3D) -> StandardMaterial3D:
	return (mi.mesh as PrimitiveMesh).material as StandardMaterial3D


# --- The camp lantern, at each of them -------------------------------------------------------------

## A lantern on a bent pole; its light is at LANTERN_AT.
const LANTERN_AT := Vector3(0.0, 1.98, 0.42)

static func lantern_post(b: KitMesh.Builder, at: Vector3) -> void:
	b.box("concrete", Vector3(0.36, 0.7, 0.36), X(at + Vector3(0, -0.27, 0)), 0.03)
	b.tube(STEEL, PackedVector3Array([at, at + Vector3(0, 2.4, 0), at + Vector3(0, 2.52, 0.42), at + Vector3(0, 2.3, 0.42)]), 0.035, 8, 0.12)
	var c: Vector3 = at + LANTERN_AT
	b.cyl("paint:#a3372a", 0.15, 0.09, X(c + Vector3(0, -0.25, 0)), 0.015, 12)
	b.add("paint:#a3372a", KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0, 1), Vector3(0.08, 0.12, 1), Vector3(0.05, 0.17, 1), Vector3(0, 0.17, 0)]), 12), X(c + Vector3(0, 0.14, 0)))
	for k: int in 4:
		var a: float = TAU * k / 4.0 + 0.4
		var o := Vector3(cos(a), 0, sin(a)) * 0.135
		b.rod(STEEL, c + o + Vector3(0, -0.17, 0), c + o + Vector3(0, 0.15, 0), 0.009, 4)


# --- 1: the kettle -----------------------------------------------------------------------------------

const STOVE_TOP: float = 1.07
const FIRE_AT := Vector3(0, 0.62, 0.41)

static func stove(b: KitMesh.Builder) -> void:
	b.add("concrete", KitMesh.bevel_cylinder(1.15, 0.6, 0.05, 14), X(Vector3(0, -0.53, 0)))
	for k: int in 3:
		var a: float = TAU * k / 3.0 + PI / 6.0
		b.rod(STEEL, Vector3(cos(a) * 0.42, 0.04, sin(a) * 0.42), Vector3(cos(a) * 0.32, 0.34, sin(a) * 0.32), 0.04, 6)
	b.cyl("rusty", 0.41, 0.72, X(Vector3(0, 0.28, 0)), 0.04, 20)
	for y: float in [0.36, 0.62, 0.88]:
		b.add(STEEL, KitMesh.bevel_cylinder(0.425, 0.04, 0.012, 20), X(Vector3(0, y, 0)))
	b.cyl(STEEL, 0.5, 0.06, X(Vector3(0, 1.0, 0)), 0.02, 20)
	# The frame of the fire door; the door itself hangs open on its left.
	for x: float in [-0.21, 0.21]:
		b.box(STEEL, Vector3(0.05, 0.36, 0.07), X(Vector3(x, 0.62, 0.4)), 0.01)
	for y2: float in [0.45, 0.79]:
		b.box(STEEL, Vector3(0.47, 0.05, 0.07), X(Vector3(0, y2, 0.4)), 0.01)
	b.box(STEEL, Vector3(0.38, 0.34, 0.035), X(Vector3(-0.36, 0.62, 0.55), Vector3(0, 62, 0)), 0.01)
	b.box("steel", Vector3(0.1, 0.03, 0.04), X(Vector3(-0.42, 0.62, 0.68), Vector3(0, 62, 0)), 0.01)
	b.box("paint:#17120f", Vector3(0.38, 0.32, 0.02), X(Vector3(0, 0.62, 0.395)), 0.0)
	# The pipe.
	b.cyl(STEEL, 0.1, 2.1, X(Vector3(0.12, 1.02, -0.26)), 0.01, 10)
	b.cyl(STEEL, 0.13, 0.08, X(Vector3(0.12, 1.9, -0.26)), 0.01, 10)
	b.add(STEEL, KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 1), Vector3(0, 0.14, 1)]), 10), X(Vector3(0.12, 3.2, -0.26)))
	for k2: int in 3:
		var a2: float = TAU * k2 / 3.0
		b.rod(STEEL, Vector3(0.12 + cos(a2) * 0.09, 3.08, -0.26 + sin(a2) * 0.09), Vector3(0.12 + cos(a2) * 0.16, 3.22, -0.26 + sin(a2) * 0.16), 0.01, 4)
	# A bench with two mugs, a basket for the wood.
	b.box(WOOD, Vector3(1.7, 0.07, 0.42), X(Vector3(2.25, 0.5, -0.1), Vector3(0, -14, 0)), 0.015)
	for s: float in [-0.6, 0.6]:
		b.box(TIMBER, Vector3(0.1, 0.95, 0.36), X(Vector3(2.25 + s * 0.97, 0.02, -0.1 + s * 0.24), Vector3(0, -14, 0)), 0.015)
	for m: Array in [[1.95, "paint:#d8d2c4"], [2.35, "paint:#a3372a"]]:
		b.cyl(str(m[1]), 0.065, 0.13, X(Vector3(float(m[0]), 0.535, -0.1)), 0.012, 10)
		b.tube(str(m[1]), PackedVector3Array([Vector3(float(m[0]) + 0.06, 0.63, -0.1), Vector3(float(m[0]) + 0.12, 0.6, -0.1), Vector3(float(m[0]) + 0.06, 0.56, -0.1)]), 0.012, 5)
	lantern_post(b, Vector3(-1.9, 0, -0.35))


## The kettle, its foot at the origin, the spout to +X.
static func kettle(b: KitMesh.Builder) -> void:
	var c: String = "paint:#2f7f7c"
	b.add(c, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.2, 0, 1), Vector3(0.25, 0.07, 0), Vector3(0.235, 0.18, 0), Vector3(0.16, 0.28, 0), Vector3(0.11, 0.3, 1), Vector3(0.1, 0.33, 1), Vector3(0, 0.35, 0)]), 18), X(Vector3.ZERO))
	b.cyl(STEEL, 0.03, 0.05, X(Vector3(0, 0.34, 0)), 0.01, 8)
	b.tube(c, PackedVector3Array([Vector3(0.2, 0.1, 0), Vector3(0.33, 0.17, 0), Vector3(0.4, 0.31, 0)]), 0.035, 8, 0.05)
	b.tube(STEEL, PackedVector3Array([Vector3(-0.17, 0.26, 0), Vector3(-0.17, 0.47, 0), Vector3(0.17, 0.47, 0), Vector3(0.17, 0.26, 0)]), 0.018, 6, 0.1)


## A bundle of split boards, tied with a rope.
static func firewood(b: KitMesh.Builder) -> void:
	var at: Array = [[-0.13, 0.08, 4.0], [0.05, 0.08, -3.0], [0.2, 0.09, 6.0], [-0.04, 0.21, -5.0], [0.12, 0.22, 3.0], [0.03, 0.33, 0.0]]
	for i: int in at.size():
		b.box(WOOD if i % 2 == 0 else TIMBER, Vector3(0.13, 0.12, 0.78 - 0.05 * (i % 3)), X(Vector3(float(at[i][0]), float(at[i][1]), 0.02 * (i % 3)), Vector3(0, float(at[i][2]), 12.0 * i)), 0.018)
	for z: float in [-0.2, 0.2]:
		b.tube("paint:#c9b27c", PackedVector3Array([Vector3(-0.23, 0.03, z), Vector3(-0.19, 0.3, z), Vector3(0.03, 0.43, z), Vector3(0.24, 0.3, z), Vector3(0.29, 0.03, z)]), 0.014, 5)


# --- 2: the weather flag -----------------------------------------------------------------------------

const POST_X: float = 2.7
const CRANK_AT := Vector3(0.27, 1.0, 0.2)

static func flag_pole(b: KitMesh.Builder) -> void:
	b.box("concrete", Vector3(0.95, 0.75, 0.95), X(Vector3(0, -0.25, 0)), 0.05)
	b.cyl("paint:#d8d2c4", 0.085, 4.2, X(Vector3.ZERO), 0.01, 12)
	b.cyl("paint:#d8d2c4", 0.06, 3.4, X(Vector3(0, 4.2, 0)), 0.01, 12)
	b.cyl(STEEL, 0.1, 0.12, X(Vector3(0, 4.14, 0)), 0.015, 12)
	b.cyl(STEEL, 0.09, 0.06, X(Vector3(0, 7.58, 0)), 0.01, 12)
	b.add("paint:#d99a1c", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.1, 0.05, 0), Vector3(0.1, 0.13, 0), Vector3(0, 0.19, 0)]), 12), X(Vector3(0, 7.63, 0)))
	# The winch: two cheeks, a drum, a toothed wheel.
	b.box(STEEL, Vector3(0.36, 0.42, 0.07), X(Vector3(0, 1.0, 0.09)), 0.015)
	for x: float in [-0.17, 0.17]:
		b.box(STEEL, Vector3(0.035, 0.3, 0.26), X(Vector3(x, 1.0, 0.2)), 0.01)
	b.cyl("paint:#c9b27c", 0.09, 0.3, X(Vector3(0.15, 1.0, 0.2), Vector3(0, 0, 90)), 0.01, 12)
	b.cyl("steel", 0.135, 0.03, X(Vector3(-0.19, 1.0, 0.2), Vector3(0, 0, 90)), 0.008, 10)
	b.rod("paint:#c9b27c", Vector3(0, 1.08, 0.13), Vector3(0, 7.55, 0.08), 0.012, 5)
	for s: float in [-1.0, 1.0]:
		b.box(TIMBER, Vector3(0.17, 1.75, 0.17), X(Vector3(s * POST_X, 0.3, 0)), 0.02)
		b.rod(STEEL, Vector3(s * POST_X, 1.1, 0), Vector3(s * 0.05, 5.3, 0), 0.01, 4)
		b.cyl(STEEL, 0.03, 0.34, X(Vector3(s * POST_X, 1.02, 0.17), Vector3(0, 0, 90)) * X(Vector3(0, -0.17, 0)), 0.008, 6)
	lantern_post(b, Vector3(-1.25, 0, -0.45))


## The handle, turning round X at the origin.
static func crank(b: KitMesh.Builder) -> void:
	b.cyl(STEEL, 0.04, 0.1, X(Vector3(0.05, 0, 0), Vector3(0, 0, 90)), 0.01, 8)
	b.box(STEEL, Vector3(0.035, 0.34, 0.05), X(Vector3(0.05, 0.14, 0)), 0.01)
	b.cyl("paint:#a3372a", 0.035, 0.2, X(Vector3(0.24, 0.28, 0), Vector3(0, 0, 90)), 0.012, 8)


static func flag() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const W: int = 18
	const H: int = 6
	for j: int in H + 1:
		for i: int in W + 1:
			var u := Vector2(float(i) / W, float(j) / H)
			st.set_uv(u)
			st.set_normal(Vector3.BACK)
			var tail: float = 0.32 * (1.0 - absf(u.y - 0.5) * 2.0) * u.x  # cut in at the free end
			st.add_vertex(Vector3(u.x * (2.5 - tail), -u.y * 1.25, 0))
	for j: int in H:
		for i: int in W:
			var a: int = j * (W + 1) + i
			for k: int in [a, a + 1, a + W + 2, a, a + W + 2, a + W + 1]:
				st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://planet/planets/ochre/moments/ochre_moment_camps_flag.gdshader")
	mi.material_override = m
	mi.extra_cull_margin = 1.5
	return mi


## The rope caught on a post: from the pole at height y out to the post on side s.
static func caught_rope(b: KitMesh.Builder, s: float, y: float) -> void:
	var a := Vector3(0, y, 0.1)
	var p := Vector3(s * (POST_X - 0.02), 1.05, 0.2)
	var pts := PackedVector3Array()
	for k: int in 7:
		var t: float = k / 6.0
		pts.append(a.lerp(p, t) + Vector3(0, -sin(t * PI) * 0.12, 0))
	b.tube("paint:#e0a030", pts, 0.022, 6)
	for r: float in [0.09, 0.075]:
		b.add("paint:#e0a030", KitMesh.lathe(OchreHinterProps._circle(r, 0.02, 6), 12), X(p + Vector3(0, 0, 0.0), Vector3(90, 0, 0)))


# --- 3: the radio --------------------------------------------------------------------------------------

const NOTCHES: int = 6
const NOTCH_M: float = 0.17
const SCALE_AT := Vector3(0.18, 1.42, 0.275)
const KNOB_AT := Vector3(0.18, 1.12, 0.27)
const MAST_X: float = 3.1
const MAST_TOP: float = 3.5

static func radio(b: KitMesh.Builder) -> void:
	# The table: a plank top on a steel frame.
	b.box(WOOD, Vector3(2.1, 0.07, 0.78), X(Vector3(0, 0.82, 0)), 0.015)
	for x: float in [-0.92, 0.92]:
		for z: float in [-0.3, 0.3]:
			b.box(STEEL, Vector3(0.07, 1.2, 0.07), X(Vector3(x, 0.2, z)), 0.01)
		b.rod(STEEL, Vector3(x, 0.25, -0.3), Vector3(x, 0.25, 0.3), 0.025, 6)
	b.rod(STEEL, Vector3(-0.92, 0.3, -0.3), Vector3(0.92, 0.3, -0.3), 0.025, 6)
	# The set.
	b.box("paint:#6d3f22", Vector3(1.62, 0.78, 0.5), X(Vector3(0, 1.245, 0)), 0.06, 2)
	b.box("paint:#2a2019", Vector3(0.44, 0.52, 0.03), X(Vector3(-0.54, 1.26, 0.25)), 0.02)
	for k: int in 7:
		b.box("paint:#c9a566", Vector3(0.4, 0.022, 0.03), X(Vector3(-0.54, 1.05 + k * 0.07, 0.268)), 0.006)
	b.box("paint:#c9a566", Vector3(1.08, 0.3, 0.02), X(SCALE_AT + Vector3(0, 0, -0.022)), 0.01)
	for n: int in NOTCHES:
		b.box("paint:#2a2019", Vector3(0.014, 0.07, 0.01), X(SCALE_AT + Vector3((n - 2.5) * NOTCH_M, -0.115, -0.008)), 0.0)
	for x2: float in [-0.2, 0.56]:  # small knobs beside the big one
		b.cyl("paint:#c9a566", 0.045, 0.05, X(Vector3(x2, 1.02, 0.25), Vector3(90, 0, 0)), 0.01, 10)
	b.box(STEEL, Vector3(1.24, 0.05, 0.2), X(Vector3(0, 1.655, 0)), 0.015)
	# The mast of the aerial and its wire to the set.
	b.box("concrete", Vector3(0.6, 0.7, 0.6), X(Vector3(MAST_X, -0.25, 0)), 0.04)
	b.cyl("paint:#8a8f90", 0.06, MAST_TOP - 0.05, X(Vector3(MAST_X, 0, 0)), 0.01, 10)
	b.box("paint:#d99a1c", Vector3(0.3, 0.3, 0.22), X(Vector3(MAST_X, 1.0, 0.1)), 0.03)
	KitProps.cable(b, Transform3D.IDENTITY, Vector3(MAST_X, 3.1, 0), Vector3(0.7, 1.6, -0.2), 0.45, 0.014)
	lantern_post(b, Vector3(-1.75, 0, -0.25))


## The aerial turning round Y at the top of the mast.
static func aerial(b: KitMesh.Builder) -> void:
	b.cyl(STEEL, 0.085, 0.18, X(Vector3(0, -0.05, 0)), 0.015, 10)
	b.rod("paint:#a9b0b2", Vector3(0, 0.06, -0.6), Vector3(0, 0.06, 1.1), 0.026, 6)
	for k: Array in [[-0.55, 0.72], [-0.15, 0.62], [0.25, 0.52], [0.65, 0.43], [1.05, 0.34]]:
		b.rod("paint:#a9b0b2", Vector3(-float(k[1]), 0.06, float(k[0])), Vector3(float(k[1]), 0.06, float(k[0])), 0.016, 5)
	b.box("paint:#a3372a", Vector3(0.09, 0.09, 0.09), X(Vector3(0, 0.06, 1.12)), 0.015)


static func knob(b: KitMesh.Builder) -> void:
	b.cyl("paint:#c9a566", 0.1, 0.07, X(Vector3.ZERO, Vector3(90, 0, 0)), 0.015, 16)
	b.box("paint:#2a2019", Vector3(0.022, 0.08, 0.012), X(Vector3(0, 0.05, 0.075)), 0.0)


# --- 4: the tally board ----------------------------------------------------------------------------------

const HOOK_Y: float = 1.78

static func hook_x(i: int) -> float:
	return (i - (HOOKS - 1) * 0.5) * HOOK_M


static func board(b: KitMesh.Builder) -> void:
	var half: float = 4.6
	for x: float in [-half, -hook_x(3), hook_x(3), half]:
		b.box(TIMBER, Vector3(0.17, 3.0, 0.17), X(Vector3(x, 0.95, -0.14)), 0.02)
	for k: int in 3:  # planks behind the names
		b.box("paint:#3f4c42", Vector3(half * 2.0 + 0.1, 0.37, 0.05), X(Vector3(0, 0.84 + 0.4 * k, -0.03)), 0.015)
	b.box(TIMBER, Vector3(half * 2.0 + 0.3, 0.3, 0.09), X(Vector3(0, 2.05, 0.0)), 0.02)
	for r: int in 10:  # a strip of tin roof
		b.box("paint:#9aa0a0" if r % 2 == 0 else "paint:#8a8f90", Vector3(0.98, 0.035 + 0.01 * (r % 2), 0.85), X(Vector3(-4.41 + 0.98 * r, 2.48, 0.06), Vector3(14, 0, 0)), 0.01)
	for i: int in HOOKS:
		var x2: float = hook_x(i)
		b.box("paint:#d8d2c4", Vector3(0.38, 0.36, 0.03), X(Vector3(x2 - 0.12, 2.06, 0.06)), 0.01)
		b.tube("steel", PackedVector3Array([Vector3(x2, 1.88, 0.02), Vector3(x2, 1.86, 0.17), Vector3(x2, 1.76, 0.17), Vector3(x2, 1.8, 0.23)]), 0.018, 6, 0.03)


## The number of hook i, painted on its white plate.
static func hook_number(parent: Node3D, i: int) -> void:
	OchreLandmarks.marking(parent, str(i + 1), Transform3D(Basis(), Vector3(hook_x(i) - 0.12, 2.06, 0.08)), 0.34, Color(0.12, 0.1, 0.09), 90.0)


## A soft light round a lamp (the lamp line's own glow, in this colour). Its "dark" makes it wider at night.
static func halo(col: Color, size: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := ShaderMaterial.new()
	m.shader = preload("res://planet/planets/ochre/ochre_lamp_glow.gdshader")
	m.set_shader_parameter("warm", col)
	quad.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## One name plate, hanging from the origin (its hook).
static func name_plate(number: int, who: String, col: String) -> Node3D:
	var n := Node3D.new()
	n.add_child(OchreMoment.kit(40 + number, func(b: KitMesh.Builder) -> void:
		for x: float in [-0.5, 0.5]:
			b.rod("steel", Vector3(0, 0, 0), Vector3(x, -0.26, 0), 0.01, 4)
		b.box("paint:#d8d2c4", Vector3(1.6, 0.62, 0.045), X(Vector3(0, -0.56, 0)), 0.03)
		b.box(col, Vector3(0.44, 0.52, 0.02), X(Vector3(-0.54, -0.56, 0.022)), 0.01)))
	OchreLandmarks.marking(n, str(number), Transform3D(Basis(), Vector3(-0.54, -0.56, 0.036)), 0.5, Color(0.97, 0.95, 0.88), 90.0)
	var at: int = who.find(" ")
	OchreLandmarks.marking(n, who.substr(0, at), Transform3D(Basis(), Vector3(0.22, -0.44, 0.027)), 0.25, Color(0.12, 0.1, 0.09), 60.0)
	OchreLandmarks.marking(n, who.substr(at + 1), Transform3D(Basis(), Vector3(0.22, -0.7, 0.027)), 0.25, Color(0.12, 0.1, 0.09), 60.0)
	return n


# --- 5: the string of lamps ---------------------------------------------------------------------------------

static func lamp_at(i: int) -> Vector3:
	var t: float = (i + 0.5) / LAMPS
	return Vector3(lerpf(-LAMP_X, LAMP_X, t), _cable_y(t) - 0.42, 0.0)


static func _cable_y(t: float) -> float:
	return 3.95 - 0.55 * (1.0 - pow(t * 2.0 - 1.0, 2.0))


static func lamp_string(b: KitMesh.Builder, toggles: Array) -> void:
	for s: float in [-1.0, 1.0]:
		b.box("concrete", Vector3(0.5, 0.7, 0.5), X(Vector3(s * LAMP_X, -0.26, 0)), 0.04)
		b.box(TIMBER, Vector3(0.18, 4.1, 0.18), X(Vector3(s * LAMP_X, 2.05, 0)), 0.02)
		b.rod(TIMBER, Vector3(s * LAMP_X, 1.7, 0), Vector3(s * (LAMP_X - 0.02), 0.05, -0.75), 0.05, 6)
	var pts := PackedVector3Array()
	for k: int in 19:
		pts.append(Vector3(lerpf(-LAMP_X, LAMP_X, k / 18.0), _cable_y(k / 18.0), 0))
	b.tube("rubber", pts, 0.022, 6)
	for i: int in LAMPS:
		var c: Vector3 = lamp_at(i)
		b.rod("rubber", c + Vector3(0, 0.42, 0), c + Vector3(0, 0.26, 0), 0.016, 5)
		b.add("paint:#8a8f90", KitMesh.lathe(PackedVector3Array([Vector3(0.23, 0, 1), Vector3(0.2, 0.05, 1), Vector3(0.09, 0.12, 1), Vector3(0.07, 0.2, 1), Vector3(0, 0.2, 0)]), 14), X(c + Vector3(0, 0.1, 0)))
	for k2: int in toggles.size():
		var at := Vector3(SWITCH_X[k2], 0, 0.1)
		b.box(STEEL, Vector3(0.12, 1.5, 0.12), X(at + Vector3(0, 0.2, 0)), 0.015)
		b.box("paint:#d99a1c", Vector3(0.74, 0.5, 0.2), X(at + Vector3(0, 1.12, 0)), 0.03)
		b.box("paint:#2a2019", Vector3(0.12, 0.3, 0.02), X(at + Vector3(-0.23, 1.12, 0.1)), 0.01)
		if k2 > 0:  # the line from box to box
			b.rod("rubber", Vector3(SWITCH_X[k2 - 1], 0.6, 0.04), at + Vector3(0, 0.6, -0.06), 0.018, 5)
	b.rod("rubber", Vector3(-LAMP_X, 0.6, 0.0), Vector3(SWITCH_X[0], 0.6, 0.04), 0.018, 5)
	b.rod("rubber", Vector3(-LAMP_X + 0.1, 0.6, 0.02), Vector3(-LAMP_X + 0.1, 3.95, 0.02), 0.018, 5)


## The coloured glass on a switch box that tells which lamps it works.
static func switch_dots(which: Array) -> Node3D:
	var n := Node3D.new()
	for k: int in which.size():
		var dot: MeshInstance3D = bulb(0.075, LAMP_COLS[int(which[k])], false)
		bulb_mat(dot).albedo_color = LAMP_COLS[int(which[k])]
		bulb_mat(dot).emission_energy_multiplier = 0.12
		dot.scale.z = 0.45
		dot.position = Vector3(0.03 + 0.2 * (k % 2), (0.09 if k < 2 else -0.09) if which.size() > 2 else 0.0, 0.1)
		n.add_child(dot)
	return n


static func lever(b: KitMesh.Builder) -> void:
	b.rod("steel", Vector3.ZERO, Vector3(0, 0.05, 0.2), 0.02, 6)
	b.add("paint:#a3372a", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.045, 0), Vector3(0.045, 0, 0), Vector3(0, 0.045, 0)]), 10), X(Vector3(0, 0.05, 0.21)))
