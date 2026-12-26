class_name VisionScenes
extends RefCounted
## The five visions the old TVs of Verdance show (story/vision_player.gd plays them): small 3D sets of
## Verdance as it was, oldest first. Each is built in short steps while the static plays, moves by
## its own clock (tick(t) sets everything for second t, so any moment can be looked at), and is
## freed when the static takes it back. Sizes are metres; nothing here touches the real planet.

## The plant shaders take "up" from a point's place on the planet: every set stands this far up +Y.
const LIFT := Vector3(0, 4000, 0)


static func make(kind: String) -> Stage:
	match kind:
		"sea": return Sea.new()
		"ferns": return Ferns.new()
		"birds": return Birds.new()
		"town": return Town.new()
		"leaving": return Leaving.new()
	var own: GDScript = own_script(kind)
	return own.make() if own else null


## The later planets' visions have a file each, story/visions/<scene>.gd:
##   static func make() -> VisionScenes.Stage
##   static func files() -> PackedStringArray     everything it loads
##   const BEDS: Array                            its sounds, as StorySfx.VISION_BEDS has them
##   static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV
##       makes one of them on a worker thread; null for one StorySfx already knows
static func own_script(kind: String) -> GDScript:
	var path: String = "res://story/visions/%s.gd" % kind
	return load(path) as GDScript if ResourceLoader.exists(path) else null


## What a vision reads from disk, for the loader threads to fetch while Lumi walks up to the set.
static func files(kind: String) -> PackedStringArray:
	var own: GDScript = own_script(kind)
	if own:
		var l: PackedStringArray = own.files()
		l.append("res://art/shaders/vision_crt.gdshader")
		return l
	var out := PackedStringArray([VisionKit.FROND, VisionKit.BEAST, VisionKit.SKY, VisionKit.SHAFT, "res://art/shaders/vision_crt.gdshader"])
	var tex: Array = {"sea": ["damp_sand"], "ferns": ["leafy_grass"], "birds": ["leafy_grass"], "town": ["concrete_pavement", "concrete_wall_008", "dirt"], "leaving": ["concrete_pavement", "concrete_wall_008"]}.get(kind, [])
	for t: String in tex:
		for m: String in ["diff", "nor_gl"] + (["arm"] if kind in ["town", "leaving"] else []):
			out.append(AssetLib.TEX_DIR % [t, t, m])
	match kind:
		"sea": out.append_array([VisionKit.GROUND, VisionKit.SURFACE])
		"ferns": out.append(VisionKit.GROUND)
		"birds": out.append_array([VisionKit.GROUND, VisionKit.RIVER, "res://plants/flora.gdshader", "res://art/shaders/fauna.gdshader", FloraKit.GLB, FloraKit.ATLAS])
		"town": out.append_array(["res://plants/flora.gdshader", FloraKit.GLB, FloraKit.ATLAS])
		"leaving":
			out.append_array([VisionKit.PUFF, "res://art/shaders/rocket_plume.gdshader", "res://plants/flora.gdshader", FloraKit.GLB, FloraKit.ATLAS, "res://assets/litter/litter.tres"])
			for g: String in ["can_01", "can_02", "can_03", "food_01", "bag_01", "bag_02", "cardboard_01", "cardboard_02", "bottle_01"]:
				out.append("res://assets/litter/%s.res" % g)
	return out


class Stage extends Node3D:
	var cam: Camera3D
	var env: Environment
	var sun: DirectionalLight3D
	var length_s: float = 20.0
	var calm: bool = false  # reduced motion: the camera holds nearly still
	var _rng := RandomNumberGenerator.new()

	func _init() -> void:
		position = LIFT
		cam = Camera3D.new()
		cam.fov = 50.0
		cam.near = 0.1
		cam.far = 2200.0
		add_child(cam)
		env = Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color.BLACK
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.glow_enabled = true
		env.glow_intensity = 0.7
		env.glow_bloom = 0.06
		env.glow_hdr_threshold = 1.0
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		env.adjustment_enabled = true
		env.fog_enabled = true
		env.set_meta("own_look", true)  # the quality preset leaves it alone
		var we := WorldEnvironment.new()
		we.environment = env
		add_child(we)
		sun = DirectionalLight3D.new()
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_max_distance = 90.0
		add_child(sun)

	## The set's parts, each a few milliseconds, run one after another by the player.
	func steps() -> Array[Callable]:
		return []

	func tick(_t: float) -> void:
		pass

	func light_from(dir: Vector3, col: Color, energy: float) -> void:
		sun.look_at_from_position(LIFT + dir.normalized() * 10.0, LIFT, Vector3.UP if absf(dir.normalized().y) < 0.95 else Vector3.BACK)
		sun.light_color = col
		sun.light_energy = energy

	func ambient(col: Color, energy: float) -> void:
		env.ambient_light_color = col
		env.ambient_light_energy = energy

	func fog(col: Color, density: float, sun_scatter: float = 0.0) -> void:
		env.fog_light_color = col
		env.fog_light_energy = 1.0
		env.fog_density = density
		env.fog_sun_scatter = sun_scatter
		env.fog_sky_affect = 0.0

	func view(at: Vector3, to: Vector3, fov: float = 50.0) -> void:
		cam.transform = Transform3D(Basis(), at).looking_at(to, Vector3.UP)
		cam.fov = fov

	## Slow in, slow out across the whole vision; a much smaller path with reduced motion.
	func glide(t: float) -> float:
		var u: float = clampf(t / length_s, 0.0, 1.0)
		u = lerpf(u, smoothstep(0.0, 1.0, u), 0.6)
		return 0.35 + u * 0.3 if calm else u

	## The game's leaves, a little darker: these low suns shine straight through them.
	func leaves(gain: float) -> ShaderMaterial:
		var m := FloraKit.material().duplicate() as ShaderMaterial
		m.set_shader_parameter("leaf_gain", gain)
		return m

	func r(a: float, b: float) -> float:
		return _rng.randf_range(a, b)


# --- 1. The warm sea ---------------------------------------------------------------------------

