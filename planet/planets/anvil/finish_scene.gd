class_name AnvilFinish
extends Node3D
## [anvil-finish] Anvil's finish: the last furnace in the system goes out. Forty-five calm seconds at
## The Pour (AnvilSites "lava_forge", the restored set), eight shots, no shake, no flash:
##   1. before  high over the works: black smoke from every stack to the horizon under a shut lid of
##              smoke, red light, embers, soot, dry ground;
##   2. pour    from down the channel: the last pour leaves the furnace;
##   3. cool    over the pool, looking back: it crusts over and goes dark;
##   4. stacks  over the furnace, down the rows of stacks: they go quiet one after another to the horizon;
##   5. sky     low under the chimney: the lid tears open and the sun and a real sky stand behind it;
##   6. ingot   close: the foundry's last metal, a ring with a seed struck into it, in its mould;
##   7. garden  clean water comes down the old channel past the counting robot's numbered pots
##              (data/homeward.json anvil_half: "Unauthorised gardens. 214 counts."); the last pot in
##              the row has no number: he stopped counting. He himself is never seen;
##   8. wide    the first shot's camera again: green on the slag, creeper on the stacks, turbines
##              turning, and Anvil's first starry evening with the other four worlds in it, as
##              green as this save has them. One line.
## It is a set of its own (its own site, sky, suns and camera, on a globe of Anvil's size so the
## game's round-planet sky can light it): nothing in the game world is read or changed but how far
## the other planets have come (Homeward.stored_pct), no save flag, no sound. In play it is shown by
## finish_show.gd (AnvilFinish.hook, at the end of this file).
## Its parts: finish_air.gd (stacks, smoke, lid, embers), finish_garden.gd (plants, creeper, pots,
## turbines), finish_sky.gd (the four worlds, cranes); what stands where and when it moves: finish.json.
##
## Interface (for the frame that shows it, finish_show.gd):
##   var scene := AnvilFinish.build(parent, opts)   # adds the set under `parent` (a Node3D in the
##                                                  # tree; in play: inside a SubViewport with its
##                                                  # own World3D, as story/space_stage.gd does)
##   scene.raise() / scene.stands   with opts "in_pieces": builds the set a piece a frame; build()
##                           without it does all of it at once (preview, tests)
##   scene.play()            starts from 0 and takes the camera
##   scene.finished          signal: the last frame is up (played through or skipped); the set
##                           holds that picture until the caller fades out and frees it
##   scene.skip()            jumps to the last frame and emits `finished` (once)
##   scene.duration_s        45.0
##   scene.seek(seconds)     sets the whole picture for that second (stills, tests); only the thin
##                           dust haze is particles and exact only in a run played from 0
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
##   "hour"           the set's time of day before the last shot's evening (0.5 = noon, 0.75 = sunset)
##   "worlds"  {}     {planet id: 0..1} instead of this save's own (preview)
##   "in_pieces" false   see raise()
##   "rehearsal" false   finish_rehearsal.gd: the other worlds' pictures wait for its views to be drawn
## Skipping, pausing, letterbox, fade and music belong to the frame (finish_show.gd). On Low the
## set has about half the plants and smoke; nothing in it needs screen glow. With Settings.reduced_motion
## the camera stands still in each shot. Preview and stills: finish_preview.tscn (finish_preview.gd).

signal finished
signal cue(id: String, at_s: float)
signal line(text: String)

const DURATION: float = 45.0
const SITE: String = "lava_forge"

# l10n:begin
const LINE: String = "The last furnace is out. The sky over Anvil clears."
# l10n:end
const LINE_AT: float = 40.6
const LINE_FADE_S: float = 1.2

## The shots: [id, start second, camera from, camera to, look from, look to, fov from, fov to],
## in the site's own metres (furnace at -6, -18; the channel runs to the pool at 18, 30). Every
## move is slow and eased (_camera): it starts and comes to rest gently inside its shot.
## The first and the last shot end on the same camera: before and after are one picture.
const SHOTS: Array[Array] = [
	["before", 0.0, Vector3(33.0, 14.4, 55.6), Vector3(33.0, 13.6, 55.6), Vector3(1.0, 13.4, -4.0), Vector3(1.0, 13.4, -4.0), 50.0, 50.0],
	["pour", 5.5, Vector3(3.2, 1.25, 3.4), Vector3(4.0, 1.7, 5.0), Vector3(-4.6, 2.3, -9.0), Vector3(-4.2, 2.2, -8.4), 52.0, 50.0],
	["cool", 11.5, Vector3(27.0, 8.6, 39.0), Vector3(25.4, 9.6, 40.6), Vector3(11.0, 0.8, 12.0), Vector3(10.0, 1.0, 10.0), 46.0, 46.0],
	["stacks", 16.5, Vector3(-9.0, 27.0, -46.0), Vector3(-10.4, 28.6, -48.4), Vector3(-104.0, 43.0, -223.0), Vector3(-104.0, 45.0, -223.0), 44.0, 42.0],
	["sky", 22.5, Vector3(19.5, 1.4, -3.6), Vector3(18.6, 1.4, -4.8), Vector3(-9.0, 14.0, -21.0), Vector3(-9.0, 17.0, -21.0), 72.0, 70.0],
	["ingot", 28.5, Vector3(8.75, 1.32, 23.35), Vector3(8.95, 1.2, 22.72), Vector3(9.55, 0.66, 20.6), Vector3(9.42, 0.53, 20.9), 38.0, 34.0],
	["garden", 33.0, Vector3(6.2, 1.5, 15.6), Vector3(6.6, 1.35, 14.6), Vector3(13.3, 0.85, 8.1), Vector3(13.1, 0.8, 7.9), 48.0, 46.0],
	["wide", 38.0, Vector3(32.0, 13.0, 54.0), Vector3(33.0, 13.6, 55.6), Vector3(1.0, 12.4, -4.0), Vector3(1.0, 13.4, -4.0), 50.0, 50.0],
]
## The last shot's drift comes to rest this many seconds after it starts, then holds.
const WIDE_SETTLE_S: float = 4.5
## How far the sun's shadows reach in each shot (m): short and crisp on the ingot, long on the wide.
const SHADOW_M: Array[float] = [200.0, 70.0, 120.0, 240.0, 150.0, 20.0, 50.0, 240.0]

## Sound cue points, for the sound thread: [second, id, what is on screen]. Emitted through `cue`.
const CUES: Array[Array] = [
	[0.0, "furnace_bed", "the works before: the furnace's low roar and the channel's hiss, already running"],
	[6.3, "pour_start", "the tap opens: a bright stream falls into the channel and the last pour starts down it"],
	[10.6, "tap_close", "the stream thins and stops, the furnace mouth dims; the roar starts to fall away"],
	[11.8, "pour_pool", "over the pool: the pour reaches it, a soft quench"],
	[13.2, "cooling", "the channel crusts over from the tap end: slow ticks of cooling metal, the roar gone"],
	[17.0, "last_smoke", "the furnace's chimney goes quiet, then stack after stack to the horizon: wind, open air"],
	[24.6, "sky_clears", "the lid of smoke tears open on blue sky, white cloud and a low warm sun; the first cranes"],
	[28.5, "ingot", "close on the ring ingot in its mould, the seed stamp catching the sun: one soft metal ring-out"],
	[33.0, "first_green", "water comes down the old channel past the numbered pots in flower: a light, small rustle"],
	[38.0, "wide", "the first shot's camera again, everything grown: the planet's own theme, quiet"],
	[40.6, "line", "the first starry evening with the other four worlds in it; the closing line comes up"],
]

