class_name AnvilFinish
extends Node3D
## [anvil-finish] Anvil's finish moment: the last furnace goes out and the sky clears. Thirty calm
## seconds at The Pour (AnvilSites "lava_forge", the restored set), five shots, no shake, no flash:
##   1. pour   from down the channel: the last pour leaves the tap and runs toward us;
##   2. cool   over the pool, looking back: the pour cools from orange to dark and the first green
##             and red-leaf come up along the channel;
##   3. sky    up the furnace's chimney: the last smoke drifts off and the rust haze thins to blue;
##   4. ingot  close: the foundry's last metal, a plain ring with a seed stamped in it, cooling in
##             its mould (Lumi and Juno beside it, their own models and idle motion, untouched);
##   5. wide   high and held: The Pour under a clear sky, and one line.
## It is a set of its own (its own site, sky, suns and camera): nothing in the game world is read
## or changed, no save flag, no sound. It is not the game's ending and shows nothing of it.
##
## Interface (for the shared finish-film frame, story/finish/):
##   var scene := AnvilFinish.build(parent, opts)   # adds the set under `parent` (a Node3D in the
##                                                  # tree; in play: inside a SubViewport with its
##                                                  # own World3D, as story/space_stage.gd does)
##   scene.play()            starts from 0 and takes the camera
##   scene.finished          signal: the last frame is up (played through or skipped); the set
##                           holds that picture until the caller fades out and frees it
##   scene.skip()            jumps to the last frame and emits `finished` (once)
##   scene.duration_s        30.0
##   scene.seek(seconds)     sets the whole picture for that second (stills, tests); smoke and
##                           haze are particles and only exact in a run played from 0
##   scene.cue(id, at_s)     signal at each sound cue (CUES): the sound thread hooks these
##   scene.line(text)        signal when the closing line is due (already through tr())
##   scene.camera            the film's Camera3D
##   AnvilFinish.LINE / LINE_AT / SHOTS / CUES / shot_at(t)   the table, for the frame and tests
## opts (all optional):
##   "stage"   true   build the sky, suns and environment too. false = only the site, its effects
##                    and the camera, in the caller's own environment (then the sky does not clear)
##   "caption" true   draw the closing line itself (a CanvasLayer in this viewport); false when the
##                    frame draws it from the `line` signal
##   "cast"    true   Lumi and Juno stand by the ingot
##   "hour"    0.4    the set's time of day (0.5 = noon)
## Skipping, pausing, letterbox, fade and music belong to the frame. Preview and stills:
## finish_preview.tscn (finish_preview.gd).

signal finished
signal cue(id: String, at_s: float)
signal line(text: String)

const DURATION: float = 30.0
const SITE: String = "lava_forge"

# l10n:begin
const LINE: String = "The last furnace is out. Anvil can breathe again."
# l10n:end
const LINE_AT: float = 26.0
const LINE_FADE_S: float = 1.2

## The shots: [id, start second, camera from, camera to, look from, look to, fov from, fov to],
## in the site's own metres (furnace at -6, -18; the channel runs to the pool at 18, 30).
const SHOTS: Array[Array] = [
	["pour", 0.0, Vector3(3.6, 1.6, 4.6), Vector3(4.6, 2.0, 6.0), Vector3(-4.5, 2.6, -9.0), Vector3(-4.0, 2.4, -8.0), 56.0, 54.0],
	["cool", 8.0, Vector3(25.0, 7.5, 41.0), Vector3(23.0, 8.5, 42.5), Vector3(11.0, 0.5, 12.0), Vector3(10.0, 0.5, 10.0), 50.0, 50.0],
	["sky", 14.5, Vector3(-1.0, 1.8, -38.0), Vector3(-2.0, 1.8, -39.0), Vector3(-7.5, 31.0, -18.0), Vector3(-8.5, 37.0, -18.0), 58.0, 58.0],
	["ingot", 20.5, Vector3(11.7, 1.2, 25.0), Vector3(11.4, 1.3, 24.6), Vector3(8.95, 0.6, 20.8), Vector3(8.95, 0.62, 20.8), 38.0, 36.0],
	["wide", 25.0, Vector3(33.0, 15.0, 55.0), Vector3(34.4, 16.6, 57.4), Vector3(1.0, 7.0, -4.0), Vector3(1.0, 8.0, -4.0), 50.0, 50.0],
]
## The last shot's drift comes to rest this many seconds after it starts, then holds.
const WIDE_SETTLE_S: float = 3.4

