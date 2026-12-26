extends SubViewportContainer
## [rime-finish] The film set of Rime's finish moment (planet/planets/rime/rime_finish.gd): a frozen
## lake with a base on its far shore, in a 3D world of its own, shown full screen under the film's
## black bars. Nothing here is in the game world, so the film cannot change it; free the node and
## everything is gone.
##
##   the lake     water that mirrors the scene (a second, smaller view from under the water line) under
##                a sheet of ice made of plates that lie edge to edge (one mesh, moved in its shader)
##   the land     a low shore, hills and far ridges; grey old snow, later clean, with moss at the edge
##   the base     Glasshouse Ridge (RimeHubSite "hub_glasshouse") turned with its long glasshouse to
##                the lake: ruined before, restored after (set_after())
##   the bundle   the keeper's coat round the seedlings (data/homeward.json rime_half, rime_restored)
##   the life     moss, grass, snow flowers and small trees from the game's plant kit; an arctic fox
##                on the bank and a seal in the water (fauna/)
##   Lumi, Juno   the game's own models at the near shore
##
## Numbers: data/planets/rime/finish.json ("set"). The director calls frame(t, dt) once a drawn frame,
## sets `amounts` and calls place_camera(). All places are metres: x right, z toward the camera, the
## lake's middle at 0 and the water at y = 0.

const GROUND := preload("res://planet/planets/rime/rime_finish_ground.gdshader")
const ICE := preload("res://planet/planets/rime/rime_finish_ice.gdshader")
const WATER := preload("res://planet/planets/rime/rime_finish_water.gdshader")
const AURORA := preload("res://planet/planets/rime/rime_aurora.gdshader")
const SKY := preload("res://planet/planets/rime/rime_sky.gdshader")
## The plant shader takes "up" from where a plant stands on a globe round the world's middle: the
## whole set stands this high over it, so up is up.
const LIFT := 4000.0
const NO_MIRROR := 1 << 9  # render layer of what the mirror's camera leaves out (the water itself, the ice)

var cfg: Dictionary = {}
var vp: SubViewport
var cam: Camera3D
var built: bool = false
var rehearsal: bool = false  # finish_rehearsal.gd draws it itself, a little at a time
## Named places (Transform3D): "lake", "shore" (x along the bank, z away from the water), "house"
## (the long glasshouse, x along it).
var anchors: Dictionary = {"lake": Transform3D.IDENTITY}
## What the director sets each frame.
var amounts: Dictionary = {"wake": 0.0, "clear": 0.0, "front": 0.0, "open": 0.0, "glow": 0.0, "steam": 0.0, "life": 0.0, "aurora": 0.0, "seedlings": 0.0, "seal": 0.0, "fox": 0.0}
var after: bool = false  # the base is restored

var _root: Node3D
var _mirror: SubViewport
var _mirror_cam: Camera3D
var _envs: Array[Environment] = []
var _sky_mat: ShaderMaterial
var _moon: DirectionalLight3D
var _fill: DirectionalLight3D
var _ground_mat: ShaderMaterial
var _ice_mat: ShaderMaterial
var _water_mat: ShaderMaterial
var _aurora: Array[ShaderMaterial] = []
var _site: RimeHubSite
var _steam_mat: ShaderMaterial
var _plants: Array = []  # [MultiMesh, [[Transform3D, delay], ...]]
var _life_done: float = -1.0
var _plant_mat: ShaderMaterial
var _seedlings: Array = []  # as _plants, inside the coat
var _seed_done: float = -1.0
var _coat_mat: ShaderMaterial
var _house_lamp: OmniLight3D
var _lamps: Array[Node3D] = []  # the base's own light, on after
var _fox: FaunaRig
var _seal: MultiMesh
var _lumi: PatchModel
var _task: int = -1
var _made: Dictionary = {}
var _nz := FastNoiseLite.new()
var _slow: float = 0.0
var _mirror_share: float = 0.6


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nz.seed = int(_p("seed", 5.0))
	_nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_nz.frequency = 0.02
	_nz.fractal_octaves = 3
	vp = SubViewport.new()
	vp.world_3d = World3D.new()
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED  # until it is built: drawn unseen, every step of the building was a slow frame
	vp.handle_input_locally = false
	vp.gui_disable_input = true
	vp.scaling_3d_scale = [0.8, 1.0, 1.0, 1.0][clampi(Settings.quality, 0, 3)]
	add_child(vp)
	_mirror_share = _p("mirror_share_low", 0.4) if Settings.quality <= 0 else _p("mirror_share", 0.6)
	_mirror = SubViewport.new()
	_mirror.world_3d = vp.world_3d
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror.handle_input_locally = false
	_mirror.gui_disable_input = true
	_mirror.size = Vector2i(480, 270)
	_mirror.positional_shadow_atlas_size = 0
	vp.add_child(_mirror)
	_root = Node3D.new()
	_root.name = "Stage"
	_root.position = Vector3(0, LIFT, 0)
	vp.add_child(_root)
	_light()
	cam = Camera3D.new()
	cam.near = 0.15
	cam.far = 2400.0
	_root.add_child(cam)
	cam.current = true
	_mirror_cam = Camera3D.new()
	_mirror_cam.near = 0.15
	_mirror_cam.far = 2400.0
	_mirror_cam.cull_mask = 0xFFFFF & ~NO_MIRROR
	_mirror_cam.environment = _envs[1]
	_mirror.add_child(_mirror_cam)
	_mirror_cam.current = true
	_task = WorkerThreadPool.add_task(_sample, true, "Rime finish set")
	_build.call_deferred()


func _exit_tree() -> void:
	_end_task()


func _end_task() -> void:
	if _task >= 0:  # a task left unwaited holds this script past the end of the game
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _p(key: String, fallback: float) -> float:
	return float((cfg.get("set", {}) as Dictionary).get(key, fallback))


func _pv(key: String, fallback: Vector3) -> Vector3:
	return v3((cfg.get("set", {}) as Dictionary).get(key), fallback)


static func v3(a: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2])) if a is Array and (a as Array).size() >= 3 else fallback


