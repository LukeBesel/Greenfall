class_name VerdanceFinishSet
extends Node3D
## [verdance-finish] The Wend at Bellford as Verdance's 100% film shows it (story/finish/
## verdance_finish.gd plays it): a stretch of the river with both its banks, the town's own
## buildings (planet/building_detail.gd), lanterns, bridge, plants, trash, pod, ducks and sky, in a
## world of its own, so the film looks the same wherever on Verdance Lumi stands and at any hour.
## apply(t) puts the whole picture where second t of the film wants it: nothing here keeps time
## itself, so stills, tests and a skip all ask the same way. Numbers: verdance_finish.json.
## Set metres: x across the river, y up from the water, -z downstream towards the sunset.
## build() is a coroutine: it works in pieces under the film's black screen, the heavy part (the
## town's meshes) on a worker thread.

const CFG: String = "res://story/finish/verdance_finish.json"
const PLANET: String = "verdance"
const SITE_LAT_DEG: float = 24.0
## Where the sun goes down, from Lumi (x, z).
const SUN_FROM := Vector2(0.16, -1.0)
const BANK_Y: float = 1.4
const BED_Y: float = -1.0
## The town's meshes hang from here: whole 36 m blocks off zero, so their windows and the wave's
## block texture (building_city.gdshader, life_tex) line up.
const TOWN_Z: float = -144.0
const BLOCK_M: float = 36.0
const LAMP_U: float = 27.0
const LAMP_STEP: float = 14.0
const BRIDGE_Z: float = -62.0
const WATER_LAYER: int = 1 << 10
const POD_AT := Vector2(-20.6, -1.2)
## [metres from the river's middle, chance of a gap, floors from, floors to, depth, with small parts]
const ROWS: Array[Array] = [
	[37.0, 0.04, 3, 6, 12.0, true], [59.0, 0.12, 4, 8, 13.0, true], [84.0, 0.18, 4, 9, 14.0, false],
	[112.0, 0.2, 5, 11, 15.0, false], [146.0, 0.25, 5, 12, 16.0, false], [186.0, 0.3, 4, 10, 17.0, false],
	[228.0, 0.4, 3, 8, 17.0, false],
]
const TRASH: Array[String] = [
	"litter/bag_01", "litter/bag_02", "litter/barrel_02", "litter/cardboard_01", "litter/cardboard_03", "litter/tyre_02",
	"litter/scrap_01", "litter/scrap_02", "litter/tyre_01", "litter/can_01", "litter/bottle_01", "litter/glass_01",
]
const JUNK: Array[String] = ["car", "cart", "fridge", "washer", "tangle", "crt", "dumpster"]


## Lumi's place, as Juno reads it (GlimBot asks its target for `sphere` and up()).
class Stand extends Node3D:
	var sphere: bool = true

	func up() -> Vector3:
		return global_basis.y.normalized()


var cfg: Dictionary = {}
var camera: Camera3D
var ready_to_show: bool = false
var sky_director: SkyDirector
var lumi_stand: Stand
var clock: float = 0.0  # seconds of film, for what drifts: ripples, leaves, wings

var _low: bool = false
var _site: Node3D
var _env: Environment
var _sun: DirectionalLight3D
var _mirror: SubViewport
var _mirror_cam: Camera3D
var _mirror_env: Environment
var _water: ShaderMaterial
var _ground: ShaderMaterial
var _town: ShaderMaterial
var _life: Image
var _life_tex: ImageTexture
var _plants: Array[ShaderMaterial] = []
var _lamps: Array[ShaderMaterial] = []
var _bridge_lamp: StandardMaterial3D
var _bridge_dead: BellfordBridge
var _bridge_new: BellfordBridge
var _pod: Node3D
var _pod_light: OmniLight3D
var _pod_glow: MeshInstance3D
var _before: Array[Node3D] = []  # only in the river as it was
var _after: Array[Node3D] = []   # only in the river as it is
var _ducks: MultiMesh
var _birds: MultiMesh
var _birds_node: Node3D
var _lumi: PatchModel
var _juno: GlimBot
var _lumi_spot: String = "-"
var _alive: int = -1
var _task: int = -1
var _arrays: Dictionary = {}


static func load_cfg() -> Dictionary:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	return d if d is Dictionary else {}


## How far the river's middle has moved aside at z (a mild bend downstream).
static func bend(z: float) -> float:
	var d: float = maxf(0.0, -z - 90.0)
	return minf(d * d * 0.00042, 0.16 * d)


static func bank_h(u: float) -> float:
	return lerpf(BED_Y, BANK_Y, smoothstep(14.0, 24.0, absf(u)))


## Value of a [[second, value], ...] track, straight lines between.
static func track(keys: Array, t: float) -> float:
	if keys.is_empty():
		return 0.0
	for i: int in keys.size():
		if t < float(keys[i][0]):
			if i == 0:
				return 0.0
			var a: Array = keys[i - 1]
			return lerpf(float(a[1]), float(keys[i][1]), inverse_lerp(float(a[0]), float(keys[i][0]), t))
	return float(keys[-1][1])