## Where things stand, in site metres.
const FURNACE := Vector3(-6.0, 0.0, -18.0)
const CHIMNEY_TOP := Vector3(-6.0, 37.0, -18.0)
const MOULD_AT := Vector3(9.3, 0.0, 20.9)
const LUMI_AT := Vector3(10.75, 0.0, 19.3)
## The mould is turned so two of its sides take the low sun, and the seed stamp sits on the ring
## where the close shot's camera comes to rest.
const MOULD_YAW: float = -0.6435
const STAMP_FACES := Vector3(8.8, 0.0, 23.3)
## How far out from the channel the green has spread by the end (m).
const GREEN_REACH_M: float = 125.0
const CFG_PATH: String = "res://planet/planets/anvil/finish.json"
const AIR := preload("res://planet/planets/anvil/finish_air.gd")
const GARDEN := preload("res://planet/planets/anvil/finish_garden.gd")
const SKY := preload("res://planet/planets/anvil/finish_sky.gd")
## Nothing grows this close to the channel's middle (the melt and its slag banks).
const CHANNEL_CLEAR_M: float = 2.4
## The site's own ground reaches this far; the film's first growth goes on past it (the wide shot).
const SITE_R: float = 44.0
const GROWTH_R: float = 100.0
## The set stands on Anvil's own globe for its sky (planet/sky_director.gd's round sky, the same
## shader and data/globe_skies/anvil.json as in play): this far north, at finish.json's hour,
## with the low sun standing in this direction from the site (x, z).
const SITE_LAT_DEG: float = 15.0
const SUN_FROM := Vector2(-0.9, -0.44)
## Cloud cover under the smog lid and in the cleared sky.
const CLOUDS_FROM: float = 0.5
const CLOUDS_TO: float = 0.4
const CLOUDS_EVENING: float = 0.12
## The ground's own colours before the smoke is gone, under its soot.
const SOOTED: float = 0.5

var duration_s: float = DURATION
var playing: bool = false
var done: bool = false
var t: float = 0.0
var camera: Camera3D
## The whole set stands (at once with build(), piece by piece with raise()).
var stands: bool = false
var cfg: Dictionary = {}
var opts: Dictionary = {}
var low: bool = false
var air: AIR
var garden: GARDEN
var sky: SKY

var _env: Environment
var _sun: DirectionalLight3D
var sky_director: SkyDirector

var _steps: Array[Callable] = []
var _hour: float = 0.7
var _kit: AnvilEnv
var _site: Node3D
var _site_root: Node3D
var _sky_mat: ShaderMaterial
var _pour: ShaderMaterial
var _pour_len: float = 60.0
var _pool: ShaderMaterial
var _pool_at := Vector3(18.0, 0.0, 30.0)
var _tap: ShaderMaterial
var _tap_at := FURNACE + Vector3(0.0, 2.2, 7.3)
var _tap_light: OmniLight3D
var _stream: MeshInstance3D
var _stream_mat: ShaderMaterial
var _strip: ShaderMaterial
var _tap_halo: MeshInstance3D
var _head_halo: MeshInstance3D
var _pool_halo: MeshInstance3D
var _head_light: OmniLight3D
var _pool_light: OmniLight3D
var _wisps: CPUParticles3D
var _wisp_mat: StandardMaterial3D
var _ground_cols: Dictionary = {}  # the ground's own dust, rock and band colours
var _cover_to: float = 0.88
var _grass: Array[ShaderMaterial] = []
var _plants: Array[Dictionary] = []  # {mm, xf: Array[Transform3D], d: PackedFloat32Array, last: float}
var _line_pts: PackedVector2Array = PackedVector2Array()
var _line_cum: PackedFloat32Array = PackedFloat32Array()
var _haze: CPUParticles3D
var _haze_mat: StandardMaterial3D
var _ring: MeshInstance3D
var _ring_mat: ShaderMaterial
var _sand_mat: ShaderMaterial
var _ring_light: OmniLight3D
var _ingot_key: OmniLight3D
var _far_mat: ShaderMaterial
var _lumi: PatchModel
var _juno: GlimBot
var _layer: CanvasLayer
var _label: Label
var _cue_i: int = 0
var _line_sent: bool = false


## Lumi's place on the set, as Juno reads it (she asks her target for `sphere` and up()).
class Stand extends Node3D:
	var sphere: bool = true
	var on_globe: bool = false

	func up() -> Vector3:
		return global_basis.y.normalized() if on_globe else Vector3.ZERO


## Builds the set under `parent` and returns it (see the interface above).
static func build(parent: Node3D, p_opts: Dictionary = {}) -> AnvilFinish:
	var s := AnvilFinish.new()
	s.name = "AnvilFinish"
	s.opts = p_opts
	parent.add_child(s)
	return s


## Which shot is on at second `at` (index into SHOTS).
static func shot_at(at: float) -> int:
	var i: int = 0
	for k: int in SHOTS.size():
		if at >= float(SHOTS[k][1]):
			i = k
	return i


## The shot called `id` (index into SHOTS).
static func shot_named(id: String) -> int:
	for k: int in SHOTS.size():
		if str(SHOTS[k][0]) == id:
			return k
	return 0


static func shot_start(i: int) -> float:
	return float(SHOTS[i][1])


static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


func play() -> void:
	t = 0.0
	done = false
	_cue_i = 0
	_line_sent = false
	playing = true
	if camera and bool(opts.get("camera", true)):
		camera.current = true
	for p: CPUParticles3D in [_haze, _wisps]:
		if p:
			p.restart()
	seek(0.0)


func skip() -> void:
	if done:
		return
	_end()


## The whole picture for second `at`. Does not start or stop anything.
func seek(at: float) -> void:
	t = clampf(at, 0.0, DURATION)
	if is_inside_tree() and stands:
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
	process_priority = 10  # after the cast
	low = Settings.quality <= 0
	cfg = AnvilEnv.load_json(CFG_PATH)
	_hour = float(opts.get("hour", (cfg["sky"] as Dictionary)["hour"]))
	camera = Camera3D.new()
	camera.name = "FinishCamera"
	camera.far = 5000.0
	camera.near = 0.1
	add_child(camera)
	_site_root = Node3D.new()
	_site_root.name = "Site"
	add_child(_site_root)
	_steps = [_build_site]
	if bool(opts.get("stage", true)):
		_steps.append(_build_stage)
	_steps.append_array([_hook_site, _build_melt, _build_haze, _build_ingot, _build_growth, _build_parts])
	if bool(opts.get("cast", true)):
		_steps.append(_build_cast)
	if bool(opts.get("caption", true)):
		_steps.append(_build_caption)
	if not bool(opts.get("in_pieces", false)):
		while not _steps.is_empty():
			_step()


## With opts "in_pieces": builds the set, one piece a frame, under the caller's black. `stands` says
## when it is all there. Goes on by itself; a set freed in the middle just stops.
func raise() -> void:
	while not _steps.is_empty():
		_step()
		await get_tree().process_frame


func _step() -> void:
	var was: int = Time.get_ticks_usec()
	var step: Callable = _steps.pop_front()
	step.call()
	if DevHooks.has("finish-build-times"):
		print("[anvil-finish] built %s in %.0f ms" % [step.get_method(), (Time.get_ticks_usec() - was) * 0.001])
	if _steps.is_empty():
		stands = true
		_apply()


func _build_site() -> void:
	_site = AnvilSites.build(_site_root, SITE, 5, 1.0)
	_kit = _site_root.get_node("AnvilKit") as AnvilEnv


## The film's three helpers bring their own pieces, each a step of its own.
func _build_parts() -> void:
	air = AIR.new(self)
	garden = GARDEN.new(self)
	sky = SKY.new(self)
	var more: Array[Callable] = air.steps()
	more.append_array(garden.steps())
	more.append_array(sky.steps())
	more.append_array(_steps)
	_steps = more


# --- For the helpers ----------------------------------------------------------------------------

func site() -> Node3D:
	return _site