## A piece a frame, so the black before the film never stands still for long.
func _build() -> void:
	while _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
		await get_tree().process_frame
		if not is_inside_tree():
			return
	_end_task()
	_land()
	for step: Callable in [_lake, _build_aurora, _build_steam, _build_life, _build_animals, _build_lumi, _build_juno]:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		step.call()
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var holder := Node3D.new()
	holder.name = "Base"
	var at: Vector3 = _pv("base_at", Vector3(0, 0, -52))
	at.y = _p("base_y", 1.5)
	holder.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(_p("base_yaw_deg", 180.0))), at)
	_root.add_child(holder)
	await RimeHubSite.build_async(holder, "hub_glasshouse", 1, 0.0, {"seed": int(_p("base_seed", 41.0)), "unhurried": rehearsal})
	if not is_inside_tree():
		return
	_site = holder.get_child(0) as RimeHubSite
	_bare_site()
	if _site.cold != null:
		_site.cold.at_once = true  # the snow on the lamps is there or gone at the cut, not seconds after it
	if rehearsal:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var hb := Transform3D(Basis(), Vector3(3.0, 0.0, -20.0))
	anchors["house"] = holder.transform * hb
	_build_bundle(anchors["house"])
	for l: Array in (cfg.get("set", {}) as Dictionary).get("lamps", []):  # [x, y, z in the base, range, energy, size and strength of its shine from afar]
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.72, 0.4)
		o.position = Vector3(float(l[0]), float(l[1]), float(l[2]))
		o.omni_range = float(l[3])
		o.light_energy = float(l[4])
		o.light_specular = 0.05
		holder.add_child(o)
		_lamps.append(o)
		if l.size() > 6:
			_shine(o.position, float(l[5]), float(l[6]), holder)
	if rehearsal:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	set_after(false)
	if not rehearsal:
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	built = true
	print("[rime-finish] set built%s" % (" (rehearsal)" if rehearsal else ""))


## The base's own drifts and ice blocks stay away: it stands on the set's ground.
func _bare_site() -> void:
	for n: Node in _site.find_children("*", "GeometryInstance3D", true, false):
		var g: GeometryInstance3D = n
		var m: Material = g.material_override
		if m == null and g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			m = (g as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
		if m == null and g is MeshInstance3D and (g as MeshInstance3D).mesh and (g as MeshInstance3D).mesh.get_surface_count() > 0:
			m = (g as MeshInstance3D).get_active_material(0)
		if g.name == "SiteIce" or (m is ShaderMaterial and (m as ShaderMaterial).shader == RimeHubSite.PROP_ICE_SHADER):
			g.visible = false
	for l: Node in _site.find_children("*", "OmniLight3D", true, false):
		(l as OmniLight3D).light_specular = 0.05  # no hot spots on the glasshouse's end wall


## The base before (ruined, dark) or after (restored, lit). Called between two shots.
func set_after(on: bool) -> void:
	after = on
	if _site:
		_site.set_state(1 if on else 0, 1.0 if on else 0.0)
		_site.set_night(1.0)
	if _house_lamp:
		_house_lamp.visible = on
	for o: Node3D in _lamps:
		o.visible = on


# --- Light and sky -------------------------------------------------------------------------------

func _light() -> void:
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = SKY
	var g: Vector3 = _pv("giant_dir", Vector3(-0.62, 0.3, -0.72)).normalized()
	_sky_mat.set_shader_parameter("giant_dir", g)
	_sky_mat.set_shader_parameter("giant_r", _p("giant_r", 0.085))
	_sky_mat.set_shader_parameter("sun_a_dir", Vector3(-0.75, -0.35, 0.2).normalized())
	_sky_mat.set_shader_parameter("sun_b_dir", Vector3(-0.7, -0.4, 0.3).normalized())
	var sky := Sky.new()
	sky.sky_material = _sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	for k: int in 2:  # 0 what the camera sees, 1 the mirror's: no film curve twice over
		var env := Environment.new()
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
		env.fog_enabled = true
		env.fog_sky_affect = 0.0
		if k == 0:
			env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
			env.tonemap_white = 6.0
			env.adjustment_enabled = true
			env.glow_enabled = Settings.quality >= 1
			env.glow_intensity = 0.5
			env.glow_bloom = 0.04
			env.glow_hdr_threshold = 1.0
		env.set_meta("own_look", true)  # the quality preset leaves it alone
		_envs.append(env)
	var we := WorldEnvironment.new()
	we.environment = _envs[0]
	vp.add_child(we)
	_moon = DirectionalLight3D.new()
	_moon.look_at_from_position(Vector3.ZERO, -_pv("moon_dir", Vector3(-0.55, 0.5, 0.35)), Vector3.UP)
	_moon.shadow_enabled = true
	_moon.directional_shadow_max_distance = 130.0
	_moon.shadow_bias = 0.06
	_root.add_child(_moon)
	_fill = DirectionalLight3D.new()  # the aurora's own light from over the far shore
	_fill.look_at_from_position(Vector3.ZERO, -Vector3(0.15, 0.6, -0.7), Vector3.UP)
	_fill.shadow_enabled = false
	_fill.light_specular = 0.0
	_root.add_child(_fill)


static func _c(a: Variant, fallback: Color) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2])) if a is Array and (a as Array).size() >= 3 else fallback


## Between the two looks of finish.json set.look ("dead" and "awake").
func _grade(k: float, aur: float) -> void:
	var look: Dictionary = (cfg.get("set", {}) as Dictionary).get("look", {})
	var a: Dictionary = look.get("dead", {})
	var b: Dictionary = look.get("awake", {})
	var f := func(key: String, fb: float) -> float: return lerpf(float(a.get(key, fb)), float(b.get(key, fb)), k)
	var c := func(key: String) -> Color: return _c(a.get(key), Color.WHITE).lerp(_c(b.get(key), Color.WHITE), k)
	_sky_mat.set_shader_parameter("day", f.call("day", 0.0))
	_sky_mat.set_shader_parameter("haze", f.call("haze", 0.5))
	_sky_mat.set_shader_parameter("horizon_col", _cv(c.call("horizon")))
	_sky_mat.set_shader_parameter("night_horizon", _cv(c.call("horizon")))
	_sky_mat.set_shader_parameter("zenith_col", _cv(c.call("zenith")))
	_sky_mat.set_shader_parameter("night_zenith", _cv(c.call("zenith")))
	_sky_mat.set_shader_parameter("stars_day", f.call("stars", 0.0))
	_sky_mat.set_shader_parameter("giant_fade", f.call("giant_fade", 0.3))
	for i: int in 2:
		var env: Environment = _envs[i]
		env.ambient_light_color = c.call("ambient_col")
		env.ambient_light_energy = f.call("ambient", 1.0)
		env.fog_light_color = c.call("fog_col")
		env.fog_density = f.call("fog", 0.001)
		if i == 0:
			env.tonemap_exposure = f.call("exposure", 1.0)
			env.adjustment_saturation = f.call("saturation", 1.0)
			env.adjustment_contrast = f.call("contrast", 1.0)
	_moon.light_color = c.call("moon_col")
	_moon.light_energy = f.call("moon", 1.0)
	_fill.light_color = Color(0.45, 0.95, 0.8)
	_fill.light_energy = aur * _p("aurora_light", 0.35)


