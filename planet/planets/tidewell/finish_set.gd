extends Node3D
## [tw-finish] The set of Tidewell's finish film: a north quay of its own, small enough to be lit and planted
## for its six pictures (finish.json `shots`), whatever base Lumi is at in the game.
##   before  the quay as it was found: a brown sea with a skin on it, dumped trash, bare sticks along the
##           quay where the mangroves were planted, a dark lighthouse;
##   tide    the same camera, unmoved: the clean tide comes in, takes the trash, the smog goes with it and
##           the mangroves grow up;
##   reef    under the surface: the silted reef takes its colour back in a wave that spreads from the
##           middle, grass and kelp stand up, fish come;
##   giants  farther down the reef: a turtle close by, a longback going past in the blue;
##   lights  dusk: the lighthouse calls, and towns and a second lighthouse answer across the sea;
##   watch   the quay again, the mangroves over Lumi's head, every light still on.
## seek(t) sets the whole picture for second t: nothing here keeps a state of its own, so stills, skips and
## tests all see what the film shows. Nothing in the game world is read or changed.
## make_data() is plain arithmetic for a worker; build() then takes a few frames (it awaits between steps).

const DIR := "res://planet/planets/tidewell/"
const DATA := DIR + "finish.json"
const Meshes := preload("res://planet/planets/tidewell/finish_meshes.gd")
const Outskirts := preload("res://planet/planets/tidewell/outskirts_meshes.gd")
const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")
const TEX := "res://art/vendor/polyhaven/textures/"
const LITTER := "res://assets/litter/"

const BED := Rect2(-70.0, -110.0, 140.0, 134.0)  # the sea bed that is modelled
const MAP := Rect2(-130.0, -300.0, 260.0, 330.0)  # what the water knows the depth of
const QUAY_X: float = -5.0
const DECK_Y: float = 0.57
const LUMI_AT := Vector3(-4.65, DECK_Y, -1.5)
const SUN_DAY := Vector3(0.56, 0.70, -0.24)
const SUN_DUSK := Vector3(0.42, 0.055, -0.90)
## The reef's rises: x, z, radius, height.
const MOUNDS: Array[Vector4] = [Vector4(2.5, -39.5, 4.6, 2.3), Vector4(-5.5, -42.5, 5.0, 2.9), Vector4(8.5, -45.0, 5.5, 3.2), Vector4(-1.0, -49.5, 5.0, 2.2),
	Vector4(-12.0, -38.0, 5.0, 2.6), Vector4(10.5, -35.5, 4.0, 1.9), Vector4(-9.0, -52.0, 6.0, 3.0), Vector4(3.5, -56.0, 5.5, 2.4)]
## Islands: x, z, radius, height, seed.
const ISLANDS: Array[Array] = [[33.0, -141.0, 25.0, 6.6, 3], [-42.0, -272.0, 38.0, 11.0, 8], [86.0, -262.0, 40.0, 10.0, 14], [-104.0, -262.0, 34.0, 9.0, 21]]
const REEF: Array[Array] = [  # name, share, size from, to, how far it sinks in, colours
	["staghorn", 0.15, 0.7, 1.5, 0.05, [Color("f2a65a"), Color("8fb7ff"), Color("f7d774"), Color("ff8f7a")]],
	["staghorn2", 0.13, 0.7, 1.4, 0.05, [Color("ff7d92"), Color("c99bff"), Color("f7c15a")]],
	["table", 0.12, 0.6, 1.25, 0.12, [Color("e58fae"), Color("d9b45f"), Color("7fc7b0")]],
	["brain", 0.16, 0.6, 1.6, 0.12, [Color("d8b24a"), Color("7fbf6a"), Color("e0789a"), Color("c98a4b")]],
	["fan", 0.13, 0.7, 1.35, 0.03, [Color("d62f6b"), Color("a24be0"), Color("ff8a3c")]],
	["sponge", 0.12, 0.6, 1.3, 0.04, [Color("ffb02e"), Color("c05be8"), Color("ff6f52"), Color("49c5b1")]],
	["fingers", 0.19, 0.7, 1.4, 0.02, [Color("7fe0b0"), Color("ff9fb4"), Color("d5f07a"), Color("9ec4ff")]],
]
const COATS: Array[Color] = [Color(0.42, 0.66, 0.92), Color(1.0, 0.84, 0.16), Color(1.0, 0.47, 0.12), Color(0.72, 0.52, 0.90)]

var t: float = 0.0
var camera: Camera3D
var env: Environment
var ready_to_play: bool = false
var lumi: PatchModel

var _d: Dictionary = {}
var _shots: Array = []
var _low: bool = false
var _made: Dictionary = {}
var _mats: Array[ShaderMaterial] = []
var _sea: MeshInstance3D
var _sea_mat: ShaderMaterial
var _under: MeshInstance3D
var _sun: DirectionalLight3D
var _tree_mats: Array[ShaderMaterial] = []
var _trees: Array[Array] = []     # [multimesh, index, place, size, delay]
var _sticks: Node3D
var _junk: Array[Array] = []      # [node, place, turn, how deep it sits, phase]
var _pairs: Array[Array] = []     # [as found, as now, its z]
var _unlit: Array[Array] = []     # [mesh node, surface, the dark material, second it lights up]
var _schools: Array[Dictionary] = []
var _school_mm: MultiMesh
var _turtle: MultiMeshInstance3D
var _whale: MultiMeshInstance3D
var _shafts: MultiMeshInstance3D
var _motes: MultiMeshInstance3D
var _glints: MultiMesh
var _lamps: Array[Dictionary] = []
var _quay_lights: Array[OmniLight3D] = []
var _beams: Array[Array] = []      # [node, lamp index, first turn, material]
var _buoy: Node3D


static func read() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA)) if FileAccess.file_exists(DATA) else null
	return d if d is Dictionary else {}


## The shot playing at second `at` (its index in `shots`).
static func shot_at(shots: Array, at: float) -> int:
	var i: int = 0
	for k: int in shots.size():
		if at >= float(shots[k][1]):
			i = k
	return i


## The tide line's z at second `at`: it only ever comes in.
static func front_at(cfg: Dictionary, at: float) -> float:
	var a: float = float(cfg.get("from_s", 6.6))
	var b: float = float(cfg.get("reach_s", 13.6))
	var u: float = maxf(0.0, (at - a) / maxf(0.1, b - a))
	# Fast while it is far out, slower as it comes near: about the same speed to the eye.
	var e: float = 1.0 - pow(1.0 - minf(u, 1.0), 2.1)
	return lerpf(float(cfg.get("from_z", -150.0)), float(cfg.get("reach_z", 13.0)), e) + maxf(0.0, u - 1.0) * 60.0


