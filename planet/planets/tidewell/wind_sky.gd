extends Node
## The storm itself (wind_run.gd): the big wind's sky, sea, rain, sound and the rhythm of its gusts.
## Everything is laid over what the planet's own weather wrote this frame (process_priority: after
## SkyDirector, Rainfall and SphereWater) and is written again by them the frame after, so with
## `level`, `night` and `golden` at 0 nothing of it is left. The cloud cover in the save
## (SkyDirector.clouds, flags.orbit_clouds) is never touched, only what the sky shader is shown.
##
## Others set `level` 0..1 (how strong the storm is; it builds over about 25 s), `night` 0..1 (the sun
## goes down behind the clouds, by SkyDirector.film_sun: the clock and the save stay as they are) and
## `golden` 0..1 (the morning after: a low warm sun, washed air, a still sea). Read: `gust`, gust_in(),
## wind_dir(), `gust_coming`. Reduced motion: fainter rain, slower spray, no glow behind the clouds.
## The parts: wind_dome.gdshader (clouds), wind_sea.gdshader (swell), wind_streaks.gd (rain, spray).
## Numbers: wind_sky.json. Dev: --tw-wind-level=X, --tw-wind-night=X and --tw-wind-golden=X hold values.

## About 2.5 s before a gust begins.
signal gust_coming

const DIR: String = "res://planet/planets/tidewell/"
const SITE_POLL_S: float = 0.5
const TURN_AWAY: float = 0.3  # rad: how far an island's wind may lie off due east

static var _noise: ImageTexture

var run: Node3D
var level: float = 0.0
var night: float = 0.0
var golden: float = 0.0
var open: float = 1.0
var gust: float = 0.0
var _cfg: Dictionary = {}

var _to_gust: float = 0.0
var _gust_left: float = 0.0
var _told: bool = false

var _ramp: float = 0.0  # level, night and golden as far as they have come
var _ramp_to: float = 0.0
var _ramp_rate: float = 0.0
var _first: bool = true
var _k: float = 0.0
var _night: float = 0.0
var _golden: float = 0.0
var _air: float = 1.0  # 0 high above the ground and in space: no storm up there
var _sun_turn: float = 0.0  # film_sun, in turns
var _moved_sun: bool = false
var _turned: SkyDirector

var _on: bool = false
var _dome: MeshInstance3D
var _dome_mat: ShaderMaterial
var _streaks: Node3D
var _sea_mat: ShaderMaterial
var _base_sea_mat: ShaderMaterial
var _base_sea: ShaderMaterial  # the material of the base's sea the swell lies on now
var _base_swell: float = 0.0
var _look_base: bool = true
var _water: SphereWater
var _seen_sky: Vector3 = Vector3.ZERO
var _anchor: Vector3 = Vector3.ZERO
var _drift := Vector2.ZERO
var _glow_t: float = 0.0
var _glow_wait: float = 6.0
var _glow_dir := Vector3.UP
var _sounds: Array[Dictionary] = []  # {player, at: [db at level 0, at 1], gust: db}
var _site_wait: float = 0.0


func _init() -> void:
	name = "WindSky"
	process_priority = 40
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(DIR + "wind_sky.json"))
	_to_gust = float(_cfg["pause_low_s"][0]) * 0.5


## Another planet, the menu or the end of the game: nothing of it may stay behind.
func _exit_tree() -> void:
	_clear()
	if _moved_sun and is_instance_valid(_turned):
		_turned.film_sun = 0.0