class Sea extends Stage:
	const TOP := 24.0
	const WATER := Color(0.075, 0.34, 0.36)
	const STONES: Array = [[-4.6, -8.2, 1.5], [-6.1, -9.4, 0.9], [-3.1, -7.3, 0.55], [5.2, -11.5, 1.2], [6.6, -12.6, 1.9], [3.9, -10.6, 0.5], [-0.6, -17.5, 0.8], [0.6, -18.4, 1.3], [-13.0, -22.0, 2.4], [13.0, -27.0, 2.8], [-6.0, -34.0, 2.2]]
	var _giants: Array[Dictionary] = []
	var _shoal: MultiMeshInstance3D
	var _fish: Array[Vector4] = []

	func _init() -> void:
		super()
		_rng.seed = 11
		ambient(Color(0.2, 0.5, 0.52), 0.75)
		fog(WATER, 0.021)
		env.background_color = WATER
		light_from(Vector3(0.25, 1.0, -0.35), Color(0.78, 1.0, 0.93), 1.5)
		env.adjustment_saturation = 0.95
		env.adjustment_contrast = 1.08
		env.tonemap_exposure = 1.15

	func _floor(x: float, z: float) -> float:
		return 1.1 * sin(x * 0.07 + 0.6) * cos(z * 0.06) + 0.45 * sin(x * 0.21 + z * 0.13) + 0.09 * sin(z * 1.7 + sin(x * 0.4) * 1.5 + x * 0.3)

	func steps() -> Array[Callable]:
		return [_sand, _stones, _surface, _kelp, _giant_mesh, _small, _rays]

	func _sand() -> void:
		var m := VisionKit.mat(VisionKit.GROUND, {
			"tex": AssetLib.tex("damp_sand", "diff"), "nrm": AssetLib.tex("damp_sand", "nor_gl"), "tex_m": 5.0, "tint": Color(0.35, 0.6, 0.66), "tint_b": Color(0.19, 0.38, 0.44),
			"caustics": 2.0, "steep_at": 0.2, "patch_m": 9.0})
		add_child(VisionKit.node(VisionKit.ground(150.0, 74, _floor, Vector2(0, -45)), m))
		var q := PlaneMesh.new()  # the floor goes on into the dark, under the swells
		q.size = Vector2(900, 900)
		add_child(VisionKit.node(q, m, Vector3(0, -1.7, -300)))
		var far := SphereMesh.new()  # and the water closes behind everything: the fog colours it
		far.radius = 700.0
		far.height = 1400.0
		far.radial_segments = 16
		far.rings = 8
		far.flip_faces = true
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = WATER
		add_child(VisionKit.node(far, fm))

	## Worn stones half in the sand, the nearest ones low in the picture's corners.
	func _stones() -> void:
		var s := VisionKit.Soup.new()
		s.loft([[Vector3(0, -0.1, -1.0), 0.25, 0.2], [Vector3(0.05, 0.0, -0.7), 0.72, 0.5], [Vector3(-0.08, 0.06, -0.1), 0.95, 0.72], [Vector3(0.1, 0.0, 0.5), 0.75, 0.5], [Vector3(0, -0.1, 0.95), 0.25, 0.2]],
			Vector3.RIGHT, 12, Vector2.ZERO, Vector2.ZERO, 0.0)
		var xfs: Array[Transform3D] = []
		for p: Array in STONES:  # [x, z, size]
			xfs.append(Transform3D(Basis(Vector3.UP, float(p[0]) * 2.3).scaled(Vector3(1.0, 0.75, 1.1) * float(p[2])), Vector3(p[0], _floor(p[0], p[1]) - 0.12 * float(p[2]), p[1])))
		add_child(VisionKit.many(s.mesh(), VisionKit.mat(VisionKit.GROUND, {"tex": AssetLib.tex("damp_sand", "diff"), "nrm": AssetLib.tex("damp_sand", "nor_gl"), "tex_m": 1.7, "tint": Color(0.23, 0.37, 0.37), "tint_b": Color(0.14, 0.26, 0.22),
			"caustics": 1.6, "steep": Color(0.05, 0.1, 0.1), "steep_at": 0.35, "patch_m": 1.2}), xfs))

	func _surface() -> void:
		var q := PlaneMesh.new()
		q.size = Vector2(420, 420)
		add_child(VisionKit.node(q, VisionKit.mat(VisionKit.SURFACE, {"window": Color(0.72, 0.93, 0.88), "deep": Color(0.06, 0.3, 0.32), "sun_at": LIFT + Vector3(9, TOP, -34), "power": 2.2}), Vector3(0, TOP, -40)))

	func _kelp() -> void:
		var m := VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.11, 0.17, 0.07), "leaf_b": Color(0.2, 0.22, 0.08), "stem": Color(0.12, 0.13, 0.06), "sway": 0.9, "sway_hz": 0.09, "glow": 0.9, "caustics": 0.35})
		for k: int in 3:
			var xfs: Array[Transform3D] = []
			for i: int in 22:
				var side: float = -1.0 if i % 2 == 0 else 1.0
				var z: float = r(-62, -6)
				var x: float = side * (r(8, 13) + absf(z) * r(0.22, 0.75))
				if i == 0 and k < 2:
					x = -5.2 + k * 1.1
					z = -4.4 - k * 1.6
				xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.8, 1.2)), Vector3(x, _floor(x, z) - 0.1, z)))
			add_child(VisionKit.many(VisionKit.kelp([15.0, 11.0, 6.0][k], k * 7 + 3), m, xfs, PackedColorArray(), true))
		var grass := VisionKit.fern_crown(16, 1.0, 5, 7, 0.15)
		var gm := VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.16, 0.27, 0.1), "leaf_b": Color(0.36, 0.3, 0.16), "stem": Color(0.2, 0.2, 0.1), "sway": 0.25, "sway_hz": 0.11, "glow": 0.6, "caustics": 0.6})
		var gx: Array[Transform3D] = []
		for i: int in 130:
			var x: float = r(-34, 34)
			var z: float = r(-58, 1)
			if sin(x * 0.23) * cos(z * 0.19 + 1.0) < -0.1:
				continue
			if i % 3 == 0:  # a third of it grows in the lee of the stones
				var by: Array = STONES[floori(i / 3.0) % STONES.size()]
				x = float(by[0]) + r(-1.5, 1.5) * float(by[2])
				z = float(by[1]) + r(-0.4, 1.7) * float(by[2])
			gx.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(1, 1.7, 1) * r(0.5, 1.2)), Vector3(x, _floor(x, z) - 0.05, z)))
		add_child(VisionKit.many(grass, gm, gx))

	func _giant_mesh() -> void:
		var mesh := VisionKit.drifter()
		for g: Array in [
			# start, end, size, start phase, first second, last second
			[Vector3(-34, 12.5, -33), Vector3(36, 14.0, -34), 1.15, 0.3, -3.0, 22.0],
			[Vector3(-46, 8.8, -34), Vector3(24, 10.0, -33), 0.48, 1.7, -3.0, 22.0],
			[Vector3(9.5, 13.4, 30), Vector3(-13, 15.5, -56), 1.0, 2.1, 6.0, 26.0],
			[Vector3(40, 15.5, -66), Vector3(-26, 16.5, -58), 1.25, 4.0, -6.0, 28.0],
		]:
			var m := VisionKit.mat(VisionKit.BEAST, {"mode": 0, "body_len": 21.0, "body_half": 1.9, "back": Color(0.13, 0.19, 0.2), "belly": Color(0.66, 0.68, 0.6),
				"mark": Color(0.045, 0.07, 0.08), "mottle": 0.75, "mottle_m": 1.5, "caustics": 0.8, "rough": 0.55, "rim": 0.5})
			var n := VisionKit.node(mesh, m, Vector3.ZERO, true)
			n.extra_cull_margin = 6.0
			add_child(n)
			_giants.append({"n": n, "m": m, "a": g[0], "b": g[1], "s": g[2], "ph": g[3], "t0": g[4], "t1": g[5]})

	func _small() -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 110:
			_fish.append(Vector4(r(-1, 1), r(-1, 1), r(-1, 1), r(0, TAU)))
			xfs.append(Transform3D())
			cu.append(Color(r(0, TAU), 0.0, 0.0, 9.0))
		var m := VisionKit.mat(VisionKit.BEAST, {"mode": 0, "body_len": 0.44, "body_half": 5.0, "back": Color(0.24, 0.36, 0.36), "belly": Color(0.9, 0.95, 0.9), "mottle": 0.0, "rough": 0.25, "caustics": 0.9})
		_shoal = VisionKit.many(VisionKit.small_fish(), m, xfs, cu)
		_shoal.custom_aabb = AABB(Vector3(-60, 0, -90), Vector3(120, 30, 120))
		add_child(_shoal)
		# Specks drifting in the light.
		var p := CPUParticles3D.new()
		p.amount = 160
		p.lifetime = 14.0
		p.preprocess = 14.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(12, 7, 10)
		p.position = Vector3(0, 8, -9)
		p.gravity = Vector3(0, -0.02, 0)
		p.initial_velocity_min = 0.02
		p.initial_velocity_max = 0.12
		p.spread = 180.0
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.4
		var q := QuadMesh.new()
		q.size = Vector2(0.035, 0.035)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.albedo_color = Color(0.8, 1.0, 0.92, 0.32)
		pm.albedo_texture = VisionScenes.soft_dot()
		q.material = pm
		p.mesh = q
		add_child(p)

	func _rays() -> void:
		for i: int in 9:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 0, "color": Color(0.62, 0.95, 0.88, 0.15), "speed": 0.045, "scale": 4.5, "seed": float(i) * 0.37, "near_m": 9.0})
			var z: float = -12.0 - i * 5.5
			var b := Basis(Vector3.UP, r(-0.5, 0.5)) * Basis(Vector3.FORWARD, 0.24)
			add_child(VisionKit.card(Vector2(30, 34), m, Transform3D(b, Vector3(r(-12, 14), TOP - 15.5, z))))

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(-2.2, 2.6, u), lerpf(4.6, 6.4, u), lerpf(3.0, -3.5, u)), Vector3(lerpf(-3.0, 1.5, u), lerpf(10.2, 12.6, u), -30.0), 58.0)
		for g: Dictionary in _giants:
			var k: float = (t - float(g["t0"])) / (float(g["t1"]) - float(g["t0"]))
			var n: Node3D = g["n"]
			n.visible = k > -0.02 and k < 1.05
			var a: Vector3 = g["a"]
			var b: Vector3 = g["b"]
			var p: Vector3 = a.lerp(b, k) + Vector3(0, sin(k * PI * 2.0 + float(g["ph"])) * 0.9, sin(k * PI) * 3.0)
			var p2: Vector3 = a.lerp(b, k + 0.01) + Vector3(0, sin((k + 0.01) * PI * 2.0 + float(g["ph"])) * 0.9, sin((k + 0.01) * PI) * 3.0)
			var bs := Basis.looking_at(-(p2 - p), Vector3.UP) * Basis(Vector3.BACK, 0.12 * sin(t * 0.35 + float(g["ph"])))
			n.transform = Transform3D(bs.scaled(Vector3.ONE * float(g["s"])), p)
			(g["m"] as ShaderMaterial).set_shader_parameter("phase", float(g["ph"]) + t * (0.95 if float(g["s"]) > 0.7 else 1.35))
		if _shoal:
			for i: int in _fish.size():
				_shoal.multimesh.set_instance_transform(i, _fish_at(_fish[i], t))

	func _fish_at(f: Vector4, t: float) -> Transform3D:
		var a: Vector3 = _fish_pos(f, t)
		var b: Vector3 = _fish_pos(f, t + 0.05)
		return Transform3D(Basis.looking_at(a - b, Vector3.UP).scaled(Vector3.ONE * (1.25 + 0.3 * f.x)), a)

	func _fish_pos(f: Vector4, t: float) -> Vector3:
		var s: float = t * 0.17 - f.x * 0.22
		var c := Vector3(9.0 * sin(s * 1.5 + 2.4) + 1.0, 6.4 + 1.3 * sin(s * 2.1), -15.0 + 5.0 * cos(s * 1.5 + 2.4))
		return c + Vector3(f.y * 2.6 + 0.25 * sin(t * 1.1 + f.w), f.z * 1.5 + 0.2 * sin(t * 0.8 + f.w * 2.0), f.x * f.y * 2.2)