## Sound cue points, for the sound thread: [second, id, what is on screen]. Emitted through `cue`.
const CUES: Array[Array] = [
	[0.0, "furnace_bed", "the furnace's low roar and the channel's hiss, already running"],
	[0.8, "pour_start", "the tap opens: the last pour starts down the channel"],
	[6.0, "tap_close", "the tap hole dims; the roar starts to fall away"],
	[8.4, "pour_pool", "the pour reaches the pool: a soft quench"],
	[10.0, "cooling", "the channel cools: slow ticks of cooling metal, the roar gone by 12 s"],
	[11.0, "first_green", "the first shoots come up along the channel: a light, small rustle"],
	[14.5, "last_smoke", "the chimney's last smoke drifts off (gone by 20 s): wind, open air"],
	[17.0, "sky_clears", "the haze thins to blue: the air opens up, first birds if Anvil has any"],
	[20.5, "ingot", "close on the ring ingot cooling in its mould: one soft metal ring-out"],
	[25.0, "wide", "the held wide shot: the planet's own theme, quiet"],
	[26.0, "line", "the closing line comes up"],
]

## Where things stand, in site metres.
const FURNACE := Vector3(-6.0, 0.0, -18.0)
const CHIMNEY_TOP := Vector3(-6.0, 37.0, -18.0)
const MOULD_AT := Vector3(9.3, 0.0, 20.9)
const LUMI_AT := Vector3(7.75, 0.0, 20.2)
## The site's ground cover before the film greens it (the built set's own value comes back by the end).
const BARE_COVER: float = 0.22
## How the sky stands at the start (AnvilEnv.sky_grade's restore, 1 = the pale blue of planets.json).
const SKY_FROM: float = 0.0
const GREEN_REACH_M: float = 78.0
## Nothing grows this close to the channel's middle (the melt and its slag banks).
const CHANNEL_CLEAR_M: float = 2.4

var duration_s: float = DURATION
var playing: bool = false
var done: bool = false
var t: float = 0.0
var camera: Camera3D

# Named as the slice's (and site_preview.gd's) so AnvilEnv's sky code finds them.
var _env: Environment
var _sun: DirectionalLight3D
var sky_director: SkyDirector

var _opts: Dictionary = {}
var _kit: AnvilEnv
var _site: Node3D
var _site_root: Node3D
var _pour: ShaderMaterial
var _pour_len: float = 60.0
var _pool: ShaderMaterial
var _tap: StandardMaterial3D
var _tap_light: OmniLight3D
var _cover_to: float = 0.88
var _grass: Array[ShaderMaterial] = []
var _plants: Array[Dictionary] = []  # {mm, xf: Array[Transform3D], d: PackedFloat32Array, last: float}
var _line_pts: PackedVector2Array = PackedVector2Array()
var _smoke: CPUParticles3D
var _smoke_mat: StandardMaterial3D
var _haze: CPUParticles3D
var _haze_mat: StandardMaterial3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _stamp_mat: StandardMaterial3D
var _lumi: PatchModel
var _juno: GlimBot
var _layer: CanvasLayer
var _label: Label
var _cue_i: int = 0
var _line_sent: bool = false


## Builds the set under `parent` and returns it (see the interface above).
static func build(parent: Node3D, opts: Dictionary = {}) -> AnvilFinish:
	var s := AnvilFinish.new()
	s.name = "AnvilFinish"
	s._opts = opts
	parent.add_child(s)
	return s


## Which shot is on at second `at` (index into SHOTS).
static func shot_at(at: float) -> int:
	var i: int = 0
	for k: int in SHOTS.size():
		if at >= float(SHOTS[k][1]):
			i = k
	return i