func _process(delta: float) -> void:
	_held()
	_site_wait -= delta
	if _site_wait <= 0.0:
		_site_wait = SITE_POLL_S
		_look_base = true
		open = float(run.row(run.purpose().site).get("open", 1.0)) if run.purpose() != null else 1.0
	_beat(delta)
	_ease(delta)
	var sky: SkyDirector = run.world().get("sky_director") as SkyDirector
	var cam: Camera3D = get_viewport().get_camera_3d()
	if sky == null or not sky.sphere or sky.env == null or cam == null:
		return
	_turn_sun(sky, delta)
	if _k <= 0.0 and _golden <= 0.0:
		_clear()
		return
	_on = true
	var eye: Vector3 = cam.global_position
	var space: bool = sky.space_fn.is_valid() and bool(sky.space_fn.call())
	var high: float = eye.length() - sky.planet_radius
	var clear_air: float = 0.0 if space else 1.0 - smoothstep(float(_cfg["fade_high_m"][0]), float(_cfg["fade_high_m"][1]), high)
	_air = 0.0 if space else move_toward(_air, clear_air, delta)
	var k: float = _k * _air
	_rain(sky)
	_light(sky, k)
	_clouds(sky, cam, k, delta)
	_sea(sky, cam, k)
	var feet: Vector3 = run.lumi().global_position
	_streaks_node().call("drive", delta, eye, feet, wind_dir(feet), _rain_want() * _air, _blow() * _air, gust, sky.daylight)
	_sound(k)


## Dev flags hold the values against wind_run.gd's.
func _held() -> void:
	if DevHooks.has("tw-wind-level"):
		level = clampf(DevHooks.get_f("tw-wind-level", 1.0), 0.0, 1.0)
	if DevHooks.has("tw-wind-night"):
		night = clampf(DevHooks.get_f("tw-wind-night", 1.0), 0.0, 1.0)
	if DevHooks.has("tw-wind-golden"):
		golden = clampf(DevHooks.get_f("tw-wind-golden", 1.0), 0.0, 1.0)


# --- The wind -------------------------------------------------------------------------------------

## The way the wind blows to at a place, along the ground: from the west, a little turned from island
## to island. It never changes, because walls and lamps are set square to it (wind_work.gd).
func wind_dir(at: Vector3) -> Vector3:
	var up: Vector3 = at.normalized()
	var east: Vector3 = Vector3.UP.cross(up)
	if east.length_squared() < 0.0025:
		east = Vector3.RIGHT
	return east.slide(up).normalized().rotated(up, TURN_AWAY * sin(2.6 * (up.x + up.z) + 1.9 * up.y))


## Seconds until the next gust begins: 0 while one blows, INF while there is no wind.
func gust_in() -> float:
	if level <= 0.0:
		return INF
	return 0.0 if _gust_left > 0.0 else _to_gust


func _beat(delta: float) -> void:
	var out: float = float(_cfg["gust_out_s"])
	if level <= 0.0:
		_gust_left = 0.0
		_told = false
		_to_gust = maxf(_to_gust, float(_cfg["pause_low_s"][0]) * 0.5)
		gust = move_toward(gust, 0.0, delta / out)
		return
	if _gust_left > 0.0:
		_gust_left = maxf(0.0, _gust_left - delta)
		if _gust_left <= 0.0:
			_to_gust = _pause()
			_told = false
	else:
		_to_gust -= delta
		if not _told and _to_gust <= float(_cfg["gust_warn_s"]):
			_told = true
			gust_coming.emit()
		if _to_gust <= 0.0:
			_gust_left = randf_range(float(_cfg["gust_s"][0]), float(_cfg["gust_s"][1]))
	if _gust_left > out:
		gust = move_toward(gust, 1.0, delta / float(_cfg["gust_in_s"]))
	else:
		gust = move_toward(gust, 0.0, delta / out)


## Calm from the end of a gust to the start of the next: shorter in a stronger wind and on an open island.
func _pause() -> float:
	var hard: float = clampf(maxf(level, open * 0.5), 0.0, 1.0)
	var calm: Array = _cfg["pause_low_s"]
	var wild: Array = _cfg["pause_high_s"]
	return randf_range(lerpf(calm[0], wild[0], hard), lerpf(calm[1], wild[1], hard))


# --- How far it has come --------------------------------------------------------------------------