# --- 2. The forest of ferns -----------------------------------------------------------------------

class Ferns extends Stage:
	var _herd: Array[Dictionary] = []

	func _init() -> void:
		super()
		_rng.seed = 29
		ambient(Color(0.42, 0.54, 0.46), 0.36)
		fog(Color(0.5, 0.56, 0.44), 0.015, 0.16)
		env.background_color = Color(0.6, 0.64, 0.5)
		env.fog_height = 4.0
		env.fog_height_density = 0.05
		light_from(Vector3(-0.45, 0.62, -1.0), Color(1.0, 0.9, 0.66), 2.3)
		env.adjustment_contrast = 1.1
		env.adjustment_saturation = 0.92

	func _land(x: float, z: float) -> float:
		return 0.7 * sin(x * 0.09 + 1.0) * cos(z * 0.08) + 0.18 * sin(x * 0.5 + z * 0.3) - 0.5 * exp(-pow((z + 19.0) / 6.0, 2.0))

	func steps() -> Array[Callable]:
		return [_earth, _trees_a, _trees_b, _under, _beasts, _air]

	func _earth() -> void:
		add_child(VisionKit.node(VisionKit.ground(130.0, 64, _land, Vector2(0, -45)), VisionKit.mat(VisionKit.GROUND, {
			"tex": AssetLib.tex("leafy_grass", "diff"), "nrm": AssetLib.tex("leafy_grass", "nor_gl"), "tex_m": 3.0, "tint": Color(0.3, 0.38, 0.24), "tint_b": Color(0.17, 0.32, 0.15), "steep_at": 0.3, "patch_m": 3.5})))
		add_child(VisionKit.dome(VisionKit.mat(VisionKit.SKY, {"sky_top": Color(0.5, 0.62, 0.62), "sky_mid": Color(0.78, 0.8, 0.66), "sky_low": Color(0.68, 0.7, 0.55),
			"sun_dir": Vector3(-0.45, 0.62, -1.0), "sun2_dir": Vector3(-0.1, 0.5, -1.0), "sun_power": 3.0, "cloud": 0.2})))

	func _leaf(a: Color, b: Color, sway: float, glow: float = 1.1) -> ShaderMaterial:
		return VisionKit.mat(VisionKit.FROND, {"leaf": a, "leaf_b": b, "stem": Color(0.17, 0.12, 0.075), "sway": sway, "sway_hz": 0.13, "glow": glow, "shine": 0.3 if glow > 1.0 else 0.06})

	func _trees_a() -> void:
		_grove(0)

	func _trees_b() -> void:
		_grove(1)

	func _grove(which: int) -> void:
		var crowns: Array[Transform3D] = []
		var trunks: Array[Transform3D] = []
		var spots: Array[Vector3] = []
		if which == 0:
			spots = [Vector3(-8.5, 11.0, -9), Vector3(10.5, 13.0, -11.5), Vector3(-15, 14.5, -15), Vector3(4.6, 8.6, -30), Vector3(-5.5, 13.5, -33)]
		for i: int in 62:
			var z: float = r(-95, -27) if i % 5 != 0 else r(-14, -3)
			var x: float = r(-1.0, 1.0) * (14.0 + absf(z) * 0.72)
			if z > -15.0 and absf(x) < 9.0:
				x = signf(x) * r(10, 20)
			spots.append(Vector3(x, r(8.5, 16.5), z))
		for s: Vector3 in spots:
			var foot := Vector3(s.x, _land(s.x, s.z) - 0.2, s.z)
			var lean := Vector3(r(-0.07, 0.07), 1.0, r(-0.07, 0.07)).normalized()
			var b := Basis(Quaternion(Vector3.UP, lean))
			var w: float = r(0.2, 0.32)
			trunks.append(Transform3D(b * Basis.from_scale(Vector3(w, s.y, w)), foot))
			crowns.append(Transform3D(b * Basis(Vector3.UP, r(0, TAU)) * Basis.from_scale(Vector3.ONE * r(0.82, 1.2)), foot + lean * (s.y - 0.1)))
		add_child(VisionKit.many(VisionKit.fern_crown(17, 4.8, 3 + which * 5, 24), _leaf(Color(0.1, 0.19, 0.05), Color(0.24, 0.31, 0.08), 0.35), crowns, PackedColorArray(), true))
		add_child(VisionKit.many(VisionKit.fern_trunk(), _leaf(Color.BLACK, Color.BLACK, 0.1), trunks, PackedColorArray(), true))

	func _under() -> void:
		var xfs: Array[Transform3D] = []
		for i: int in 640:
			var z: float = r(-1, 0) * r(0, 1) * 62.0 + 1.5 if i % 3 != 0 else r(-15, -3)
			var x: float = r(-1, 1) * (9.0 + absf(z) * 0.7)
			if absf(z + 19.5) < 3.6 or (absf(x) < 3.4 and z > -3.2):
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.3, 1.15)), Vector3(x, _land(x, z) + 0.05, z)))
		for i: int in 48:  # and low ones over the bare ground at our feet
			var x: float = r(-5.0, 7.0)
			var z: float = r(-5.2, -1.2)
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.2, 0.42)), Vector3(x, _land(x, z) + 0.02, z)))
		add_child(VisionKit.many(VisionKit.fern_crown(12, 1.7, 21, 15, 0.8), _leaf(Color(0.12, 0.22, 0.05), Color(0.29, 0.36, 0.09), 0.12, 0.45), xfs, PackedColorArray(), true))

	func _beasts() -> void:
		var big := VisionKit.grazer()
		var small := VisionKit.grazer(true)
		for g: Array in [
			# start x, z, size, speed, phase, young
			[-17.0, -20.5, 1.0, 1.5, 0.0, 0], [-27.5, -22.0, 0.46, 1.52, 1.2, 1], [-31.0, -18.5, 0.92, 1.5, 2.6, 0],
			[-9.0, -31.0, 1.08, 1.4, 4.0, 0], [-46.0, -20.0, 1.05, 1.5, 5.2, 0], [4.0, -44.0, 1.0, 1.3, 0.8, 0], [-22.0, -47.0, 1.1, 1.3, 3.1, 0],
		]:
			var m := VisionKit.mat(VisionKit.BEAST, {"mode": 1, "body_len": 14.0, "back": Color(0.17, 0.14, 0.1), "belly": Color(0.42, 0.36, 0.26), "mark": Color(0.06, 0.05, 0.04),
				"mottle": 0.8, "mottle_m": 1.1, "gait": 0.3, "rim": 0.6, "rough": 0.85})
			var n := VisionKit.node(small if int(g[5]) == 1 else big, m, Vector3.ZERO, true)
			n.extra_cull_margin = 3.0
			add_child(n)
			_herd.append({"n": n, "m": m, "x": g[0], "z": g[1], "s": g[2], "v": g[3], "ph": g[4]})

	func _air() -> void:
		for i: int in 5:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 0, "color": Color(1.0, 0.94, 0.72, 0.2), "speed": 0.014, "scale": 5.0, "seed": 0.7 + i * 0.31, "near_m": 9.0})
			add_child(VisionKit.card(Vector2(34, 32), m, Transform3D(Basis(Vector3.FORWARD, -0.42), Vector3(-3.0 + i * 2.5, 11.0, -15.0 - i * 7.0))))
		for i: int in 4:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 2, "color": Color(0.84, 0.86, 0.7, 0.42), "speed": 0.012, "scale": 12.0, "seed": i * 0.23, "near_m": 8.0})
			add_child(VisionKit.card(Vector2(90, 9), m, Transform3D(Basis(), Vector3(0, 2.6, -14.5 - i * 9.5))))
		var p := CPUParticles3D.new()  # spores in the beams
		p.amount = 90
		p.lifetime = 12.0
		p.preprocess = 12.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(9, 4, 7)
		p.position = Vector3(0, 4, -8)
		p.gravity = Vector3(0, 0.012, 0)
		p.initial_velocity_min = 0.03
		p.initial_velocity_max = 0.18
		p.spread = 180.0
		var q := QuadMesh.new()
		q.size = Vector2(0.045, 0.045)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.albedo_color = Color(1.0, 0.95, 0.75, 0.55)
		pm.albedo_texture = VisionScenes.soft_dot()
		q.material = pm
		p.mesh = q
		add_child(p)

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(-2.6, 2.4, u), lerpf(1.5, 2.1, u), lerpf(2.5, 0.5, u)), Vector3(lerpf(-3.5, 2.2, u), lerpf(4.6, 5.6, u), -20.0), 60.0)
		for g: Dictionary in _herd:
			var x: float = float(g["x"]) + t * float(g["v"])
			var z: float = float(g["z"])
			var s: float = g["s"]
			(g["n"] as Node3D).transform = Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.05 * sin(t * 0.2 + float(g["ph"]))).scaled(Vector3.ONE * s), Vector3(x, _land(x, z), z))
			(g["m"] as ShaderMaterial).set_shader_parameter("phase", float(g["ph"]) + t * float(g["v"]) / (s * 0.82))


# --- 3. The first birds ------------------------------------------------------------------------------