static func _v3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


# --- The ground (plain numbers) ---------------------------------------------------------------

## Ground at x, z: [height, rock, green].
static func bed(x: float, z: float, nz: FastNoiseLite) -> Array:
	var shore: float = 9.5 + 2.2 * sin(x * 0.07 + 1.0)
	var d: float = shore - z
	var n: float = nz.get_noise_2d(x, z)
	var h: float = 0.0
	if d < 0.0:
		h = 1.5 * (1.0 - exp(d * 0.16))
	else:
		var last := Vector2.ZERO
		h = -13.0
		for p: Vector2 in [Vector2(5, -0.75), Vector2(14, -1.7), Vector2(26, -3.4), Vector2(38, -6.6), Vector2(52, -7.6), Vector2(70, -9.5), Vector2(100, -13.0)]:
			if d < p.x:
				h = lerpf(last.y, p.y, (d - last.x) / (p.x - last.x))
				break
			last = p
		h += n * (0.25 + 0.5 * smoothstep(8.0, 30.0, d))
	# The mud bank the mangroves stand in, on both sides of the quay.
	var bank: float = exp(-pow((x + 5.5) / 6.0, 4.0)) * smoothstep(-33.0, -24.0, z)
	h = lerpf(h, maxf(h, -0.38 + 0.12 * n), bank)
	# The town's side: the land rises on the left.
	var land: float = smoothstep(-15.0, -34.0, x + 5.0 * n) * smoothstep(-62.0, -30.0, z)
	h = lerpf(h, 3.4 + 3.0 * n + 2.4 * smoothstep(-34.0, -60.0, x), land)
	var rock: float = 0.0
	for m: Vector4 in MOUNDS:
		var q: float = Vector2(x - m.x, z - m.y).length() / m.z
		var up: float = exp(-pow(q, 3.0) * 1.4)
		h += m.w * up * (0.8 + 0.5 * n)
		rock = maxf(rock, smoothstep(0.15, 0.5, up))
	return [h, rock, smoothstep(0.5, 1.3, h) * (1.0 - rock)]


static func island(i: int, x: float, z: float, nz: FastNoiseLite) -> Array:
	var c: Array = ISLANDS[i]
	var p := Vector2(x - float(c[0]), z - float(c[1]))
	var a: float = p.angle()
	var r: float = float(c[2]) * (1.0 + 0.16 * sin(a * 2.0 + float(c[4])) + 0.09 * sin(a * 5.0 + float(c[4]) * 2.0))
	var q: float = p.length() / r
	var n: float = nz.get_noise_2d(x * 1.6 + float(c[4]) * 50.0, z * 1.6)
	var h: float = -7.0 + (7.0 + 0.9) * (1.0 - smoothstep(0.55, 1.45, q)) + float(c[3]) * pow(maxf(1.0 - q, 0.0), 1.15) * (1.0 + 0.7 * n)
	return [h, smoothstep(0.1, 0.4, n) * smoothstep(1.6, 3.2, h), smoothstep(0.9, 1.7, h)]


## All the geometry that is only arithmetic. Safe on a worker: no nodes, no resources of the renderer.
static func make_data(low: bool) -> Dictionary:
	var out: Dictionary = Meshes.all(low)
	var nz := FastNoiseLite.new()
	nz.seed = 5
	nz.frequency = 0.045
	nz.fractal_octaves = 3
	out["bed"] = Meshes.ground(BED, 110 if low else 170, 100 if low else 160, func(x: float, z: float) -> Array: return bed(x, z, nz))
	for i: int in ISLANDS.size():
		var r: float = float(ISLANDS[i][2]) * 1.6
		var n: int = 34 if i == 0 else 22
		out["island%d" % i] = Meshes.ground(Rect2(float(ISLANDS[i][0]) - r, float(ISLANDS[i][1]) - r, r * 2.0, r * 2.0), n, n, func(x: float, z: float) -> Array: return island(i, x, z, nz))
	var w: int = 130
	var hgt: int = 165
	var depth := PackedFloat32Array()
	depth.resize(w * hgt)
	for j: int in hgt:
		for i: int in w:
			var x: float = MAP.position.x + MAP.size.x * (i + 0.5) / w
			var z: float = MAP.position.y + MAP.size.y * (j + 0.5) / hgt
			var h: float = float(bed(x, z, nz)[0]) if z > -120.0 else -16.0
			for k: int in ISLANDS.size():
				if Vector2(x - float(ISLANDS[k][0]), z - float(ISLANDS[k][1])).length() < float(ISLANDS[k][2]) * 1.8:
					h = maxf(h, float(island(k, x, z, nz)[0]))
			depth[j * w + i] = h
	out["map"] = Image.create_from_data(w, hgt, false, Image.FORMAT_RF, depth.to_byte_array())
	# The water: fine under the camera's shots, a few long strips out to the skyline.
	var span := func(u: float) -> float: return signf(u) * (95.0 * absf(u) + 1900.0 * pow(absf(u), 7.0))
	var g: int = 90 if low else 150
	out["sea"] = Meshes.ground(Rect2(-1, -1, 2, 2), g, g, func(_x: float, _z: float) -> Array: return [0.0, 0.0, 0.0])
	var v: PackedVector3Array = out["sea"][Mesh.ARRAY_VERTEX]
	for i: int in v.size():
		v[i] = Vector3(span.call(v[i].x), 0.0, span.call(v[i].z) - 25.0)
	out["sea"][Mesh.ARRAY_VERTEX] = v
	return out


# --- Building ------------------------------------------------------------------------------------

## Raises the set from make_data()'s numbers, a step a frame while `alive` says so.
func build(data: Dictionary, step: Callable = Callable()) -> void:
	_made = data
	_d = read()
	_shots = _d["shots"]
	_low = Settings.quality <= Settings.Quality.LOW
	for work: Callable in [_build_light, _build_ground, _build_water, _build_reef, _build_swimmers, _build_quay, _build_trees, _build_town, _build_lamps, _build_trash, _build_cast]:
		work.call()
		if step.is_valid():
			await step.call()
			if not is_inside_tree():
				return
	_made = {}
	ready_to_play = true
	seek(0.0)


func _mat(shader: String, params: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + shader) as Shader
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	_mats.append(m)
	return m