static func _cv(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


# --- The land and the lake -----------------------------------------------------------------------

## Metres from the water's edge (inside the lake: less than 0).
func shore_d(x: float, z: float) -> float:
	var rx: float = _p("lake_rx", 36.0)
	var rz: float = _p("lake_rz", 23.0)
	var a: float = atan2(z / rz, x / rx)
	var wob: float = 1.0 + 0.07 * sin(a * 3.0 + 0.8) + 0.05 * sin(a * 5.0 + 2.0) + 0.02 * sin(a * 11.0)
	var ex: float = cos(a) * rx * wob
	var ez: float = sin(a) * rz * wob
	return Vector2(x, z).length() - Vector2(ex, ez).length()


func ground_y(x: float, z: float) -> float:
	var d: float = shore_d(x, z)
	if d < 0.0:
		return maxf(d * 0.35, -2.0) - 0.02
	var n: float = _nz.get_noise_2d(x * 3.0, z * 3.0)
	var h: float = 0.1 * d if d < 3.0 else 0.3 + 0.5 * smoothstep(3.0, 14.0, d)
	h += n * 0.5 * smoothstep(1.5, 9.0, d)
	var hills: float = maxf(_nz.get_noise_2d(x * 1.1 + 90.0, z * 1.1) + 0.45, 0.0)
	h += hills * 7.0 * smoothstep(26.0, 85.0, d)
	# Far ridges close the picture; lower straight behind the base, so the sky opens there.
	var ang: float = absf(atan2(x, -z))
	var r: float = Vector2(x, z).length()
	var ridge: float = 1.0 - absf(_nz.get_noise_2d(x * 0.32 - 40.0, z * 0.32))
	h += pow(ridge, 2.0) * (0.8 + 0.35 * _nz.get_noise_2d(x * 1.6, z * 1.6)) * lerpf(20.0, 58.0, smoothstep(0.1, 1.0, ang)) * smoothstep(120.0, 330.0, r)
	# The camera's own ground stays low.
	if z > 0.0:
		h = lerpf(h, minf(h, 1.1), (1.0 - smoothstep(14.0, 30.0, absf(x))) * (1.0 - smoothstep(60.0, 90.0, z)))
	# The base's yard.
	var at: Vector3 = _pv("base_at", Vector3(0, 0, -52))
	var bd: float = Vector2(x - at.x, z - at.z).length()
	return lerpf(h, _p("base_y", 1.5) - 0.02, (1.0 - smoothstep(26.0, 40.0, bd)) * smoothstep(0.5, 6.0, d))


## Where the shore lies at `deg` (0 = right, 90 = toward the camera), d metres up the bank.
func shore_point(deg: float, d: float) -> Vector3:
	var dir := Vector2(cos(deg_to_rad(deg)), sin(deg_to_rad(deg)))
	var lo: float = 1.0
	var hi: float = 120.0
	for i: int in 24:
		var mid: float = (lo + hi) * 0.5
		if shore_d(dir.x * mid, dir.y * mid) < d:
			lo = mid
		else:
			hi = mid
	return Vector3(dir.x * lo, ground_y(dir.x * lo, dir.y * lo), dir.y * lo)


## Worker thread: the ground's and the ice's points.
func _sample() -> void:
	_made["ground"] = _sample_ground()
	_made["ice"] = _sample_ice()


func _sample_ground() -> Array:
	const SPOKES := 432
	var ds := PackedFloat32Array([-7.0, -4.0, -2.0, -1.0, -0.4, 0.0, 0.35, 0.8, 1.4, 2.1, 3.0, 4.0, 5.2, 6.6, 8.2, 10.0, 12.0, 14.5, 17.5, 21.0, 25.0, 30.0, 36.0, 43.0, 51.0, 60.0, 71.0, 84.0, 100.0, 118.0, 128.0, 139.0, 151.0, 164.0, 178.0, 193.0, 209.0, 226.0, 244.0, 263.0, 283.0, 304.0, 326.0, 350.0, 376.0, 410.0, 460.0, 540.0])
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j: int in SPOKES:
		var a: float = TAU * j / SPOKES
		var dir := Vector2(cos(a), sin(a))
		var edge: float = -shore_d(dir.x * 0.01, dir.y * 0.01) + 0.01  # on a spoke the shore is a plain distance
		for i: int in ds.size():
			var r: float = maxf(edge + ds[i], 0.5)
			var x: float = dir.x * r
			var z: float = dir.y * r
			var y: float = ground_y(x, z)
			var e: float = clampf(ds[i] * 0.06, 0.25, 6.0)
			v.append(Vector3(x, y, z))
			n.append(Vector3(ground_y(x - e, z) - ground_y(x + e, z), 2.0 * e, ground_y(x, z - e) - ground_y(x, z + e)).normalized())
			uv.append(Vector2(ds[i], 0.0))
	var rows: int = ds.size()
	for j: int in SPOKES:
		var k: int = (j + 1) % SPOKES
		for i: int in rows - 1:
			for q: int in [j * rows + i, j * rows + i + 1, k * rows + i + 1, j * rows + i, k * rows + i + 1, k * rows + i]:
				idx.append(q)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


func _crack_x(z: float) -> float:
	return _p("crack_x", 2.0) + sin(z * 0.21) * 2.2


## The ice sheet: plates cut so they fit edge to edge, small along the long crack and large away
## from it, their edges broken by one noise (the same for both neighbours, so no gap shows).
func _sample_ice() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_p("ice_seed", 23.0))
	var pts: Array[Vector2] = []
	var want: int = int(_p("plates", 150.0))
	var tries: int = 0
	var rx: float = _p("lake_rx", 36.0) + 5.0
	var rz: float = _p("lake_rz", 23.0) + 5.0
	while pts.size() < want and tries < 9000:
		tries += 1
		var p := Vector2(rng.randf_range(-rx, rx), rng.randf_range(-rz, rz))
		if shore_d(p.x, p.y) > 2.5:
			continue
		var from_crack: float = absf(p.x - _crack_x(p.y))
		var gap: float = lerpf(_p("plate_small", 1.7), _p("plate_large", 5.6), smoothstep(1.0, 16.0, from_crack)) * rng.randf_range(0.8, 1.2)
		var ok: bool = true
		for q: Vector2 in pts:
			if q.distance_squared_to(p) < gap * gap:
				ok = false
				break
		if ok:
			pts.append(p)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var col := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var top: float = _p("ice_top", 0.07)
	var deep: float = _p("ice_thick", 0.34)
	for i: int in pts.size():
		var c: Vector2 = pts[i]
		var poly: PackedVector2Array = [c + Vector2(-9, -9), c + Vector2(9, -9), c + Vector2(9, 9), c + Vector2(-9, 9)]
		for j: int in pts.size():
			if j == i or pts[j].distance_squared_to(c) > 400.0:
				continue
			poly = _clip(poly, (c + pts[j]) * 0.5, (pts[j] - c).normalized())
			if poly.size() < 3:
				break
		if poly.size() < 3:
			continue
		# Which way it drifts: off the long crack, then outward; those by the shore stay as a rim of ice.
		var side: float = signf(c.x - _crack_x(c.y))
		var out: float = -shore_d(c.x, c.y)
		var drift := Vector2(side * rng.randf_range(3.0, 7.5), rng.randf_range(-2.6, 2.6)) + c.normalized() * 1.5
		var left: float = 0.0
		if out < _p("rim_ice", 5.0) and rng.randf() < _p("rim_keep", 0.4):
			left = rng.randf_range(0.5, 0.85)
			drift = c.normalized() * rng.randf_range(0.4, 1.4) + Vector2(-c.y, c.x).normalized() * rng.randf_range(-1.6, 1.6)
		elif rng.randf() < _p("floes_keep", 0.07):
			left = rng.randf_range(0.4, 0.62)
		var turn: float = rng.randf_range(-0.55, 0.55)
		var delay: float = clampf(absf(c.x - _crack_x(c.y)) / 34.0 + (22.0 - c.y) / 90.0 + rng.randf_range(-0.08, 0.08), 0.0, 1.0)
		var num: float = rng.randf()
		var ring := PackedVector2Array()
		for k: int in poly.size():
			var a: Vector2 = poly[k]
			var b: Vector2 = poly[(k + 1) % poly.size()]
			# Split so that both neighbours split the same edge at the same places.
			var parts: int = maxi(1, int(round(a.distance_to(b) / 0.9)))
			for s: int in parts:
				var p: Vector2 = a.lerp(b, float(s) / parts)
				ring.append(p + Vector2(_nz.get_noise_2d(p.x * 26.0, p.y * 26.0), _nz.get_noise_2d(p.y * 26.0 + 70.0, p.x * 26.0)) * 0.55)
		for k: int in ring.size():
			var a: Vector2 = ring[k]
			var b: Vector2 = ring[(k + 1) % ring.size()]
			var h: float = absf((b - a).normalized().cross(c - a))
			for e: Array in [[c, 0.0], [a, 1.0], [b, 1.0]]:
				var q: Vector2 = e[0]
				v.append(Vector3(q.x, top, q.y))
				n.append(Vector3.UP)
				col.append(Color(e[1], 0.0, 0.0))
				uv.append(Vector2(h, 0.0))
				uv2.append(q)
			var nn: Vector2 = (b - a).normalized()
			var wall := Vector3(nn.y, 0.0, -nn.x)
			for e: Array in [[a, 0.0], [b, 0.0], [b, 1.0], [a, 0.0], [b, 1.0], [a, 1.0]]:
				var q: Vector2 = e[0]
				v.append(Vector3(q.x, top - deep * float(e[1]), q.y))
				n.append(wall)
				col.append(Color(1.0, 1.0, 0.0))
				uv.append(Vector2(h, e[1]))
				uv2.append(q)
			for m: int in 9:
				c0.append_array([c.x, c.y, drift.x, drift.y])
				c1.append_array([turn, left, delay, num])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_CUSTOM1] = c1
	return arr