class Birds extends Stage:
	const RIVER_Y := 0.0
	var _flock: MultiMeshInstance3D
	var _far: MultiMeshInstance3D
	var _seat: Array[Vector4] = []
	var _noise := FastNoiseLite.new()

	func _init() -> void:
		super()
		_rng.seed = 7
		_noise.seed = 5
		_noise.frequency = 0.006
		_noise.fractal_octaves = 4
		ambient(Color(0.36, 0.46, 0.72), 0.34)
		fog(Color(0.56, 0.47, 0.52), 0.0012, 0.2)
		light_from(Vector3(-0.42, 0.2, -1.0), Color(1.0, 0.76, 0.5), 2.4)
		sun.directional_shadow_max_distance = 260.0
		env.adjustment_contrast = 1.16
		env.adjustment_saturation = 1.08

	func _bend(z: float) -> float:
		return 46.0 * sin(z * 0.0095 + 0.4) + 14.0 * sin(z * 0.023)

	func _land(x: float, z: float) -> float:
		var d: float = absf(x - _bend(z))
		var bank: float = smoothstep(15.0, 27.0, d) * 3.4 - 2.2
		var hill: float = smoothstep(75.0, 330.0, d)
		return bank + hill * (12.0 + 66.0 * (0.5 + 0.5 * _noise.get_noise_2d(x, z)) + hill * 36.0) + 2.2 * _noise.get_noise_2d(x * 4.0, z * 4.0) * smoothstep(20.0, 40.0, d)

	func steps() -> Array[Callable]:
		return [_near_land, _far_land, _water, _woods, _woods_c, _woods_b, _birds, _mist]

	func _ground_mat() -> ShaderMaterial:
		return VisionKit.mat(VisionKit.GROUND, {"tex": AssetLib.tex("leafy_grass", "diff"), "nrm": AssetLib.tex("leafy_grass", "nor_gl"), "tex_m": 9.0, "tint": Color(0.5, 0.62, 0.34), "tint_b": Color(0.62, 0.58, 0.34),
			"steep": Color(0.36, 0.31, 0.26), "steep_at": 0.72, "patch_m": 60.0})

	func _near_land() -> void:
		add_child(VisionKit.node(VisionKit.ground(420.0, 84, _land, Vector2(0, -150)), _ground_mat(), Vector3.ZERO, true))

	func _far_land() -> void:
		var far := func(x: float, z: float) -> float:
			return _land(x, z) - (3.0 if absf(x) < 206.0 and z > -356.0 else 0.0)
		add_child(VisionKit.node(VisionKit.ground(1300.0, 72, far, Vector2(0, -560)), _ground_mat()))

	func _sky_params() -> Dictionary:
		return {"sky_top": Color(0.15, 0.25, 0.47), "sky_mid": Color(0.56, 0.46, 0.54), "sky_low": Color(1.0, 0.6, 0.36), "sun_dir": Vector3(-0.3, 0.115, -1.0), "sun2_dir": Vector3(-0.12, 0.085, -1.0),
			"sun_power": 9.0, "sun_size": 0.028, "cloud": 0.62, "cloud_lit": Color(1.0, 0.8, 0.62), "cloud_dark": Color(0.52, 0.46, 0.56)}

	func _water() -> void:
		var q := PlaneMesh.new()
		q.size = Vector2(700, 1500)
		add_child(VisionKit.node(q, VisionKit.mat(VisionKit.RIVER, _sky_params()), Vector3(0, RIVER_Y, -560)))
		add_child(VisionKit.dome(VisionKit.mat(VisionKit.SKY, _sky_params())))

	func _trees(nm: String, count: int, near_z: float, far_z: float, big: float) -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		var tries: int = 0
		while xfs.size() < count and tries < count * 6:
			tries += 1
			var z: float = lerpf(near_z, far_z, pow(_rng.randf(), 1.3))
			var x: float = _bend(z) + (1.0 if _rng.randf() < 0.5 else -1.0) * (30.0 + (18.0 if z > -60.0 else 0.0) + pow(_rng.randf(), 1.6) * 210.0)
			if _noise.get_noise_2d(x * 2.3 + 400.0, z * 2.3) < -0.02:
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.8, 1.35) * big), Vector3(x, _land(x, z) - 0.2, z)))
			cu.append(Color(1, 1, 1, _rng.randf() * 0.99))
		var mi := VisionKit.many(FloraKit.mesh(nm), leaves(0.38 if nm.ends_with("_lod") else 0.7), xfs, cu, true)
		add_child(mi)

	func _woods() -> void:
		_trees("tree_oak_2", 130, 0.0, -190.0, 1.1)

	func _woods_c() -> void:
		_trees("tree_pine_2", 120, 0.0, -200.0, 1.3)
		_trees("tree_oak_2_lod", 420, -190.0, -520.0, 1.15)

	func _woods_b() -> void:
		_trees("tree_pine_2_lod", 460, -190.0, -600.0, 1.35)
		_trees("tree_birch_2", 70, 0.0, -180.0, 1.1)

	func _birds() -> void:
		var mesh: Mesh = FaunaModels.mesh("crane_fly")
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/fauna.gdshader") as Shader
		m.set_shader_parameter("coats", PackedVector3Array([Vector3(0.34, 0.3, 0.28), Vector3(0.28, 0.26, 0.26), Vector3(0.42, 0.37, 0.33), Vector3(1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, 1)]))
		FaunaModels.dress(m, mesh)
		m.set_shader_parameter("look_tint", Vector3(0.42, 0.38, 0.36))
		m.set_shader_parameter("look_amt", 0.75)
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 17:
			var row: float = floorf((i + 1) / 2.0)
			var sd: float = -1.0 if i % 2 == 0 else 1.0
			_seat.append(Vector4(sd * row * 2.9 + r(-0.7, 0.7), r(-0.9, 0.9) - row * 0.12, row * 2.7 + r(-0.8, 0.8), r(0, TAU)))
			xfs.append(Transform3D())
			cu.append(Color(0, 0, 0, 0))
		_flock = VisionKit.many(mesh, m, xfs, cu)
		for i: int in _seat.size():  # against the light: dark birds, so that the pale wings are not lost in the sky
			_flock.multimesh.set_instance_color(i, Color(0.55, 0.52, 0.52))
		_flock.custom_aabb = AABB(Vector3(-300, -20, -700), Vector3(600, 200, 900))
		add_child(_flock)
		var xf2: Array[Transform3D] = []
		var cu2 := PackedColorArray()
		for i: int in 60:
			xf2.append(Transform3D())
			cu2.append(Color(0, 0, 0, 0))
		_far = VisionKit.many(mesh, m, xf2, cu2)
		for i: int in 60:
			_far.multimesh.set_instance_color(i, Color(0.5, 0.47, 0.5))
		_far.custom_aabb = _flock.custom_aabb
		add_child(_far)

	func _mist() -> void:
		for i: int in 6:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 1, "color": Color(0.86, 0.68, 0.62, 0.17 - i * 0.02), "speed": 0.012, "scale": 70.0 - i * 5.0, "seed": i * 0.19, "near_m": 46.0, "far_m": 900.0})
			add_child(VisionKit.card(Vector2(620, 900), m, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 2.0 + i * 1.7, -330))))

	func tick(t: float) -> void:
		var u: float = glide(t)
		# Low over the river behind them, and up a little as they draw ahead towards the suns.
		var lead := Vector3(lerpf(3.0, -30.0, t / length_s), 23.0 + 1.6 * sin(t * 0.3) + 7.0 * t / length_s, 2.0 - t * 9.4)
		var eye := Vector3(lerpf(9.0, -17.0, u), lerpf(17.0, 21.0, u), 26.0 - t * lerpf(9.4, 8.2, u))
		view(eye, Vector3(lerpf(lead.x - 5.0, lead.x - 9.0, u), lerpf(20.5, 24.0, u), lead.z - 14.0), 50.0)
		if _flock == null:
			return
		var dir := Vector3(-1.9, 0.05, -9.0).normalized()
		var b := Basis.looking_at(-dir, Vector3.UP)
		for i: int in _seat.size():
			var s: Vector4 = _seat[i]
			var p: Vector3 = lead + b * Vector3(s.x + 0.4 * sin(t * 0.5 + s.w), s.y + 0.5 * sin(t * 0.7 + s.w * 2.0), -s.z)
			var beat: float = smoothstep(-0.35, 0.25, sin(t * 0.55 + s.w * 0.6))
			_flock.multimesh.set_instance_transform(i, Transform3D((b * Basis(Vector3.BACK, 0.1 * sin(t * 0.6 + s.w))).scaled(Vector3.ONE * 2.1), p))
			_flock.multimesh.set_instance_custom_data(i, Color(t * 6.2 + s.w, 0.12 + 0.5 * beat, floorf(2.0 * 50.0) + 0.4 * 0.99, float(i % 3) * 2.0 + 0.6))
		for i: int in 60:
			var row: float = float(i % 20)
			var grp: int = floori(i / 20.0)
			var base := Vector3([-60.0, 70.0, -10.0][grp] - t * 2.0, [58.0, 72.0, 48.0][grp], [-190.0, -260.0, -330.0][grp] - t * 7.0)
			var sd: float = -1.0 if i % 2 == 0 else 1.0
			var p := base + Vector3(sd * row * 1.9 + sin(i * 3.1) * 1.5, sin(i * 1.7) * 1.4, row * 1.7)
			_far.multimesh.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * 1.8), p))
			_far.multimesh.set_instance_custom_data(i, Color(t * 6.0 + i * 1.3, 0.5, floorf(2.0 * 50.0) + 0.4 * 0.99, 0.5))