func _add(mesh: Mesh, m: Material, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _many(mesh: Mesh, m: Material, xf: Array[Transform3D], custom: Array[Color], shadow: bool = true) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # Compatibility reads the mesh's own colours as black beside custom data without it
	mm.mesh = mesh
	mm.instance_count = xf.size()
	for i: int in xf.size():
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_transform(i, xf[i])
		mm.set_instance_custom_data(i, custom[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-80, -20, -120), Vector3(160, 40, 160))
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _build_light() -> void:
	camera = Camera3D.new()
	camera.name = "FinishCamera"
	camera.near = 0.08
	camera.far = 2600.0
	add_child(camera)
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = _mat("finish_sky.gdshader")
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_QUALITY  # the light is set by hand below: the sky is only looked at
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_sky_affect = 0.0
	env.glow_enabled = not _low
	env.glow_intensity = 0.45
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.05
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.light_angular_distance = 0.5
	_sun.shadow_enabled = true
	add_child(_sun)
	Settings.apply_sun_quality(_sun)
	_sun.directional_shadow_max_distance = 46.0


func _build_ground() -> void:
	var tex: Dictionary = {"sand_tex": load(TEX + "sand_01/sand_01_diff_1k.jpg"), "rock_tex": load(TEX + "quarry_wall/quarry_wall_diff_1k.jpg")}
	var m: ShaderMaterial = _mat("finish_bed.gdshader", tex)
	_add(Meshes.to_mesh(_made["bed"]), m)
	for i: int in ISLANDS.size():
		_add(Meshes.to_mesh(_made["island%d" % i]), m, false)


func _build_water() -> void:
	var mesh: ArrayMesh = Meshes.to_mesh(_made["sea"])
	_sea_mat = _mat("finish_sea.gdshader", {"bed_tex": ImageTexture.create_from_image(_made["map"]), "bed_rect": Vector4(MAP.position.x, MAP.position.y, MAP.size.x, MAP.size.y), "fine": 0.0 if _low else 1.0})
	_sea = _add(mesh, _sea_mat, false)
	_sea.extra_cull_margin = 5.0
	_under = _add(mesh, _mat("finish_under.gdshader"), false)
	_under.extra_cull_margin = 5.0
	_under.visible = false


func _nz() -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = 5
	nz.frequency = 0.045
	nz.fractal_octaves = 3
	return nz


func _count(what: String) -> int:
	return int((_d["count"] as Dictionary)[what][1 if _low else 0])


## Metres from the reef shots' cameras: nothing is planted where they pass.
func _off_camera(p: Vector3) -> float:
	var best: float = 99.0
	for s: Array in _shots:
		if str(s[0]) in ["reef", "giants"]:
			var a: Vector3 = _v3(s[2])
			var b: Vector3 = _v3(s[3])
			var u: float = clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 0.01), 0.0, 1.0)
			best = minf(best, p.distance_to(a.lerp(b, u)))
	return best


## A boulder here would fill a reef shot: right ahead of where its camera starts or ends.
func _blocks_view(p: Vector3, size: float) -> bool:
	for s: Array in _shots:
		if str(s[0]) in ["reef", "giants"]:
			for k: int in 2:
				var eye: Vector3 = _v3(s[2 + k])
				var ahead: Vector3 = (_v3(s[4 + k]) - eye).normalized()
				var along: float = (p - eye).dot(ahead)
				if along > -1.0 and along < 6.5 and ((p - eye) - ahead * along).length() < 1.0 + along * 0.4 + size:
					return true
	return false


func _build_reef() -> void:
	var nz: FastNoiseLite = _nz()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7717
	var hard: ShaderMaterial = _mat("finish_life.gdshader", {"sway_m": 0.25})
	var soft: ShaderMaterial = _mat("finish_life.gdshader", {"soft": 1.0, "sway_m": 0.42})
	var place := func(near_mound: float) -> Vector3:
		for tries: int in 30:
			var x: float
			var z: float
			if rng.randf() < near_mound:
				var m: Vector4 = MOUNDS[rng.randi() % MOUNDS.size()]
				var a: float = rng.randf() * TAU
				var r: float = m.z * sqrt(rng.randf()) * 1.05
				x = m.x + cos(a) * r
				z = m.y + sin(a) * r
			else:
				x = rng.randf_range(-20.0, 20.0)
				z = rng.randf_range(-62.0, -28.0)
			var p := Vector3(x, float(bed(x, z, nz)[0]), z)
			if _off_camera(p) > 1.25:
				return p
		return Vector3(0, -50, 0)
	var lists: Dictionary = {}
	var put := func(id: String, p: Vector3, size: float, tilt: float, c: Color, squash: float = 1.0) -> void:
		if not lists.has(id):
			lists[id] = [[] as Array[Transform3D], [] as Array[Color]]
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-tilt, tilt))
		(lists[id][0] as Array[Transform3D]).append(Transform3D(b.scaled_local(Vector3(size, size * squash, size)), p))
		(lists[id][1] as Array[Color]).append(Color(c.r, c.g, c.b, rng.randf()))
	for i: int in _count("rock"):
		var p: Vector3 = place.call(0.8)
		var size: float = rng.randf_range(0.7, 2.1)
		if _blocks_view(p, size):
			size = 0.32
		put.call("rock" if i % 2 == 0 else "rock2", p - Vector3(0, 0.15, 0), size, 0.3, Color(0.50, 0.42, 0.44).lerp(Color(0.62, 0.36, 0.46), rng.randf()).srgb_to_linear())
	for i: int in _count("coral"):
		var u: float = rng.randf()
		for k: Array in REEF:
			u -= float(k[1])
			if u <= 0.0:
				var size: float = rng.randf_range(float(k[2]), float(k[3]))
				var p: Vector3 = place.call(0.88)
				if _off_camera(p) < 1.2 + size * 0.7:
					break
				var cols: Array = k[5]
				var c: Color = (cols[rng.randi() % cols.size()] as Color).lerp(cols[rng.randi() % cols.size()], rng.randf() * 0.3)
				put.call(str(k[0]), p - Vector3(0, float(k[4]) * size, 0), size, 0.22, c.srgb_to_linear())
				break
	for i: int in _count("grass"):
		var p: Vector3 = place.call(0.15)
		put.call("grass", p, rng.randf_range(0.6, 1.2), 0.1, Color(0.40, 0.66, 0.26).lerp(Color(0.24, 0.55, 0.34), rng.randf()).srgb_to_linear())
	var stands: Array[Vector2] = [Vector2(-13, -47), Vector2(12, -50), Vector2(-7, -57), Vector2(15, -40), Vector2(-15.5, -42)]
	for i: int in _count("kelp"):
		var s: Vector2 = stands[i % stands.size()] + Vector2(rng.randf_range(-2.2, 2.2), rng.randf_range(-2.2, 2.2))
		put.call("kelp", Vector3(s.x, float(bed(s.x, s.y, nz)[0]) - 0.1, s.y), rng.randf_range(0.72, 0.98), 0.03, Color(0.52, 0.46, 0.13).lerp(Color(0.40, 0.50, 0.16), rng.randf()).srgb_to_linear())
	for id: String in lists:
		var is_soft: bool = id in ["grass", "kelp", "fingers"]
		_many(Meshes.to_mesh(_made[id]), soft if is_soft else hard, lists[id][0], lists[id][1], id != "grass")
	# The light standing in the water, and what drifts in it.
	var xf: Array[Transform3D] = []
	var cu: Array[Color] = []
	for i: int in (9 if _low else 18):
		var x: float = rng.randf_range(-15.0, 16.0)
		var z: float = rng.randf_range(-62.0, -40.0)
		xf.append(Transform3D(Basis.from_scale(Vector3(rng.randf_range(0.8, 2.6), rng.randf_range(8.0, 12.0), 1.0)), Vector3(x, -3.6, z)))
		cu.append(Color(rng.randf(), 0, 0, 0))
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	card.center_offset = Vector3(0, 0.5, 0)
	_shafts = _many(card, _mat("finish_shaft.gdshader"), xf, cu, false)
	xf = []
	cu = []
	for i: int in (60 if _low else 160):
		xf.append(Transform3D(Basis.from_scale(Vector3.ONE * rng.randf_range(0.02, 0.05)), Vector3(rng.randf_range(-8, 8), rng.randf_range(-6.5, -1.0), rng.randf_range(-52, -32))))
		cu.append(Color(rng.randf(), 0, 0, 0))
	_motes = _many(QuadMesh.new(), _glint_mat(), xf, cu, false)
	for i: int in xf.size():
		_motes.multimesh.set_instance_color(i, Color(0.5, 0.9, 0.85, 0.16))