## The part of a convex shape on the near side of the line through m, normal d.
static func _clip(poly: PackedVector2Array, m: Vector2, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in poly.size():
		var a: Vector2 = poly[k]
		var b: Vector2 = poly[(k + 1) % poly.size()]
		var da: float = (a - m).dot(d)
		var db: float = (b - m).dot(d)
		if da <= 0.0:
			out.append(a)
		if (da < 0.0 and db > 0.0) or (da > 0.0 and db < 0.0):
			out.append(a.lerp(b, da / (da - db)))
	return out


func _land() -> void:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _made["ground"])
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = GROUND
	_ground_mat.set_shader_parameter("snow_tex", AssetLib.tex("snow_02", "diff"))
	_ground_mat.set_shader_parameter("snow_nrm", AssetLib.tex("snow_02", "nor_gl"))
	_ground_mat.set_shader_parameter("moss_tex", AssetLib.tex("leafy_grass", "diff"))
	_ground_mat.set_shader_parameter("grit_tex", AssetLib.tex("dry_ground_rocks", "diff"))
	var mi := MeshInstance3D.new()
	mi.name = "Land"
	mi.mesh = mesh
	mi.material_override = _ground_mat
	_root.add_child(mi)


func _lake() -> void:
	# The water: a fan to just past the shore, the bank covers its edge.
	const SPOKES := 96
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var steps: Array[float] = [40.0, 9.0, 5.0, 2.5, 1.0, 0.0, -1.5]
	for j: int in SPOKES:
		var a: float = TAU * j / SPOKES
		var dir := Vector2(cos(a), sin(a))
		var edge: float = -shore_d(dir.x * 0.01, dir.y * 0.01) + 0.01
		for s: float in steps:
			var r: float = maxf(edge - s, 0.0) if s < 40.0 else 0.0
			v.append(Vector3(dir.x * r, 0.0, dir.y * r))
			n.append(Vector3.UP)
			uv.append(Vector2(edge - r, 0.0))
	for j: int in SPOKES:
		var k: int = (j + 1) % SPOKES
		for i: int in steps.size() - 1:
			for q: int in [j * steps.size() + i, j * steps.size() + i + 1, k * steps.size() + i + 1, j * steps.size() + i, k * steps.size() + i + 1, k * steps.size() + i]:
				idx.append(q)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER
	_water_mat.set_shader_parameter("mirror_tex", _mirror.get_texture())
	_water_mat.set_shader_parameter("mirror_gain", _p("mirror_gain", 1.0))
	var w := MeshInstance3D.new()
	w.name = "Water"
	w.mesh = mesh
	w.material_override = _water_mat
	w.layers = NO_MIRROR
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(w)
	var ice := ArrayMesh.new()
	var fmt: int = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	ice.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _made["ice"], [], {}, fmt)
	_ice_mat = ShaderMaterial.new()
	_ice_mat.shader = ICE
	_ice_mat.set_shader_parameter("snow_tex", AssetLib.tex("snow_02", "diff"))
	_ice_mat.set_shader_parameter("crack_from", Vector2(_p("crack_x", 2.0), _p("crack_z", 24.0)))
	var mi := MeshInstance3D.new()
	mi.name = "Ice"
	mi.mesh = ice
	mi.material_override = _ice_mat
	mi.layers = NO_MIRROR
	mi.extra_cull_margin = 10.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)
	_made.clear()


# --- Sky lights, steam ---------------------------------------------------------------------------