func shot_at(t: float) -> int:
	var shots: Array = cfg["shots"]
	var i: int = 0
	for k: int in shots.size():
		if t >= float(shots[k]["at"]):
			i = k
	return i


# --- Building ---------------------------------------------------------------------------------

## Builds everything, a piece a frame. `next` is awaited between pieces (the film's own frame
## signal: a wait on the tree would wake a node that is gone when the world is left meanwhile).
func build(next: Signal) -> void:
	var t0: int = Time.get_ticks_msec()
	var step := func(what: String) -> void:
		if DevHooks.has("vf-times"):  # dev: what the building costs
			print("[verdance-finish] %5d ms  %s" % [Time.get_ticks_msec() - t0, what])
	cfg = load_cfg()
	_low = Settings.quality <= 0
	_site = Node3D.new()
	_site.name = "Wend"
	add_child(_site)
	_site.visible = false  # not drawn half built: that made every step of the building a slow frame
	camera = Camera3D.new()
	camera.name = "FilmCamera"
	camera.near = 0.12
	camera.far = 4000.0
	add_child(camera)
	camera.current = true
	_build_sky()
	BuildingDetail.material()  # its textures load here, not on the worker
	_task = WorkerThreadPool.add_task(_town_arrays, false, "verdance finish town")
	await next
	_build_ground()
	step.call("banks")
	await next
	_build_water()
	await next
	step.call("water")
	_build_lamps()
	step.call("lamps")
	await next
	_build_bridges()
	step.call("bridges")
	await next
	_build_plants()
	step.call("plants")
	await next
	_build_trash()
	await next
	step.call("trash")
	_build_cast()
	_build_animals()
	step.call("cast")
	while _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
		await next
	_end_task()
	step.call("the town's arrays")
	for key: String in _arrays:
		_town_mesh(key)
		await next
	_arrays.clear()
	step.call("the town")
	var inv: Transform3D = _site.global_transform.affine_inverse()
	for m: ShaderMaterial in _plants + _lamps:
		m.set_shader_parameter("to_site", Projection(inv))
	_site.visible = true
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	apply(0.0)
	ready_to_show = true


func _end_task() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _exit_tree() -> void:
	_end_task()


## The game's own round-planet sky, just after sunset, with the last light down the river.
func _build_sky() -> void:
	var radius: float = GlobeSize.radius_m(PLANET)
	var hour: float = 0.76
	var up: Vector3 = Basis(Vector3.RIGHT, deg_to_rad(SITE_LAT_DEG - 90.0)) * Vector3.UP
	var s1: Vector3 = SkyDirector.sphere_sun_dir(SkyDirector.spin_for_local_time(hour, up))
	var toward: Vector3 = (s1 - up * s1.dot(up)).normalized()
	var across: Vector3 = up.cross(toward)
	var from: Vector2 = SUN_FROM.normalized()
	_site.transform = Transform3D(Basis(toward * from.x + across * from.y, up, toward * from.y - across * from.x), up * radius)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://planet/orbit/orbit_sky.gdshader")
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.01
	env.glow_hdr_threshold = 1.1
	env.ssao_enabled = true
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_aerial_perspective = 0.4
	env.adjustment_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	add_child(_sun)
	Settings.apply_render_quality(env, get_viewport())
	Settings.apply_sun_quality(_sun)
	sky_director = SkyDirector.new()
	sky_director.name = "FinishSky"
	sky_director.player_fn = func() -> Vector3: return _site.global_position
	sky_director.eye_fn = func() -> Vector3: return camera.global_position
	sky_director.weather_frozen = true
	sky_director.frozen = true
	add_child(sky_director)
	# The director reads its planet from PlanetCfg and notes its hour in the game's flags: both are
	# the running game's and go back at once.
	var planet_was: String = PlanetCfg.current
	PlanetCfg.current = PLANET
	_keep_hour(func() -> void: sky_director.setup_sphere(env, _sun, sky_mat, radius, hour))
	PlanetCfg.current = planet_was
	sky_director.set_process(false)
	if sky_director.moon:
		sky_director.moon.shadow_enabled = false


func _keep_hour(what: Callable) -> void:
	var had: bool = GameState.flags.has("time_of_day")
	var was: Variant = GameState.flags.get("time_of_day")
	what.call()
	if had:
		GameState.flags["time_of_day"] = was
	else:
		GameState.flags.erase("time_of_day")