func _glint_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "finish_glint.gdshader") as Shader
	return m


func _build_swimmers() -> void:
	var coats := PackedVector3Array()
	for c: Color in COATS:
		coats.append(Vector3(c.r, c.g, c.b))
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var n: int = 0
	for s: Dictionary in _d["schools"]:
		var fish: Array[Dictionary] = []
		var spread: Vector3 = _v3(s["spread"])
		for i: int in int(int(s["n"]) * (0.5 if _low else 1.0)):
			var o := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			o = o.normalized() * pow(rng.randf(), 0.45)
			fish.append({"off": o * spread, "ph": rng.randf() * TAU, "size": float(s["size"]) * rng.randf_range(0.8, 1.2), "slot": n})
			n += 1
		_schools.append({"cfg": s, "fish": fish})
	var xf: Array[Transform3D] = []
	var cu: Array[Color] = []
	xf.resize(n)
	cu.resize(n)
	_school_mm = _many(Meshes.to_mesh(_made["fish"]), _mat("finish_beast.gdshader", {"coats": coats, "shine": 0.9}), xf, cu, false).multimesh
	var one: Array[Transform3D] = [Transform3D()]
	var dark: Array[Color] = [Color(0, 0, 0, 1)]
	_turtle = _many(Meshes.to_mesh(_made["turtle"]), _mat("finish_beast.gdshader", {"coats": coats, "shine": 0.5}), one, dark)
	var hide := PackedVector3Array([Vector3(0.40, 0.50, 0.58), Vector3.ONE, Vector3.ONE, Vector3.ONE])
	_whale = _many(FaunaModels.mesh("longback"), _mat("finish_beast.gdshader", {"coats": hide, "shine": 0.7, "hide": 1.0}), one, dark, false)


## One of the outskirts' own pieces (outskirts_meshes.gd), as found and as it stands now.
func _pair(kind: int, variant: int, at: Vector3, yaw: float, lit_s: float = -1.0, size: float = 1.0) -> void:
	var made: Array[Node3D] = []
	for now: bool in [false, true]:
		var mi := MeshInstance3D.new()
		mi.mesh = Outskirts.build(kind, variant, now)
		mi.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at)
		add_child(mi)
		made.append(mi)
		if now:
			_darken(mi, lit_s)
	_pairs.append([made[0], made[1], at.z])


## Its windows and lamps stay dark until second lit_s (never: -1).
func _darken(mi: MeshInstance3D, lit_s: float) -> void:
	for s: int in mi.mesh.get_surface_count():
		var key: String = (mi.mesh as ArrayMesh).surface_get_name(s)
		if key.begins_with("trim"):
			_unlit.append([mi, s, KitMat.for_key(key, "restored", false), lit_s])


func _build_quay() -> void:
	var deck: float = Plan.SIZE[Plan.K_PIER].z
	for k: int in 3:
		_pair(Plan.K_PIER, 0, Vector3(QUAY_X, 0.0, 5.4 - deck * 0.5 - k * deck * 0.985), 0.0)
	# The town behind it, on the left.
	_pair(Plan.K_SHACK, 0, Vector3(-13.0, 0.35, -11.0), 1.25, 33.5)
	_pair(Plan.K_SHACK, 1, Vector3(-17.5, 1.2, -19.0), 1.1, 34.0)
	_pair(Plan.K_SHACK, 2, Vector3(-15.0, 0.6, -29.0), 0.9, 34.5)
	_pair(Plan.K_BOAT, 0, Vector3(-7.4, 0.0, 3.6), 0.10)
	_pair(Plan.K_WORKBOAT, 0, Vector3(9.5, 0.0, -24.0), -0.7, 34.0)
	# The quay's lamp posts.
	var b := KitMesh.Builder.new(41, {}, "restored")
	for q: Array in _d["lights"]["quay"]:
		var p: Vector3 = _v3(q)
		b.rod("paint:navy", Vector3(p.x - 0.18, 0.45, p.z), Vector3(p.x - 0.18, p.y + 0.22, p.z), 0.045, 8)
		b.tube("paint:navy", PackedVector3Array([Vector3(p.x - 0.18, p.y + 0.16, p.z), Vector3(p.x - 0.1, p.y + 0.24, p.z), Vector3(p.x, p.y + 0.20, p.z)]), 0.022, 6, 0.05)
		b.cyl("paint:navy", 0.12, 0.06, KitMesh.xf(p + Vector3(0, 0.12, 0)), 0.02, 12)
		b.cyl("trim:warm", 0.075, 0.17, KitMesh.xf(p + Vector3(0, -0.05, 0)), 0.03, 12)
		b.cyl("paint:navy", 0.09, 0.03, KitMesh.xf(p + Vector3(0, -0.08, 0)), 0.01, 12)
		b.box("paint:navy", Vector3(0.18, 0.06, 0.18), KitMesh.xf(Vector3(p.x - 0.18, 0.62, p.z)), 0.01)
	var posts: MeshInstance3D = KitMesh.instance(b, "restored", true)
	for s: int in posts.mesh.get_surface_count():
		if (posts.mesh as ArrayMesh).surface_get_name(s).begins_with("trim"):
			_unlit.append([posts, s, KitMat.for_key("trim", "restored", false), 34.0])
	add_child(posts)