## The ground point `m` metres straight ahead of the first and last shot's camera and `side` metres
## to its right, `y` up (site metres).
func ahead(m: float, side: float, y: float = 0.0) -> Vector3:
	var s: Array = SHOTS[SHOTS.size() - 1]
	var eye: Vector3 = s[3]
	var f: Vector3 = (s[5] as Vector3) - eye
	f = Vector3(f.x, 0.0, f.z).normalized()
	var at: Vector3 = eye + f * m + Vector3(-f.z, 0.0, f.x) * side
	return Vector3(at.x, y, at.z)


## A direction in the sky (site axes): degrees right of the last shot's middle, degrees up.
func toward(right_deg: float, up_deg: float) -> Vector3:
	var f: Vector3 = (ahead(1.0, 0.0) - ahead(0.0, 0.0)).rotated(Vector3.UP, -deg_to_rad(right_deg))
	return (f * cos(deg_to_rad(up_deg)) + Vector3.UP * sin(deg_to_rad(up_deg))).normalized()


func line_at(m: float) -> Vector3:
	return _line_at(m)


func line_dist(p: Vector2) -> float:
	return _line_dist(p)


func pool_at() -> Vector3:
	return _pool_at


## Places nothing may grow: the mould, Lumi, the row of pots and the close shots' own cameras.
func keep_clear(at: Vector3) -> bool:
	var p := Vector2(at.x, at.z)
	if p.distance_to(Vector2(MOULD_AT.x, MOULD_AT.z)) < 1.9 or p.distance_to(Vector2(LUMI_AT.x, LUMI_AT.z)) < 1.3:
		return true
	for k: int in 6:
		var pot: Vector3 = garden.pot_at(k)
		# Nor right in front of a pot, where it would hide the number.
		var foot := Vector2(pot.x, pot.z)
		var eye: Vector3 = SHOTS[shot_named("garden")][3]
		var front: Vector2 = foot + (Vector2(eye.x, eye.z) - foot).limit_length(3.2)
		if p.distance_to(Geometry2D.get_closest_point_to_segment(p, foot, front)) < 0.75:
			return true
	for i: int in [1, 4, 5, 6]:
		if p.distance_to(Vector2((SHOTS[i][3] as Vector3).x, (SHOTS[i][3] as Vector3).z)) < 1.6 or p.distance_to(Vector2((SHOTS[i][2] as Vector3).x, (SHOTS[i][2] as Vector3).z)) < 1.6:
			return true
	return false


## Plants whose transforms the film grows as the green reaches them (d = metres it has to come).
func grow_by_reach(mm: MultiMesh, xf: Array[Transform3D], d: PackedFloat32Array) -> void:
	_plants.append({"mm": mm, "xf": xf, "d": d, "last": -1.0})


## The colour far things sink into this second.
func air_colour() -> Color:
	return _env.fog_light_color if _env else Color(0.5, 0.4, 0.34)


func sun_in_view() -> Vector3:
	return camera.global_basis.inverse() * _sun.global_basis.z if _sun else Vector3(-0.5, 0.6, 0.4)


func sun_in_site() -> Vector3:
	return _site.global_basis.inverse() * _sun.global_basis.z if _sun else Vector3(-0.8, 0.3, -0.5)


func _process(delta: float) -> void:
	if sky:
		sky.settle()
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

## The sky, the suns and the air of the set: the game's own round-planet sky (orbit_sky.gdshader
## driven by a SkyDirector of the film's own, with Anvil's data/globe_skies values), so the lid of
## smog, the clouds, the low sun and the cleared blue are the ones the player knows. The set stands
## on a globe of Anvil's size for it, turned so the evening sun stands where the shots want it.
func _build_stage() -> void:
	var radius: float = GlobeSize.radius_m("anvil")
	var hour: float = _hour
	var up: Vector3 = Basis(Vector3.RIGHT, deg_to_rad(SITE_LAT_DEG - 90.0)) * Vector3.UP
	var s1: Vector3 = SkyDirector.sphere_sun_dir(SkyDirector.spin_for_local_time(hour, up))
	var toward: Vector3 = s1 - up * s1.dot(up)
	toward = toward.normalized() if toward.length() > 0.001 else up.cross(Vector3.RIGHT).normalized()
	var across: Vector3 = up.cross(toward)
	var from: Vector2 = SUN_FROM.normalized()
	_site_root.transform = Transform3D(Basis(toward * from.x + across * from.y, up, toward * from.y - across * from.x), up * radius)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var dome := Sky.new()
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = load("res://planet/orbit/orbit_sky.gdshader")
	dome.sky_material = _sky_mat
	dome.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky = dome
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.015
	env.glow_hdr_threshold = 1.15
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.6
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
	_sun.light_angular_distance = 0.6
	add_child(_sun)
	Settings.apply_render_quality(env, null)  # Low and software GL: no glow, SSAO or volumetric fog
	Settings.apply_sun_quality(_sun)
	sky_director = SkyDirector.new()
	sky_director.name = "FinishSky"
	sky_director.player_fn = func() -> Vector3: return _site_root.global_position
	sky_director.eye_fn = func() -> Vector3: return camera.global_position
	sky_director.weather_frozen = true
	sky_director.frozen = true
	add_child(sky_director)
	# The director reads the planet from the globe in play; the preview and the tests have none.
	# It also notes the hour in the game's flags: the game's own hour must not change.
	var planet_was: String = PlanetCfg.current
	var had_hour: bool = GameState.flags.has("time_of_day")
	var hour_was: Variant = GameState.flags.get("time_of_day")
	PlanetCfg.current = "anvil"
	sky_director.setup_sphere(env, _sun, _sky_mat, radius, hour)
	PlanetCfg.current = planet_was
	if had_hour:
		GameState.flags["time_of_day"] = hour_was
	else:
		GameState.flags.erase("time_of_day")
	sky_director.set_process(false)  # the film sets the sky itself, once a frame (_air)
	if sky_director.moon:
		sky_director.moon.shadow_enabled = false
	var back := MeshInstance3D.new()
	back.name = "Backdrop"
	var pm := PlaneMesh.new()
	pm.size = Vector2(7000, 7000)
	back.mesh = pm
	back.position.y = -0.22
	# The plain beyond the site takes the same colours, and greens over a little behind it (_apply).
	_far_mat = ShaderMaterial.new()
	_far_mat.shader = preload("res://planet/planets/anvil/finish_plain.gdshader")
	back.material_override = _far_mat
	_site_root.add_child(back)
	# Far ground: low rises on the plain and two ranges of old slag hills behind them, so the horizon
	# is land in layers and not a ruled line.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4107
	var heaps: Array[ArrayMesh] = []
	for k: int in 5:
		heaps.append(AnvilProps.slag_mesh(900 + k))
	for k: int in 34:
		var hill := MeshInstance3D.new()
		hill.name = "FarRise%d" % k
		hill.mesh = heaps[k % heaps.size()]
		var a: float = TAU * (k + rng.randf() * 0.6) / 9.0
		var r: float = rng.randf_range(360.0, 640.0)
		var w: float = rng.randf_range(90.0, 170.0)
		var up_k: float = rng.randf_range(0.1, 0.17)
		if k >= 9:
			a = TAU * (k - 9 + rng.randf() * 0.7) / 25.0
			r = rng.randf_range(1000.0, 1700.0)
			w = rng.randf_range(230.0, 420.0)
			up_k = rng.randf_range(0.16, 0.3)
		hill.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(w, w * up_k, w * 0.7)), Vector3(cos(a) * r, -3.0, sin(a) * r))
		hill.material_override = _far_mat
		hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_site_root.add_child(hill)
	# Old slag tips between the stacks, so the plain is not empty.
	for p: Array in cfg["tips"]["list"]:
		var tip := MeshInstance3D.new()
		tip.name = "Tip"
		tip.mesh = heaps[int(p[0]) % heaps.size()]
		var tw: float = p[2]
		tip.transform = Transform3D(Basis(Vector3.UP, tw) * Basis.from_scale(Vector3(tw, tw * 0.3, tw * 0.7)), ahead(p[0], p[1], -0.6))
		tip.material_override = _far_mat
		tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_site_root.add_child(tip)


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
	_line_cum.append(0.0)
	for k: int in range(1, _line_pts.size()):
		_line_cum.append(_line_cum[k - 1] + _line_pts[k].distance_to(_line_pts[k - 1]))
	var pool: MeshInstance3D = _site.get_node_or_null("LavaPool") as MeshInstance3D
	_pool = ShaderMaterial.new()
	_pool.shader = preload("res://planet/planets/anvil/finish_pour.gdshader")
	_pool.set_shader_parameter("pool", 1.0)
	if pool:
		pool.material_override = _pool
		pool.position.y += 0.07  # clear of the site's ground, which lies level with it in places
		_pool_at = pool.position
	var tap: MeshInstance3D = _site.get_node_or_null("TapHole") as MeshInstance3D
	_tap = ShaderMaterial.new()
	_tap.shader = preload("res://planet/planets/anvil/finish_melt.gdshader")
	if tap:
		tap.material_override = _tap
		_tap_at = tap.position
	_cover_to = float(_kit.terrain_mat.get_shader_parameter("restore"))
	for key: String in ["dust_col", "rock_col", "band_col"]:
		_ground_cols[key] = _as_v3(_kit.terrain_mat.get_shader_parameter(key))
	for n: Node in _site.get_children():
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or not String(mmi.name).begins_with("Plants_"):
			continue
		if mmi.material_override is ShaderMaterial:  # the meadow and its flowers: grown in the shader
			var gm: ShaderMaterial = _growth_mat(0, 0.0)
			mmi.material_override = gm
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
			var in_pool: bool = p.distance_to(Vector2(_pool_at.x, _pool_at.z)) < 8.8
			if in_pool or _line_dist(p) < CHANNEL_CLEAR_M or p.distance_to(Vector2(MOULD_AT.x, MOULD_AT.z)) < 1.8 or p.distance_to(Vector2(LUMI_AT.x, LUMI_AT.z)) < 1.5:
				dist = 1.0e6  # nothing grows in the channel or the pool, through the mould or under Lumi
			d.append(dist)
		_plants.append({"mm": mm, "xf": xf, "d": d, "last": -1.0})