static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


func play() -> void:
	t = 0.0
	done = false
	_cue_i = 0
	_line_sent = false
	playing = true
	if camera and bool(_opts.get("camera", true)):
		camera.current = true
	if _smoke:
		_smoke.restart()
	if _haze:
		_haze.restart()
	seek(0.0)


func skip() -> void:
	if done:
		return
	_end()


## The whole picture for second `at`. Does not start or stop anything.
func seek(at: float) -> void:
	t = clampf(at, 0.0, DURATION)
	if is_inside_tree() and _site != null:
		_apply()


func _end() -> void:
	playing = false
	done = true
	seek(DURATION)
	if not _line_sent:
		_line_sent = true
		line.emit(tr(LINE))
	finished.emit()


func _ready() -> void:
	process_priority = 10  # after the set's own SkyDirector and the cast
	_site_root = Node3D.new()
	_site_root.name = "Site"
	add_child(_site_root)
	_site = AnvilSites.build(_site_root, SITE, 5, 1.0)
	_kit = _site_root.get_node("AnvilKit") as AnvilEnv
	if bool(_opts.get("stage", true)):
		_build_stage()
	_hook_site()
	_build_air()
	_build_ingot()
	if bool(_opts.get("cast", true)):
		_build_cast()
	camera = Camera3D.new()
	camera.name = "FinishCamera"
	camera.far = 2600.0
	camera.near = 0.1
	add_child(camera)
	if bool(_opts.get("caption", true)):
		_build_caption()
	_apply()


func _process(delta: float) -> void:
	if not playing:
		return
	t = minf(t + delta, DURATION)
	while _cue_i < CUES.size() and t >= float(CUES[_cue_i][0]):
		cue.emit(str(CUES[_cue_i][1]), float(CUES[_cue_i][0]))
		_cue_i += 1
	if t >= LINE_AT and not _line_sent:
		_line_sent = true
		line.emit(tr(LINE))
	if t >= DURATION:
		_end()
	else:
		_apply()


# --- The set ----------------------------------------------------------------------------------

## The sky, the suns and the air of the set: as the site preview builds them (site_preview.gd),
## with the day clock held still.
func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := PhysicalSkyMaterial.new()
	sm.rayleigh_coefficient = 2.4
	sm.mie_eccentricity = 0.82
	sm.turbidity = 6.0
	sm.sun_disk_scale = 1.2
	sky.sky_material = sm
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.3
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.015
	env.glow_hdr_threshold = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.6
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0025
	env.fog_sky_affect = 0.4
	env.volumetric_fog_density = 0.004
	env.adjustment_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 160.0
	_sun.light_angular_distance = 0.6
	add_child(_sun)
	Settings.apply_render_quality(env, get_viewport())  # Low and software GL: no glow, SSAO or volumetric fog
	Settings.apply_sun_quality(_sun)
	sky_director = SkyDirector.new()
	add_child(sky_director)
	sky_director.setup(env, _sun)
	sky_director.time_of_day = float(_opts.get("hour", 0.4))
	sky_director.frozen = true
	sky_director.set_process(false)  # the film sets the sky itself, once a frame (_air)
	_kit.world = self
	_kit._sky()
	var back := MeshInstance3D.new()
	back.name = "Backdrop"
	var pm := PlaneMesh.new()
	pm.size = Vector2(1800, 1800)
	back.mesh = pm
	back.position.y = -0.22
	back.material_override = _kit.terrain_mat
	add_child(back)