## The mangroves: planted along both sides of the quay, "only little" when their people left.
func _build_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 66
	var nz: FastNoiseLite = _nz()
	var where: Array[Vector3] = []
	for k: int in 6:
		where.append(Vector3(-1.75 + rng.randf_range(-0.25, 0.35), 0, -5.2 - k * 3.6 + rng.randf_range(-0.5, 0.5)))
	for k: int in 7:
		where.append(Vector3(-8.5 + rng.randf_range(-0.6, 0.4), 0, 3.4 - k * 4.0 + rng.randf_range(-0.6, 0.6)))
	for k: int in 3:
		where.append(Vector3(1.4 + rng.randf_range(-0.5, 0.5), 0, -15.0 - k * 4.4))
	var sticks_xf: Array[Transform3D] = []
	var sticks_cu: Array[Color] = []
	var greens: Array[Color] = [Color("5f9a3c"), Color("86b04a"), Color("4b8a45"), Color("9bbb4e")]
	for v: int in 2:
		var xf: Array[Transform3D] = []
		var cu: Array[Color] = []
		var m: ShaderMaterial = _mat("finish_life.gdshader", {"tree": 1.0, "sway_m": 0.6})
		_tree_mats.append(m)
		var mine: Array[Array] = []
		for i: int in where.size():
			if i % 2 != v:
				continue
			var p: Vector3 = where[i]
			p.y = float(bed(p.x, p.z, nz)[0]) + 0.42
			var size: float = rng.randf_range(0.82, 1.12) * (1.12 if i == 0 else 1.0)
			var turn := Basis(Vector3.UP, rng.randf() * TAU)
			mine.append([xf.size(), Transform3D(turn, p), size, rng.randf() * 0.35 + clampf((p.z + 26.0) / 30.0, 0.0, 1.0) * 0.4])
			xf.append(Transform3D(turn, p))
			var c: Color = greens[rng.randi() % greens.size()].srgb_to_linear()
			cu.append(Color(c.r, c.g, c.b, rng.randf()))
			sticks_xf.append(Transform3D(turn * Basis(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)), Vector3(p.x, 0.0, p.z)).scaled_local(Vector3.ONE * 1.5))
			sticks_cu.append(Color(0.2, 0.17, 0.08, 0.5))
		var mi: MultiMeshInstance3D = _many(Meshes.to_mesh(_made["mangrove" if v == 0 else "mangrove2"]), m, xf, cu)
		for a: Array in mine:
			_trees.append([mi.multimesh, a[0], a[1], a[2], a[3]])
	_sticks = _many(Meshes.to_mesh(_made["sapling"]), _mat("finish_life.gdshader", {"tree": 1.0, "alive": 0.0, "sway_m": 0.0}), sticks_xf, sticks_cu)


## A stand-in for a site's own node (tide_props.gd asks one for its groups).
class Host extends Node:
	var _groups: Dictionary = {}
	var _rng := RandomNumberGenerator.new()

	func _lumpy(_i: int, _a: float, _b: float) -> Mesh:
		return SphereMesh.new()


## The islands across the water: the Pan Light on the near one, a second lighthouse far out, houses.
func _build_town() -> void:
	var nz: FastNoiseLite = _nz()
	var host := Host.new()
	add_child(host)
	for spec: Array in [[Vector3(34.0, 0, -140.0), 0, 13.0], [Vector3(-52.0, 0, -270.0), 1, 13.0]]:
		var at: Vector3 = spec[0]
		at.y = float(island(int(spec[1]), at.x, at.z, nz)[0]) - 0.5
		host._groups["always"] = Node3D.new()
		var b := KitMesh.Builder.new(5, {}, "restored")
		TideProps.lighthouse(host, b, KitMesh.Builder.new(6, {}, "broken"), Vector3.ZERO, float(spec[2]))
		(host._groups["always"] as Node).free()  # its walls for walking into: nobody walks here
		for now: bool in [false, true]:
			var mi: MeshInstance3D = KitMesh.instance(b, "restored" if now else "broken", now)
			mi.position = at
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			if now:
				for s: int in mi.mesh.get_surface_count():
					if (mi.mesh as ArrayMesh).surface_get_name(s).begins_with("trim"):
						_unlit.append([mi, s, KitMat.for_key("trim", "restored", false), 32.6 if int(spec[1]) == 0 else 35.6])
				_pairs[-1][1] = mi
			else:
				_pairs.append([mi, mi, at.z])
	host.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for h: Array in [[0, 25.0, -128.5, 33.5], [0, 29.5, -124.0, 33.5], [0, 41.0, -127.0, 33.8], [0, 45.5, -131.0, 33.8], [0, 18.0, -133.5, 34.5], [1, -24.0, -258.0, 34.5], [1, -40.0, -250.0, 35.6], [2, 84.0, -240.0, 35.9], [2, 66.0, -246.0, 37.1]]:
		var y: float = maxf(float(island(int(h[0]), float(h[1]), float(h[2]), nz)[0]), 0.0)
		_pair(Plan.K_SHACK, rng.randi() % 3, Vector3(float(h[1]), y, float(h[2])), rng.randf_range(-0.5, 0.5), float(h[3]), 1.15 if int(h[0]) == 0 else 1.6)
	# Woods on the islands' backs: round crowns, a little lighter on top.
	var xf: Array[Transform3D] = []
	var cu: Array[Color] = []
	for i: int in ISLANDS.size():
		var c: Array = ISLANDS[i]
		for k: int in (12 if _low else 26):
			var a: float = rng.randf() * TAU
			var r: float = float(c[2]) * sqrt(rng.randf()) * 0.74
			var x: float = float(c[0]) + cos(a) * r
			var z: float = float(c[1]) + sin(a) * r
			var y: float = float(island(i, x, z, nz)[0])
			if y < 1.6 or (i == 0 and Vector2(x - 34.0, z + 140.0).length() < 5.0) or (i == 1 and Vector2(x + 52.0, z + 270.0).length() < 6.0):
				continue
			var size: float = rng.randf_range(0.8, 1.35) * (1.0 if i == 0 else 1.7)
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, y + 0.2, z)))
			var g: Color = Color("5c8f3f").lerp(Color("3f7a48"), rng.randf()).srgb_to_linear()
			cu.append(Color(g.r, g.g, g.b, rng.randf()))
	for k: int in (8 if _low else 18):  # and on the town's own hill
		var x: float = rng.randf_range(-44.0, -19.0)
		var z: float = rng.randf_range(-34.0, 6.0)
		var y: float = float(bed(x, z, nz)[0])
		if y > 1.4:
			xf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.5)), Vector3(x, y + 0.2, z)))
			var g: Color = Color("6d9a42").lerp(Color("4a8044"), rng.randf()).srgb_to_linear()
			cu.append(Color(g.r, g.g, g.b, rng.randf()))
	var wood: ShaderMaterial = _mat("finish_life.gdshader", {"tree": 1.0, "sway_m": 0.0})
	_tree_mats.append(wood)
	var mi2: MultiMeshInstance3D = _many(Meshes.to_mesh(_made["wood"]), wood, xf, cu, false)
	mi2.custom_aabb = AABB(Vector3(-160, -5, -330), Vector3(320, 60, 360))
	# The bell buoy, near the light's shot.
	var bell := KitMesh.Builder.new(9, {}, "restored")
	TideProps.bell_buoy(bell, Transform3D(Basis(), Vector3(0, -0.5, 0)), "paint:red", "paint:white")
	_buoy = KitMesh.instance(bell, "restored", true)
	add_child(_buoy)