## A material that grows its plants out from the channel (finish_grass.gdshader).
func _growth_mat(kind: int, early: float) -> ShaderMaterial:
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://planet/planets/anvil/finish_grass.gdshader")
	for k: int in 5:  # the channel as four straight runs
		gm.set_shader_parameter("line_%s" % "abcde"[k], _line_pts[int(round((_line_pts.size() - 1) * k / 4.0))])
	gm.set_shader_parameter("keep_clear_c", Vector3(_pool_at.x, _pool_at.z, 8.6))
	gm.set_shader_parameter("keep_clear", Vector3(MOULD_AT.x, MOULD_AT.z, 1.35))
	gm.set_shader_parameter("keep_clear_b", Vector3(LUMI_AT.x, LUMI_AT.z, 1.1))
	gm.set_shader_parameter("kind", kind)
	gm.set_shader_parameter("early", early)
	_grass.append(gm)
	return gm


func _line_dist(p: Vector2) -> float:
	var best: float = 1.0e6
	for k: int in _line_pts.size() - 1:
		var a: Vector2 = _line_pts[k]
		var ab: Vector2 = _line_pts[k + 1] - a
		var u: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.001), 0.0, 1.0)
		best = minf(best, p.distance_to(a + ab * u))
	return best


## The point `m` metres down the channel (site metres, on the ground).
func _line_at(m: float) -> Vector3:
	var last: int = _line_pts.size() - 1
	if m <= 0.0:
		return Vector3(_line_pts[0].x, 0.0, _line_pts[0].y)
	for k: int in range(1, _line_pts.size()):
		if m <= _line_cum[k]:
			var p: Vector2 = _line_pts[k - 1].lerp(_line_pts[k], (m - _line_cum[k - 1]) / maxf(_line_cum[k] - _line_cum[k - 1], 0.001))
			return Vector3(p.x, 0.0, p.y)
	return Vector3(_line_pts[last].x, 0.0, _line_pts[last].y)


## The pour's own light: the stream from the tap, the glow it throws on the ground and the air
## (soft additive shapes with a hot core and a long falloff: they work without screen glow, so on
## Low too), three small lights that travel with the metal, and a faint warm rise of air.
func _build_melt() -> void:
	# A dark iron collar round the furnace mouth, so the glow sits in a throat.
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.085, 0.07, 0.065)
	iron.metallic = 0.55
	iron.roughness = 0.62
	var collar := MeshInstance3D.new()
	collar.name = "TapCollar"
	var tm := TorusMesh.new()
	tm.inner_radius = 1.12
	tm.outer_radius = 1.62
	tm.rings = 28
	tm.ring_segments = 10
	collar.mesh = tm
	collar.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, 0.55, 0.72)), _tap_at + Vector3(0.0, 0.0, 0.42))
	collar.material_override = iron
	_site.add_child(collar)
	# The stream: from the mouth's lip down into the head of the channel.
	var lip: Vector3 = _tap_at + Vector3(0.0, -0.62, 0.62)
	var foot: Vector3 = _line_at(1.2) + Vector3(0.0, 0.1, 0.0)
	var pts := PackedVector3Array()
	for k: int in 13:
		var u: float = k / 12.0
		var p: Vector3 = lip.lerp(foot, u)
		p.y = lerpf(lip.y, foot.y, u * u)
		pts.append(p)
	_stream = MeshInstance3D.new()
	_stream.name = "TapStream"
	_stream.mesh = _tube_mesh(pts, 0.2, 0.3, 10)
	_stream_mat = ShaderMaterial.new()
	_stream_mat.shader = preload("res://planet/planets/anvil/finish_melt.gdshader")
	_stream_mat.set_shader_parameter("flow", 2.4)
	_stream_mat.set_shader_parameter("core_pow", 1.2)
	_stream_mat.set_shader_parameter("glow", 1.9)
	_stream.material_override = _stream_mat
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_site.add_child(_stream)
	# The glow on the ground beside the channel.
	var strip := MeshInstance3D.new()
	strip.name = "PourGlow"
	strip.mesh = _strip_mesh(5.2, 0.06)
	_strip = ShaderMaterial.new()
	_strip.shader = preload("res://planet/planets/anvil/finish_glow.gdshader")
	_strip.set_shader_parameter("length_m", _line_cum[_line_cum.size() - 1])
	strip.material_override = _strip
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_site.add_child(strip)
	_tap_halo = _halo("TapHalo", 9.0)
	_tap_halo.position = _tap_at + Vector3(0.0, -0.1, 0.9)
	_head_halo = _halo("HeadHalo", 8.0)
	_pool_halo = _halo("PoolHalo", 22.0)
	_pool_halo.position = _pool_at + Vector3(0.0, 0.5, 0.0)
	# It stands in the pool facing the camera: tested against the depth, the melt cut it in half and
	# the far half of the pool was lighter than the near one, with a straight edge across the middle.
	(_pool_halo.material_override as StandardMaterial3D).no_depth_test = true
	_tap_light = _ember_light("TapGlow", 15.0)
	_tap_light.position = _tap_at + Vector3(0.0, 0.2, 2.2)
	_head_light = _ember_light("HeadGlow", 13.0)
	_pool_light = _ember_light("PoolGlow", 20.0)
	_pool_light.position = _pool_at + Vector3(0.0, 1.8, 0.0)
	# Warm air rising off the melt: a few faint wisps, slow. (A true refracting shimmer reads the
	# screen, which differs between the renderers: this is the calm, safe stand-in.)
	_wisps = CPUParticles3D.new()
	_wisps.name = "HeatRise"
	_wisps.amount = 10 if low else 18
	_wisps.lifetime = 5.0
	_wisps.preprocess = 5.0
	_wisps.local_coords = false
	var wq := QuadMesh.new()
	wq.size = Vector2(1, 1)
	_wisp_mat = _kit._puff_mat(Color(1.0, 0.5, 0.2, 1.0))
	_wisp_mat.billboard_keep_scale = true
	_wisp_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	wq.material = _wisp_mat
	_wisps.mesh = wq
	_wisps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_wisps.emission_box_extents = Vector3(1.0, 0.2, 5.0)
	_wisps.direction = Vector3(0.1, 1.0, 0.05)
	_wisps.spread = 10.0
	_wisps.initial_velocity_min = 0.35
	_wisps.initial_velocity_max = 0.7
	_wisps.gravity = Vector3.ZERO
	_wisps.scale_amount_min = 1.6
	_wisps.scale_amount_max = 3.2
	_wisps.color_ramp = _kit._fade_ramp(0.05)
	_wisps.position = _line_at(6.0) + Vector3(0.0, 0.5, 0.0)
	_wisps.rotation.y = atan2(_line_at(12.0).x - _line_at(0.0).x, _line_at(12.0).z - _line_at(0.0).z)
	_site.add_child(_wisps)