func _build_ground() -> void:
	var us := PackedFloat32Array()
	for u: float in [-3000.0, -1700.0, -1000.0, -640.0, -430.0, -330.0, -262.0, -150.0, -80.0, -50.0, -35.0, -30.0]:
		us.append(u)
	for k: int in 17:
		us.append(-26.0 + k * 0.85)
	var n: int = us.size()
	for k: int in n:
		us.append(-us[n - 1 - k])
	var zs := PackedFloat32Array([260.0, 140.0, 90.0])
	var z: float = 60.0
	while z > -130.0:
		zs.append(z)
		z -= 1.5 if z > -50.0 else 4.0
	while z > -440.0:
		zs.append(z)
		z -= 14.0
	for far: float in [-440.0, -520.0, -640.0, -820.0, -1050.0, -1400.0, -1900.0, -3000.0]:
		zs.append(far)
	var noise := FastNoiseLite.new()
	noise.seed = 4471
	noise.frequency = 0.0028
	var small := FastNoiseLite.new()
	small.seed = 12
	small.frequency = 0.21
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for zz: float in zs:
		var c: float = bend(zz)
		for u: float in us:
			var y: float = bank_h(u)
			var slope: float = smoothstep(15.0, 17.0, absf(u)) * (1.0 - smoothstep(23.6, 24.8, absf(u)))
			y += slope * small.get_noise_2d(u, zz) * 0.34
			var out: float = maxf(smoothstep(280.0, 900.0, absf(u)), smoothstep(-430.0, -1000.0, zz) * smoothstep(20.0, 260.0, absf(u)))
			y += out * (26.0 + 70.0 * noise.get_noise_2d(u, zz)) * (1.0 + 0.6 * smoothstep(700.0, 2000.0, absf(u)))
			st.set_uv(Vector2(u, zz))
			st.add_vertex(Vector3(u + c, y, zz))
	var w: int = us.size()
	for j: int in zs.size() - 1:
		for i: int in w - 1:
			var a: int = j * w + i
			for q: int in [a, a + w, a + 1, a + 1, a + w, a + w + 1]:
				st.add_index(q)
	st.generate_normals()
	_ground = _shader("verdance_finish_ground")
	_ground.set_shader_parameter("mud", AssetLib.tex("brown_mud_dry", "diff"))
	_ground.set_shader_parameter("grass", AssetLib.tex("leafy_grass", "diff"))
	_ground.set_shader_parameter("stone", AssetLib.tex("concrete_pavement", "diff"))
	_ground.set_shader_parameter("road", AssetLib.tex("asphalt_02", "diff"))
	_ground.set_shader_parameter("lamp_u", LAMP_U)
	_ground.set_shader_parameter("lamp_step", LAMP_STEP)
	var mi := _mesh("Banks", st.commit(), _ground)
	if mi.get_active_material(0) == null:
		push_warning("VerdanceFinishSet: the banks have no material")


## The water, and the camera under it that draws the town upside down for it.
func _build_water() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var zs: Array[float] = [260.0, 60.0, 0.0, -90.0]
	var z: float = -90.0
	while z > -640.0:
		z -= 20.0
		zs.append(z)
	zs.append_array([-900.0, -1400.0])
	for zz: float in zs:
		for s: float in [-22.0, 22.0]:
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(bend(zz) + s, 0.0, zz))
	for j: int in zs.size() - 1:
		for q: int in [0, 2, 1, 1, 2, 3]:
			st.add_index(j * 2 + q)
	_water = _shader("verdance_finish_water")
	var mi := _mesh("Water", st.commit(), _water)
	mi.layers = WATER_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mirror = SubViewport.new()
	_mirror.name = "Mirror"
	_mirror.size = Vector2i(480, 270)
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror.gui_disable_input = true
	_mirror.positional_shadow_atlas_size = 0
	add_child(_mirror)  # no world of its own: it draws this film's
	_mirror_cam = Camera3D.new()
	_mirror_cam.near = 0.12
	_mirror_cam.far = 4000.0
	_mirror_cam.cull_mask = 0xFFFFF & ~WATER_LAYER
	_mirror_env = _env.duplicate() as Environment
	_mirror_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_mirror_env.glow_enabled = false
	_mirror_env.ssao_enabled = false
	_mirror_env.ssil_enabled = false
	_mirror_env.volumetric_fog_enabled = false
	_mirror_env.adjustment_enabled = false
	_mirror_cam.environment = _mirror_env
	_mirror.add_child(_mirror_cam)
	_mirror_cam.current = true
	_water.set_shader_parameter("mirror", _mirror.get_texture())