func _build_lamps() -> void:
	var cfg: Dictionary = _d["lights"]
	var warm: Array = cfg["warm"]
	var house: Array = cfg["house"]
	for q: Array in cfg["quay"]:
		_lamps.append({"at": _v3(q), "on": 34.0, "col": Color(float(warm[0]), float(warm[1]), float(warm[2])), "size": 1.5, "gain": 0.8})
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.68, 0.36)
		l.omni_range = 9.0
		l.omni_attenuation = 1.3
		l.position = _v3(q) + Vector3(0.12, -0.1, 0)
		l.light_energy = 0.0
		add_child(l)
		_quay_lights.append(l)
	for f: Array in cfg["far"]:
		var c: Array = house if int(f[4]) == 1 else warm
		_lamps.append({"at": _v3(f), "on": float(f[3]), "col": Color(float(c[0]), float(c[1]), float(c[2])), "size": float(f[5]), "gain": 1.5 if int(f[4]) == 1 else 1.0, "house": int(f[4]) == 1})
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = _lamps.size()
	var cols := PackedVector3Array()
	for i: int in _lamps.size():
		var l: Dictionary = _lamps[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(l["size"])), l["at"]))
		mm.set_instance_custom_data(i, Color(fposmod(i * 0.37, 1.0), 0, 0, 0))
		var c: Color = l["col"]
		cols.append(Vector3(c.r, c.g, c.b) * float(l["gain"]))
		if l.get("house", false):
			for half: int in 2:  # the lantern turns, a beam each way
				var cone := CylinderMesh.new()
				cone.top_radius = 0.35
				cone.bottom_radius = 5.5
				cone.height = 95.0
				cone.radial_segments = 20
				cone.cap_top = false
				cone.cap_bottom = false
				var bm := ShaderMaterial.new()
				bm.shader = load(DIR + "finish_beam.gdshader") as Shader
				var pivot := Node3D.new()
				pivot.position = l["at"]
				add_child(pivot)
				var mi := MeshInstance3D.new()
				mi.mesh = cone
				mi.material_override = bm
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -47.5))
				pivot.add_child(mi)
				_beams.append([pivot, i, half * PI + i * 0.9, bm])
	var g := MultiMeshInstance3D.new()
	g.multimesh = mm
	g.material_override = _glint_mat()
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.extra_cull_margin = 16000.0
	add_child(g)
	_glints = mm
	_sea_mat.set_shader_parameter("lamp_col", cols)
	_sea_mat.set_shader_parameter("lamp_n", _lamps.size())


## What was dumped here, afloat in the foul water. The tide takes it.
func _build_trash() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var big: Array[Array] = [["fridge", Vector3(4.6, 0, 2.2), 0.42], ["car", Vector3(8.5, 0, -7.5), 0.62], ["washer", Vector3(-0.6, 0, 0.8), 0.40], ["cart", Vector3(2.4, 0, -4.6), 0.35], ["dumpster", Vector3(1.0, 0, -12.5), 0.6], ["tangle", Vector3(6.6, 0, -2.6), 0.45], ["crt", Vector3(3.3, 0, 4.8), 0.25], ["hatch", Vector3(12.0, 0, -14.0), 0.4], ["tower", Vector3(16.0, 0, -22.0), 0.5]]
	for b: Array in big:
		var path: String = "res://assets/junk/%s/%s" % [b[0], b[0]]
		_float(load(path + ".res") as Mesh, load(path + ".tres") as Material, b[1], rng, float(b[2]), 1.0)
	var litter: Material = load(LITTER + "litter.tres") as Material
	var small: Array[String] = ["barrel_01", "barrel_02", "tyre_01", "bag_01", "bag_02", "bottle_01", "can_01", "cardboard_01", "tyre_02", "bag_03", "bottle_02", "barrel_03", "scrap_01", "food_01"]
	for i: int in (34 if _low else 64):
		var z: float = 6.3 - 26.0 * pow(rng.randf(), 1.25)
		var x: float = rng.randf_range(-3.2, 5.0 + (9.0 - z) * 0.75)
		_float(load(LITTER + small[i % small.size()] + ".res") as Mesh, litter, Vector3(x, 0, z), rng, 0.45, 1.0)


func _float(mesh: Mesh, m: Material, at: Vector3, rng: RandomNumberGenerator, deep: float, size: float) -> void:
	if mesh == null:
		return
	var mi: MeshInstance3D = _add(mesh, m)
	var box: AABB = mesh.get_aabb()
	var tilt := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.FORWARD, rng.randf_range(-0.6, 0.6))
	mi.scale = Vector3.ONE * size
	_junk.append([mi, at, tilt, -(box.position.y + box.size.y * deep) * size, rng.randf() * TAU])


## Lumi, the game's own model in the look the player gave him, on the quay from the first picture on.
class Stand extends Node3D:
	var sphere: bool = false