func _ember_light(nm: String, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = nm
	l.light_color = Color(1.0, 0.42, 0.14)
	l.omni_range = reach
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	l.light_energy = 0.0
	_site.add_child(l)
	return l


## A soft round glow that faces the camera: a small hot core and a long, thin falloff (additive).
func _halo(nm: String, size: float) -> MeshInstance3D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.07, 0.2, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.2), Color(1, 1, 1, 0.045), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = gt
	m.albedo_color = Color(1.0, 0.45, 0.14, 0.0)
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.disable_fog = true
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_site.add_child(mi)
	return mi


static func _halo_set(h: MeshInstance3D, a: float) -> void:
	h.visible = a > 0.004
	(h.material_override as StandardMaterial3D).albedo_color.a = clampf(a, 0.0, 1.0)


## A round tube along points: radius from r0 to r1, UV.y = metres along.
static func _tube_mesh(pts: PackedVector3Array, r0: float, r1: float, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along: float = 0.0
	for i: int in pts.size():
		var dir: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side: Vector3 = dir.cross(Vector3.UP).normalized() if absf(dir.y) < 0.98 else Vector3.RIGHT
		var upv: Vector3 = side.cross(dir).normalized()
		if i > 0:
			along += pts[i].distance_to(pts[i - 1])
		var r: float = lerpf(r0, r1, float(i) / (pts.size() - 1))
		for s: int in sides + 1:
			var a: float = TAU * s / sides
			var n: Vector3 = side * cos(a) + upv * sin(a)
			st.set_normal(n)
			st.set_uv(Vector2(float(s) / sides, along))
			st.add_vertex(pts[i] + n * r)
	var ring: int = sides + 1
	for i: int in pts.size() - 1:
		for s: int in sides:
			var a0: int = i * ring + s
			for idx: int in [a0, a0 + 1, a0 + ring, a0 + 1, a0 + ring + 1, a0 + ring]:
				st.add_index(idx)
	return st.commit()


## A flat band along the channel, `half_w` metres to each side: UV.x = metres along, UV.y across.
func _strip_mesh(half_w: float, y: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in _line_pts.size():
		var run: Vector2 = (_line_pts[mini(i + 1, _line_pts.size() - 1)] - _line_pts[maxi(i - 1, 0)]).normalized()
		var side := Vector3(-run.y, 0.0, run.x)
		var p := Vector3(_line_pts[i].x, y, _line_pts[i].y)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(_line_cum[i], 0.0))
		st.add_vertex(p - side * half_w)
		st.set_uv(Vector2(_line_cum[i], 1.0))
		st.add_vertex(p + side * half_w)
	for i: int in _line_pts.size() - 1:
		var a: int = i * 2
		for idx: int in [a, a + 2, a + 1, a + 1, a + 2, a + 3]:
			st.add_index(idx)
	return st.commit()


## The rust haze drifting through the site (it thins out and stops; the smoke is finish_air.gd's).
func _build_haze() -> void:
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
## it, cast in an open sand mould beside the channel: an iron flask with its lugs and corner
## straps, dark casting sand scorched round the metal, the ring standing a finger proud of it.
func _build_ingot() -> void:
	var root := Node3D.new()
	root.name = "LastIngot"
	root.position = MOULD_AT
	root.rotation.y = MOULD_YAW
	_site.add_child(root)
	var iron := ShaderMaterial.new()  # cast iron, a little rusted
	iron.shader = preload("res://planet/planets/anvil/finish_sand.gdshader")
	iron.set_shader_parameter("sand", Color(0.3, 0.215, 0.165))
	iron.set_shader_parameter("scorch_out", -1.0)
	iron.set_shader_parameter("rough", 0.66)
	iron.set_shader_parameter("metal_k", 0.35)
	var worn := StandardMaterial3D.new()  # edges handled a thousand times
	worn.albedo_color = Color(0.17, 0.135, 0.115)
	worn.metallic = 0.6
	worn.roughness = 0.52
	var flask := MeshInstance3D.new()
	flask.name = "Flask"
	flask.mesh = _frame_mesh(0.86, 0.74, 0.34)
	flask.material_override = iron
	root.add_child(flask)
	var lip := MeshInstance3D.new()  # the flask's top flange
	lip.name = "FlaskLip"
	lip.mesh = _frame_mesh(0.9, 0.72, 0.035)
	lip.position.y = 0.34
	lip.material_override = worn
	root.add_child(lip)
	var foot := MeshInstance3D.new()
	foot.name = "FlaskFoot"
	foot.mesh = _frame_mesh(0.9, 0.74, 0.05)
	foot.material_override = iron
	root.add_child(foot)
	var rib := MeshInstance3D.new()  # the stiffening rib round its middle
	rib.name = "FlaskRib"
	rib.mesh = _frame_mesh(0.885, 0.85, 0.05)
	rib.position.y = 0.16
	rib.material_override = worn
	root.add_child(rib)
	_sand_mat = ShaderMaterial.new()
	_sand_mat.shader = preload("res://planet/planets/anvil/finish_sand.gdshader")
	var bed := MeshInstance3D.new()
	bed.name = "SandBed"
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 0.31, 1.5)
	bed.mesh = bm
	bed.position.y = 0.155
	bed.material_override = _sand_mat
	root.add_child(bed)
	for k: int in 4:  # corner straps with a bolt each
		var turn := Basis(Vector3.UP, PI * 0.5 * k)
		var strap := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.2, 0.26, 0.2)
		strap.mesh = sm
		strap.position = turn * Vector3(0.81, 0.18, 0.81)
		strap.material_override = worn
		root.add_child(strap)
		var bolt := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.035
		bc.bottom_radius = 0.035
		bc.height = 0.05
		bc.radial_segments = 8
		bolt.mesh = bc
		bolt.position = turn * Vector3(0.81, 0.385, 0.81)
		bolt.material_override = iron
		bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bolt)
	for sx: float in [-1.0, 1.0]:  # the flask's lifting lugs
		var lug := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.045
		cm.bottom_radius = 0.045
		cm.height = 0.34
		cm.radial_segments = 10
		lug.mesh = cm
		lug.rotation.z = PI * 0.5
		lug.position = Vector3(sx * 1.02, 0.2, 0)
		lug.material_override = worn
		lug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lug)
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = preload("res://planet/planets/anvil/finish_ingot.gdshader")
	_ring_mat.set_shader_parameter("top_y", 0.15)
	_ring_mat.set_shader_parameter("metal", Color(0.82, 0.63, 0.44))  # data/museum.json's colour for the relic
	var to_cam: Vector3 = (STAMP_FACES - MOULD_AT).rotated(Vector3.UP, -MOULD_YAW)
	var phi: float = atan2(to_cam.x, to_cam.z)
	_ring_mat.set_shader_parameter("stamp_at", Vector2(sin(phi), cos(phi)) * 0.37)
	_ring_mat.set_shader_parameter("stamp_turn", -phi)
	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	_ring.mesh = _ring_mesh(0.21, 0.54, 0.15, 0.05, 128)
	_ring.material_override = _ring_mat
	_ring.position.y = 0.215  # its top a finger above the sand
	root.add_child(_ring)
	_ring_light = OmniLight3D.new()
	_ring_light.name = "IngotGlow"
	_ring_light.light_color = Color(1.0, 0.4, 0.12)
	_ring_light.omni_range = 3.2
	_ring_light.shadow_enabled = false
	_ring_light.position = Vector3(0.0, 0.7, 0.0)
	root.add_child(_ring_light)
	# The close shot's key: the low sun's warmth, brought a little higher onto the metal so the
	# flat top and the stamp's walls take it (the sun itself only grazes a level face).
	_ingot_key = OmniLight3D.new()
	_ingot_key.name = "IngotKey"
	_ingot_key.light_color = Color(1.0, 0.8, 0.56)
	_ingot_key.omni_range = 5.0
	_ingot_key.omni_attenuation = 1.1
	_ingot_key.shadow_enabled = false
	_ingot_key.light_energy = 0.0
	_site.add_child(_ingot_key)
	_ingot_key.position = MOULD_AT + Vector3(SUN_FROM.x, 0.0, SUN_FROM.y).normalized() * 1.5 + Vector3(0.0, 1.5, 0.0)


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
	# Rounded shoulders: a quarter turn in six steps each, so light runs round the band and does not
	# stop at an edge.
	var prof: Array[Vector2] = [Vector2(r_in, 0.0)]
	for q: int in 7:
		var a: float = PI * 0.5 * q / 6.0
		prof.append(Vector2(r_in + bev * (1.0 - cos(a)), h - bev + bev * sin(a)))
	for q: int in 7:
		var a: float = PI * 0.5 * q / 6.0
		prof.append(Vector2(r_out - bev + bev * sin(a), h - bev + bev * cos(a)))
	prof.append(Vector2(r_out, 0.0))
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
			# Smooth over the shoulders, where the next piece of the profile goes on turning.
			var na: Vector2 = _turned(prof, k, n2)
			var nb: Vector2 = _turned(prof, k + 1, n2)
			var n00 := Vector3(cos(a0) * na.x, na.y, sin(a0) * na.x)
			var n01 := Vector3(cos(a1) * na.x, na.y, sin(a1) * na.x)
			var n10 := Vector3(cos(a0) * nb.x, nb.y, sin(a0) * nb.x)
			var n11 := Vector3(cos(a1) * nb.x, nb.y, sin(a1) * nb.x)
			_tri(st, v00, v10, v11, n00, n10, n11)
			_tri(st, v00, v11, v01, n00, n11, n01)
	return st.commit()