func _ease(delta: float) -> void:
	if not is_equal_approx(level, _ramp_to):
		if level < _ramp_to:  # the same pace also when the night lets it down bit by bit (wind_watch.gd)
			_ramp_rate = 1.0 / float(_cfg["clear_s"])
		else:
			_ramp_rate = absf(level - _ramp) / float(_cfg["first_s" if _first else "night_s" if level >= 1.0 else "build_s"])
		_ramp_to = level
	_first = false
	_ramp = move_toward(_ramp, level, delta * _ramp_rate)
	_k = _soft(_k, _ramp, delta)
	_night = _soft(_night, night, delta / float(_cfg["sun_s"]))
	_golden = _soft(_golden, golden, delta / float(_cfg["sun_s"] if golden > 0.0 else _cfg["day_s"]))


## Toward `to` without a corner at either end; there in the end, not only nearly.
static func _soft(now: float, to: float, delta: float) -> float:
	return move_toward(lerpf(now, to, 1.0 - exp(-delta * 0.6)), to, delta * 0.004)


func _rain_want() -> float:
	var from: Array = _cfg["rain_level"]
	return smoothstep(float(from[0]), float(from[1]), _k) * (1.0 - _golden)


## How much goes with the wind along the ground.
func _blow() -> float:
	return clampf(_k * float(_cfg["blow_steady"]) + gust * lerpf(0.35, 1.0, _k), 0.0, 1.0) * smoothstep(0.0, 0.06, _k)


# --- Sun, light and air ---------------------------------------------------------------------------

## The hour the sky shows: the sun's and moon's directions only, always the shorter way round.
func _turn_sun(sky: SkyDirector, delta: float) -> void:
	if night <= 0.0 and golden <= 0.0 and not _moved_sun:
		return
	_moved_sun = true
	_turned = sky
	var local: Vector3 = (sky.sky_frame.transposed() * run.lumi().global_position).normalized()
	var goal: float = _turn_to(sky, local, float(_cfg["night_sun_deg"]), 1.0) * night
	goal = lerpf(goal, _turn_to(sky, local, float(_cfg["golden_sun_deg"]), -1.0), golden)
	var left: float = wrapf(goal - _sun_turn, -0.5, 0.5)
	var step: float = left * (1.0 - exp(-delta / float(_cfg["sun_ease_s"] if night > 0.0 or golden > 0.0 else _cfg["day_ease_s"])))
	var most: float = delta * float(_cfg["sun_turns_per_s"])
	_sun_turn = wrapf(_sun_turn + clampf(step, -most, most), -0.5, 0.5)
	if night <= 0.0 and golden <= 0.0 and absf(left) < 0.0004:
		_sun_turn = 0.0
		_moved_sun = false
	sky.film_sun = _sun_turn * TAU


## Turns from the clock's hour to the one with the sun `deg` over the horizon, in the evening
## (part 1) or the morning (part -1); midnight or noon where it never stands there.
static func _turn_to(sky: SkyDirector, local: Vector3, deg: float, part: float) -> float:
	var decl: float = SkyDirector.SPHERE_DECL
	var flat: float = maxf(cos(asin(clampf(local.y, -1.0, 1.0))) * cos(decl), 0.001)
	var hour: float = acos(clampf((sin(deg_to_rad(deg)) - local.y * sin(decl)) / flat, -1.0, 1.0))
	return wrapf(0.5 + part * hour / TAU - SkyDirector.local_time_at(sky.spin, local), -0.5, 0.5)


## A real shower where the planet's own weather has none, through Rainfall: its bed of sound, the wet
## ground and the dimmer sun come with it. None on the golden morning.
func _rain(sky: SkyDirector) -> void:
	var fall: Rainfall = run.world().get_node_or_null("Rainfall") as Rainfall
	if fall == null:
		return
	var want: float = _rain_want()
	if want > 0.0:
		fall.amount = maxf(fall.amount, want)
	if _golden > 0.0:
		fall.amount = minf(fall.amount, 1.0 - _golden)
	if want > 0.0 and fall.drops != null and fall.drops.visible and sky.fog_scale >= 1.0:
		var mat: StandardMaterial3D = (fall.drops.mesh as QuadMesh).material as StandardMaterial3D
		mat.albedo_color.a *= 1.0 - smoothstep(0.0, 0.2, want)  # the driven rain takes the place of the straight one