## On the worker thread: the town's houses as plain arrays. No nodes, no materials.
func _town_arrays() -> void:
	var out: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	for side: int in [-1, 1]:
		var bd := BuildingDetail.new()
		var body := BuildingDetail.Geo.new()
		var det := BuildingDetail.Geo.new()
		var broken := BuildingDetail.Geo.new()
		var spare := BuildingDetail.Geo.new()  # parts too small to see from the river
		bd.roof_damage = broken
		rng.seed = 8800 + side
		var rows: int = ROWS.size() - (2 if _low else 0)
		for r: int in rows:
			var row: Array = ROWS[r]
			var z: float = 84.0 if r < 3 else 40.0
			var k: int = 0
			while z > -400.0:
				var bays: int = rng.randi_range(3, 6)
				var w: float = bays * BuildingDetail.BAY
				var gap: bool = rng.randf() < float(row[1])
				var mid: float = z - w * 0.5
				# The street over the bridge stays open on both sides.
				if absf(mid - BRIDGE_Z) < w * 0.5 + 5.5:
					z = BRIDGE_Z - 5.6 if z > BRIDGE_Z - 5.6 and z < BRIDGE_Z + 5.6 + w else z - 3.0
					continue
				if not gap:
					var depth: float = float(row[4])
					var near: float = float(row[0]) + bend(mid) * side
					var x: float = near if side > 0 else -near - depth
					var floors: int = rng.randi_range(int(row[2]), int(row[3]))
					var clock_tower: bool = side > 0 and r == 1 and mid < -112.0 and mid > -112.0 - 18.0
					if clock_tower:
						floors = 11
						w = minf(w, 9.0)
					var small: bool = bool(row[5]) and z > -210.0
					bd.proxy_building({
						"rect": Rect2(x, z - w - TOWN_Z, depth, w), "face": Vector2(-side, 0), "floors": floors, "bays": bays,
						"style": "factory" if rng.randf() < 0.08 else "apartments", "seed": 1000 * (r + 1) + k * 7 + (500 if side > 0 else 0),
						"ruined": rng.randf() < 0.3 and not clock_tower and r < 4, "trim": k % 8, "clock": clock_tower,
						"gable": r == 0 and rng.randf() < 0.35, "river": r == 0,
					}, body, det if small else spare)
				k += 1
				z -= w + (0.0 if rng.randf() < 0.62 else rng.randf_range(1.6, 5.0))
		var tag: String = "west" if side < 0 else "east"
		out["Town_" + tag] = body.arrays()
		out["Parts_" + tag] = det.arrays()
		out["Broken_" + tag] = broken.arrays()
	_arrays = out


func _town_mesh(key: String) -> void:
	if _town == null:
		_town = BuildingDetail.material().duplicate() as ShaderMaterial
		_life = Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
		_life_tex = ImageTexture.create_from_image(_life)
		_town.set_shader_parameter("local_space", true)
		_town.set_shader_parameter("life_on", 1.0)
		_town.set_shader_parameter("life_night", 1.0)
		_town.set_shader_parameter("life_tex", _life_tex)
	var arr: Array = _arrays[key]
	if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := _mesh(key, m, _town)
	mi.position = Vector3(0.0, BANK_Y, TOWN_Z)
	if key.begins_with("Broken"):
		_before.append(mi)
	if key.begins_with("Parts"):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_lamps() -> void:
	var at: Array[Transform3D] = []
	for k: int in range(-22, 5):
		var z: float = k * LAMP_STEP
		if absf(z - BRIDGE_Z) < 6.0:
			continue
		for s: float in [-1.0, 1.0]:
			at.append(Transform3D(Basis(Vector3.UP, k * 0.7), Vector3(bend(z) + s * LAMP_U, BANK_Y, z)))
	var lantern := preload("res://planet/street_lantern.gd")
	_many("Lanterns", lantern.casing(), at, null)
	var heads: Array[Transform3D] = []
	for x: Transform3D in at:
		heads.append(x.translated(Vector3.UP * lantern.HEAD_Y))
	# The bridge's own lanterns, along both its rails. They were not there when it was broken.
	var over: Array[Transform3D] = []
	var over_heads: Array[Transform3D] = []
	for x: float in [-13.0, -6.5, 6.5, 13.0]:
		for s: float in [-1.0, 1.0]:
			over.append(Transform3D(Basis.IDENTITY, Vector3(x, BANK_Y + 0.93, BRIDGE_Z + s * 3.05)))
			over_heads.append(over[-1].translated(Vector3.UP * lantern.HEAD_Y))
	_after.append(_many("BridgeLanterns", lantern.casing(), over, null))
	var panes := _shader("verdance_finish_lamp")
	_lamps.append(panes)
	_many("LanternPanes", lantern.panes(), heads, panes).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo := _shader("verdance_finish_halo")
	_lamps.append(halo)
	var q := QuadMesh.new()
	q.size = Vector2(3.4, 3.4)
	var h := _many("LanternAir", q, heads, halo)
	h.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_after.append(_many("BridgePanes", lantern.panes(), over_heads, panes))
	_after.append(_many("BridgeAir", q, over_heads, halo))


func _build_bridges() -> void:
	_bridge_dead = _bridge(false)
	_bridge_new = _bridge(true)
	_before.append(_bridge_dead)
	_after.append(_bridge_new)
	_bridge_lamp = StandardMaterial3D.new()
	_bridge_lamp.albedo_color = Color(0.03, 0.03, 0.03)
	_bridge_lamp.emission_enabled = true
	_bridge_lamp.emission = Color(1.0, 0.72, 0.38)
	var span := _bridge_new.get_node_or_null("Looks/Span") as MeshInstance3D
	if span:
		for i: int in span.mesh.get_surface_count():
			if span.mesh.surface_get_name(i) == "lamp":
				span.set_surface_override_material(i, _bridge_lamp)