# --- The street of the last two visions ----------------------------------------------------------

class Street extends Stage:
	const HALF := 7.6  # house front to the middle of the street
	const KERB := 4.4
	const LONG := 78.0
	var _walls: ShaderMaterial
	var _lit: float = 0.8
	var _night: float = 1.0
	var _road := Color(1.05, 1.02, 0.99)
	var _road_rough: float = 1.0
	var _body: BuildingDetail.Geo
	var _det: BuildingDetail.Geo
	var _detail: BuildingDetail

	func _house_steps() -> Array[Callable]:
		var out: Array[Callable] = [_street_floor]
		_body = BuildingDetail.Geo.new()
		_det = BuildingDetail.Geo.new()
		_detail = BuildingDetail.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 90210
		for sd: float in [-1.0, 1.0]:
			var z: float = 10.0
			var k: int = 0
			while z > -LONG:
				var bays: int = rng.randi_range(3, 5)
				var w: float = bays * 3.0
				var bd: Dictionary = {"rect": Rect2(Vector2(HALF if sd > 0.0 else -HALF - 10.0, z - w), Vector2(10.0, w)), "face": Vector2(-sd, 0), "bays": bays,
					"floors": rng.randi_range(2, 4), "style": "apartments", "seed": rng.randi(), "ruined": false, "trim": k % 2 + (2 if sd > 0.0 else 0)}
				out.append(func() -> void: _detail.proxy_building(bd, _body, _det))
				z -= w + (0.0 if rng.randf() < 0.75 else 2.4)
				k += 1
		out.append(func() -> void: _hang(_body))
		out.append(func() -> void: _hang(_det))
		return out

	func _hang(g: BuildingDetail.Geo) -> void:
		if _walls == null:
			_walls = BuildingDetail.material().duplicate() as ShaderMaterial
			_walls.set_shader_parameter("local_space", true)
			_walls.set_shader_parameter("life_on", 0.0)
			_walls.set_shader_parameter("life_tex", null)
			_walls.set_shader_parameter("street_repairs", 15)
			_walls.set_shader_parameter("life_flat", Vector3(_lit, 1.0, 1.0))
			_walls.set_shader_parameter("life_night", _night)
		if not g.empty():
			add_child(VisionKit.node(g.mesh(), _walls, Vector3.ZERO, true))

	func _street_floor() -> void:
		var road := AssetLib.pbr_material("concrete_pavement", 0.35, _road, true)
		road.roughness = _road_rough
		var walk := AssetLib.pbr_material("concrete_wall_008", 0.35, Color(1.1, 1.04, 0.96), true)
		var b := BoxMesh.new()
		b.size = Vector3(40, 0.4, LONG + 60)
		add_child(VisionKit.node(b, road, Vector3(0, -0.34, -LONG * 0.5 + 14.0)))
		for sd: float in [-1.0, 1.0]:
			var w := BoxMesh.new()
			w.size = Vector3(HALF - KERB + 0.6, 0.3, LONG + 40)
			add_child(VisionKit.node(w, walk, Vector3(sd * (KERB + (HALF - KERB + 0.6) * 0.5), -0.15, -LONG * 0.5 + 10.0)))

	func _street_trees(dry: float, gain: float) -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for sd: float in [-1.0, 1.0]:
			for i: int in 5:
				var z: float = -7.0 - i * 15.0 - (6.0 if sd > 0.0 else 0.0)
				xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.72, 0.92)), Vector3(sd * (KERB + 0.75), -0.02, z)))
				cu.append(Color(1, 1, 1, floorf(dry * 8.0) + 0.4))
		var m := leaves(gain)
		m.set_shader_parameter("gain", 1.3)  # the bark a little lighter
		add_child(VisionKit.many(FloraKit.mesh("tree_oak_1"), m, xfs, cu, true))

	## Strings across the street: [points for bulbs, transforms for flags].
	func _strings(from_z: float, step: float, count: int, droop: float) -> Array:
		var bulbs: Array[Transform3D] = []
		var flags: Array[Transform3D] = []
		var wire := VisionKit.Soup.new()
		for i: int in count:
			var z: float = from_z - i * step
			var z2: float = z - (3.0 if i % 2 == 0 else -2.4)
			var a := Vector3(-HALF + 0.1, 5.2 + r(-0.3, 0.4), z)
			var b := Vector3(HALF - 0.1, 5.3 + r(-0.3, 0.4), z2)
			var prev: Vector3 = a
			for k: int in range(1, 19):
				var u: float = k / 18.0
				var p: Vector3 = a.lerp(b, u) - Vector3(0, droop * 4.0 * u * (1.0 - u), 0)
				var q0: int = wire.vert(prev, Vector3.UP, Color.WHITE)
				var q1: int = wire.vert(p, Vector3.UP, Color.WHITE)
				var q2: int = wire.vert(p + Vector3(0, 0.022, 0), Vector3.UP, Color.WHITE)
				var q3: int = wire.vert(prev + Vector3(0, 0.022, 0), Vector3.UP, Color.WHITE)
				wire.tri(q0, q1, q2)
				wire.tri(q0, q2, q3)
				if i % 2 == 0:
					bulbs.append(Transform3D(Basis(), p - Vector3(0, 0.07, 0)))
				elif k < 18:
					flags.append(Transform3D(Basis(Vector3.UP, atan2((b - a).z, -(b - a).x)) * Basis(Vector3.RIGHT, r(-0.35, 0.35)), p))
				prev = p
		var wm := StandardMaterial3D.new()
		wm.albedo_color = Color(0.05, 0.05, 0.05)
		wm.cull_mode = BaseMaterial3D.CULL_DISABLED
		add_child(VisionKit.node(wire.mesh(), wm))
		return [bulbs, flags]

	func _bunting(flags: Array[Transform3D], dim: float) -> void:
		var cols: Array[Color] = [Color(0.62, 0.2, 0.15), Color(0.76, 0.6, 0.3), Color(0.22, 0.36, 0.46), Color(0.78, 0.74, 0.64)]
		for c: int in cols.size():
			var part: Array[Transform3D] = []
			for i: int in flags.size():
				if i % cols.size() == c:
					part.append(flags[i])
			var s := VisionKit.Soup.new()
			var a: int = s.vert(Vector3(-0.17, 0, 0), Vector3.BACK, Color(0, 1, 0.2, 1))
			var b: int = s.vert(Vector3(0.17, 0, 0), Vector3.BACK, Color(0, 1, 0.2, 1))
			var d: int = s.vert(Vector3(0, -0.4, 0), Vector3.BACK, Color(0.3, 1, 0.2, 1))
			s.tri(a, b, d)
			add_child(VisionKit.many(s.mesh(), VisionKit.mat(VisionKit.FROND, {"leaf": cols[c] * dim, "leaf_b": cols[c] * dim, "sway": 0.3, "sway_hz": 0.35, "glow": 0.8}), part))


# --- 4. The Settlers' summer evening --------------------------------------------------------------