func _light(sky: SkyDirector, k: float) -> void:
	var env: Environment = sky.env
	var day: float = sky.daylight
	var grey: float = smoothstep(0.0, 1.0, k) * 0.45 + k * 0.55
	var gold: float = _golden * (1.0 - k) * _air
	var fog: Color = _tone("fog", day)
	env.fog_light_color = env.fog_light_color.lerp(fog, grey * 0.92)
	env.fog_density = lerpf(env.fog_density, float(_cfg["fog_density"]) * sky.fog_scale, k * k * 0.75 + k * 0.25)
	env.fog_density *= 1.0 - 0.45 * gold
	env.fog_sun_scatter *= 1.0 - grey
	env.ambient_light_color = env.ambient_light_color.lerp(_tone("ambient", day), grey * 0.8)
	env.ambient_light_energy *= lerpf(1.0, lerpf(float(_cfg["fill_night"]), float(_cfg["fill_day"]), day), grey)
	env.tonemap_exposure *= lerpf(1.0, lerpf(float(_cfg["exposure_night"]), float(_cfg["exposure_day"]), day), grey)
	env.adjustment_saturation *= 1.0 - 0.2 * grey * day
	sky.sun.light_color = sky.sun.light_color.lerp(Color(0.8, 0.9, 0.94), grey * 0.85)
	sky.sun.light_energy *= 1.0 - float(_cfg["sun_dim"]) * grey
	sky.companion.light_energy *= 1.0 - float(_cfg["sun_dim"]) * grey
	sky.moon.light_energy *= 1.0 - float(_cfg["moon_dim"]) * grey
	var shader: ShaderMaterial = sky.sky_shader
	shader.set_shader_parameter("fog_col", env.fog_light_color)
	var cover: float = lerpf(sky.clouds, maxf(sky.clouds, 0.95), smoothstep(0.0, 0.5, k))
	shader.set_shader_parameter("clouds", lerpf(cover, minf(cover, float(_cfg["golden_clouds"])), gold))
	if gold > 0.0:
		shader.set_shader_parameter("haze", sky.haze * (1.0 - 0.7 * gold))


## A colour of wind_sky.json by day and by night.
func _tone(key: String, day: float) -> Color:
	return _col(_cfg[key + "_night"]).lerp(_col(_cfg[key + "_day"]), day)


static func _col(a: Array) -> Color:
	return Color(a[0], a[1], a[2])


# --- Clouds ---------------------------------------------------------------------------------------

func _clouds(sky: SkyDirector, cam: Camera3D, k: float, delta: float) -> void:
	if _dome == null:
		_make_dome()
	_dome.visible = k > 0.003
	if not _dome.visible:
		return
	var eye: Vector3 = cam.global_position
	_dome.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * cam.far * 0.8), eye)
	_drift = (_drift + Vector2(float(_cfg["cloud_drift"]) * lerpf(0.35, 1.0, k) * delta, 0.0)).posmod(2000.0)
	_glow(k, eye, delta)
	_dome_mat.set_shader_parameter("strength", k)
	_dome_mat.set_shader_parameter("day", sky.daylight)
	_dome_mat.set_shader_parameter("rain", _rain_want())
	_dome_mat.set_shader_parameter("drift", _drift)
	_dome_mat.set_shader_parameter("up_dir", eye.normalized())
	_dome_mat.set_shader_parameter("wind", wind_dir(eye))
	_dome_mat.set_shader_parameter("horizon_col", sky.env.fog_light_color)