## The parts of the built site the film moves: the channel, the pool, the tap, the ground cover
## and the plants.
func _hook_site() -> void:
	var ch: MeshInstance3D = _site.get_node_or_null("LavaChannel") as MeshInstance3D
	_pour = ShaderMaterial.new()
	_pour.shader = preload("res://planet/planets/anvil/finish_pour.gdshader")
	if ch and ch.mesh:
		var arr: Array = ch.mesh.surface_get_arrays(0)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		for uv: Vector2 in uvs:
			_pour_len = maxf(_pour_len, uv.x)
		var pairs: int = int(vs.size() / 2.0)
		for k: int in pairs:
			var c: Vector3 = (vs[k * 2] + vs[k * 2 + 1]) * 0.5
			_line_pts.append(Vector2(c.x, c.z))
		ch.material_override = _pour
	while _line_pts.size() < 5:
		_line_pts.append(Vector2(FURNACE.x, FURNACE.z) + Vector2(5.0, 10.0) * _line_pts.size())
	var pool: MeshInstance3D = _site.get_node_or_null("LavaPool") as MeshInstance3D
	_pool = AnvilSites.lava_material(0.1)
	if pool:
		pool.material_override = _pool
	var tap: MeshInstance3D = _site.get_node_or_null("TapHole") as MeshInstance3D
	if tap and tap.material_override is StandardMaterial3D:
		_tap = (tap.material_override as StandardMaterial3D).duplicate()
		tap.material_override = _tap
	_tap_light = OmniLight3D.new()
	_tap_light.name = "TapGlow"
	_tap_light.position = FURNACE + Vector3(0.0, 2.6, 9.4)
	_tap_light.light_color = AnvilEnv.EMBER
	_tap_light.omni_range = 15.0
	_tap_light.shadow_enabled = false
	_site.add_child(_tap_light)
	_cover_to = float(_kit.terrain_mat.get_shader_parameter("restore"))
	for n: Node in _site.get_children():
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or not String(mmi.name).begins_with("Plants_"):
			continue
		if mmi.material_override is ShaderMaterial:  # the meadow and its flowers: grown in the shader
			var gm := ShaderMaterial.new()
			gm.shader = preload("res://planet/planets/anvil/finish_grass.gdshader")
			for k: int in 5:  # the channel as four straight runs
				gm.set_shader_parameter("line_%s" % "abcde"[k], _line_pts[int(round((_line_pts.size() - 1) * k / 4.0))])
			if pool:
				gm.set_shader_parameter("keep_clear_c", Vector3(pool.position.x, pool.position.z, 8.6))
			gm.set_shader_parameter("keep_clear", Vector3(MOULD_AT.x, MOULD_AT.z, 1.5))
			gm.set_shader_parameter("keep_clear_b", Vector3(LUMI_AT.x, LUMI_AT.z, 1.3))
			mmi.material_override = gm
			_grass.append(gm)
			continue
		# The planet's own plant models (red-leaf, lichen): each grows by its own transform.
		var mm: MultiMesh = mmi.multimesh
		var xf: Array[Transform3D] = []
		var d := PackedFloat32Array()
		for i: int in mm.instance_count:
			var x: Transform3D = mm.get_instance_transform(i)
			var p := Vector2(x.origin.x, x.origin.z)
			xf.append(x)
			var dist: float = _line_dist(p) + float(i % 7) * 0.7
			var in_pool: bool = pool != null and p.distance_to(Vector2(pool.position.x, pool.position.z)) < 8.8
			if in_pool or _line_dist(p) < CHANNEL_CLEAR_M or p.distance_to(Vector2(MOULD_AT.x, MOULD_AT.z)) < 1.8 or p.distance_to(Vector2(LUMI_AT.x, LUMI_AT.z)) < 1.5:
				dist = 1.0e6  # nothing grows in the channel or the pool, through the mould or under Lumi
			d.append(dist)
		_plants.append({"mm": mm, "xf": xf, "d": d, "last": -1.0})


func _line_dist(p: Vector2) -> float:
	var best: float = 1.0e6
	for k: int in _line_pts.size() - 1:
		var a: Vector2 = _line_pts[k]
		var ab: Vector2 = _line_pts[k + 1] - a
		var u: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * u))
	return best