class Town extends Street:
	var _walkers: Array[Dictionary] = []
	var _flies: MultiMeshInstance3D

	func _init() -> void:
		super()
		_rng.seed = 41
		_lit = 0.82
		ambient(Color(0.42, 0.4, 0.62), 0.62)
		fog(Color(0.62, 0.42, 0.4), 0.0052, 0.2)
		light_from(Vector3(0.25, 0.2, -1.0), Color(1.0, 0.6, 0.4), 0.7)
		env.glow_intensity = 0.95
		env.adjustment_saturation = 1.04
		env.tonemap_exposure = 1.12

	func steps() -> Array[Callable]:
		var out: Array[Callable] = _house_steps()
		out.append_array([_sky, _greens, _lights, _tables, _doorsteps, _people_a, _people_b, _people_c, _glows])
		return out

	func _sky() -> void:
		add_child(VisionKit.dome(VisionKit.mat(VisionKit.SKY, {"sky_top": Color(0.13, 0.16, 0.36), "sky_mid": Color(0.52, 0.36, 0.5), "sky_low": Color(1.0, 0.55, 0.32), "sun_dir": Vector3(0.05, 0.03, -1.0), "sun2_dir": Vector3(0.13, 0.055, -1.0),
			"sun_power": 5.0, "sun_size": 0.03, "cloud": 0.5, "cloud_lit": Color(1.0, 0.6, 0.48), "cloud_dark": Color(0.33, 0.27, 0.42)})))

	func _greens() -> void:
		_street_trees(0.0, 0.45)

	func _lights() -> void:
		var st: Array = _strings(-3.0, 5.2, 14, 0.75)
		var sp := SphereMesh.new()
		sp.radius = 0.062
		sp.height = 0.13
		sp.radial_segments = 8
		sp.rings = 5
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.72, 0.38) * 4.2
		add_child(VisionKit.many(sp, m, st[0]))
		_bunting(st[1], 1.0)

	func _tables() -> void:
		var wood := AssetLib.pbr_material("dirt", 0.6, Color(0.75, 0.52, 0.36), true)
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = Color(0.82, 0.76, 0.66)
		cloth.roughness = 0.9
		var lamp := StandardMaterial3D.new()
		lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lamp.albedo_color = Color(1.0, 0.66, 0.3) * 3.4
		var tops: Array[Transform3D] = []
		var cloths: Array[Transform3D] = []
		var benches: Array[Transform3D] = []
		var legs: Array[Transform3D] = []
		var lamps: Array[Transform3D] = []
		for i: int in 5:
			var z: float = -11.0 - i * 4.6
			var x: float = -1.5
			tops.append(Transform3D(Basis.from_scale(Vector3(1.0, 0.05, 4.1)), Vector3(x, 0.74, z)))
			cloths.append(Transform3D(Basis.from_scale(Vector3(0.9, 0.012, 3.6)), Vector3(x, 0.775, z)))
			for sd: float in [-1.0, 1.0]:
				benches.append(Transform3D(Basis.from_scale(Vector3(0.3, 0.05, 3.9)), Vector3(x + sd * 0.86, 0.44, z)))
				for e: float in [-1.0, 1.0]:
					legs.append(Transform3D(Basis.from_scale(Vector3(0.08, 0.72, 0.08)), Vector3(x + sd * 0.4, 0.36, z + e * 1.8)))
					legs.append(Transform3D(Basis.from_scale(Vector3(0.24, 0.42, 0.06)), Vector3(x + sd * 0.86, 0.21, z + e * 1.6)))
			for k: int in 3:
				lamps.append(Transform3D(Basis(), Vector3(x + r(-0.15, 0.15), 0.86, z - 1.3 + k * 1.3)))
		var b := BoxMesh.new()
		for l: Array in [[tops + benches + legs, wood], [cloths, cloth]]:
			add_child(VisionKit.many(b, l[1], _typed(l[0]), PackedColorArray(), true))
		var c := CylinderMesh.new()
		c.top_radius = 0.045
		c.bottom_radius = 0.055
		c.height = 0.15
		c.radial_segments = 8
		c.rings = 1
		add_child(VisionKit.many(c, lamp, lamps))
		# Plates and jugs, as small pale shapes.
		var plates: Array[Transform3D] = []
		for i: int in 44:
			plates.append(Transform3D(Basis.from_scale(Vector3(1, 1, 1) * r(0.7, 1.1)), Vector3(-1.5 + (0.28 if i % 2 == 0 else -0.28), 0.795, -9.4 - i * 0.49)))
		var pl := CylinderMesh.new()
		pl.top_radius = 0.12
		pl.bottom_radius = 0.08
		pl.height = 0.025
		pl.radial_segments = 12
		pl.rings = 1
		add_child(VisionKit.many(pl, cloth, plates))

	## The near street: tubs of flowers along the kerbs, and what the children drew before supper.
	func _doorsteps() -> void:
		var tubs: Array[Transform3D] = []
		var green: Array[Transform3D] = []
		var bloom: Array[Transform3D] = []
		var gc := PackedColorArray()
		var bc := PackedColorArray()
		for p: Array in [[4.75, -8.0, 0.85], [4.85, -9.2, 0.7], [-4.8, -9.3, 0.9], [-4.75, -12.3, 1.0], [4.8, -17.0, 1.0], [-4.8, -19.5, 0.9]]:  # [x, z, size]
			var k: float = p[2]
			var at := Vector3(p[0], 0.0, p[1])
			tubs.append(Transform3D(Basis.from_scale(Vector3.ONE * k), at + Vector3(0, 0.21 * k, 0)))
			green.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(0.36, 0.34, 0.36) * k), at + Vector3(0, 0.4 * k, 0)))
			gc.append(Color(1, 1, 1, _rng.randf() * 0.99))
			for i: int in 5:
				bloom.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3.ONE * r(0.42, 0.6) * k), at + Vector3(r(-0.2, 0.2), 0.42, r(-0.2, 0.2)) * k))
				bc.append(Color([Color(0.85, 0.42, 0.16), Color(0.85, 0.66, 0.5), Color(0.75, 0.24, 0.2)][i % 3], _rng.randf() * 0.99))
		var tub := CylinderMesh.new()
		tub.top_radius = 0.32
		tub.bottom_radius = 0.25
		tub.height = 0.42
		tub.radial_segments = 14
		tub.rings = 1
		add_child(VisionKit.many(tub, AssetLib.pbr_material("dirt", 0.6, Color(0.95, 0.6, 0.42), true), tubs, PackedColorArray(), true))
		add_child(VisionKit.many(FloraKit.mesh("bush_a"), leaves(0.55), green, gc, true))
		add_child(VisionKit.many(FloraKit.mesh("flower_daisy"), leaves(0.55), bloom, bc))
		var s := VisionKit.Soup.new()
		var o := Vector3(1.5, -0.13, -6.6)
		var z: float = 0.0
		for n: int in [1, 1, 2, 1, 2, 1]:  # a hopping game
			for i: int in n:
				var x: float = (i - (n - 1) * 0.5) * 0.5
				_chalk(s, [o + Vector3(x - 0.24, 0, z), o + Vector3(x + 0.25, 0, z - 0.02), o + Vector3(x + 0.23, 0, z - 0.47), o + Vector3(x - 0.25, 0, z - 0.45), o + Vector3(x - 0.24, 0, z)])
			z -= 0.5
		for sn: Array in [[Vector3(-0.1, -0.13, -7.7), 0.3], [Vector3(0.6, -0.13, -8.3), 0.17]]:  # and the two suns
			var ring: Array = []
			for i: int in 15:
				var d := Vector3(cos(TAU * i / 14.0), 0, sin(TAU * i / 14.0))
				ring.append((sn[0] as Vector3) + d * float(sn[1]) * (1.0 + 0.05 * sin(i * 2.0)))
				if i % 2 == 0 and i < 14:
					_chalk(s, [(sn[0] as Vector3) + d * float(sn[1]) * 1.3, (sn[0] as Vector3) + d * float(sn[1]) * (1.75 + 0.15 * sin(i * 3.0))])
			_chalk(s, ring)
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(0.95, 0.88, 0.78, 0.6)
		cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cm.cull_mode = BaseMaterial3D.CULL_DISABLED
		cm.roughness = 1.0
		add_child(VisionKit.node(s.mesh(), cm))

	## One stroke of chalk, flat on the street.
	func _chalk(s: VisionKit.Soup, pts: Array) -> void:
		for i: int in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var w: Vector3 = (b - a).cross(Vector3.UP).normalized() * 0.022
			var q: int = s.vert(a - w, Vector3.UP, Color.WHITE)
			s.vert(a + w, Vector3.UP, Color.WHITE)
			s.vert(b + w, Vector3.UP, Color.WHITE)
			s.vert(b - w, Vector3.UP, Color.WHITE)
			s.tri(q, q + 2, q + 1)
			s.tri(q, q + 3, q + 2)

	func _typed(a: Array) -> Array[Transform3D]:
		var out: Array[Transform3D] = []
		out.assign(a)
		return out

	const COATS: Array[Color] = [Color(0.32, 0.13, 0.1), Color(0.14, 0.2, 0.28), Color(0.42, 0.33, 0.2), Color(0.17, 0.24, 0.16), Color(0.45, 0.4, 0.34), Color(0.3, 0.17, 0.25)]
	const LOWS: Array[Color] = [Color(0.12, 0.12, 0.15), Color(0.2, 0.16, 0.12), Color(0.1, 0.13, 0.17)]
	const HAIRS: Array[Color] = [Color(0.06, 0.045, 0.035), Color(0.15, 0.09, 0.05), Color(0.3, 0.28, 0.26), Color(0.24, 0.14, 0.06)]

	func _people_mat() -> ShaderMaterial:
		return VisionKit.mat(VisionKit.BEAST, {"mode": 1, "many": true, "body_len": 1.7, "back": Color(1.7, 1.62, 1.55), "mottle": 0.0, "rough": 0.85, "rim": 0.8})

	func _folk(kind: int, k: int, spots: Array, arms: float = 0.0) -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for s: Array in spots:  # [position, yaw, gait, sway]
			xfs.append(Transform3D(Basis(Vector3.UP, float(s[1])).scaled(Vector3.ONE * r(0.94, 1.06)), s[0]))
			cu.append(Color(r(0, TAU), float(s[2]), float(s[3]), 6.4 if float(s[2]) > 0.0 else 0.0))
		var mi := VisionKit.many(VisionKit.settler(kind, COATS[k % 6], LOWS[k % 3], HAIRS[k % 4], arms), _people_mat(), xfs, cu, true)
		mi.custom_aabb = AABB(Vector3(-10, -1, -80), Vector3(20, 5, 95))
		add_child(mi)

	## Along the tables, on both sides, their backs or their sides to us.
	func _people_a() -> void:
		for k: int in 4:
			var spots: Array = []
			for i: int in 5:
				var n: int = i * 4 + k
				var sd: float = -1.0 if n % 2 == 0 else 1.0
				var z: float = -9.6 - n * 1.12 + r(-0.15, 0.15)
				spots.append([Vector3(-1.5 + sd * 0.86, -0.42, z), -sd * PI * 0.5 + r(-0.5, 0.5), 0.0, 0.035])
			_folk(3, k, spots, [0.5, 0.35, 0.8, 0.6][k])

	## Dancing where the street opens, and a few talking in doorways.
	func _people_b() -> void:
		for k: int in 4:
			var spots: Array = []
			for i: int in 2:
				var a: float = TAU * (i * 4 + k) / 8.0
				spots.append([Vector3(2.0 + 1.55 * cos(a), -0.13, -23.0 + 1.9 * sin(a)), -a - PI * 0.5, 0.22, 0.07])
			spots.append([Vector3((-1.0 if k % 2 == 0 else 1.0) * (KERB + 1.9), 0.0, -13.0 - k * 7.5), (1.0 if k % 2 == 0 else -1.0) * (PI * 0.5) + r(-0.6, 0.6), 0.0, 0.015])
			spots.append([Vector3((-1.0 if k % 2 == 0 else 1.0) * (KERB + 1.5), 0.0, -13.9 - k * 7.5), (1.0 if k % 2 == 0 else -1.0) * 0.4, 0.0, 0.015])
			_folk((k + 1) % 2, k + 2, spots, 0.9 if k == 1 else 0.0)

	## Two arm in arm coming home, two children running across.
	func _people_c() -> void:
		for w: Array in [[0, 1, Vector3(2.4, -0.13, -40), Vector3(0, 0, 0.95), 0.32, 4.6], [1, 4, Vector3(2.95, -0.13, -40.1), Vector3(0, 0, 0.95), 0.28, 4.6],
			[2, 3, Vector3(5.6, -0.13, -12.5), Vector3(-0.95, 0, -0.62), 0.62, 9.5], [2, 0, Vector3(7.4, -0.13, -11.9), Vector3(-0.95, 0, -0.62), 0.6, 10.2]]:
			var m := _people_mat()
			var xs: Array[Transform3D] = [Transform3D()]
			var mi := VisionKit.many(VisionKit.settler(int(w[0]), COATS[int(w[1])], LOWS[int(w[1]) % 3], HAIRS[int(w[1]) % 4], 0.0), m, xs, PackedColorArray([Color(r(0, 6), float(w[4]), 0.01, float(w[5]))]), true)
			mi.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))
			add_child(mi)
			_walkers.append({"n": mi, "p": w[2], "v": w[3]})

	func _glows() -> void:
		for p: Vector3 in [Vector3(-0.8, 2.6, -7.0), Vector3(0.2, 3.4, -15.5), Vector3(0.0, 3.9, -28.0)]:  # the first a little before the tables, on the sides we see
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.68, 0.38)
			l.light_energy = 4.2
			l.omni_range = 13.0
			l.omni_attenuation = 1.1
			l.position = p
			add_child(l)
		var xfs: Array[Transform3D] = []
		for i: int in 40:
			xfs.append(Transform3D(Basis(), Vector3(r(-6, 6), r(0.6, 4.5), r(-26, -4))))
		var q := QuadMesh.new()
		q.size = Vector2(0.09, 0.09)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.albedo_color = Color(1.2, 1.1, 0.45)
		m.albedo_texture = VisionScenes.soft_dot()
		_flies = VisionKit.many(q, m, xfs)
		add_child(_flies)
		_home = xfs

	var _home: Array[Transform3D] = []

	func tick(t: float) -> void:
		var u: float = glide(t)
		view(Vector3(lerpf(2.5, 0.75, u), lerpf(1.6, 2.3, u), lerpf(-1.2, -3.6, u)), Vector3(lerpf(-1.3, 0.1, u), lerpf(1.75, 2.0, u), -24.0), 50.0)
		for w: Dictionary in _walkers:
			var v: Vector3 = w["v"]
			var p: Vector3 = (w["p"] as Vector3) + v * t * (1.0 if absf(v.x) < 0.1 else 1.6)
			(w["n"] as Node3D).transform = Transform3D(Basis(Vector3.UP, atan2(v.x, v.z)), p)
		if _flies:
			for i: int in _home.size():
				var h: Vector3 = _home[i].origin
				var k: float = maxf(sin(t * 0.8 + i * 1.9), 0.0)
				_flies.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * (0.02 + k)), h + Vector3(sin(t * 0.4 + i), 0.5 * sin(t * 0.3 + i * 2.0), cos(t * 0.35 + i * 1.3))))