## The town's own bridge, stood here without its globe and without anything to walk on.
func _bridge(fixed: bool) -> BellfordBridge:
	var b := BellfordBridge.new()
	b.name = "BridgeNow" if fixed else "BridgeFound"
	b.width = 7.0
	b.length = 52.0
	b.deck_y = 0.95
	b.water_a = 8.0
	b.water_b = 44.0
	b.repair_anchor = Node3D.new()
	b.add_child(b.repair_anchor)
	b.position = Vector3(-26.0, BANK_Y, BRIDGE_Z)
	_site.add_child(b)
	b.set_fixed(fixed, false)
	var bodies: Node = b.get_node_or_null("Bodies")
	if bodies:
		bodies.queue_free()
	return b


func deck_height(x: float) -> float:
	return BANK_Y + _bridge_new.deck_h(x + 26.0)


func _build_plants() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var share: float = 0.5 if _low else 1.0
	var grown: Dictionary = {}  # mesh name -> [transforms, customs]
	var trees: Dictionary = {}
	# Street trees along the path and by the water's edge. They stood there all along, bare.
	for s: float in [-1.0, 1.0]:
		var z: float = 66.0
		while z > -330.0:
			z -= rng.randf_range(9.0, 15.0)
			if absf(z - BRIDGE_Z) < 9.0:
				continue
			var u: float = 29.3 if rng.randf() < 0.6 else rng.randf_range(22.6, 24.2)
			if s < 0.0 and z > -34.0 and z < 22.0 and u < 28.0:
				u = 29.3  # Lumi's stretch of the bank keeps its view
			var kind: String = ["oak", "birch", "oak", "blossom"][rng.randi() % 4]
			_put(trees, "tree_%s_%d%s" % [kind, 2 if rng.randf() < 0.6 else 1, "_lod" if z < -120.0 else ""], s * u, z, rng.randf_range(0.8, 1.1), rng)
	# Behind the first houses, in the courts.
	for k: int in int(150 * share):
		var u: float = [54.0, 78.5, 106.0, 139.0][rng.randi() % 4] + rng.randf_range(-1.5, 1.5)
		_put(trees, "tree_%s_2_lod" % ["oak", "birch"][rng.randi() % 2], u * (1.0 if rng.randf() < 0.5 else -1.0), rng.randf_range(40.0, -380.0), rng.randf_range(0.8, 1.15), rng)
	for k: int in int(3600 * share):
		var u: float = rng.randf_range(17.6, 25.0)
		var z: float = 22.0 - 150.0 * pow(rng.randf(), 1.7)
		_put(grown, ["grass_a", "grass_a", "grass_b"][rng.randi() % 3], u * (1.0 if rng.randf() < 0.45 else -1.0), z, rng.randf_range(0.5, 0.85), rng)
	for k: int in int(520 * share):
		var u: float = rng.randf_range(18.2, 24.6)
		_put(grown, ["flower_daisy", "flower_poppy", "flower_aster"][rng.randi() % 3], u * (1.0 if rng.randf() < 0.4 else -1.0), 20.0 - 110.0 * pow(rng.randf(), 1.5), rng.randf_range(0.5, 0.8), rng)
	for k: int in int(230 * share):
		var u: float = rng.randf_range(18.6, 24.4) if rng.randf() < 0.6 else rng.randf_range(35.2, 36.4)
		var z: float = rng.randf_range(40.0, -300.0)
		if absf(z - BRIDGE_Z) < 7.0 or (u < 25.0 and z > -30.0 and z < 16.0):
			continue
		_put(grown, FloraKit.BUSHES[rng.randi() % 3], u * (1.0 if rng.randf() < 0.5 else -1.0), z, rng.randf_range(0.7, 1.3), rng)
	for set_: Array in [[grown, 0.0], [trees, 1.0]]:
		var mat := _shader("verdance_finish_plant")
		mat.set_shader_parameter("atlas", load(FloraKit.ATLAS))
		mat.set_shader_parameter("bare", set_[1])
		mat.set_shader_parameter("wind", 0.4 if Settings.reduced_motion else 1.0)
		_plants.append(mat)
		var by: Dictionary = set_[0]
		for nm: String in by:
			var mesh: Mesh = FloraKit.mesh(nm)
			if mesh == null:
				continue
			var mi := _many(nm, mesh, by[nm][0], mat, by[nm][1])
			if float(set_[1]) < 0.5:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _put(into: Dictionary, nm: String, u: float, z: float, size: float, rng: RandomNumberGenerator) -> void:
	if not into.has(nm):
		into[nm] = [[] as Array[Transform3D], PackedColorArray()]
	var p := Vector3(u + bend(z), bank_h(u) - 0.05, z)
	if p.y < 0.12:
		return
	# Room round the pod and Lumi, so the green does not swallow them.
	if u < 0.0 and u > -26.0 and (Vector2(u, z).distance_to(POD_AT) < 2.7 or Vector2(u, z).distance_to(_lumi_home()) < 1.9):
		return
	(into[nm][0] as Array[Transform3D]).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), p))
	var tint: Color = [Color(1, 0.96, 0.9), Color(1.0, 0.72, 0.28), Color(1.0, 0.45, 0.36), Color(0.66, 0.55, 1.0)][rng.randi() % 4]
	# A packed array inside an array is a copy: put it back.
	var cols: PackedColorArray = into[nm][1]
	cols.append(Color(tint.r, tint.g, tint.b, rng.randf()))
	into[nm][1] = cols