## The chimney's smoke and the rust haze drifting through the site (both thin out and stop).
func _build_air() -> void:
	var low: bool = Settings.quality <= 0 or RenderingServer.get_current_rendering_method() != "forward_plus"
	_smoke = CPUParticles3D.new()
	_smoke.name = "LastSmoke"
	_smoke.amount = 20 if low else 34
	_smoke.lifetime = 8.0
	_smoke.preprocess = 8.0
	_smoke.local_coords = false
	_smoke.fixed_fps = 0
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_smoke_mat = _kit._puff_mat(Color(0.17, 0.14, 0.13, 1.0))
	_smoke_mat.billboard_keep_scale = true  # or every puff is drawn one metre across
	q.material = _smoke_mat
	_smoke.mesh = q
	_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_smoke.emission_sphere_radius = 0.7
	_smoke.direction = Vector3(0.45, 1.0, 0.3)
	_smoke.spread = 9.0
	_smoke.initial_velocity_min = 1.3
	_smoke.initial_velocity_max = 1.9
	_smoke.gravity = Vector3(0.3, 0.03, 0.2)  # the site's wind (AnvilEnv's haze drifts the same way)
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.25))
	sc.add_point(Vector2(1, 1.0))
	_smoke.scale_amount_curve = sc
	_smoke.scale_amount_min = 5.0
	_smoke.scale_amount_max = 7.5
	_smoke.color_ramp = _kit._fade_ramp(0.6)
	_smoke.position = CHIMNEY_TOP
	_site.add_child(_smoke)
	var dust: Color = AnvilEnv.col((_kit.entry.get("palette", {}) as Dictionary).get("dust"), Color(0.78, 0.4, 0.24))
	_haze = CPUParticles3D.new()
	_haze.name = "RustHaze"
	_haze.amount = 8 if low else 14
	_haze.lifetime = 16.0
	_haze.preprocess = 16.0
	_haze.local_coords = false
	var hq := QuadMesh.new()
	hq.size = Vector2(1, 1)
	_haze_mat = _kit._puff_mat(Color(dust.r * 1.15, dust.g * 1.1, dust.b * 1.05, 1.0))
	_haze_mat.billboard_keep_scale = true
	hq.material = _haze_mat
	_haze.mesh = hq
	_haze.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_haze.emission_box_extents = Vector3(60, 3, 60)
	_haze.direction = Vector3(0.83, 0.05, 0.56)
	_haze.spread = 15.0
	_haze.initial_velocity_min = 1.5
	_haze.initial_velocity_max = 3.0
	_haze.gravity = Vector3.ZERO
	_haze.scale_amount_min = 14.0
	_haze.scale_amount_max = 26.0
	_haze.color_ramp = _kit._fade_ramp(0.035)
	_haze.position = Vector3(0, 3.0, 0)
	_site.add_child(_haze)


## The last ingot (data/homeward.json relic "anvil_ingot"): a plain ring with a seed stamped in
## it, in a foundry mould beside the channel.
func _build_ingot() -> void:
	var root := Node3D.new()
	root.name = "LastIngot"
	root.position = MOULD_AT
	root.rotation.y = 0.5
	_site.add_child(root)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.18, 0.17)
	iron.metallic = 0.25
	iron.roughness = 0.82
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.27, 0.215, 0.18)
	sand.roughness = 1.0
	var flask := MeshInstance3D.new()
	flask.name = "Flask"
	flask.mesh = _frame_mesh(0.86, 0.72, 0.3)
	flask.material_override = iron
	root.add_child(flask)
	var bed := MeshInstance3D.new()
	bed.name = "SandBed"
	var bm := BoxMesh.new()
	bm.size = Vector3(1.46, 0.22, 1.46)
	bed.mesh = bm
	bed.position.y = 0.11
	bed.material_override = sand
	root.add_child(bed)
	for sx: float in [-1.0, 1.0]:  # the flask's lifting lugs
		var lug := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.05
		cm.height = 0.3
		cm.radial_segments = 10
		lug.mesh = cm
		lug.rotation.z = PI * 0.5
		lug.position = Vector3(sx * 0.98, 0.17, 0)
		lug.material_override = iron
		lug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lug)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(0.82, 0.63, 0.44)  # data/museum.json's colour for the relic
	_ring_mat.metallic = 0.9
	_ring_mat.roughness = 0.38
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(1.0, 0.42, 0.1)
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	_ring.mesh = _ring_mesh(0.27, 0.5, 0.13, 0.022, 56)
	_ring.material_override = _ring_mat
	_ring.position.y = 0.2
	root.add_child(_ring)
	_stamp_mat = StandardMaterial3D.new()
	_stamp_mat.albedo_color = Color(0.13, 0.095, 0.07)  # a struck hollow reads dark
	_stamp_mat.metallic = 0.0
	_stamp_mat.roughness = 0.9
	_stamp_mat.emission_enabled = true
	_stamp_mat.emission = Color(1.0, 0.3, 0.06)
	_stamp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var stamp := MeshInstance3D.new()
	stamp.name = "SeedStamp"
	stamp.mesh = _seed_mesh(0.25, 0.12)
	stamp.material_override = _stamp_mat
	stamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# On the ring's flat top, on the side the close shot sees.
	stamp.position = Vector3(0.0, 0.134, 0.385)
	_ring.add_child(stamp)