func _build_cast() -> void:
	var stand := Stand.new()
	add_child(stand)
	stand.position = LUMI_AT
	stand.rotation.y = -0.32
	lumi = PatchModel.new()
	lumi.name = "Lumi"
	stand.add_child(lumi)


# --- The picture at second t ----------------------------------------------------------------------

static func _swell(p: Vector2, at: float) -> float:  # finish_lib.gdshaderinc swell()
	return 0.055 * sin(p.x * 0.21 + p.y * 0.34 + at * 0.9) + 0.04 * sin(-p.x * 0.43 + p.y * 0.27 + at * 1.13 + 1.7) \
		+ 0.028 * sin(p.x * 0.11 - p.y * 0.71 + at * 1.5 + 4.1) + 0.018 * sin(p.x * 0.93 + p.y * 0.62 + at * 1.9 + 2.3)


func _all(key: String, value: Variant) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter(key, value)


func seek(at: float) -> void:
	t = at
	if not ready_to_play:
		return
	var i: int = shot_at(_shots, t)
	var s: Array = _shots[i]
	var id: String = s[0]
	var t1: float = float(_shots[i + 1][1]) if i + 1 < _shots.size() else float(_d["total_s"])
	var u: float = clampf((t - float(s[1])) / maxf(0.01, t1 - float(s[1])), 0.0, 1.0)
	var e: float = u * u * (3.0 - 2.0 * u)
	if id == "reef":  # through the surface early, then down to the reef and at rest
		e = 1.0 - pow(1.0 - u, 2.6)
	if Settings.reduced_motion:
		e = 0.85 if id == "reef" else 0.6
	camera.position = _v3(s[2]).lerp(_v3(s[3]), e)
	camera.look_at_from_position(camera.position, _v3(s[4]).lerp(_v3(s[5]), e), Vector3.UP)
	camera.fov = lerpf(float(s[6]), float(s[7]), e)
	var under: bool = camera.position.y < -0.02
	# The hour.
	var clear: Array = _d["mood"]["clear_s"]
	var day: float = smoothstep(float(clear[0]), float(clear[1]), t)
	var mood := Vector3(1.0 - day, day, 0.0)
	if id in ["lights", "watch"]:
		mood = Vector3(0, 0, 1)
	var front: float = front_at(_d["tide"], t)
	var wake: Dictionary = _d["wake"]
	var woke: float = maxf(0.0, t - float(wake["at_s"]))
	var wake_r: float = woke * float(wake["mps"]) - 3.0 if id != "before" and id != "tide" else 60.0
	var under_clean: float = lerpf(0.55, 1.0, smoothstep(0.0, 2.6, woke))
	var sun_dir: Vector3 = (SUN_DUSK if mood.z > 0.5 else SUN_DAY).normalized()
	for pair: Array in [["mood", mood], ["sun_dir", sun_dir], ["front", front], ["clock", t], ["under", 1.0 if under else 0.0], ["under_clean", under_clean], ["wake_at", Vector2(float(wake["at"][0]), float(wake["at"][1]))], ["wake_r", wake_r]]:
		_all(pair[0], pair[1])
	_light(mood, under, under_clean, sun_dir)
	_sea.visible = not under
	_under.visible = under
	_shafts.visible = under
	_motes.visible = under
	_quay_at(front, id)
	_swim(id)
	_lamps_at(mood.z > 0.5)


func _light(mood: Vector3, under: bool, under_clean: float, sun_dir: Vector3) -> void:
	var to: Vector3 = sun_dir if mood.z < 0.5 else Vector3(sun_dir.x, 0.24, sun_dir.z).normalized()
	_sun.look_at_from_position(Vector3.ZERO, -to, Vector3.UP if absf(to.y) < 0.95 else Vector3.RIGHT)
	_sun.light_color = Color(0.70, 0.67, 0.60) * mood.x + Color(1.0, 0.93, 0.80) * mood.y + Color(1.0, 0.50, 0.30) * mood.z
	_sun.light_energy = 0.42 * mood.x + 1.55 * mood.y + 0.22 * mood.z
	env.ambient_light_color = Color(0.46, 0.455, 0.42) * mood.x + Color(0.60, 0.76, 0.92) * mood.y + Color(0.33, 0.33, 0.46) * mood.z
	env.ambient_light_energy = 0.95 * mood.x + 0.62 * mood.y + 0.62 * mood.z
	env.fog_light_color = Color(0.30, 0.285, 0.245) * mood.x + Color(0.62, 0.80, 0.88) * mood.y + Color(0.26, 0.17, 0.23) * mood.z
	env.fog_density = 0.0065 * mood.x + 0.0016 * mood.y + 0.0018 * mood.z
	if under:
		env.ambient_light_color = Color(0.40, 0.41, 0.32).lerp(Color(0.62, 0.92, 0.95), under_clean)
		env.ambient_light_energy = lerpf(0.75, 1.15, under_clean)
		_sun.light_energy = lerpf(0.7, 2.5, under_clean)
	env.fog_light_energy = 1.0
	env.adjustment_saturation = 0.92 * mood.x + 1.10 * mood.y + 0.96 * mood.z