## The profile's normal at point `i`: the mean of the pieces that meet there.
static func _turned(prof: Array[Vector2], i: int, own: Vector2) -> Vector2:
	var sum := Vector2.ZERO
	for k: int in [i - 1, i]:
		if k >= 0 and k < prof.size() - 1:
			var e: Vector2 = (prof[k + 1] - prof[k]).normalized()
			sum += Vector2(-e.y, e.x)
	return sum.normalized() if sum.length() > 0.01 else own


## One triangle, wound so that it faces along its normals (Godot's front faces are clockwise).
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var flip: bool = (c - a).cross(b - a).dot(na + nb + nc) < 0.0
	var vs: Array = [[a, na], [c, nc], [b, nb]] if flip else [[a, na], [b, nb], [c, nc]]
	for vn: Array in vs:
		st.set_normal(vn[1])
		st.add_vertex(vn[0])


# --- First growth ------------------------------------------------------------------------------

## A seedling: a low rosette of lance leaves, each folded along its midrib. About 1 m across and
## 0.6 high at scale 1; vertex colour black (no petals), so finish_grass draws it as leaf.
static func _rosette_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.BLACK)
	var rng := RandomNumberGenerator.new()
	rng.seed = 311
	var leaves: int = 7
	for l: int in leaves:
		var a: float = TAU * l / leaves + rng.randf_range(-0.25, 0.25)
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x)
		var length: float = rng.randf_range(0.36, 0.52)
		var rise: float = rng.randf_range(0.34, 0.62)
		var wid: float = rng.randf_range(0.075, 0.105)
		var prev_c := Vector3.ZERO
		var prev_w: float = 0.0
		for k: int in range(1, 6):
			var u: float = k / 5.0
			# Up and out, the tip bending back down a little.
			var c: Vector3 = out * (length * u) + Vector3.UP * (rise * (u * 1.7 - u * u * 0.9))
			var w: float = wid * sin(PI * pow(u, 0.7)) + 0.004
			var fold := Vector3.UP * 0.035
			for sgn: float in [-1.0, 1.0]:
				var p0: Vector3 = prev_c
				var p1: Vector3 = prev_c + side * sgn * prev_w + fold * (1.0 if prev_w > 0.0 else 0.0)
				var q0: Vector3 = c
				var q1: Vector3 = c + side * sgn * w + fold * (1.0 if k < 5 else 0.0)
				for v: Vector3 in [p0, p1, q1, p0, q1, q0]:
					st.add_vertex(v)
			prev_c = c
			prev_w = w if k < 5 else 0.0
	st.generate_normals()
	return st.commit()


## A lichen crust: a low, ragged-edged pad, 1 m across at scale 1 (vertex colour black).
static func _lichen_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color.BLACK)
	var nz := FastNoiseLite.new()
	nz.seed = 77
	var n: int = 14
	var rim: Array[Vector3] = []
	for k: int in n:
		var a: float = TAU * k / n
		var r: float = 0.5 * (0.72 + 0.28 * nz.get_noise_1d(a * 60.0) + 0.14 * sin(a * 3.0))
		rim.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	for k: int in n:
		for v: Vector3 in [Vector3(0.0, 0.05, 0.0), rim[k] * 0.6 + Vector3(0.0, 0.04, 0.0), rim[(k + 1) % n] * 0.6 + Vector3(0.0, 0.04, 0.0)]:
			st.add_vertex(v)
		for v: Vector3 in [rim[k] * 0.6 + Vector3(0.0, 0.04, 0.0), rim[k], rim[(k + 1) % n], rim[k] * 0.6 + Vector3(0.0, 0.04, 0.0), rim[(k + 1) % n], rim[(k + 1) % n] * 0.6 + Vector3(0.0, 0.04, 0.0)]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## The film's own first growth, in the order the planet's ground takes it (anvil_terrain: lichen,