## A square open frame (the mould's flask): outer half-width, inner half-width, height.
static func _frame_mesh(outer: float, inner: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = outer - inner
	for k: int in 4:
		var basis := Basis(Vector3.UP, PI * 0.5 * k)
		var bm := BoxMesh.new()
		bm.size = Vector3(outer * 2.0 - w, h, w)
		st.append_from(bm, 0, Transform3D(basis, basis * Vector3(-w * 0.5, h * 0.5, inner + w * 0.5)))
	return st.commit()


## A flat-topped band: inner and outer radius, height, bevel, sides. Base at y 0.
static func _ring_mesh(r_in: float, r_out: float, h: float, bev: float, sides: int) -> ArrayMesh:
	var prof: Array[Vector2] = [Vector2(r_in, 0.0), Vector2(r_in, h - bev), Vector2(r_in + bev, h), Vector2(r_out - bev, h), Vector2(r_out, h - bev), Vector2(r_out, 0.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: int in sides:
		var a0: float = TAU * s / sides
		var a1: float = TAU * (s + 1) / sides
		for k: int in prof.size() - 1:
			var p0: Vector2 = prof[k]
			var p1: Vector2 = prof[k + 1]
			var v00 := Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x)
			var v01 := Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x)
			var v10 := Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)
			var v11 := Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)
			# Face normal from the profile (pointing out of the band), smooth round the ring.
			var e: Vector2 = (p1 - p0).normalized()
			var n2 := Vector2(-e.y, e.x)
			var n0 := Vector3(cos(a0) * n2.x, n2.y, sin(a0) * n2.x)
			var n1 := Vector3(cos(a1) * n2.x, n2.y, sin(a1) * n2.x)
			_tri(st, v00, v10, v11, n0, n0, n1)
			_tri(st, v00, v11, v01, n0, n1, n1)
	return st.commit()


## One triangle, wound so that it faces along its normals (Godot's front faces are clockwise).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var flip: bool = (c - a).cross(b - a).dot(na + nb + nc) < 0.0
	var vs: Array = [[a, na], [c, nc], [b, nb]] if flip else [[a, na], [b, nb], [c, nc]]
	for vn: Array in vs:
		st.set_normal(vn[1])
		st.add_vertex(vn[0])