func _make_dome() -> void:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.seed = 12
		n.frequency = 0.018
		n.fractal_octaves = 4
		var img: Image = n.get_seamless_image(256, 256)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	_dome_mat = ShaderMaterial.new()
	_dome_mat.shader = load(DIR + "wind_dome.gdshader")
	_dome_mat.render_priority = Material.RENDER_PRIORITY_MIN  # behind the beam, the rain and all else see-through
	_dome_mat.set_shader_parameter("noise_tex", _noise)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 32
	ball.rings = 16
	_dome = MeshInstance3D.new()
	_dome.name = "WindDome"
	_dome.mesh = ball
	_dome.material_override = _dome_mat
	_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dome.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(_dome)


## Far lightning without the flash: one soft light behind the clouds, two seconds up and two down.
func _glow(k: float, eye: Vector3, delta: float) -> void:
	var bright: float = 0.0
	if Settings.reduced_motion or k < float(_cfg["glow_level"]):
		_glow_t = 0.0
	elif _glow_t > 0.0:
		_glow_t = maxf(0.0, _glow_t - delta)
		var s: float = sin(PI * _glow_t / float(_cfg["glow_s"]))
		bright = s * s * float(_cfg["glow"])
	else:
		_glow_wait -= delta
		if _glow_wait <= 0.0:
			_glow_wait = randf_range(float(_cfg["glow_pause_s"][0]), float(_cfg["glow_pause_s"][1]))
			_glow_t = float(_cfg["glow_s"])
			var up: Vector3 = eye.normalized()
			_glow_dir = (wind_dir(eye).rotated(up, randf() * TAU) + up * randf_range(0.12, 0.3)).normalized()
	_dome_mat.set_shader_parameter("glow", Vector4(_glow_dir.x, _glow_dir.y, _glow_dir.z, bright))


# --- Sea ------------------------------------------------------------------------------------------

## The swell lies over both seas near Lumi: the open water (SphereWater) and the one that belongs to
## the base he is at (sites.gd), whose own small swell rests under it.
func _sea(sky: SkyDirector, cam: Camera3D, k: float) -> void:
	if _water == null:
		var found: Array[Node] = run.world().find_children("*", "SphereWater", true, false)
		_water = found[0] as SphereWater if not found.is_empty() else null
	if _sea_mat == null:
		_sea_mat = _swell(float(_cfg["swell_m"]))
		_base_sea_mat = _swell(float(_cfg["base_swell_m"]))
		_base_sea_mat.set_shader_parameter("base_sea", true)
	var eye: Vector3 = cam.global_position
	if _anchor.distance_to(eye) > float(_cfg["anchor_m"]):
		_anchor = eye.normalized() * sky.planet_radius
		var on: Vector3 = wind_dir(_anchor)
		for m: ShaderMaterial in [_sea_mat, _base_sea_mat]:
			m.set_shader_parameter("anchor", _anchor)
			m.set_shader_parameter("wind", on)
			m.set_shader_parameter("side", _anchor.normalized().cross(on))
	for m: ShaderMaterial in [_sea_mat, _base_sea_mat]:
		m.set_shader_parameter("strength", k)
		for key: String in ["trough", "crest", "foam"]:
			m.set_shader_parameter(key + "_col", _tone(key, sky.daylight))
	_cover_base(k)
	var open_sea: ShaderMaterial = _water.get("_mat") if _water != null else null
	if open_sea != null:
		open_sea.next_pass = _sea_mat if k > 0.01 else null
		_mirror(sky, cam, open_sea, k)


func _swell(lift_m: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + "wind_sea.gdshader")
	m.set_shader_parameter("lift_m", lift_m)
	return m


func _cover_base(k: float) -> void:
	var sea: ShaderMaterial = _base_sea
	if _look_base:
		_look_base = false
		var site: SitePrefab = run.purpose().sm.prefab(run.purpose().site) if run.purpose() != null else null
		var plate: MeshInstance3D = site.find_child("SiteSea", true, false) as MeshInstance3D if site != null else null
		sea = plate.material_override as ShaderMaterial if plate != null else null
	if sea != _base_sea:
		_uncover_base()
		_base_sea = sea
		if sea != null:
			_base_swell = float(sea.get_shader_parameter("swell_amp"))
			for key: String in ["near_tex", "near_size", "sea_y"]:
				_base_sea_mat.set_shader_parameter(key, sea.get_shader_parameter(key))
	if sea != null:
		sea.next_pass = _base_sea_mat if k > 0.01 else null
		sea.set_shader_parameter("swell_amp", _base_swell * (1.0 - smoothstep(0.0, 0.1, k)))