## What lay on both banks and in the river when Lumi came down.
func _build_trash() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var root := Node3D.new()
	root.name = "Trash"
	_site.add_child(root)
	_before.append(root)
	for nm: String in TRASH:
		var mesh: Mesh = load("res://assets/%s.res" % nm) as Mesh
		if mesh == null:
			continue
		var at: Array[Transform3D] = []
		for k: int in 34 if _low else 60:
			var u: float = rng.randf_range(15.5, 29.5)
			var s: float = -1.0 if rng.randf() < 0.5 else 1.0
			var z: float = 14.0 - 150.0 * pow(rng.randf(), 1.35)
			var y: float = maxf(bank_h(u), -0.12)
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.35, 0.35))
			at.append(Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.9, 1.35)), Vector3(s * u + bend(z), y, z)))
		_many(nm.get_file(), mesh, at, null, PackedColorArray(), root)
	var k: int = 0
	for spot: Vector3 in [Vector3(-16.8, 0, -13.0), Vector3(-19.5, 0, -8.5), Vector3(18.0, 0, -22.0), Vector3(-24.0, 0, -27.0), Vector3(20.5, 0, -40.0), Vector3(-15.6, 0, -35.0), Vector3(23.0, 0, -11.0), Vector3(17.0, 0, -52.0), Vector3(-21.0, 0, -46.0)]:
		var nm: String = JUNK[k % JUNK.size()]
		var res := load("res://assets/junk/%s/%s.res" % [nm, nm])
		k += 1
		if not res is Mesh:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = res
		mi.position = Vector3(spot.x, maxf(bank_h(spot.x), -0.4) - 0.08, spot.z)
		mi.rotation = Vector3(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12))
		root.add_child(mi)


func _build_cast() -> void:
	_pod = EscapePod.build()
	_pod.name = "Pod"
	_pod.position = Vector3(POD_AT.x, bank_h(POD_AT.x) + 0.1, POD_AT.y)
	_pod.rotation = Vector3(0.05, deg_to_rad(-115.0), -0.07)
	_site.add_child(_pod)
	_pod_light = OmniLight3D.new()
	_pod_light.light_color = Color(0.16, 0.5, 1.0)
	_pod_light.omni_range = 7.0
	_pod_light.position = Vector3(0.0, 0.16, 0.0)
	_pod.add_child(_pod_light)
	# The light itself, under the hull.
	_pod_glow = MeshInstance3D.new()
	var lens := SphereMesh.new()
	lens.radius = 0.11
	lens.height = 0.22
	_pod_glow.mesh = lens
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.25, 0.95, 3.0)
	_pod_glow.material_override = m
	_pod.add_child(_pod_glow)
	_pod_glow.position = Vector3(0.0, 0.3, 0.0)
	_before.append(_pod_glow)
	lumi_stand = Stand.new()
	lumi_stand.name = "LumiStand"
	_site.add_child(lumi_stand)
	_lumi = PatchModel.new()
	_lumi.name = "Lumi"
	lumi_stand.add_child(_lumi)
	_juno = GlimBot.new()
	_juno.name = "Juno"
	_juno.target = lumi_stand
	_juno.sky = sky_director
	_site.add_child(_juno)


func _build_animals() -> void:
	_ducks = _flock("duck", 6)
	_birds = _flock("duck_fly", 9)


func _flock(model: String, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = FaunaModels.mesh(model)
	mm.instance_count = n
	for i: int in n:
		mm.set_instance_color(i, Color.WHITE)
	var mi := MultiMeshInstance3D.new()
	mi.name = "Flock_" + model
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-400, -10, -600), Vector3(800, 200, 900))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/fauna.gdshader")
	var coats := PackedVector3Array()
	coats.resize(8)
	coats.fill(Vector3.ONE)
	mat.set_shader_parameter("coats", coats)
	mat.set_shader_parameter("fur_rim", 0.12)
	mat.set_shader_parameter("roughness_base", 0.5)
	FaunaModels.dress(mat, mm.mesh, model)
	if Fauna.is_rigged(mm.mesh):
		mi.material_override = mat
	_site.add_child(mi)
	_after.append(mi)
	return mm