## A seed (pointed oval with a centre crease), flat, lying in XZ with its point toward +X.
static func _seed_mesh(length: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 14
	for side: float in [-1.0, 1.0]:
		for k: int in n:
			var u0: float = float(k) / n
			var u1: float = float(k + 1) / n
			var pts: Array[Vector3] = []
			for u: float in [u0, u1]:
				# Round at the back, drawn to a point at the front.
				var wv: float = sin(PI * pow(u, 0.72)) * width * 0.5
				pts.append(Vector3((u - 0.5) * length, 0.0, wv * side))
			var c0 := Vector3((u0 - 0.5) * length, -0.002, side * 0.004)
			var c1 := Vector3((u1 - 0.5) * length, -0.002, side * 0.004)
			var nrm := Vector3(0, 1, side * 0.25).normalized()
			_tri(st, c0, pts[0], pts[1], nrm, nrm, nrm)
			_tri(st, c0, pts[1], c1, nrm, nrm, nrm)
	return st.commit()


## Lumi and Juno by the ingot: the game's own models with their own idle motion, in the looks the
## player gave them. Nothing of theirs is set here but where they stand.
func _build_cast() -> void:
	_lumi = PatchModel.new()
	_lumi.name = "Lumi"
	_site.add_child(_lumi)
	_lumi.position = LUMI_AT
	var to: Vector3 = MOULD_AT - LUMI_AT
	_lumi.rotation.y = atan2(-to.x, -to.z)  # he faces his own -Z
	_juno = GlimBot.new()
	_juno.name = "Juno"
	_juno.target = _lumi
	_juno.sky = sky_director
	_site.add_child(_juno)
	_juno.snap_to_target()


func _build_caption() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "FinishCaption"
	_layer.layer = 3
	add_child(_layer)
	_label = Label.new()
	_label.text = tr(LINE)
	_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # already translated
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_label.offset_left = 80.0
	_label.offset_right = -80.0
	_label.offset_top = -170.0
	_label.offset_bottom = -78.0
	_label.add_theme_font_size_override("font_size", Subtitles.font_sizes()[0] + 6)
	_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.9))
	Subtitles.style_text(_label, 0)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.modulate.a = 0.0
	_layer.add_child(_label)


# --- The picture at second t ------------------------------------------------------------------

func _apply() -> void:
	# The pour: its head runs the channel, the cooling follows from the tap end.
	var head: float = lerpf(-3.0, _pour_len + 6.0, _ss(0.8, 8.4, t) * 0.35 + clampf((t - 0.8) / 7.6, 0.0, 1.0) * 0.65)
	var tail: float = lerpf(-20.0, _pour_len + 22.0, _ss(6.5, 17.5, t))
	_pour.set_shader_parameter("head", head)
	_pour.set_shader_parameter("tail", tail)
	_pour.set_shader_parameter("seam", lerpf(1.0, 0.35, _ss(12.0, 24.0, t)))
	_pour.set_shader_parameter("clock", t)
	_pool.set_shader_parameter("heat", lerpf(0.1, 0.82, _ss(7.8, 10.4, t)) * lerpf(1.0, 0.07, _ss(11.5, 21.5, t)))
	var fire: float = 1.0 - _ss(5.6, 10.5, t)  # the furnace itself
	if _tap:
		_tap.emission_energy_multiplier = 0.06 + 0.95 * fire
		_tap.albedo_color = Color(0.2, 0.05, 0.02).lerp(Color(0.05, 0.04, 0.04), 1.0 - fire)
	_tap_light.light_energy = 2.6 * fire
	_tap_light.visible = fire > 0.01
	# Green: the ground's own cover, the meadow, then the red-leaf and lichen, out from the channel.
	var green: float = _ss(9.0, 24.0, t)
	_kit.terrain_mat.set_shader_parameter("restore", lerpf(BARE_COVER, _cover_to, _ss(8.0, 24.5, t)))
	var reach: float = GREEN_REACH_M * green
	var inv: Transform3D = _site.global_transform.affine_inverse() if _site.is_inside_tree() else Transform3D.IDENTITY
	for gm: ShaderMaterial in _grass:
		gm.set_shader_parameter("reach", reach)
		gm.set_shader_parameter("clock", t)
		gm.set_shader_parameter("to_site", inv)
	for pl: Dictionary in _plants:
		if absf(float(pl["last"]) - reach) < 0.04:
			continue
		pl["last"] = reach
		var mm: MultiMesh = pl["mm"]
		var xf: Array[Transform3D] = pl["xf"]
		var d: PackedFloat32Array = pl["d"]
		for i: int in xf.size():
			var k: float = maxf(_ss(d[i], d[i] + 9.0, reach), 0.001)
			mm.set_instance_transform(i, Transform3D(xf[i].basis * k, xf[i].origin))
	# The air: smoke stops with the fire, the haze thins, the sky clears.
	var smoke: float = 1.0 - _ss(15.5, 20.5, t)
	_smoke.emitting = playing and t < 16.0
	_smoke.visible = t < 20.5
	_smoke_mat.albedo_color.a = smoke
	var clear: float = _ss(9.5, 22.5, t)
	_haze.emitting = playing and t < 13.0
	_haze.visible = t < 21.0
	_haze_mat.albedo_color.a = 1.0 - _ss(9.0, 19.5, t)
	_air(lerpf(SKY_FROM, 1.0, clear))
	# The ingot: poured with the pool, red at first, a warm bronze by the time the camera leaves it.
	var cast: float = _ss(8.6, 10.2, t)
	_ring.visible = cast > 0.0
	_ring.scale = Vector3(1.0, maxf(cast, 0.02), 1.0)
	var glow: float = 1.0 - _ss(12.0, 24.2, t)
	_ring_mat.emission_energy_multiplier = 2.4 * glow * glow
	_stamp_mat.emission_energy_multiplier = 0.9 * glow * glow
	_camera()
	if _label:
		_label.modulate.a = _ss(LINE_AT, LINE_AT + LINE_FADE_S, t)