## The quay's own things: as found before the line has passed them, as now behind it.
func _quay_at(front: float, id: String) -> void:
	var later: bool = not id in ["before", "tide"]
	var above: bool = _sea.visible
	for p: Array in _pairs:
		var now: bool = later or front > float(p[2]) + 1.0
		(p[0] as Node3D).visible = not now and above
		(p[1] as Node3D).visible = now and above
	for q: Array in _unlit:
		var lit: bool = float(q[3]) >= 0.0 and t >= float(q[3])
		(q[0] as MeshInstance3D).set_surface_override_material(int(q[1]), KitMat.for_key("trim", "restored", true) if lit else q[2])
	for j: Array in _junk:
		var node: Node3D = j[0]
		var at: Vector3 = j[1]
		var b: float = front - at.z
		var k: float = 1.0 if later else clampf(b / 5.0, 0.0, 1.0)
		node.visible = k < 1.0
		if not node.visible:
			continue
		var y: float = _swell(Vector2(at.x, at.z), t) * 0.35 + float(j[3]) - 1.7 * k * k + 0.30 * exp(-b * b * 0.3)
		var roll: float = 0.05 * sin(t * 0.8 + float(j[4])) + 0.6 * k
		node.transform = Transform3D((Basis(Vector3.RIGHT, roll) * Basis(Vector3.FORWARD, roll * 0.6) * (j[2] as Basis)).scaled(node.scale), Vector3(at.x, y, at.z + 1.2 * k))
	var grow: Dictionary = _d["grow"]
	var g: float = 1.0 if later else clampf((t - float(grow["from_s"])) / (float(grow["to_s"]) - float(grow["from_s"])), 0.0, 1.0)
	for tr_: Array in _trees:
		var k: float = clampf(g * 1.75 - float(tr_[4]), 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 2.2)
		var base: Transform3D = tr_[2]
		var size: float = float(tr_[3]) * lerpf(0.10, 1.0, k)
		var place := Transform3D(base.basis.scaled(Vector3(size, size * lerpf(1.15, 1.0, k), size)), Vector3(base.origin.x, lerpf(0.0, base.origin.y, k) if k > 0.0 else -8.0, base.origin.z))
		(tr_[0] as MultiMesh).set_instance_transform(int(tr_[1]), place)
	_sticks.visible = g < 0.5
	var leaf: float = 1.0 if later else smoothstep(0.12, 0.85, g)
	for m: ShaderMaterial in _tree_mats:
		m.set_shader_parameter("leaf_k", leaf)
		m.set_shader_parameter("alive", 1.0 if later else smoothstep(0.0, 0.3, g))
	_tree_mats[2].set_shader_parameter("leaf_k", 1.0)
	_tree_mats[2].set_shader_parameter("alive", 1.0 if later else smoothstep(8.6, 11.5, t) * 0.88 + 0.12)
	var by: Vector2 = Vector2(5.4, -66.0)
	_buoy.visible = id in ["lights", "watch"]  # its float would hang over the reef
	_buoy.transform = Transform3D(Basis(Vector3.RIGHT, 0.06 * sin(t * 1.1)) * Basis(Vector3.FORWARD, 0.09 * sin(t * 0.83 + 1.0)), Vector3(by.x, _swell(by, t), by.y))


static func _path(cfg: Dictionary, k: float) -> Vector3:
	var a: Vector3 = _v3(cfg["from"])
	var b: Vector3 = _v3(cfg["to"])
	var side: Vector3 = (b - a).cross(Vector3.UP).normalized()
	return a.lerp(b, k) + side * 0.7 * sin(k * 5.0) + Vector3.UP * 0.30 * sin(k * 7.0 + 1.0)


func _swim(id: String) -> void:
	for sc: Dictionary in _schools:
		var cfg: Dictionary = sc["cfg"]
		var k: float = (t - float(cfg["at_s"])) / float(cfg["for_s"])
		var shown: float = smoothstep(-0.02, 0.10, k) * (1.0 - smoothstep(0.96, 1.05, k))
		var shallow: bool = _v3(cfg["from"]).y > -1.0
		if (id in ["reef", "giants"]) == shallow or not id in ["tide", "reef", "giants"]:
			shown = 0.0
		for f: Dictionary in sc["fish"]:
			var n: int = f["slot"]
			if shown <= 0.0:
				_school_mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -60, 0)))
				continue
			var ph: float = f["ph"]
			var off: Vector3 = f["off"]
			# The school breathes: it draws together and lets go again.
			off *= 0.86 + 0.18 * sin(t * 0.9 + off.x * 0.6)
			var kk: float = k + off.x * 0.004
			var p: Vector3 = _path(cfg, kk) + off + Vector3(0, 0.07 * sin(t * 1.4 + ph), 0.09 * sin(t * 1.1 + ph * 2.0))
			var dir: Vector3 = (_path(cfg, kk + 0.01) - _path(cfg, kk)).normalized() + Vector3(0, 0.10 * cos(t * 1.4 + ph), 0.12 * cos(t * 1.1 + ph * 2.0))
			_school_mm.set_instance_transform(n, Transform3D(Basis.looking_at(dir, Vector3.UP).scaled_local(Vector3.ONE * float(f["size"])), p))
			_school_mm.set_instance_custom_data(n, Color(t * 9.0 + ph, 1.0, float(cfg["coat"]), shown))
	for beast: Array in [[_turtle, _d["turtle"], 2.1, 0.62], [_whale, _d["longback"], 1.25, 0.20]]:
		var node: MultiMeshInstance3D = beast[0]
		var cfg: Dictionary = beast[1]
		node.visible = id == "giants"
		if not node.visible:
			continue
		var k: float = (t - float(cfg["at_s"])) / float(cfg["for_s"])
		var a: Vector3 = _v3(cfg["from"])
		var b: Vector3 = _v3(cfg["to"])
		var p: Vector3 = a.lerp(b, k) + Vector3.UP * 0.18 * sin(t * 0.7)
		var dir: Vector3 = (b - a).normalized() + Vector3.UP * 0.06 * cos(t * 0.7)
		var bank: float = 0.16 * sin(t * 0.5 + 1.0) - (0.22 if node == _turtle else 0.0)
		node.multimesh.set_instance_transform(0, Transform3D((Basis.looking_at(dir, Vector3.UP) * Basis(Vector3.FORWARD, bank)).scaled_local(Vector3.ONE * float(cfg["size"])), p))
		node.multimesh.set_instance_custom_data(0, Color(t * float(beast[2]), float(beast[3]), 0.0, 1.0))


func _lamps_at(dusk: bool) -> void:
	var up_s: float = float(_d["lights"]["up_s"])
	var turn: float = deg_to_rad(float(_d["lights"]["beam_turn_deg_s"]))
	var on := PackedColorArray()
	for i: int in _lamps.size():
		var l: Dictionary = _lamps[i]
		var k: float = smoothstep(0.0, 1.0, (t - float(l["on"])) / up_s) if dusk else 0.0
		var c: Color = l["col"]
		_glints.set_instance_color(i, Color(c.r, c.g, c.b, k))
		var p: Vector3 = l["at"]
		on.append(Color(p.x, p.y, p.z, k))
	_sea_mat.set_shader_parameter("lamps", on)
	for i: int in _quay_lights.size():
		_quay_lights[i].light_energy = 1.5 * on[i].a
		_quay_lights[i].visible = on[i].a > 0.01
	for m: ShaderMaterial in _tree_mats.slice(0, 2):
		m.set_shader_parameter("warm", 0.9 * on[0].a)
	for b: Array in _beams:
		var k: float = on[int(b[1])].a
		(b[0] as Node3D).visible = k > 0.01
		(b[0] as Node3D).rotation.y = float(b[2]) + (t if not Settings.reduced_motion else 36.0) * turn
		(b[3] as ShaderMaterial).set_shader_parameter("energy", 0.42 * k)