# --- 5. The last rocket ------------------------------------------------------------------------------

class Leaving extends Street:
	const PAD := Vector3(-7.0, -10.0, -400.0)
	const LIFT_OFF := 1.0
	const DAWN := Color(0.52, 0.6, 0.76)
	var _rocket: Node3D
	var _plume: Array[ShaderMaterial] = []
	var _puff_mat: ShaderMaterial
	var _papers: MultiMeshInstance3D
	var _paper: Array[Vector4] = []
	var _junk: Array[Dictionary] = []
	var _flame: OmniLight3D

	func _init() -> void:
		super()
		_rng.seed = 77
		_lit = 0.0
		_night = 0.25
		_road = Color(1.02, 0.98, 1.0)
		_road_rough = 0.7  # still damp from the night: it takes the sky and the fire
		ambient(DAWN, 0.8)
		fog(Color(0.5, 0.48, 0.52), 0.0017, 0.15)
		light_from(Vector3(-0.8, 0.62, -0.75), Color(1.0, 0.8, 0.64), 1.3)
		env.adjustment_saturation = 0.82
		env.adjustment_contrast = 1.12
		env.tonemap_exposure = 1.35

	func steps() -> Array[Callable]:
		var out: Array[Callable] = _house_steps()
		out.append_array([_sky, _greens, _weeds, _old_strings, _ship, _smoke, _litter, _litter_b])
		return out

	func _sky() -> void:
		add_child(VisionKit.dome(VisionKit.mat(VisionKit.SKY, {"sky_top": Color(0.13, 0.21, 0.4), "sky_mid": Color(0.5, 0.44, 0.56), "sky_low": Color(1.0, 0.58, 0.38), "sun_dir": Vector3(-0.8, 0.12, -0.75), "sun2_dir": Vector3(-0.66, 0.08, -0.8),
			"sun_power": 2.0, "cloud": 0.5, "cloud_lit": Color(1.0, 0.8, 0.7), "cloud_dark": Color(0.45, 0.42, 0.55)})))

	func _greens() -> void:
		_street_trees(0.4, 0.62)

	## Grass nobody pulls up any more, along the kerbs and in the joints of the street.
	func _weeds() -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i: int in 54:
			var kerb: bool = i % 4 != 0
			var x: float = (-1.0 if i % 2 == 0 else 1.0) * (KERB - rng.randf_range(0.02, 0.16)) if kerb else rng.randf_range(-3.6, 3.6)
			var z: float = -2.5 - 34.0 * pow(rng.randf(), 1.5)
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0, TAU)).scaled(Vector3.ONE * (rng.randf_range(0.28, 0.55) if kerb else rng.randf_range(0.14, 0.24))), Vector3(x, -0.15, z)))
			cu.append(Color(1, 1, 1, 3.0 + rng.randf() * 0.99))
		add_child(VisionKit.many(FloraKit.mesh("grass_b"), leaves(0.8), xfs, cu))

	func _old_strings() -> void:
		var st: Array = _strings(-4.0, 6.5, 4, 1.0)
		var sp := SphereMesh.new()
		sp.radius = 0.055
		sp.height = 0.12
		sp.radial_segments = 6
		sp.rings = 4
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.4, 0.38, 0.34)
		m.roughness = 0.3
		add_child(VisionKit.many(sp, m, st[0]))
		_bunting(st[1], 0.7)

	func _ship() -> void:
		_rocket = Node3D.new()
		_rocket.name = "Rocket"
		add_child(_rocket)
		var s := VisionKit.Soup.new()
		s.loft([[Vector3(0, 0, 0), 5.2, 5.2], [Vector3(0, 6, 0), 5.0, 5.0], [Vector3(0, 30, 0), 5.0, 5.0], [Vector3(0, 52, 0), 4.9, 4.9], [Vector3(0, 63, 0), 4.0, 4.0], [Vector3(0, 71, 0), 2.1, 2.1], [Vector3(0, 76, 0), 0.4, 0.4]],
			Vector3.RIGHT, 20, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.0, 0.0, 1.0), true)
		for i: int in 4:
			var a: float = TAU * i / 4.0 + 0.5
			var o := Vector3(cos(a), 0, sin(a)) * 6.9
			s.loft([[o + Vector3(0, -1, 0), 2.3, 2.3], [o + Vector3(0, 3, 0), 2.2, 2.2], [o + Vector3(0, 24, 0), 2.2, 2.2], [o + Vector3(0, 30, 0), 1.4, 1.4], [o * 0.93 + Vector3(0, 34, 0), 0.3, 0.3]], Vector3.RIGHT, 12, Vector2.ZERO, Vector2.ZERO, 0.0, Color(0.0, 0.25, 1.0), true)
		_rocket.add_child(VisionKit.node(s.mesh(), VisionKit.mat(VisionKit.BEAST, {"mode": 1, "body_len": 1.0, "gait": 0.0, "back": Color(0.72, 0.72, 0.7), "belly": Color(0.7, 0.7, 0.7), "mark": Color(0.2, 0.2, 0.22), "mottle": 0.25, "mottle_m": 9.0, "rough": 0.5})))
		for k: int in 2:
			var c := CylinderMesh.new()
			c.top_radius = [4.6, 8.0][k]
			c.bottom_radius = [1.2, 5.0][k]
			c.height = [62.0, 86.0][k]
			c.radial_segments = 20
			c.rings = 6
			c.cap_top = false
			c.cap_bottom = false
			var m := ShaderMaterial.new()
			m.shader = load("res://art/shaders/rocket_plume.gdshader") as Shader
			m.set_shader_parameter("brightness", [5.0, 2.2][k])
			m.set_shader_parameter("opacity", [1.0, 0.55][k])
			_plume.append(m)
			_rocket.add_child(VisionKit.node(c, m, Vector3(0, -float(c.height) * 0.5, 0)))

	## Metres climbed s seconds after lift-off: heavy and slow at first.
	func _climb(s: float) -> float:
		return 0.0 if s <= 0.0 else 1.75 * s * s + 0.018 * s * s * s

	func _smoke() -> void:
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in 110:  # billowing out along the ground behind the roofs
			var a: float = r(0, TAU)
			var d: float = 12.0 + 90.0 * pow(_rng.randf(), 1.3)
			xfs.append(Transform3D(Basis(), PAD + Vector3(cos(a) * d * 1.4, r(4, 16) + (90.0 - d) * 0.14, sin(a) * d * 0.5)))
			cu.append(Color(LIFT_OFF - 3.0 + d * 0.055 + r(0, 1.0), r(26, 40), r(34, 62), _rng.randf()))
		for i: int in 150:  # the column it stands on
			var s: float = pow(float(i) / 150.0, 0.72) * 19.0
			xfs.append(Transform3D(Basis(), PAD + Vector3(r(-3, 3) + s * s * 0.06, _climb(s) - 26.0 + r(-6, 6), r(-3, 3))))
			cu.append(Color(LIFT_OFF + s + 0.35, r(24, 34), lerpf(38.0, 24.0, s / 19.0) * r(0.8, 1.2), _rng.randf()))
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		_puff_mat = VisionKit.mat(VisionKit.PUFF, {"lit": Color(1.0, 0.86, 0.74), "shade": Color(0.42, 0.42, 0.5), "wind": Vector3(1.6, 0.35, 0.0)})
		var mi := VisionKit.many(q, _puff_mat, xfs, cu)
		mi.custom_aabb = AABB(PAD + Vector3(-300, -60, -200), Vector3(600, 1200, 400))
		add_child(mi)
		_flame = OmniLight3D.new()
		_flame.light_color = Color(1.0, 0.7, 0.42)
		_flame.omni_range = 120.0
		_flame.omni_attenuation = 0.4
		_flame.light_energy = 0.0
		add_child(_flame)

	func _litter() -> void:
		var s := VisionKit.Soup.new()  # a sheet of newsprint, a little curled
		var row: Array[int] = []
		for i: int in 5:
			var u: float = i / 4.0 - 0.5
			for e: float in [-0.5, 0.5]:
				row.append(s.vert(Vector3(e * 0.3, 0.05 * sin(u * 5.0) + 0.03 * e, u * 0.42), Vector3(0, 1, -0.3 * cos(u * 5.0)).normalized(), Color(0, 1, 0.3, 1)))
			if i > 0:
				s.tri(row[-4], row[-3], row[-1])
				s.tri(row[-4], row[-1], row[-2])
		var xfs: Array[Transform3D] = []
		for i: int in 52:
			_paper.append(Vector4(r(-4.4, 4.4), r(-50, -9), r(1.7, 3.5), r(0, TAU)))
			xfs.append(Transform3D())
		_papers = VisionKit.many(s.mesh(), VisionKit.mat(VisionKit.FROND, {"leaf": Color(0.8, 0.76, 0.66), "leaf_b": Color(0.64, 0.61, 0.55), "sway": 0.0, "glow": 0.4}), xfs, PackedColorArray(), true)
		_papers.custom_aabb = AABB(Vector3(-20, -2, -80), Vector3(40, 20, 120))
		add_child(_papers)

	func _litter_b() -> void:
		var mat: Material = load("res://assets/litter/litter.tres")
		for g: Array in [
			# file, x, start z, speed, metres it rests off the ground, how it moves (0 rolls, 1 hops, 2 lies)
			["can_01", 1.1, -15.0, 1.15, 0.035, 0], ["food_01", -1.9, -17.0, 1.35, 0.03, 1], ["bag_02", 2.8, -26.0, 1.5, 0.12, 1], ["cardboard_01", -3.0, -6.4, 0.0, 0.0, 2],
			["bottle_01", 3.3, -5.6, 0.0, 0.0, 2], ["can_02", -0.4, -5.2, 0.0, 0.0, 2], ["bag_01", -4.0, -10.5, 0.0, 0.0, 2], ["cardboard_02", 3.6, -11.0, 0.0, 0.0, 2], ["can_03", -2.4, -24.0, 1.3, 0.035, 0],
		]:
			var mesh: Mesh = load("res://assets/litter/%s.res" % g[0]) as Mesh
			var n := VisionKit.node(mesh, mat, Vector3.ZERO, true)
			add_child(n)
			_junk.append({"n": n, "x": g[1], "z": g[2], "v": g[3], "h": g[4], "k": g[5], "yaw": r(0, TAU), "low": -mesh.get_aabb().position.y})

	func tick(t: float) -> void:
		var u: float = glide(t)
		# Up with the rocket, then slowly down to the street it left.
		var down: float = smoothstep(7.0, 14.5, t)
		if calm:
			down = smoothstep(9.0, 11.0, t)
		var look := Vector3(lerpf(-1.6, -0.3, u), lerpf(4.6 + 2.2 * smoothstep(1.0, 7.0, t), 0.75, down), -20.0)
		view(Vector3(lerpf(1.3, 0.5, u), lerpf(1.7, 0.55, down), lerpf(4.0, 1.2, u)), look, lerpf(48.0, 50.0, down))
		if _rocket == null or _puff_mat == null:
			return
		var s: float = t - LIFT_OFF
		_rocket.position = PAD + Vector3(maxf(s, 0.0) * maxf(s, 0.0) * 0.06, _climb(s), 0)
		_rocket.rotation.z = -0.012 * maxf(s - 4.0, 0.0)
		var pw: float = smoothstep(-0.9, 0.6, s)
		for m: ShaderMaterial in _plume:
			m.set_shader_parameter("power", pw)
		_puff_mat.set_shader_parameter("now", t)
		# Its fire comes up the street over some seconds, on the fronts, the leaves and the damp stones, and goes with it.
		var fire: float = smoothstep(-0.4, 4.5, s) * (1.0 - smoothstep(5.0, 13.0, s))
		_flame.position = Vector3(-2.5, 13.0 + 1.6 * maxf(s, 0.0), -52.0)
		_flame.light_energy = 4.5 * fire
		env.ambient_light_color = DAWN.lerp(Color(0.92, 0.66, 0.5), 0.4 * fire)
		var gust: float = maxf(t - 5.0, 0.0)
		for i: int in _paper.size():
			var p: Vector4 = _paper[i]
			var go: float = gust * p.z + 0.5 * sin(gust * 0.9 + p.w) * minf(gust, 1.0)
			var hop: float = pow(maxf(sin(go * 0.85 + p.w), 0.0), 2.0) * (0.25 + 0.75 * fposmod(p.w, 1.0)) * minf(gust * 0.5, 1.0)
			var pos := Vector3(p.x + 0.5 * sin(go * 0.35 + p.w), -0.1 + hop, p.y + go)
			var spin: float = go * 0.9 * minf(hop * 4.0, 1.0)
			_papers.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, p.w + go * 0.25) * Basis(Vector3.RIGHT, spin + 0.15 * sin(go * 3.0)), pos))
		for g: Dictionary in _junk:
			var go: float = gust * float(g["v"])
			var n: Node3D = g["n"]
			var y: float = -0.14 + float(g["low"])
			var b := Basis(Vector3.UP, float(g["yaw"]))
			match int(g["k"]):
				0:
					b = Basis(Vector3.RIGHT, go / 0.035 * 0.55) * Basis(Vector3.BACK, PI * 0.5)
					y = -0.14 + float(g["h"])
				1:
					var hop: float = pow(maxf(sin(go * 1.6 + float(g["yaw"])), 0.0), 2.0)
					y += hop * 0.35 * minf(gust, 1.0)
					b = Basis(Vector3.UP, float(g["yaw"]) + go * 0.4) * Basis(Vector3.RIGHT, hop * 0.9)
			n.transform = Transform3D(b, Vector3(float(g["x"]) + 0.2 * sin(go * 0.7), y, float(g["z"]) + go))


static var _dot: GradientTexture2D


static func soft_dot() -> Texture2D:
	if _dot == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		_dot = GradientTexture2D.new()
		_dot.gradient = g
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5)
		_dot.fill_to = Vector2(1.0, 0.5)
		_dot.width = 32
		_dot.height = 32
	return _dot
