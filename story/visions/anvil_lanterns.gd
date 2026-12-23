extends RefCounted
## The night of lanterns (Anvil, Lantern Court): once a year the furnaces were banked, so that people
## could see the stars, and everyone in the court let a paper lantern go. Built from the planet's own
## brick terraces and its Great Lantern; the stacks behind the roofs stand dark and smokeless.

const BEDS: Array = [["anvil_lanterns_air", -9.0, true], ["anvil_lanterns_court", -7.0, false], ["anvil_lanterns_sky", -13.0, false]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	var out := PackedStringArray([VisionKit.SKY, VisionKit.SHAFT, "res://planet/planets/anvil/anvil_hubs.gd", "res://art/kit/kit_surface.gdshader"])
	for t: String in ["red_brick", "brick_wall_02", "painted_metal_shutter", "metal_plate", "rusty_metal_02", "rusty_metal_03", "concrete_floor_worn_001"]:
		for m: String in ["diff", "nor_gl", "arm"]:
			var p: String = AssetLib.TEX_DIR % [t, t, m]
			if ResourceLoader.exists(p):
				out.append(p)
	return out


# --- Its sounds ------------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"anvil_lanterns_air": return StorySfx.wav(FaunaSounds.loopify(_air(rng), 1.5), true)
		"anvil_lanterns_court": return StorySfx.wav(_court(rng))
		"anvil_lanterns_sky": return StorySfx.wav(_choir())
	return null


## A still night: air over the roofs, no furnace in it.
static func _air(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(11.0)
	var a: float = 0.0
	var c: float = 0.0
	var low: float = 0.0
	for i: int in b.size():
		var t: float = float(i) / StorySfx.RATE
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.06
		c += (a - c) * 0.06
		low += (c - low) * 0.012
		b[i] = (c - low) * 1.5 * (0.7 + 0.2 * sin(TAU * t / 9.5) + 0.1 * sin(TAU * t / 3.8 + 1.0))
	return b


## People being quiet together: a few low words, and the soft breath of each lantern as it goes.
static func _court(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	for w: Array in [[0.3, 190.0, 3], [3.4, 128.0, 4], [5.6, 236.0, 3], [8.3, 150.0, 5], [11.4, 205.0, 2], [14.6, 118.0, 4]]:
		var at: float = w[0]
		for k: int in int(w[2]):
			StorySfx._v_syll(b, at, rng.randf_range(0.12, 0.2), float(w[1]) * rng.randf_range(0.9, 1.1), rng.randf_range(380.0, 620.0), 0.035)
			at += rng.randf_range(0.17, 0.26)
	for t0: float in [1.5, 3.7, 4.6, 5.2, 5.9, 6.3, 6.9, 7.4, 7.8, 8.5, 9.1, 9.8, 10.6]:
		var amp: float = 0.2 if t0 < 2.0 else rng.randf_range(0.05, 0.11)
		var lp: float = 0.0
		var lp2: float = 0.0
		var first: int = int(t0 * StorySfx.RATE)
		for i: int in int(1.1 * StorySfx.RATE):
			var u: float = float(i) / (1.1 * StorySfx.RATE)
			lp += (rng.randf_range(-1.0, 1.0) - lp) * lerpf(0.05, 0.16, u)
			lp2 += (lp - lp2) * 0.12
			b[first + i] += lp2 * pow(sin(PI * sqrt(u)), 2.0) * amp * 3.0
	return b


## The sky filling: one held chord that opens slowly, voice by voice, like air across tall pipes.
static func _choir() -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	for v: Array in [[110.0, 2.5, 0.5], [164.8, 5.0, 0.42], [220.0, 7.0, 0.34], [277.2, 9.5, 0.2], [329.6, 11.5, 0.2], [493.9, 13.0, 0.1], [659.3, 14.5, 0.055]]:
		var f: float = v[0]
		var from: float = v[1]
		var amp: float = v[2]
		for d: float in [-0.35, 0.4]:  # two of each, a hair apart, so it breathes
			var ph: float = 0.0
			var step: float = TAU * (f + d) / StorySfx.RATE
			for i: int in range(int(from * StorySfx.RATE), b.size()):
				var t: float = float(i) / StorySfx.RATE
				ph += step
				b[i] += (sin(ph) + 0.14 * sin(ph * 2.0)) * smoothstep(from, from + 5.0, t) * (1.0 - smoothstep(17.0, 19.9, t)) * amp * 0.16
	return b


# --- The set ---------------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const PALETTE: Dictionary = {"main": "#a89c84", "accent": "#5e2630", "pole": "#2e2a2c", "pot": "#8a4a32"}  # Lantern Court's own, as the night has it
	const GREAT := Vector3(12.0, 0.0, -11.5)
	const FIRST_GO := 1.7      # the second the first lantern leaves its hands
	const WEST := 7            # the lanterns that pass closest to the west and the north row
	const NORTH := 3
	var _houses: Array[ArrayMesh] = []
	var _plain: bool = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var _head: StandardMaterial3D
	var _paper: MultiMesh
	var _tint: PackedColorArray = []
	var _halo: MultiMesh
	var _from: PackedVector3Array = []  # where each lantern waits
	var _go: PackedFloat32Array = []    # when it is let go
	var _up: PackedFloat32Array = []    # how fast it climbs, m/s
	var _big: PackedFloat32Array = []
	var _ph: PackedFloat32Array = []
	var _pool: OmniLight3D
	var _near: OmniLight3D
	var _far: OmniLight3D

	func _init() -> void:
		super()
		_rng.seed = 219
		ambient(Color(0.34, 0.42, 0.72), 0.55)
		fog(Color(0.075, 0.075, 0.125), 0.0042)
		env.background_color = Color(0.02, 0.025, 0.05)
		light_from(Vector3(-0.75, 0.75, -0.55), Color(0.62, 0.74, 1.0), 0.62)
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = 48.0
		env.tonemap_exposure = 1.25
		env.adjustment_contrast = 1.06
		env.adjustment_saturation = 1.0
		env.glow_intensity = 0.55

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_sky, _stars, _milk, _wares, _house_a, _house_b, _house_c, _place, _roofs, _yard, _great, _strings, _works, _folk_a, _folk_b, _folk_c, _folk_d, _folk_e, _folk_f, _lanterns, _lights]
		for s: Array in STACKS:
			out.append(_stack.bind(s))
		return out

	# --- the sky ---

	func _sky() -> void:
		add_child(VisionKit.dome(VisionKit.mat(VisionKit.SKY, {"sky_top": Color(0.035, 0.05, 0.125), "sky_mid": Color(0.075, 0.095, 0.2), "sky_low": Color(0.27, 0.16, 0.17),
			"sun_col": Color.BLACK, "sun2_col": Color.BLACK, "sun_power": 0.0, "cloud": 0.0})))

	## A direction in the river of stars: along it, and off its middle.
	func _river(along: float, off: float) -> Vector3:
		var mid := Vector3(-0.12, 0.62, -0.78).normalized()
		var run := Vector3(-0.8, 0.55, 0.25)
		run = (run - mid * run.dot(mid)).normalized()
		return (mid * cos(along) + run * sin(along) + mid.cross(run) * off).normalized()

	func _stars() -> void:
		var xfs: Array[Transform3D] = []
		var tint := PackedColorArray()
		for i: int in 2300:
			var d: Vector3
			var thick: bool = i % 5 < 3
			if thick:
				d = _river(r(-1.2, 1.2), _rng.randfn(0.0, 0.05 if i % 2 == 0 else 0.12))
			else:
				d = Vector3(r(-1, 1), r(0.02, 1), r(-1, 0.25)).normalized()
			if d.y < 0.03:
				continue
			var m: float = pow(_rng.randf(), 5.0)  # many faint, few bright
			var glim: float = (0.2 + 0.5 * _rng.randf() + 0.9 * m) * (0.7 if thick else 1.0) * smoothstep(0.02, 0.3, d.y)
			xfs.append(Transform3D(Basis.looking_at(d, Vector3.UP if d.y < 0.98 else Vector3.RIGHT).scaled(Vector3.ONE * (4.6 + 7.5 * m)), d * 1250.0))
			var c: Color = Color(0.72, 0.83, 1.0).lerp(Color(1.0, 0.86, 0.72), _rng.randf() if i % 3 == 0 else 0.15)
			tint.append(Color(c.r * glim, c.g * glim, c.b * glim))
		add_child(_dots(xfs, tint, false))

	## Soft points of light, each in its own colour.
	func _dots(xfs: Array[Transform3D], tint: PackedColorArray, turn: bool) -> MultiMeshInstance3D:
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_texture = VisionScenes.soft_dot()
		if turn:
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
		return _tinted(q, m, xfs, tint)

	func _tinted(mesh: Mesh, m: Material, xfs: Array[Transform3D], tint: PackedColorArray) -> MultiMeshInstance3D:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = xfs.size()
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			mm.set_instance_color(i, tint[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return mi

	func _milk() -> void:
		for i: int in 4:
			var u: float = [-0.75, -0.3, 0.15, 0.6][i]
			var d: Vector3 = _river(u, [0.01, -0.01, 0.01, -0.01][i])
			var on: Vector3 = _river(u + 0.05, 0.0) - _river(u, 0.0)
			var bx: Vector3 = (on - d * on.dot(d)).normalized()
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "color": Color(0.5, 0.54, 0.76, 0.15 if _plain else 0.045), "speed": 0.0, "seed": 0.31 + i * 0.57, "near_m": 10.0, "far_m": 9000.0})
			add_child(VisionKit.card(Vector2(1700, 430), m, Transform3D(Basis(bx, (-d).cross(bx), -d), d * 1300.0)))

	# --- the court ---

	func _builder(seed_v: int) -> KitMesh.Builder:
		var inks: Dictionary = {}
		for k: String in PALETTE:
			inks[k] = _ink(Color.html(PALETTE[k]))
		return KitMesh.Builder.new(seed_v, inks, "repaired")

	## The kit's paint takes its colours as they come, and the two renderers read them differently.
	func _ink(c: Color) -> Color:
		return c if _plain else c.srgb_to_linear()

	## The builder's parts as one mesh in the planet's materials.
	func _mesh(b: KitMesh.Builder) -> ArrayMesh:
		var out: ArrayMesh = b.commit(ArrayMesh.new())
		for s: int in out.get_surface_count():
			var k: String = out.surface_get_name(s)
			var m: Material
			match k:
				"brick", "slate", "cobble": m = AnvilHubs.mat(k)
				"sash": m = _pane()
				"trim": m = _glass_dim()
				_: m = KitMat.for_key(k, "repaired")
			out.surface_set_material(s, m)
		return out

	## A dark window with a little of the sky in it.
	func _pane() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.05, 0.07, 0.11)
		m.roughness = 0.25
		m.emission_enabled = true
		m.emission = Color(0.03, 0.045, 0.09)
		return m

	## The court's hanging lanterns are not lit tonight.
	func _glass_dim() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.42, 0.2, 0.08)
		m.roughness = 0.4
		return m

	## The planet's own materials, fetched before anything is built from them.
	func _wares() -> void:
		for k: String in ["brick", "slate", "cobble", "iron"]:
			AnvilHubs.mat(k)
		for k: String in ["paint", "concrete", "dark_steel"]:
			KitMat.for_key(k, "repaired")

	func _house(k: int) -> void:
		var b := _builder(2013 + k)
		b.palette["door"] = _ink(Color.html(AnvilHubs.DOORS[k]))
		var w: float = 6.0
		var h: float = 6.2 + [0.0, 0.5, 0.0][k]
		var t := Transform3D.IDENTITY
		AnvilHubs.brick_block(b, t, Vector3(w, h, 7.5), {"roof": "gable", "roof_key": "slate", "rise": 2.6, "door": -1.5 if k != 1 else 1.5,
			"door_key": "paint:door", "win_rows": [1.7, 4.4], "win": Vector2(1.0, 1.35), "win_n": 2, "back_windows": false})
		var stack: Transform3D = AnvilHubs.x(Vector3(w * 0.5, h + 1.6, -0.6))
		b.box("brick", Vector3(0.9, 3.6, 1.6), stack, 0.03)
		b.box("concrete", Vector3(1.05, 0.2, 1.75), stack * AnvilHubs.x(Vector3(0, 1.8, 0)), 0.02)
		for z: float in [-0.4, 0.4]:
			b.cyl("paint:pot", 0.16, 0.6, stack * AnvilHubs.x(Vector3(0, 1.9, z)), 0.02, 8)
		_houses.append(_mesh(b))

	func _house_a() -> void:
		_house(0)

	func _house_b() -> void:
		_house(1)

	func _house_c() -> void:
		_house(2)

	## Terraces on three sides of the court, and the few windows where somebody stayed in.
	func _place() -> void:
		var at: Array = [[], [], []]
		var all: Array[Transform3D] = []
		var lit: Array[Transform3D] = []
		var tint := PackedColorArray()
		var n: int = 0
		for l: Array in [[Vector3(-23, 0, -25), 0.0, 9, Vector3(6, 0, 0)], [Vector3(-19, 0, -15.5), 90.0, 5, Vector3(0, 0, 6)], [Vector3(24.5, 0, -15.5), -90.0, 5, Vector3(0, 0, 6)]]:
			for i: int in int(l[2]):
				var k: int = [0, 1, 2, 1, 0, 2, 0, 1][n % 8]
				var xf: Transform3D = AnvilHubs.x((l[0] as Vector3) + (l[3] as Vector3) * i, Vector3(0, float(l[1]), 0))
				(at[k] as Array).append(xf)
				if n in [1, 4, 6, 11, 16]:
					lit.append(xf * Transform3D(Basis(), Vector3(-1.5 if n % 2 == 0 else 1.5, 4.4, 3.812)))
					tint.append(Color(1.0, 0.56, 0.24) * [0.55, 0.8, 0.45, 0.7, 0.5][lit.size() - 1])
				n += 1
		for k: int in 3:
			var xfs: Array[Transform3D] = []
			xfs.assign(at[k])
			all.append_array(xfs)
			add_child(VisionKit.many(_houses[k], null, xfs))
		# One plain shape casts the shadow of them all: a sixth of the draws.
		var b := _builder(1)
		b.box("brick", Vector3(6.0, 6.2, 7.5), AnvilHubs.x(Vector3(0, 3.1, 0)), 0.0)
		b.add("brick", AnvilHubs.prism(PackedVector2Array([Vector2(-4.1, -0.1), Vector2(4.1, -0.1), Vector2(0, 2.5)]), 6.1), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 6.2, 0)))
		b.box("brick", Vector3(0.9, 3.6, 1.6), AnvilHubs.x(Vector3(3.0, 7.8, -0.6)), 0.0)
		var shade := VisionKit.many(_mesh(b), null, all)
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(shade)
		var q := QuadMesh.new()
		q.size = Vector2(0.86, 1.21)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		add_child(_tinted(q, m, lit, tint))

	## The rows behind, up the rise: only their roofs and chimneys are ever seen.
	func _roofs() -> void:
		var b := _builder(77)
		b.box("brick", Vector3(6.0, 7.0, 7.0), AnvilHubs.x(Vector3(0, 3.0, 0)), 0.03)
		b.add("slate", AnvilHubs.prism(PackedVector2Array([Vector2(-3.8, -0.1), Vector2(3.8, -0.1), Vector2(0, 2.7)]), 6.1), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 6.5, 0)))
		b.box("brick", Vector3(0.9, 3.4, 1.5), AnvilHubs.x(Vector3(3.0, 8.3, -0.4)), 0.03)
		for z: float in [-0.8, 0.0]:
			b.cyl("brick", 0.17, 0.6, AnvilHubs.x(Vector3(3.0, 10.0, z)), 0.02, 6)
		var xfs: Array[Transform3D] = []
		for row: int in 3:
			for i: int in 15 + row * 4:
				if _rng.randf() < 0.1:
					continue
				xfs.append(AnvilHubs.x(Vector3((i - 7 - row * 2) * 6.1 + row * 2.3, 0.6 + row * 2.6 + r(-0.3, 0.3), -42.0 - row * 13.0)))
		add_child(VisionKit.many(_mesh(b), null, xfs))

	func _yard() -> void:
		var b := BoxMesh.new()
		b.size = Vector3(160, 0.4, 150)
		add_child(VisionKit.node(b, AnvilHubs.mat("cobble"), Vector3(0, -0.2, -50)))
		var k := _builder(5)
		for p: Array in [[Vector3(-8.5, 0, -17.6), 0.0], [Vector3(4.5, 0, -17.6), 0.0], [Vector3(-12.6, 0, -6.5), 90.0], [Vector3(-12.6, 0, 1.5), 90.0]]:
			var t: Transform3D = AnvilHubs.x(p[0], Vector3(0, float(p[1]), 0))
			k.box("paint:accent", Vector3(2.0, 0.1, 0.6), t * AnvilHubs.x(Vector3(0, 0.5, 0)), 0.03)
			for sd: float in [-0.8, 0.8]:
				k.box("dark_steel", Vector3(0.1, 0.5, 0.5), t * AnvilHubs.x(Vector3(sd, 0.25, 0)), 0.02)
		add_child(VisionKit.node(_mesh(k), null))

	func _great() -> void:
		var b := _builder(2015)
		AnvilHubs.great_lantern(b, GREAT, 1.15)
		var mesh := _mesh(b)
		_head = StandardMaterial3D.new()
		_head.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		for s: int in mesh.get_surface_count():
			if mesh.surface_get_name(s) == "trim":
				mesh.surface_set_material(s, _head)
		add_child(VisionKit.node(mesh, null, Vector3.ZERO, true))

	## The strings of lanterns round the court, dark tonight.
	func _strings() -> void:
		var b := _builder(9)
		var posts: Array[Vector3] = [Vector3(-12.4, 0, 5), Vector3(-12.4, 0, -6), Vector3(-12.0, 0, -17.2), Vector3(1.0, 0, -18.4), Vector3(17.5, 0, -17.8), Vector3(17.8, 0, -5), Vector3(17.8, 0, 6)]
		for i: int in posts.size():
			var p: Vector3 = posts[i]
			b.box("concrete", Vector3(0.55, 0.35, 0.55), AnvilHubs.x(p + Vector3(0, 0.17, 0)), 0.05)
			b.rod("paint:pole", p + Vector3(0, 0.3, 0), p + Vector3(0, 6.4, 0), 0.1, 6)
			if i == 0:
				continue
			var a: Vector3 = posts[i - 1] + Vector3(0, 6.3, 0)
			var c: Vector3 = p + Vector3(0, 6.3, 0)
			var line := PackedVector3Array()
			for k: int in 9:
				var u: float = k / 8.0
				line.append(a.lerp(c, u) - Vector3(0, 3.6 * u * (1.0 - u), 0))
			b.tube("dark_steel", line, 0.02, 3)
			for k: int in 4:
				var u: float = 0.2 + k * 0.2
				AnvilHubs.lantern(b, a.lerp(c, u) - Vector3(0, 3.6 * u * (1.0 - u) + 0.02, 0), 1.7)
		var mesh := _mesh(b)
		var soot := StandardMaterial3D.new()
		soot.albedo_color = Color(0.09, 0.08, 0.085)
		for s: int in mesh.get_surface_count():
			if mesh.surface_get_name(s) == "dark_steel":
				mesh.surface_set_material(s, soot)
		add_child(VisionKit.node(mesh, null))

	# --- the works, asleep ---

	const STACKS: Array = [[Vector3(-19, 0, -96), 78.0, 5.2], [Vector3(-52, 0, -128), 104.0, 6.6], [Vector3(25, 0, -132), 112.0, 7.0], [Vector3(60, 0, -112), 70.0, 5.0], [Vector3(4, 0, -190), 118.0, 7.0]]

	## The great stacks: riveted shells with their bands and galleries, and nothing coming out of them.
	func _stack(s: Array) -> void:
		var b := _builder(31)
		var h: float = s[1]
		var w: float = s[2]
		var t := Transform3D(Basis(), s[0])
		var p := PackedVector3Array([Vector3(w * 1.25, 0, 0)])
		for k: int in range(1, 9):
			var y: float = h * k / 9.0
			var q: float = w * lerpf(1.2, 0.8, sqrt(k / 9.0))
			p.append_array([Vector3(q, y - 0.3, 0), Vector3(q + 0.22, y - 0.2, 1), Vector3(q + 0.22, y + 0.2, 1), Vector3(q, y + 0.3, 0)])
		p.append_array([Vector3(w * 0.8, h - 0.6, 0), Vector3(w * 0.8 + 0.6, h, 1), Vector3(w * 0.8 + 0.6, h + 0.9, 1), Vector3(w * 0.7, h + 0.9, 1), Vector3(w * 0.7, h - 2.0, 0)])
		b.add("iron", KitMesh.lathe(p, 24), t)
		for g: float in [0.62, 0.9]:
			var gr: float = w * lerpf(1.2, 0.8, sqrt(g))
			b.add("iron", KitMesh.bevel_cylinder(gr + 1.7, 0.35, 0.08, 20), t * AnvilHubs.x(Vector3(0, h * g, 0)))
			b.add("iron", AnvilHubs.ring(gr + 1.6, gr + 1.68, h * g + 1.2, h * g + 1.32, 20), t)
			for k: int in 10:
				var a: float = TAU * k / 10.0
				var o := Vector3(cos(a), 0, sin(a)) * (gr + 1.64)
				b.rod("iron", t * (o + Vector3(0, h * g + 0.3, 0)), t * (o + Vector3(0, h * g + 1.3, 0)), 0.05, 4)
		b.rod("iron", t * Vector3(0.6, 4, w * 1.22), t * Vector3(0.6, h * 0.9, w * 0.88), 0.16, 5)
		var mesh := b.commit(ArrayMesh.new())
		mesh.surface_set_material(0, AnvilHubs.mat("iron"))
		add_child(VisionKit.node(mesh, null))

	## The casting halls between them: saw-tooth roofs against the last warmth on the horizon.
	func _works() -> void:
		var b := _builder(32)
		for w: Array in [[Vector3(-46, 0, -92), 7, 15.0], [Vector3(16, 0, -100), 6, 19.0], [Vector3(70, 0, -96), 5, 14.0]]:
			var n: int = w[1]
			var h: float = w[2]
			var at: Vector3 = w[0]
			b.box("iron", Vector3(n * 6.0, h, 18), AnvilHubs.x(at + Vector3(0, h * 0.5, 0)), 0.1)
			for i: int in n:
				b.add("iron", AnvilHubs.prism(PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(-3, 4.2)]), 18.0), Transform3D(Basis(), at + Vector3((i - n * 0.5 + 0.5) * 6.0, h, 0)))
		var mesh := b.commit(ArrayMesh.new())
		mesh.surface_set_material(0, AnvilHubs.mat("iron"))
		add_child(VisionKit.node(mesh, null))
		for i: int in 2:  # thin air between the roofs and the stacks
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "color": [Color(0.3, 0.24, 0.32, 0.5), Color(0.34, 0.2, 0.22, 0.45)][i], "speed": 0.006, "seed": 0.2 + i * 0.4, "near_m": 20.0, "far_m": 900.0})
			add_child(VisionKit.card(Vector2(260, 34), m, Transform3D(Basis(), Vector3(0, 13.0, [-50.0, -84.0][i]))))

	# --- the people ---

	## One look of Settler at several spots [x, z, turn], all with their backs to us; those with arms
	## up each hold a lantern, let go at `go` + a little.
	func _folk(kind: int, coat: Color, low: Color, hair: Color, arms: float, spots: Array) -> void:
		var xfs: Array[Transform3D] = []
		var k: float = 0.66 if kind == 2 else 1.0
		for s: Array in spots:
			var xf := Transform3D(Basis(Vector3.UP, PI + float(s[2])).scaled(Vector3.ONE * r(0.95, 1.05)), Vector3(float(s[0]), -0.12 if kind == 1 else 0.0, float(s[1])))
			xfs.append(xf)
			if arms > 0.0 and s.size() > 3:
				_add(xf * (Vector3(0.08, 1.7, 0.44) * k), float(s[3]), r(1.7, 2.2), r(0.8, 0.9))
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_color = Color(0.95, 0.8, 0.7)
		m.roughness = 0.9
		add_child(VisionKit.many(VisionKit.settler(kind, coat, low, hair, arms), m, xfs, PackedColorArray(), true))

	func _add(p: Vector3, go: float, up: float, big: float) -> void:
		_from.append(p)
		_go.append(go)
		_up.append(up)
		_big.append(big)
		_ph.append(r(0, TAU))

	func _folk_a() -> void:
		# The first to let go: somebody with a child beside them.
		_folk(1, Color(0.5, 0.22, 0.2), Color(0.3, 0.17, 0.16), Color(0.2, 0.12, 0.07), 1.0, [[-1.5, 1.2, -0.12, FIRST_GO], [-6.2, -8.6, -0.3, 5.7], [5.4, -9.8, 0.25, 6.9], [1.0, -14.6, 0.1, 8.7]])

	func _folk_b() -> void:
		_folk(2, Color(0.55, 0.44, 0.26), Color(0.2, 0.22, 0.3), Color(0.14, 0.09, 0.05), 0.0, [[-0.72, 1.35, 0.35], [6.3, -9.6, 0.3], [-9.0, -4.0, -0.6]])

	func _folk_c() -> void:
		_folk(0, Color(0.27, 0.33, 0.45), Color(0.17, 0.16, 0.2), Color(0.1, 0.07, 0.05), 1.0, [[3.3, -2.2, 0.2, 4.1], [-4.6, -5.2, -0.2, 5.0], [0.6, -8.0, 0.1, 6.2], [-9.6, -10.5, -0.35, 7.0], [7.6, -6.2, 0.35, 6.6], [-2.4, -15.4, 0.0, 9.6]])

	func _folk_d() -> void:
		_folk(2, Color(0.5, 0.25, 0.2), Color(0.18, 0.17, 0.22), Color(0.24, 0.15, 0.08), 1.0, [[-3.7, -5.0, 0.1, 6.0], [2.2, -11.2, 0.2, 7.9], [-7.2, -8.3, 0.1, 8.2]])

	func _folk_e() -> void:
		_folk(1, Color(0.33, 0.38, 0.3), Color(0.24, 0.2, 0.17), Color(0.32, 0.3, 0.28), 1.0, [[1.5, -5.4, 0.0, 4.7], [-2.6, -10.4, -0.1, 7.1], [4.2, -13.4, 0.2, 9.1], [9.2, -8.8, 0.5, 10.2]])

	func _folk_f() -> void:
		_folk(0, Color(0.42, 0.33, 0.24), Color(0.2, 0.17, 0.15), Color(0.26, 0.24, 0.22), 0.0, [[4.1, -2.5, 0.35], [-5.4, -5.6, -0.4], [-9.6, -4.4, -0.7], [8.4, -6.0, 0.4], [-0.3, -8.3, 0.1], [-5.8, -14.0, -0.2], [6.6, -14.2, 0.2]])

	# --- the lanterns ---

	func _lanterns() -> void:
		for i: int in 44:  # the rest of the court, to the sides of us and behind
			_add(Vector3(r(-16, 10), 1.7, r(9, 14)), r(3.0, 13.0), r(2.0, 3.6), r(0.8, 1.0))
		for i: int in 400:  # and every other court of the town, behind the roofs
			# Chosen by how high it stands in the picture at the end, so that they fill the sky evenly.
			var z: float = -lerpf(34.0, 130.0, _rng.randf())
			var high: float = pow(_rng.randf(), 0.85)
			var go: float = lerpf(12.5, 3.6, high) + r(-2.0, 2.5)
			var up: float = (7.0 - z) * tan(deg_to_rad(lerpf(9.0, 64.0, high))) / (17.6 - go)
			# One stream, along the river of stars: from the right, low, to the left, high.
			var az: float = lerpf(0.42, -0.3, high) + (_rng.randfn(0.0, 0.25) if i % 3 > 0 else r(-0.7, 0.6))
			_add(Vector3(tan(az) * (7.0 - z) + 3.4 * up, 1.5, z), go, up, r(0.8, 1.35) - z * 0.007)
		var xfs: Array[Transform3D] = []
		var tint := PackedColorArray()
		var glow := PackedColorArray()
		for i: int in _from.size():
			xfs.append(Transform3D())
			var c: Color = [Color(1.0, 0.6, 0.26), Color(1.0, 0.52, 0.2), Color(1.0, 0.7, 0.38), Color(1.0, 0.44, 0.2)][i % 4]
			tint.append(c)
			_tint.append(c)
			glow.append(Color.BLACK)
		glow.append(Color.BLACK)  # and one for the Great Lantern's head
		var last: Array[Transform3D] = [Transform3D(Basis.from_scale(Vector3.ONE * 17.0), GREAT + Vector3(0, 12.0, 0))]
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.disable_fog = true
		m.albedo_color = Color(1.9, 1.9, 1.9)
		var box := AABB(Vector3(-250, -5, -320), Vector3(500, 220, 360))
		var lamp := _tinted(_paper_lantern(), m, xfs, tint)
		lamp.custom_aabb = box
		add_child(lamp)
		_paper = lamp.multimesh
		var halo := _dots(xfs + last, glow, true)
		halo.custom_aabb = box
		add_child(halo)
		_halo = halo.multimesh

	## A paper lantern, 70 cm: open below where the flame is, brightest there, its seams showing.
	func _paper_lantern() -> ArrayMesh:
		var s := VisionKit.Soup.new()
		var prof: Array[Vector3] = [Vector3(0.17, 0.0, 0.6), Vector3(0.2, 0.05, 1.0), Vector3(0.255, 0.26, 0.86), Vector3(0.285, 0.46, 0.62), Vector3(0.25, 0.6, 0.46), Vector3(0.13, 0.69, 0.36), Vector3(0.01, 0.71, 0.34)]
		for p: Vector3 in prof:
			for k: int in 13:
				var a: float = TAU * k / 12.0
				var g: float = p.z * (0.8 if k % 3 == 0 else 1.0)
				s.vert(Vector3(cos(a) * p.x, p.y, sin(a) * p.x), Vector3(cos(a), 0, sin(a)), Color(g, g * lerpf(0.75, 1.0, p.z), g * lerpf(0.5, 1.0, p.z)))
		for j: int in prof.size() - 1:
			for k: int in 12:
				var q: int = j * 13 + k
				s._quad(q, q + 1, q + 14, q + 13)
		return s.mesh()

	func _lights() -> void:
		_pool = _omni(28.0)
		_near = _omni(13.0)
		_far = _omni(20.0)

	func _omni(reach: float) -> OmniLight3D:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.47)
		l.omni_range = reach
		l.omni_attenuation = 1.2
		add_child(l)
		return l

	## Where lantern i is at second t: a slow start out of the hands, then up and away on one wind.
	func _where(i: int, t: float) -> Vector3:
		var a: float = maxf(t - _go[i], 0.0)
		var h: float = _up[i] * (a - 2.4 * (1.0 - exp(-a / 2.4)))
		var wide: float = _up[i] * 0.5  # the far ones climb faster, and drift as much further
		var k: float = h / wide
		var ph: float = _ph[i]
		var free: float = 1.0 - exp(-a * 0.5)
		return _from[i] + Vector3(((-0.14 - 0.0045 * k) * k + 3.0 * sin(k * 0.08)) * wide + free * 0.3 * sin(t * 0.7 + ph), h, (-0.1 - 0.004 * k) * k * wide + free * 0.3 * cos(t * 0.55 + ph * 1.7))

	func tick(t: float) -> void:
		var u: float = glide(t)
		var tilt: float = smoothstep(4.5, 16.5, t)
		if calm:
			tilt = 0.3 + 0.35 * smoothstep(4.0, 17.0, t)
		var eye := Vector3(lerpf(1.6, 0.4, u), lerpf(1.55, 2.5, u), lerpf(7.6, 6.2, u))
		var el: float = deg_to_rad(lerpf(6.5, 32.0, tilt))
		var az: float = deg_to_rad(lerpf(-3.0, -5.0, u))
		view(eye, eye + Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)) * 20.0, lerpf(50.0, 58.0, tilt))
		if _head:
			# The Great Lantern is turned down first, so that the dark can come in.
			_head.albedo_color = Color(1.0, 0.5, 0.18) * lerpf(1.5, 0.3, smoothstep(0.5, 7.0, t))
		if _far == null:
			return
		for i: int in _from.size():
			var p: Vector3 = _where(i, t)
			var sway: float = 1.0 - exp(-maxf(t - _go[i], 0.0) * 0.6)
			var bs := Basis(Vector3(cos(_ph[i]), 0, sin(_ph[i])), sway * 0.09 * sin(t * 0.8 + _ph[i])) * Basis(Vector3.UP, _ph[i] + t * 0.12 * sway)
			_paper.set_instance_transform(i, Transform3D(bs.scaled(Vector3.ONE * _big[i]), p))
			# Paper is pale and dark until its flame is lit, a little before it goes.
			var lit: float = smoothstep(-2.6, -0.6, t - _go[i]) if i > 0 else 1.0
			var c: Color = _tint[i]
			_paper.set_instance_color(i, Color(0.1, 0.1, 0.12).lerp(c, lit))
			_halo.set_instance_color(i, Color(c.r, c.g * 0.82, c.b * 0.7) * 0.34 * lit)
			_halo.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _big[i] * 2.6), p + Vector3(0, 0.3, 0)))
		_halo.set_instance_color(_from.size(), Color(1.0, 0.5, 0.2) * lerpf(0.3, 0.06, smoothstep(0.5, 7.0, t)))
		# The light in the court swells as they are lit, and climbs away with them.
		var gone: float = smoothstep(6.0, 15.0, t)
		_pool.position = Vector3(-1.0, 2.8 + 12.0 * gone, lerpf(-9.0, -15.0, gone))
		_pool.light_energy = 0.4 + 4.6 * smoothstep(1.5, 6.0, t) - 1.0 * smoothstep(8.0, 15.0, t)
		# One light goes with the first lantern, then slides up the west row with another.
		if t < 6.0:
			_near.position = _where(0, t) + Vector3(0, 0.2, -0.3)
			_near.light_energy = 2.6 * (1.0 - smoothstep(3.6, 5.8, t))
		else:
			_near.position = _where(WEST, t) + Vector3(-2.4, 0.5, 1.0)
			_near.light_energy = 5.0 * smoothstep(6.0, 7.6, t)
		# The other: the Great Lantern going down, a lantern along the north row, and last the
		# many passing the nearest stack.
		if t < 6.2:
			_far.position = GREAT + Vector3(-2.6, 8.0, 2.6)
			_far.omni_range = 20.0
			_far.light_energy = 5.0 * (1.0 - smoothstep(0.5, 6.0, t))
		elif t < 13.6:
			_far.position = _where(NORTH, t) + Vector3(0.8, 0.5, -2.2)
			_far.omni_range = 14.0
			_far.light_energy = 5.0 * smoothstep(6.2, 8.0, t) * (1.0 - smoothstep(12.0, 13.5, t))
		else:
			_far.position = Vector3(-6.0, 30.0 + (t - 13.6) * 4.0, -80.0)
			_far.omni_range = 46.0
			_far.light_energy = 22.0 * smoothstep(13.6, 16.5, t)