## The sky, fog and light for sky restore r (0 dust .. 1 the planet's restored blue).
func _air(r: float) -> void:
	if sky_director == null:
		return
	var g: Dictionary = _kit.sky_grade(r)
	# The film's own air before it clears: the rust haze hangs thicker and reaches up into the sky.
	var thick: float = 1.0 - _ss(0.0, 0.8, r)
	g["fog_sky"] = lerpf(float(g.get("fog_sky", 0.2)), 0.8, thick)
	g["fog_mult"] = lerpf(float(g.get("fog_mult", 0.5)), 2.4, thick)
	sky_director.grade = g
	sky_director.grade_amt = 1.0
	sky_director.clear_bonus = 0.85 * r
	sky_director.haze = lerpf(1.0, 0.15, r)
	sky_director._apply()
	_kit._update_suns()
	var daylight: float = smoothstep(-0.05, 0.2, _sun.global_basis.z.y)
	_env.ambient_light_sky_contribution = lerpf(1.0, 0.72, daylight)
	_env.ambient_light_color = Color(0.63, 0.54, 0.48).lerp(Color(0.52, 0.59, 0.68), r)
	var sk: Dictionary = _kit.entry.get("sky", {})
	var rs: Dictionary = _kit.entry.get("restored", {})
	(_env.sky.sky_material as PhysicalSkyMaterial).rayleigh_coefficient = lerpf(float(sk.get("rayleigh_coef", 1.4)), float(rs.get("rayleigh_coef", 2.6)), smoothstep(0.1, 0.95, r))


func _camera() -> void:
	var i: int = shot_at(t)
	var s: Array = SHOTS[i]
	var start: float = float(s[1])
	var end: float = float(SHOTS[i + 1][1]) if i + 1 < SHOTS.size() else DURATION
	var k: float = clampf((t - start) / maxf(end - start, 0.01), 0.0, 1.0)
	if i == SHOTS.size() - 1:  # the last shot eases to rest and holds
		var u: float = clampf((t - start) / WIDE_SETTLE_S, 0.0, 1.0)
		k = 1.0 - (1.0 - u) * (1.0 - u)
	var pos: Vector3 = (s[2] as Vector3).lerp(s[3], k)
	var look: Vector3 = (s[4] as Vector3).lerp(s[5], k)
	var xf := Transform3D(Basis.IDENTITY, pos).looking_at(look, Vector3.UP)
	camera.transform = _site_root.transform * _site.transform * xf
	camera.fov = lerpf(float(s[6]), float(s[7]), k)


## The game's hook (planet/planets/anvil/hooks.gd, core/planet_hooks.gd "finish"). Not wired yet.
static func hook(_world: Node, _ctx: Dictionary) -> Node:
	return null