## then red-leaf, then green; colours from the planet's palette): lichen crusts over the whole
## site and the plain beyond, red-leaf seedlings in drifts, and green seedlings thick along the
## cooled channel and round the mould. On the site they stand where its own plants stand (so never
## on a pad, a path or under a building); past its rim the plain is open ground.
func _build_growth() -> void:
	var pal: Dictionary = _kit.entry.get("palette", {})
	var lichen: Color = AnvilEnv.col(pal.get("lichen"), Color(0.44, 0.54, 0.3))
	var red: Color = AnvilEnv.col(pal.get("redleaf"), Color(0.62, 0.12, 0.1))
	var green: Color = AnvilEnv.col(pal.get("green"), Color(0.3, 0.52, 0.2))
	# Where the site's ground is open: 3 m cells that hold one of its plants, and their ground height.
	var open: Dictionary = {}
	for n: Node in _site.get_children():
		var mmi: MultiMeshInstance3D = n as MultiMeshInstance3D
		if mmi == null or mmi.multimesh == null or not String(mmi.name).begins_with("Plants_"):
			continue
		var grass: bool = String(mmi.name) in ["Plants_meadow", "Plants_flowers"]
		for i: int in range(0, mmi.multimesh.instance_count, 2):
			var o: Vector3 = mmi.multimesh.get_instance_transform(i).origin
			open[Vector2i(floori(o.x / 3.0), floori(o.z / 3.0))] = o.y + (0.035 if grass else 0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90417
	var nz := FastNoiseLite.new()
	nz.seed = 612
	nz.frequency = 0.035
	var ground := func(x: float, z: float) -> float:  # NAN where nothing may stand
		if Vector2(x, z).length() > SITE_R + 1.0:
			return -0.21
		var key := Vector2i(floori(x / 3.0), floori(z / 3.0))
		if open.has(key):
			return float(open[key])
		for dx: int in [-1, 0, 1]:
			for dz: int in [-1, 0, 1]:
				if open.has(key + Vector2i(dx, dz)):
					return float(open[key + Vector2i(dx, dz)])
		return NAN
	var scale_n: float = 0.5 if low else 1.0
	# [name, mesh, kind, early, count, by channel share, scale min, scale max, colours, drift (noise gate)]
	var layers: Array[Array] = [
		["Growth_lichen", _lichen_mesh(), 2, 16.0, 1500, 0.1, 0.22, 1.0, [lichen * 0.85, lichen.lerp(Color(0.56, 0.58, 0.48), 0.6), lichen.lerp(Color(0.6, 0.5, 0.24), 0.55)], -1.0],
		["Growth_redleaf", _rosette_mesh(), 1, 7.0, 520, 0.15, 0.14, 0.34, [red * 0.95, red.lerp(Color(0.6, 0.22, 0.16), 0.5), red.lerp(Color(0.4, 0.14, 0.16), 0.4)], 0.02],
		["Growth_green", _rosette_mesh(), 1, 0.0, 1900, 0.55, 0.1, 0.3, [green * 1.2, green.lerp(Color(0.5, 0.7, 0.24), 0.6), green.lerp(Color(0.2, 0.44, 0.2), 0.5)], -1.0],
	]
	for ly: Array in layers:
		var want: int = int(int(ly[4]) * scale_n)
		var cols: Array = ly[8]
		var xfs: Array[Transform3D] = []
		var data: Array[Color] = []
		var tries: int = 0
		while xfs.size() < want and tries < want * 12:
			tries += 1
			var x: float
			var z: float
			if rng.randf() < float(ly[5]):  # beside the channel, or round the mould
				if rng.randf() < 0.12:
					var a0: float = rng.randf() * TAU
					var r0: float = rng.randf_range(1.5, 5.5)
					x = MOULD_AT.x + cos(a0) * r0
					z = MOULD_AT.z + sin(a0) * r0
				else:
					var at: Vector3 = _line_at(rng.randf() * _pour_len)
					var a1: float = rng.randf() * TAU
					var r1: float = rng.randf_range(CHANNEL_CLEAR_M, 13.0)
					x = at.x + cos(a1) * r1
					z = at.z + sin(a1) * r1
			else:
				var a2: float = rng.randf() * TAU
				var r2: float = GROWTH_R * pow(rng.randf(), 0.62)
				x = cos(a2) * r2
				z = sin(a2) * r2
			if float(ly[9]) > -1.0 and nz.get_noise_2d(x, z) < float(ly[9]):
				continue
			var y: float = ground.call(x, z)
			if is_nan(y) or (int(ly[2]) == 2 and Vector2(x - MOULD_AT.x, z - MOULD_AT.z).length() < 4.5):
				continue
			var s: float = rng.randf_range(float(ly[6]), float(ly[7]))
			var flat: float = rng.randf_range(0.7, 1.2) if int(ly[2]) == 1 else 1.0
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * flat, s)), Vector3(x, y + (0.012 if int(ly[2]) == 2 else -0.01), z)))
			var c: Color = (cols[rng.randi() % cols.size()] as Color).lerp(cols[0], rng.randf() * 0.5)
			data.append(Color(c.r, c.g, c.b, rng.randf()))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = ly[1]
		mm.instance_count = xfs.size()
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			mm.set_instance_custom_data(i, data[i])
		var mi := MultiMeshInstance3D.new()
		mi.name = str(ly[0])
		mi.multimesh = mm
		mi.material_override = _growth_mat(int(ly[2]), float(ly[3]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-GROWTH_R, -2.0, -GROWTH_R), Vector3(GROWTH_R * 2.0, 6.0, GROWTH_R * 2.0))
		_site.add_child(mi)