func _uncover_base() -> void:
	if _base_sea != null:
		_base_sea.next_pass = null
		_base_sea.set_shader_parameter("swell_amp", _base_swell)
	_base_sea = null


## The calm water, the far sea and the wet streets mirror the storm's sky, not the blue one. SphereWater
## writes their colours five times a second: each time it has, they are written over once.
func _mirror(sky: SkyDirector, cam: Camera3D, base: ShaderMaterial, k: float) -> void:
	var now: Variant = base.get_shader_parameter("sky_zen")
	if not now is Vector3 or (now as Vector3).is_equal_approx(_seen_sky):
		return
	var p: Dictionary = SphereWater.sky_params(sky.sky_shader, cam)
	var low: Color = _tone("fog", sky.daylight)
	var high: Color = _tone("mirror", sky.daylight)
	p["sky_hor"] = (p["sky_hor"] as Vector3).lerp(Vector3(low.r, low.g, low.b), k * 0.9)
	p["sky_zen"] = (p["sky_zen"] as Vector3).lerp(Vector3(high.r, high.g, high.b), k * 0.9)
	p["sun_vis"] = float(p["sun_vis"]) * (1.0 - k)
	p["moon_vis"] = float(p["moon_vis"]) * (1.0 - 0.85 * k)
	for m: ShaderMaterial in [base] + _water.streamer_mats:
		for key: String in p:
			m.set_shader_parameter(key, p[key])
	SphereWater._sync_streets(p)
	_seen_sky = p["sky_zen"]


# --- Sound ----------------------------------------------------------------------------------------

func _sound(k: float) -> void:
	if _sounds.is_empty() and k > 0.0:
		for row: Dictionary in _cfg["sounds"]:
			if not ResourceLoader.exists(str(row["file"])):
				continue
			var s: AudioStreamOggVorbis = (load(str(row["file"])) as AudioStreamOggVorbis)
			s.loop = true
			var p := AudioStreamPlayer.new()
			p.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "SFX"
			p.stream = s
			p.pitch_scale = float(row["pitch"])
			p.volume_db = -80.0
			add_child(p)
			_sounds.append({"player": p, "row": row})
	for e: Dictionary in _sounds:
		var row: Dictionary = e["row"]
		var p: AudioStreamPlayer = e["player"]
		var gain: float = smoothstep(0.0, 1.0, k * float(row["steady"]) + gust * _air * float(row["gust"]) * lerpf(0.45, 1.0, k))
		if gain <= 0.001:
			if p.playing:
				p.stop()
			continue
		AudioVol.set_db(p, float(row["db"]) + linear_to_db(gain))
		if not p.playing and not Audio.holds(p):
			p.play(randf() * p.stream.get_length() * 0.9)


# --- Off again ------------------------------------------------------------------------------------

func _streaks_node() -> Node3D:
	if _streaks == null:
		_streaks = (load(DIR + "wind_streaks.gd") as GDScript).new()
		_streaks.call("setup", _cfg)
		add_child(_streaks)
	return _streaks


## The planet's own weather again: what hangs on shared things is taken off, the rest is freed.
func _clear() -> void:
	if not _on:
		return
	_on = false
	_uncover_base()
	if is_instance_valid(_water):
		var base: ShaderMaterial = _water.get("_mat")
		if base != null:
			base.next_pass = null
	for e: Dictionary in _sounds:
		(e["player"] as AudioStreamPlayer).stop()
		(e["player"] as Node).queue_free()
	_sounds.clear()
	for n: Node in [_dome, _streaks]:
		if is_instance_valid(n):
			n.queue_free()
	_dome = null
	_streaks = null
	_seen_sky = Vector3.ZERO