func _shader(nm: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://story/finish/%s.gdshader" % nm)
	return m


func _mesh(nm: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	mi.material_override = mat
	_site.add_child(mi)
	return mi


func _many(nm: String, mesh: Mesh, at: Array[Transform3D], mat: Material, custom := PackedColorArray(), parent: Node3D = null) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = not custom.is_empty()
	mm.use_colors = mm.use_custom_data  # without them the Compatibility renderer reads COLOR as black (fauna/fauna.gd)
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i: int in at.size():
		if mm.use_colors:
			mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_transform(i, at[i])
		if i < custom.size():
			mm.set_instance_custom_data(i, custom[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = mat
	(parent if parent else _site).add_child(mi)
	return mi


# --- The picture at a second --------------------------------------------------------------------

func apply(t: float) -> void:
	clock = t
	var alive: bool = t >= float(cfg["turn"])
	if int(alive) != _alive:
		_alive = int(alive)
		_set_alive(alive)
	var waves: Dictionary = cfg["waves"]
	var green: float = track(waves["green"], t)
	var lamps: float = track(waves["lamps"], t)
	for m: ShaderMaterial in _plants:
		m.set_shader_parameter("green", green)
		m.set_shader_parameter("clock", t)
	for m: ShaderMaterial in _lamps:
		m.set_shader_parameter("front", lamps)
	_ground.set_shader_parameter("green", green)
	_ground.set_shader_parameter("lamps", lamps)
	_water.set_shader_parameter("clock", t)
	_bridge_lamp.emission_energy_multiplier = 2.4 * smoothstep(0.0, 14.0, lamps - 52.0)
	_wave(track(waves["windows"], t), alive)
	_pod_light.light_energy = (0.7 if alive else 4.0) * (1.0 + 0.06 * sin(t * 1.7))
	_place_cast(t)
	_move_animals(t)
	_shoot(t)
	_air(t, alive)


func _set_alive(alive: bool) -> void:
	for n: Node3D in _before:
		n.visible = not alive
	for n: Node3D in _after:
		n.visible = alive
	_water.set_shader_parameter("clean", 1.0 if alive else 0.0)
	_ground.set_shader_parameter("swept", 1.0 if alive else 0.0)
	EscapePod.set_condition(_pod, 2 if alive else 0)
	for nm: String in ["HoverGlow", "HoverLight"]:
		(_pod.get_node(nm) as Node3D).visible = false  # the film's own light is the one under it
	var kit: Node = _pod.find_child("WireLight", true, false)
	if kit is Light3D:
		(kit as Light3D).visible = false
	# Found, the pod is dark but for the one light under it: its porthole and seams are out.
	for nm: String in ["PodLight", "Spill", "Beacon"]:
		var lamp: Node3D = _pod.get_node_or_null(nm) as Node3D
		if lamp and (not alive or nm == "PodLight"):
			lamp.visible = alive
	for key: String in ["glyph", "seam"]:
		if _pod.has_meta(key):
			(_pod.get_meta(key) as StandardMaterial3D).emission_energy_multiplier = 1.6 if alive else 0.0


## The share of lit windows in every block of the town, from how far the wave has come.
func _wave(front: float, alive: bool) -> void:
	if _life == null:
		return
	var lit: Dictionary = cfg["lit"]
	var home := _lumi_home()
	var wide: float = float(lit["wave_m"])
	for j: int in 16:
		for i: int in 16:
			var c := Vector2(i - 8, j - 8) * BLOCK_M + Vector2(0.0, TOWN_Z)
			var share: float = lerpf(float(lit["front"]), float(lit["back"]), smoothstep(50.0, 150.0, absf(c.x)))
			var r: float = share * clampf((front - c.distance_to(home) + 18.0) / wide, 0.0, 1.0)
			_life.set_pixel(i, j, Color(r, 1.0, 0.9, 1.0) if alive else Color(0, 0, 0, 0))
	_life_tex.update(_life)


func _lumi_home() -> Vector2:
	var a: Array = cfg["lumi"]["bank"]
	return Vector2(float(a[0]), float(a[1]))


func _place_cast(t: float) -> void:
	var spot: String = str(cfg["shots"][shot_at(t)]["lumi"])
	if spot == _lumi_spot:
		return
	_lumi_spot = spot
	lumi_stand.visible = spot != ""
	_juno.visible = spot != ""
	if spot == "":
		return
	var a: Array = cfg["lumi"][spot]
	var x: float = float(a[0])
	var z: float = float(a[1])
	lumi_stand.position = Vector3(x, deck_height(x) + 0.02 if spot == "bridge" else bank_h(x), z)
	# On the bank he looks across and down the river; on the bridge, down it.
	lumi_stand.rotation.y = 0.0 if spot == "bridge" else deg_to_rad(-38.0)
	_juno.snap_to_target()


func _move_animals(t: float) -> void:
	var at: PackedVector4Array = PackedVector4Array()
	for i: int in 6:
		# A loose line of ducks crossing the lit water of the fourth shot.
		var s: float = t - 21.0 - 3.1 * i - 0.5 * sin(i * 2.4)
		var p := Vector2(-1.5 + 0.42 * s + 0.7 * sin(i * 1.9), -15.0 - 0.16 * s + 0.55 * cos(i * 2.7))
		var dir := Vector2(0.42, -0.16).normalized()
		var bob: float = 0.008 * sin(t * 2.0 + i)
		var b := Basis(Vector3.UP, atan2(-dir.x, -dir.y)).scaled(Vector3.ONE * 1.5)
		_ducks.set_instance_transform(i, Transform3D(b, Vector3(p.x, -0.03 + bob, p.y)))
		_ducks.set_instance_custom_data(i, Fauna.pack_custom(0.0, 0.0, 0.25 * sin(t * 0.6 + i * 2.0), 0.0, 0, 0.0))
		at.append(Vector4(p.x, p.y, atan2(dir.y, dir.x), 1.0))
	_water.set_shader_parameter("swimmers", at)
	_birds.visible_instance_count = 9 if str(cfg["shots"][shot_at(t)]["id"]) == "whole_city" else 0
	for i: int in 9:
		# A wedge of ducks going home over the roofs in the last shot.
		var arm: float = ceilf(i * 0.5) * (1.0 if i % 2 == 0 else -1.0)
		var dir := Vector3(0.12, 0.03, -1.0).normalized()
		var side := dir.cross(Vector3.UP).normalized()
		var p := Vector3(-9.0, 21.0, -80.0) + dir * (4.5 * (t - 33.0) - absf(arm) * 1.9) + side * arm * 1.7
		p.y += 0.25 * sin(t * 1.1 + i)
		_birds.set_instance_transform(i, Transform3D(Basis.looking_at(dir, Vector3.UP).scaled(Vector3.ONE * 2.4), p))
		_birds.set_instance_custom_data(i, Fauna.pack_custom(t * 13.0 + i * 1.3, 0.8, 0.0, 0.0, 0, 0.0))


static func _v(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _shoot(t: float) -> void:
	var shots: Array = cfg["shots"]
	var i: int = shot_at(t)
	var s: Dictionary = shots[i]
	var start: float = float(s["at"])
	var end: float = float(shots[i + 1]["at"]) if i + 1 < shots.size() else float(cfg["end"])
	var u: float = clampf((t - start) / float(s.get("settle_s", end - start)), 0.0, 1.0)
	var k: float = lerpf(u, smoothstep(0.0, 1.0, u), 0.8)
	# A rising camera looks up ahead first, or it would stare down at the water on its way.
	var look_k: float = 1.0 - pow(1.0 - k, 2.6) if s.has("via") else k
	if Settings.reduced_motion:
		look_k = 1.0
		k = 1.0  # every shot stands still where its move would have ended
	var a: Vector3 = _v(s["from"])
	var b: Vector3 = _v(s["to"])
	var p: Vector3 = a.lerp(b, k)
	if s.has("via"):
		var v: Vector3 = _v(s["via"])
		p = a.lerp(v, k).lerp(v.lerp(b, k), k)
	var fov: Array = s["fov"]
	view(p, _v(s["look_from"]).lerp(_v(s["look_to"]), look_k), lerpf(float(fov[0]), float(fov[1]), k))


## Camera at `pos` looking at `look` (set metres), and the one under the water with it.
func view(pos: Vector3, look: Vector3, fov: float) -> void:
	var xf := Transform3D(Basis.IDENTITY, pos).looking_at(look, Vector3.UP)
	camera.transform = _site.transform * xf
	camera.fov = fov
	var flip := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	# Mirrored in y = 0, then turned over so it is a camera again: the water reads it upside down.
	var m := Transform3D(Basis(flip.call(xf.basis.x), -flip.call(xf.basis.y), flip.call(xf.basis.z)), flip.call(pos))
	_mirror_cam.global_transform = _site.global_transform * m
	_mirror_cam.fov = fov
	var full: Vector2i = get_viewport().get_visible_rect().size
	var share: float = 0.4 if _low else 0.6
	var want := Vector2i(maxi(2, int(full.x * share)), maxi(2, int(full.y * share)))
	if _mirror.size != want:
		_mirror.size = want


func _air(t: float, alive: bool) -> void:
	sky_director.haze = 0.0 if alive else 1.0
	sky_director.clarity = 1.0 if alive else 0.0
	var grey: Dictionary = cfg["grey"]
	sky_director.clouds = 0.42 if alive else float(grey["clouds"])
	sky_director._cloud_t = 600.0 + t * 1.5
	sky_director.spin = SkyDirector.spin_for_local_time(track(cfg["hour"], t), _site.global_position)
	_keep_hour(func() -> void: sky_director._apply_sphere())
	_env.adjustment_brightness = 1.0 if alive else float(grey["brightness"])
	var dim: float = track(cfg["dim"], t)
	_env.ambient_light_energy *= dim
	for l: DirectionalLight3D in [sky_director.moon, sky_director.companion]:
		if l:
			l.light_energy *= dim
	var glow: float = track(cfg["glow"], t)
	_town.set_shader_parameter("life_night", glow)
	_water.set_shader_parameter("windows", (glow - 1.0) * 1.1)
	if not alive:  # the director writes saturation and fog afresh each time
		_env.adjustment_saturation *= float(grey["saturation"])
		_env.fog_density *= float(grey["fog"])
	_sun.directional_shadow_max_distance = 110.0 if _low else 190.0
	for prop: String in ["ambient_light_energy", "ambient_light_color", "ambient_light_sky_contribution", "background_energy_multiplier",
			"fog_density", "fog_light_color", "fog_light_energy", "fog_sun_scatter", "fog_sky_affect", "fog_aerial_perspective"]:
		_mirror_env.set(prop, _env.get(prop))