## Lumi and Juno by the ingot: the game's own models with their own idle motion, in the looks the
## player gave them. Nothing of theirs is set here but where they stand.
func _build_cast() -> void:
	var stand := Stand.new()
	stand.name = "LumiStand"
	stand.on_globe = sky_director != null
	_site.add_child(stand)
	stand.position = LUMI_AT
	var to: Vector3 = MOULD_AT - LUMI_AT
	stand.rotation.y = atan2(-to.x, -to.z)  # he faces his own -Z
	_lumi = PatchModel.new()
	_lumi.name = "Lumi"
	stand.add_child(_lumi)
	_juno = GlimBot.new()
	_juno.name = "Juno"
	_juno.target = stand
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
	var head: float = lerpf(-3.0, _pour_len + 6.0, _ss(6.3, 12.2, t) * 0.35 + clampf((t - 6.3) / 5.6, 0.0, 1.0) * 0.65)
	var tail: float = lerpf(-20.0, _pour_len + 22.0, _ss(10.8, 18.2, t))
	_pour.set_shader_parameter("head", head)
	_pour.set_shader_parameter("tail", tail)
	_pour.set_shader_parameter("seam", 1.0 - _ss(14.5, 27.0, t))
	_pour.set_shader_parameter("clock", t)
	_strip.set_shader_parameter("head", head)
	_strip.set_shader_parameter("tail", tail)
	var pool_heat: float = lerpf(0.06, 0.78, _ss(11.3, 13.0, t)) * lerpf(1.0, 0.05, _ss(13.4, 20.0, t))
	_pool.set_shader_parameter("pool_heat", pool_heat)
	_pool.set_shader_parameter("seam", 1.0 - _ss(16.0, 27.0, t))
	_pool.set_shader_parameter("clock", t)
	# And water comes down it, in the end.
	var g: Dictionary = cfg["garden"]
	_pour.set_shader_parameter("water_head", lerpf(-6.0, _pour_len + 8.0, clampf((t - float(g["water"][0])) / (float(g["water"][1]) - float(g["water"][0])), 0.0, 1.0)))
	_pool.set_shader_parameter("water", _ss(float(g["pool"][0]), float(g["pool"][1]), t))
	var fire: float = 1.0 - _ss(10.4, 15.5, t)  # the furnace itself
	var running: float = _ss(6.2, 7.0, t) * (1.0 - _ss(10.0, 11.3, t))  # the stream from the tap
	_tap.set_shader_parameter("heat", 0.1 + 0.9 * fire)
	_tap.set_shader_parameter("clock", t)
	_stream.visible = running > 0.03
	_stream_mat.set_shader_parameter("heat", 0.55 + 0.45 * running)
	_stream_mat.set_shader_parameter("clock", t)
	# A slow breath in the glow, never a flicker.
	var breath: float = 0.94 + 0.06 * sin(t * 1.1)
	_tap_light.light_energy = 3.0 * fire * breath
	_tap_light.visible = fire > 0.01
	_halo_set(_tap_halo, 0.5 * fire * breath)
	var head_on: float = _ss(6.3, 7.1, t) * (1.0 - _ss(11.2, 12.4, t))
	var head_at: Vector3 = _line_at(clampf(head - 3.0, 0.0, _pour_len))
	_head_halo.position = head_at + Vector3(0.0, 0.5, 0.0)
	_halo_set(_head_halo, 0.42 * head_on * breath)
	_head_light.position = head_at + Vector3(0.0, 1.4, 0.0)
	_head_light.light_energy = 2.6 * head_on * breath
	_head_light.visible = head_on > 0.01
	var pool_glow: float = maxf(pool_heat - 0.07, 0.0)
	_halo_set(_pool_halo, 0.32 * pool_glow)
	_pool_light.light_energy = 2.6 * pool_glow
	_pool_light.visible = pool_glow > 0.01
	_wisps.emitting = playing and t < 12.0
	_wisps.visible = t < 16.5
	_wisp_mat.albedo_color.a = fire
	# Green: a little lichen while it cools, then, once there is light, the meadow out from the channel.
	var from: float = g["green"][0]
	var to: float = g["green"][1]
	var green: float = _ss(from, to, t)
	_kit.terrain_mat.set_shader_parameter("restore", _cover_to * _ss(from - 6.0, to, t))
	_kit.cover_heaps(_cover_to * _ss(from - 6.0, to, t))
	var reach: float = GREEN_REACH_M * green
	if _far_mat:  # the plain: rust to moss and olive, a little behind the site
		var far: float = _ss(from + 2.0, to + 1.0, t)
		var src: ShaderMaterial = _kit.terrain_mat
		_far_mat.set_shader_parameter("green", far)
		_far_mat.set_shader_parameter("to_site", _site.global_transform.affine_inverse())
		for key: String in ["dust_col", "rock_col", "band_col"]:
			var c: Vector3 = (_ground_cols[key] as Vector3) * lerpf(SOOTED, 1.0, _ss(18.0, 30.0, t))
			src.set_shader_parameter(key, c)
			if key != "band_col":
				_far_mat.set_shader_parameter(key, c)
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
	# The ingot: poured with the pool, red at first; the last of its glow leaves it while we look.
	var cast: float = _ss(12.0, 13.4, t)
	_ring.visible = cast > 0.0
	_ring.scale = Vector3(1.0, maxf(cast, 0.02), 1.0)
	var glow: float = lerpf(1.0, 0.42, _ss(14.0, 27.0, t)) * (1.0 - _ss(28.7, 31.2, t))
	_ring_mat.set_shader_parameter("heat", glow * cast)
	_sand_mat.set_shader_parameter("warm", glow * cast)
	_ring_light.light_energy = 1.6 * glow * glow * cast
	_ring_light.visible = _ring_light.light_energy > 0.01
	_ingot_key.light_energy = 2.4 * _ss(28.6, 31.0, t) if shot_at(t) == shot_named("ingot") else 0.0
	_ingot_key.visible = _ingot_key.light_energy > 0.0
	_camera()
	_haze.emitting = playing and t < 17.0
	_haze.visible = t < 26.0
	_haze_mat.albedo_color.a = 1.0 - _ss(16.0, 25.0, t)
	var c2: Array = (cfg["sky"] as Dictionary)["clears"]
	_air(_ss(float(c2[0]), float(c2[1]), t))
	if air:
		air.apply(t)
		garden.apply(t)
		sky.apply(t)
	if _label:
		_label.modulate.a = _ss(LINE_AT, LINE_AT + LINE_FADE_S, t)


## The sky, fog and light for sky restore r (0 the smog lid .. 1 the planet's clean evening sky). The
## smoke lid (finish_air.gd) hangs in front of it: what it hides is ready when it tears.
func _air(r: float) -> void:
	if sky_director == null:
		return
	var sk: Dictionary = cfg["sky"]
	var dusk: float = _ss(float(sk["evening"][0]), float(sk["evening"][1]), t)
	sky_director.spin = SkyDirector.spin_for_local_time(lerpf(_hour, float(sk["hour_evening"]), dusk), _site_root.global_basis.y)
	sky_director.haze = 1.0 - r
	sky_director.clarity = r
	sky_director.clouds = lerpf(lerpf(CLOUDS_FROM, CLOUDS_TO, r), CLOUDS_EVENING, dusk)
	sky_director._cloud_t = 900.0 + t * 1.5
	var had_hour: bool = GameState.flags.has("time_of_day")
	var hour_was: Variant = GameState.flags.get("time_of_day")
	sky_director._apply_sphere()
	if had_hour:
		GameState.flags["time_of_day"] = hour_was
	else:
		GameState.flags.erase("time_of_day")
	_sky_mat.set_shader_parameter("solar_wind", Vector3.ZERO)  # no aurora over the four worlds
	# Under the lid: little sun gets through, and the air is thick and red-brown.
	var under: float = 1.0 - (air.opened(t) if air else r)
	_sun.light_energy *= lerpf(1.0, 0.34, under)
	if sky_director.companion:
		sky_director.companion.light_energy *= lerpf(1.0, 0.25, under)
	_env.ambient_light_energy *= lerpf(1.0, 0.95, under)
	if shot_at(t) == shot_named("sky"):  # low under the furnace, against the light: its near side stays readable
		_env.ambient_light_energy *= 1.45
	_env.fog_density *= lerpf(1.0, 1.5, under)
	_env.fog_light_color = _env.fog_light_color.lerp(Color(0.37, 0.2, 0.125), under * 0.85)
	_env.ambient_light_energy *= lerpf(1.0, 1.25, dusk)  # the first evening stays readable: it is the last picture
	_sky_mat.set_shader_parameter("fog_col", _env.fog_light_color)
	_sun.directional_shadow_max_distance = SHADOW_M[shot_at(t)] * (0.6 if low else 1.0)


static func _as_v3(v: Variant) -> Vector3:
	if v is Color:
		return Vector3((v as Color).r, (v as Color).g, (v as Color).b)
	return v as Vector3 if v is Vector3 else Vector3(0.5, 0.3, 0.2)


## Slow in, slow out: a move that starts and stops gently but keeps its pace in between.
static func _ease(u: float) -> float:
	u = clampf(u, 0.0, 1.0)
	return lerpf(u, u * u * (3.0 - 2.0 * u), 0.75)


func _camera() -> void:
	var i: int = shot_at(t)
	var s: Array = SHOTS[i]
	var start: float = float(s[1])
	var end: float = float(SHOTS[i + 1][1]) if i + 1 < SHOTS.size() else DURATION
	var k: float = _ease((t - start) / maxf(end - start, 0.01))
	if i == SHOTS.size() - 1:  # the last shot eases to rest and holds
		var u: float = clampf((t - start) / WIDE_SETTLE_S, 0.0, 1.0)
		k = 1.0 - (1.0 - u) * (1.0 - u)
	if Settings.reduced_motion:
		k = 1.0
	view((s[2] as Vector3).lerp(s[3], k), (s[4] as Vector3).lerp(s[5], k), lerpf(float(s[6]), float(s[7]), k))


## Puts the camera at `pos` looking at `look` (site metres). The shots do; the preview's
## --finish-cam does for look-dev.
func view(pos: Vector3, look: Vector3, fov: float) -> void:
	var xf := Transform3D(Basis.IDENTITY, pos).looking_at(look, Vector3.UP)
	camera.transform = _site_root.transform * _site.transform * xf
	camera.fov = fov


## The game's hook (planet/planets/anvil/hooks.gd, core/planet_hooks.gd "finish"): the film over
## the running game (finish_show.gd). The node it returns emits `finished` once, when the game has
## its screen and controls back.
static func hook(world: Node, ctx: Dictionary) -> Node:
	if not is_instance_valid(ctx.get("lumi")):
		return null  # nobody is there to see it: the director goes straight to the toast and the letter
	var show: Node = (load("res://planet/planets/anvil/finish_show.gd") as GDScript).new()
	show.name = "AnvilFinishShow"
	show.set("world", world)
	show.set("ctx", ctx)
	world.add_child(show)
	return show