func _build_aurora() -> void:
	var bands: Array = (cfg.get("set", {}) as Dictionary).get("aurora_bands", [])
	for bi: int in bands.size():
		var b: Dictionary = bands[bi]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SEG := 56
		const ROWS := 5
		for i: int in SEG:
			for j: int in ROWS:
				for c: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var u: float = float(i + int(c[0])) / SEG
					var w: float = float(j + int(c[1])) / ROWS
					var az: float = PI + float(b.get("az", 0.0)) + (u - 0.5) * 2.0 * float(b.get("span", 1.2))
					var rr: float = float(b.get("r", 500.0)) * (1.0 + 0.14 * sin(u * 11.0 + bi * 2.0) + 0.05 * sin(u * 29.0))
					st.set_normal(Vector3(-sin(az), 0, -cos(az)))
					st.set_uv(Vector2(u, w))
					st.add_vertex(Vector3(sin(az) * rr, lerpf(float(b.get("h0", 100.0)), float(b.get("h1", 400.0)), w), cos(az) * rr))
		var m := ShaderMaterial.new()
		m.shader = AURORA
		m.set_shader_parameter("phase", bi * 1.7 + 0.6)
		m.set_shader_parameter("rays", 40.0 + bi * 9.0)
		m.set_meta("k", float(b.get("k", 1.0)))
		m.set_meta("at", float(b.get("at", 0.0)))
		var mi := MeshInstance3D.new()
		mi.name = "Aurora%d" % bi
		mi.mesh = st.commit()
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 60.0
		_root.add_child(mi)
		_aurora.append(m)


## Soft steam over the open water: large thin puffs that rise and are gone, all in one mesh, moved in
## its shader (so any second of the film looks the same however it is reached).
func _build_steam() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left: int = int(_p("steam_low", 30.0) if Settings.quality <= 0 else _p("steam", 56.0))
	while left > 0:
		var p := Vector3(rng.randf_range(-32, 32), 0.3, rng.randf_range(-21, 15))
		if shore_d(p.x, p.z) > -2.0:
			continue
		left -= 1
		var own := Vector2(rng.randf(), rng.randf())
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(c)
			st.set_uv2(own)
			st.add_vertex(p)
	var sh := Shader.new()
	sh.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
uniform float amount = 0.0;
uniform float t_slow = 0.0;
uniform float strength = 0.12;
uniform vec3 tint : source_color = vec3(0.5, 0.62, 0.68);
varying float a;
void vertex() {
	float k = fract(UV2.x + t_slow * mix(0.07, 0.11, UV2.y));
	float size = mix(2.2, 6.5, k) * mix(0.7, 1.3, UV2.y);
	vec3 at = VERTEX + vec3(k * 1.6 * (UV2.x - 0.3), k * mix(1.4, 3.4, UV2.y), 0.0);
	vec3 v = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz;
	a = smoothstep(0.0, 0.3, k) * (1.0 - smoothstep(0.35, 1.0, k)) * smoothstep(3.0, 14.0, -v.z);
	v.xy += (UV - 0.5) * vec2(1.6, 0.85) * size;
	VERTEX = v;
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);
	POSITION = PROJECTION_MATRIX * vec4(v, 1.0);
}
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float soft = clamp(1.0 - r, 0.0, 1.0);
	ALBEDO = tint;
	ALPHA = soft * soft * a * strength * amount;
}"""
	_steam_mat = ShaderMaterial.new()
	_steam_mat.shader = sh
	_steam_mat.set_shader_parameter("strength", _p("steam_alpha", 0.2))
	_steam_mat.set_shader_parameter("tint", _c((cfg.get("set", {}) as Dictionary).get("steam_col"), Color(0.5, 0.62, 0.68)))
	_steam_mat.render_priority = 3
	var mi := MeshInstance3D.new()
	mi.name = "Steam"
	mi.mesh = st.commit()
	mi.material_override = _steam_mat
	mi.layers = NO_MIRROR
	mi.extra_cull_margin = 10.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)


## The soft shine of a lit room seen through its glass from far off: a card with a round glow.
func _shine(at: Vector3, size: float, strength: float, parent: Node3D) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(size * 1.5, size)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true
	m.albedo_texture = _puff()
	m.albedo_color = Color(1.0, 0.66, 0.3) * strength
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA  # never in front of the lens indoors
	m.distance_fade_min_distance = 14.0
	m.distance_fade_max_distance = 26.0
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Shine"
	mi.mesh = q
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_lamps.append(mi)


static func _puff() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


# --- Life ----------------------------------------------------------------------------------------

## Plants of the game's own kit as MultiMeshes that grow with amounts.life. spots: name -> [[Transform3D,
## delay 0..1, petal colour], ...]
func _plant(spots: Dictionary, parent: Node3D, into: Array) -> void:
	for nm: String in spots:
		var mesh: Mesh = FloraKit.mesh(nm)
		if mesh == null:
			continue
		var list: Array = spots[nm]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = list.size()
		for i: int in list.size():
			var c: Color = list[i][2]
			c.a = fposmod(float(i) * 0.37, 0.98)
			mm.set_instance_custom_data(i, c)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), (list[i][0] as Transform3D).origin))
		var mi := MultiMeshInstance3D.new()
		mi.name = "Plant_" + nm
		mi.multimesh = mm
		mi.material_override = _plant_mat
		mi.custom_aabb = AABB(Vector3(-160, -5, -160), Vector3(320, 40, 320))
		if not nm.begins_with("tree"):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		parent.add_child(mi)
		into.append([mm, list, mi])


func _build_life() -> void:
	_plant_mat = FloraKit.material().duplicate() as ShaderMaterial
	_plant_mat.set_shader_parameter("gain", _p("plant_gain", 1.8))  # night: the leaves keep their green
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_p("life_seed", 12.0))
	var spots: Dictionary = {}
	var add := func(nm: String, p: Vector3, s: float, delay: float, tint: Color = Color.WHITE) -> void:
		if not spots.has(nm):
			spots[nm] = []
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s)
		(spots[nm] as Array).append([Transform3D(b, p), clampf(delay, 0.0, 0.8), tint])
	var shot_a: float = _p("shore_deg", 38.0)
	var n: int = int(_p("plants_low", 700.0) if Settings.quality <= 0 else _p("plants", 1300.0))
	for i: int in n:
		# More where the film looks: the near banks, and the bank of the shore shot most of all.
		var a: float = rng.randf() * 360.0 if i % 3 != 0 else shot_a + rng.randfn(0.0, 7.0)
		var d: float = 0.5 + pow(rng.randf(), 1.9) * 11.0
		var p: Vector3 = shore_point(a, d)
		if p.z < 8.0 and d > 4.0:
			continue  # the far banks: only a hem of green, no dark dots up the snow
		if absf(p.x) < 5.0 and p.z > 22.0 and d > 5.0:
			continue  # not in front of the lens of the wide picture
		var delay: float = d / 16.0 + rng.randf() * 0.25
		var pick: float = rng.randf()
		var clump: float = _nz.get_noise_2d(p.x * 7.0, p.z * 7.0)
		if clump < -0.22:
			continue  # bare snow and grit between the clumps
		if pick < 0.5:
			add.call("grass_a" if rng.randf() < 0.5 else "grass_b", p - Vector3(0, 0.03, 0), rng.randf_range(0.25, 0.55), delay)
		elif pick < 0.93 and clump > -0.1:
			var white: bool = clump > 0.12 or rng.randf() < 0.4
			add.call("flower_daisy" if white else "flower_aster", p, rng.randf_range(0.26, 0.46), delay + 0.15, Color(0.97, 0.98, 1.0) if white else Color(0.62, 0.7, 1.0))
	for t: Array in (cfg.get("set", {}) as Dictionary).get("trees", []):  # [mesh, shore degree, metres up the bank, size]
		add.call(str(t[0]), shore_point(float(t[1]), float(t[2])) - Vector3(0, 0.05, 0), float(t[3]), 0.12 + float(t[2]) * 0.02)
	_plant(spots, _root, _plants)
	var at: Vector3 = shore_point(shot_a, 1.2)
	var out := Vector3(at.x, 0.0, at.z).normalized()
	anchors["shore"] = Transform3D(Basis(Vector3.UP.cross(out).normalized(), Vector3.UP, out), at)


static func _grow(set_: Array, k: float) -> void:
	for e: Array in set_:
		var mm: MultiMesh = e[0]
		var list: Array = e[1]
		(e[2] as Node3D).visible = k > 0.001
		if k <= 0.001:
			continue
		for i: int in list.size():
			var g: float = clampf((k - float(list[i][1])) / 0.2, 0.0, 1.0)
			g = 1.0 - (1.0 - g) * (1.0 - g) * (1.0 - g)
			var x: Transform3D = list[i][0]
			x.basis = x.basis.scaled(Vector3(maxf(g * g, 0.001), maxf(g, 0.001), maxf(g * g, 0.001)))
			mm.set_instance_transform(i, x)


func _build_animals() -> void:
	_fox = FaunaRig.make("arctic_fox")
	if _fox:
		_root.add_child(_fox)
		_fox.visible = false
		_fox.lift(_p("fox_lift", 2.0))  # a white fox by night, with the bright lake behind it
		_fox.play("Walk")
	var mesh: Mesh = FaunaModels.mesh("seal")
	if mesh:
		_seal = MultiMesh.new()
		_seal.transform_format = MultiMesh.TRANSFORM_3D
		_seal.use_custom_data = true
		_seal.use_colors = true
		_seal.mesh = mesh
		_seal.instance_count = 1
		_seal.set_instance_color(0, Color.WHITE)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Seal"
		mi.multimesh = _seal
		mi.custom_aabb = AABB(Vector3(-60, -4, -60), Vector3(120, 8, 120))
		if Fauna.is_rigged(mesh):
			var m := ShaderMaterial.new()
			m.shader = preload("res://art/shaders/fauna.gdshader")
			var pal := PackedVector3Array()
			for k: int in 8:
				pal.append(Vector3(0.6, 0.63, 0.67))
			m.set_shader_parameter("coats", pal)
			m.set_shader_parameter("fur_rim", 0.12)
			m.set_shader_parameter("roughness_base", 0.35)
			m.set_shader_parameter("skin_lift", _p("seal_lift", 2.6))
			FaunaModels.dress(m, mesh)
			mi.material_override = m
		mi.layers = NO_MIRROR  # half under water: the mirror's camera would see its belly
		_root.add_child(mi)


## Lumi and Juno at the near shore, looking over the lake.
func _build_lumi() -> void:
	var at: Vector3 = shore_point(_p("pair_deg", 112.0), _p("pair_d", 1.4))
	_lumi = PatchModel.new()
	_lumi.name = "Lumi"
	_root.add_child(_lumi)
	_lumi.transform = Transform3D(Basis.looking_at(Vector3(-at.x * 0.4, 0.0, -40.0), Vector3.UP), at + Vector3(0, 0.3, 0))
	_lumi.set_meta("y0", at.y + 0.3)
	var l := OmniLight3D.new()  # so the two stay readable against the bright water
	l.light_color = Color(1.0, 0.84, 0.64)
	l.omni_range = 5.0
	l.light_energy = _p("pair_light", 0.9)
	l.light_specular = 0.3
	l.position = at + Vector3(1.2, 2.2, 2.4)
	_root.add_child(l)


func _build_juno() -> void:
	var juno := GlimBot.new()
	juno.name = "Juno"
	juno.target = _lumi
	juno.set_meta("display_model", true)
	_root.add_child(juno)
	juno.set_light(2.5, 0.4)
	juno.snap_to_target()


# --- The coat ------------------------------------------------------------------------------------

## The keeper's coat, wrapped round a pot of seedlings on a crate at the end of the glasshouse:
## one piece of cloth in soft folds, a fur collar round the top, the sleeves tied in front.
func _build_bundle(house: Transform3D) -> void:
	var at: Vector3 = v3((cfg.get("set", {}) as Dictionary).get("bundle_at"), Vector3(-3.4, 0.5, 0.0))
	var hold := Node3D.new()
	hold.name = "Bundle"
	hold.transform = house * Transform3D(Basis(Vector3.UP, deg_to_rad(_p("bundle_yaw_deg", 0.0))), at)
	_root.add_child(hold)
	var crate := MeshInstance3D.new()
	crate.mesh = AssetLib.model_mesh("wooden_crate_02")
	if crate.mesh:
		var bb: AABB = crate.mesh.get_aabb()
		var s: float = 0.62 / maxf(bb.size.y, 0.01)
		crate.scale = Vector3.ONE * s
		crate.position = Vector3(-(bb.position.x + bb.size.x * 0.5) * s, -bb.position.y * s, -(bb.position.z + bb.size.z * 0.5) * s)
		hold.add_child(crate)
	_coat_mat = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type spatial;
// Heavy cloth and its fur trim (COLOR.a = 1), under a skin of frost that goes with `warm`.
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
uniform float warm = 0.0;
varying vec3 lp;
float h(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vn(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1, 0, 0)), f.x), mix(h(i + vec3(0, 1, 0)), h(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h(i + vec3(0, 0, 1)), h(i + vec3(1, 0, 1)), f.x), mix(h(i + vec3(0, 1, 1)), h(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
void vertex() { lp = VERTEX; }
void fragment() {
	float grain = vn(lp * 90.0);
	float worn = vn(lp * 9.0);
	vec3 c = COLOR.rgb * (0.82 + 0.2 * worn) * mix(1.0, 0.8 + 0.4 * grain, 0.5);
	c = mix(c, COLOR.rgb * (0.7 + 0.6 * vn(lp * 60.0)), COLOR.a);
	float frost = smoothstep(0.35, 0.75, worn * 0.7 + vn(lp * 34.0) * 0.4 + 0.1 - warm * 0.95);
	ALBEDO = mix(c, vec3(0.75, 0.83, 0.9), frost * 0.8);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}"""
	_coat_mat.shader = sh
	var y0: float = 0.62
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var cloth := Color(0.42, 0.17, 0.06, 0.0)
	var fur := Color(0.8, 0.72, 0.58, 1.0)
	# The body: foot, belly, gathered waist, open top.
	var prof: Array = [[0.0, 0.25], [0.02, 0.285], [0.08, 0.3], [0.16, 0.295], [0.24, 0.27], [0.31, 0.225], [0.36, 0.21], [0.42, 0.225], [0.47, 0.235]]
	_lathe(st, prof, y0, cloth, 0.022, 7.0)
	# The collar: a thick ring of fur, a little higher at the back.
	_tube(st, _ring(0.225, y0 + 0.475, 0.035), 0.058, fur, true)
	# The sleeves: from the shoulders round to the front, crossed and hanging.
	for sx: float in [-1.0, 1.0]:
		var arm: Array[Vector3] = []
		for q: Array in [[0.05, 0.4, -0.24], [0.2, 0.39, -0.14], [0.27, 0.34, 0.04], [0.19, 0.29, 0.22], [0.03, 0.265, 0.305], [-0.075, 0.2, 0.335], [-0.12, 0.1, 0.345], [-0.13, 0.03, 0.36]]:
			arm.append(Vector3(float(q[0]) * sx, y0 + float(q[1]), float(q[2]) + (0.02 if sx > 0.0 else 0.0)))
		_tube(st, arm, 0.05, cloth, false)
		_tube(st, [arm[7] + Vector3(0, 0.035, 0), arm[7] + Vector3(0, -0.01, 0.004)], 0.06, fur, false)
	st.generate_normals()
	st.index()
	var coat := MeshInstance3D.new()
	coat.name = "Coat"
	coat.mesh = st.commit()
	coat.material_override = _coat_mat
	hold.add_child(coat)
	var soil := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.2
	disc.bottom_radius = 0.18
	disc.height = 0.3
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.09, 0.065, 0.045)
	sm.roughness = 1.0
	disc.material = sm
	soil.mesh = disc
	soil.position = Vector3(0, y0 + 0.27, 0)
	hold.add_child(soil)
	# The note, pinned to the sleeve: a small card, its writing too small to read.
	var note := MeshInstance3D.new()
	var card := BoxMesh.new()
	card.size = Vector3(0.13, 0.095, 0.003)
	var nm := StandardMaterial3D.new()
	nm.albedo_color = Color(0.86, 0.82, 0.7)
	nm.roughness = 0.9
	card.material = nm
	note.mesh = card
	note.transform = Transform3D(Basis.from_euler(Vector3(-0.1, 0.45, 0.12)), Vector3(0.165, y0 + 0.17, 0.262))
	hold.add_child(note)
	var ink := StandardMaterial3D.new()
	ink.albedo_color = Color(0.2, 0.22, 0.3)
	for k: int in 4:
		var ln := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3([0.1, 0.092, 0.098, 0.05][k], 0.004, 0.001)
		lb.material = ink
		ln.mesh = lb
		ln.position = Vector3(-0.003 if k < 3 else -0.026, 0.028 - k * 0.018, 0.0022)
		note.add_child(ln)
	var spots: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for e: Array in (cfg.get("set", {}) as Dictionary).get("seedlings", []):  # [mesh, x, z, size, delay]
		if not spots.has(str(e[0])):
			spots[str(e[0])] = []
		(spots[str(e[0])] as Array).append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(e[3])), Vector3(float(e[1]), y0 + 0.415, float(e[2]))), float(e[4]), Color(0.97, 0.98, 1.0)])
	_plant(spots, hold, _seedlings)
	_house_lamp = OmniLight3D.new()
	_house_lamp.light_color = Color(1.0, 0.76, 0.46)
	_house_lamp.omni_range = 7.0
	_house_lamp.omni_attenuation = 1.2
	_house_lamp.light_energy = _p("house_lamp", 1.4)
	_house_lamp.light_specular = 0.05
	_house_lamp.position = Vector3(0.6, 2.0, 1.6)
	hold.add_child(_house_lamp)


static func _ring(r: float, y: float, back: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k: int in 28:
		var a: float = TAU * k / 28.0
		out.append(Vector3(sin(a) * r, y - cos(a) * back + sin(a * 5.0) * 0.006, cos(a) * r))
	return out


## A turned shape with soft upright folds.
static func _lathe(st: SurfaceTool, prof: Array, y0: float, col: Color, fold: float, folds: float) -> void:
	const N := 72
	var rows: Array = []
	for e: Array in prof:
		var y: float = e[0]
		var row: PackedVector3Array = []
		for k: int in N + 1:
			var a: float = TAU * (k % N) / N
			var f: float = sin(a * folds + sin(a * 2.0) * 1.4 + y * 5.0) * 0.6 + sin(a * (folds * 2.0 + 1.0) - y * 9.0) * 0.4
			var r: float = float(e[1]) + f * fold * smoothstep(0.0, 0.1, y)
			row.append(Vector3(sin(a) * r, y0 + y + sin(a * 3.0) * 0.008 * y, cos(a) * r))
		rows.append(row)
	for i: int in rows.size() - 1:
		for k: int in N:
			for q: Array in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				st.set_color(col)
				st.add_vertex(rows[i + int(q[0])][k + int(q[1])])


static func _tube(st: SurfaceTool, pts: Array, r: float, col: Color, closed: bool) -> void:
	const N := 14
	var fine: Array[Vector3] = []
	var n: int = pts.size()
	if n == 2:
		fine = [pts[0], pts[1]]
	else:
		var last: int = n if closed else n - 1
		for i: int in last:
			for s: int in 4:
				var p0: Vector3 = pts[(i - 1 + n) % n] if closed else pts[maxi(i - 1, 0)]
				var p3: Vector3 = pts[(i + 2) % n] if closed else pts[mini(i + 2, n - 1)]
				fine.append((pts[i] as Vector3).cubic_interpolate(pts[(i + 1) % n], p0, p3, s / 4.0))
		fine.append(pts[0] if closed else pts[n - 1])
	var rows: Array = []
	for i: int in fine.size():
		var fwd: Vector3 = (fine[mini(i + 1, fine.size() - 1)] - fine[maxi(i - 1, 0)]).normalized()
		if closed and (i == 0 or i == fine.size() - 1):
			fwd = (fine[1] - fine[fine.size() - 2]).normalized()
		var x: Vector3 = fwd.cross(Vector3.UP if absf(fwd.y) < 0.9 else Vector3.RIGHT).normalized()
		var y: Vector3 = x.cross(fwd).normalized()
		var row: PackedVector3Array = []
		for k: int in N + 1:
			var a: float = TAU * (k % N) / N
			var rr: float = r * (1.0 + 0.1 * sin(i * 1.7 + a * 2.0) + (0.07 * sin(a * 5.0 + i * 2.3) if col.a > 0.5 else 0.0))
			row.append(fine[i] + (x * cos(a) + y * sin(a)) * rr)
		rows.append(row)
	for i: int in rows.size() - 1:
		for k: int in N:
			for q: Array in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				st.set_color(col)
				st.add_vertex(rows[i + int(q[0])][k + int(q[1])])
	if not closed:
		for e: int in [0, rows.size() - 1]:
			var c: Vector3 = fine[e]
			for k: int in N:
				st.set_color(col)
				st.add_vertex(c)
				st.set_color(col)
				st.add_vertex(rows[e][k + (1 if e == 0 else 0)])
				st.set_color(col)
				st.add_vertex(rows[e][k + (0 if e == 0 else 1)])


# --- One frame -----------------------------------------------------------------------------------

func place_camera(pos: Vector3, look: Vector3, fov: float) -> void:
	# Never into a bank.
	pos.y = maxf(pos.y, ground_y(pos.x, pos.z) + 0.25)
	cam.position = pos
	if pos.distance_to(look) > 0.01:
		cam.look_at(_root.to_global(look), Vector3.UP)
	cam.fov = fov
	# The mirror's camera: this one turned over at the water, its picture upside down.
	var b: Basis = cam.global_basis
	var flip := Basis.from_scale(Vector3(1, -1, 1))
	var g: Vector3 = cam.global_position
	_mirror_cam.global_transform = Transform3D(flip * b * flip, Vector3(g.x, 2.0 * LIFT - g.y, g.z))
	_mirror_cam.fov = fov
	var want := Vector2i(maxi(int(vp.size.x * _mirror_share), 64), maxi(int(vp.size.y * _mirror_share), 36))
	if _mirror.size != want:
		_mirror.size = want


func frame(_t: float, dt: float) -> void:
	_slow += dt
	var a: Dictionary = amounts
	_grade(float(a["wake"]), float(a["aurora"]))
	if _ground_mat:
		_ground_mat.set_shader_parameter("wake", float(a["wake"]))
		_ground_mat.set_shader_parameter("green", float(a["life"]) * _p("moss_m", 9.0))
		_ground_mat.set_shader_parameter("wet", smoothstep(0.0, 0.25, float(a["life"])))
	if _ice_mat:
		for k: String in ["clear", "front", "open", "glow"]:
			_ice_mat.set_shader_parameter(k, float(a[k]))
		_ice_mat.set_shader_parameter("t_slow", _slow)
		_water_mat.set_shader_parameter("glow", float(a["glow"]))
		_water_mat.set_shader_parameter("t_slow", _slow)
		_water_mat.set_shader_parameter("calm", smoothstep(0.7, 1.0, float(a["open"])))
	for m: ShaderMaterial in _aurora:
		var at: float = float(m.get_meta("at"))
		m.set_shader_parameter("strength", smoothstep(at, at + 0.5, float(a["aurora"])) * float(m.get_meta("k")) * _p("aurora_strength", 1.0))
		m.set_shader_parameter("t_slow", _slow * _p("aurora_speed", 2.0))
	if _steam_mat:
		_steam_mat.set_shader_parameter("amount", float(a["steam"]))
		_steam_mat.set_shader_parameter("t_slow", _slow)
	if absf(float(a["life"]) - _life_done) > 0.0005:
		_life_done = float(a["life"])
		_grow(_plants, _life_done)
	if absf(float(a["seedlings"]) - _seed_done) > 0.0005:
		_seed_done = float(a["seedlings"])
		_grow(_seedlings, _seed_done)
		if _coat_mat:
			_coat_mat.set_shader_parameter("warm", clampf(_seed_done * 2.0, 0.0, 1.0))
	if _lumi:
		_lumi.position.y = float(_lumi.get_meta("y0")) + sin(_slow * 1.7) * 0.04
	_animals(dt)


## The fox walks along the bank (amounts.fox 0..1 = its way), the seal comes up in the open water
## and looks about (amounts.seal 0..1).
func _animals(dt: float) -> void:
	var fk: float = float(amounts["fox"])
	if _fox:
		_fox.visible = fk > 0.001
		if _fox.visible:
			var a0: float = _p("fox_from_deg", 60.0)
			var a1: float = _p("fox_to_deg", 40.0)
			var d: float = _p("fox_d", 4.2)
			var p: Vector3 = shore_point(lerpf(a0, a1, fk), d)
			var q: Vector3 = shore_point(lerpf(a0, a1, fk + 0.02), d)
			var way: Vector3 = (q - p) * Vector3(1, 0, 1)
			if way.length() > 0.001:  # also once it stands: a jump in time must not lose it
				_fox.transform = Transform3D(Basis.looking_at(way, Vector3.UP).scaled(Vector3.ONE * _p("fox_size", 1.25)), p)
			if fk < 0.995:
				_fox.play("Walk")
			else:
				_fox.play("Idle", 1.0, 0.6)
				_fox.look(_p("fox_look", 0.7), 0.05)
			_fox.advance(dt)
	if _seal:
		var sk: float = float(amounts["seal"])
		# First close to the shore shot's bank, later out in the wide picture.
		var at: Vector3 = _pv("seal_at", Vector3(6, 0, 9)) if float(amounts["seedlings"]) > 0.5 else shore_point(_p("seal_deg", 27.0), _p("seal_d", -4.5)) * Vector3(1, 0, 1)
		var yaw: float = deg_to_rad(_p("seal_yaw_deg", 200.0))
		var up: float = smoothstep(0.0, 1.0, sk)
		var x := Transform3D(Basis.from_euler(Vector3(0.22, yaw, 0)).scaled(Vector3.ONE * _p("seal_size", 1.2)), at + Vector3(0, lerpf(-1.3, _p("seal_y", -0.28), up) + sin(_slow * 1.3) * 0.02, 0))
		_seal.set_instance_transform(0, x)
		_seal.set_instance_custom_data(0, Fauna.pack_custom(_slow, 0.05, sin(_slow * 0.5) * 0.5, 0.05, 0, 0.1))
