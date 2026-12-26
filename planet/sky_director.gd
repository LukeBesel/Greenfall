class_name SkyDirector
extends Node
## Day/night cycle and the planet's haze. The sun stays high through most of the day so play
## areas are sunlit; nights are moonlit (bright, cool) with stars. Haze (dust in the air) lifts
## as the planet is restored and as air scrubbers run: the sky shifts from dusty to clear blue.

const DAY_LENGTH_S: float = 1200.0  # one full day in game seconds

var env: Environment
var sun: DirectionalLight3D
var moon: DirectionalLight3D
var sky_mat: PhysicalSkyMaterial
var world: Node
var time_of_day: float = 0.3  # 0 = midnight, 0.25 = sunrise, 0.5 = noon
var haze: float = 1.0          # 1 = Act 1 dusty, 0 = fully clear
var frozen: bool = false
## Hooks for the Future Layer (planet/future_layer.gd): a restored district clears its own air
## (added to the haze reduction) and tints the night fog toward its aurora (rgb, a = strength).
var clear_bonus: float = 0.0
var night_tint := Color(0, 0, 0, 0)
## [biomes] Frontier colour grade (data/frontiers.json "grade") and a sandstorm amount 0..1
## (planet/frontier_district.gd). The grade eases off as the district is restored (grade_amt).
var grade: Dictionary = {}
var grade_amt: float = 1.0
var storm: float = 0.0
## [v10guide] Critic 23: the opening film's dead, dusty planet had a clear blue sky with white
## clouds wherever the camera looked up (the falling pod at 77.5 s). While the film plays on the
## globe it sets this: the sky dome (and only the dome: the film's light stays) is dusted ochre as
## by `storm`. 0 in play.
var film_dust: float = 0.0
## [film-gold] The opening film's own hour on the planet: radians added to the spin for the suns'
## and the moon's direction only (the clock, time_of_day and the save are untouched). The film
## sets it for a low golden morning sun and eases it back to 0 by its last frame. 0 in play.
var film_sun: float = 0.0
## [worlds2] Long Nights (systems/world_look.gd): how much darker nights are, 0..1.
var night_dark: float = 0.0
## [worlds2] The binary star (planet/binary_sun.gd): the companion's disc and warm fill light.
var binary: BinarySun


func setup(p_env: Environment, p_sun: DirectionalLight3D) -> void:
	env = p_env
	sun = p_sun
	sky_mat = env.sky.sky_material as PhysicalSkyMaterial
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.72, 1.0)
	moon.light_energy = 0.0
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 50.0
	add_child(moon)
	_stars_img = _star_image()  # [vqa2] stars fade with the sun (see _apply_stars)
	_stars_tex = ImageTexture.create_from_image(_stars_img)
	sky_mat.night_sky = _stars_tex
	binary = BinarySun.new()  # [worlds2] every planet sees both suns
	binary.name = "BinarySun"
	add_child(binary)
	binary.setup(current_planet_id(), sky_mat)
	time_of_day = float(GameState.flags.get("time_of_day", 0.32))


## [worlds2] The planet this sky belongs to (data/solar_system.json ids): Verdance, or the current
## world's planet / world type.
static func current_planet_id() -> String:
	if PlanetCfg.current != "":  # [v7planet] on a globe, the globe's planet (its suns, data/solar_system.json)
		return PlanetCfg.current
	if CradleMode.profile.is_empty() or CradleMode.current_index() <= 0:
		return "verdance"
	var pid: String = WorldLook.planet_id()
	return pid if pid != "" else str(CradleMode.current_world().get("type", "verdance"))


## [vqa2] Night sky: sparse stars on a near-black sky. PhysicalSkyMaterial adds `night_sky`
## under the sun too (multiplied by the reddish extinction), so the stars showed in the day sky
## as faint orange/tan dots. The texture is scaled by how dark it is, in a few steps (only the
## 2600 star pixels are rewritten when the step changes).
const STAR_STEPS: int = 6
const SKY_BASE := Color(0.004, 0.006, 0.012)
var _stars_img: Image
var _stars_tex: ImageTexture
var _stars_step: int = -1
var _star_px := PackedInt32Array()  # x, y pairs
var _star_col := PackedColorArray()


static func star_level(sun_up: float) -> float:
	return 1.0 - smoothstep(0.0, 0.35, sun_up)


func _star_image() -> Image:
	var img := Image.create(1024, 512, false, Image.FORMAT_RGB8)
	img.fill(SKY_BASE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 2600:
		var b: float = pow(rng.randf(), 4.0)
		var c := Color(0.6 + b * 0.4, 0.65 + b * 0.35, 0.8 + b * 0.2) * (0.25 + b * 0.9)
		var x: int = rng.randi() % 1024
		var y: int = rng.randi() % 512
		_star_px.append(x)
		_star_px.append(y)
		_star_col.append(c)
		img.set_pixel(x, y, c)
	return img


func _apply_stars(level: float) -> void:
	if _stars_tex == null:
		return
	var step: int = clampi(roundi(level * STAR_STEPS), 0, STAR_STEPS)
	if step == _stars_step:
		return
	_stars_step = step
	var k: float = float(step) / STAR_STEPS
	for i: int in _star_col.size():
		_stars_img.set_pixel(_star_px[i * 2], _star_px[i * 2 + 1], SKY_BASE.lerp(_star_col[i], k) if k > 0.0 else SKY_BASE)
	_stars_tex.update(_stars_img)


func _process(delta: float) -> void:
	if env == null:
		return
	if sphere:  # [orbE] the round planet: its own clock (the spin), lights and sky shader
		_process_sphere(delta)
		return
	if not frozen:
		# [late] Long Nights; [buddy] longer days and quicker nights until Glim is found
		time_of_day = fmod(time_of_day + delta / DAY_LENGTH_S * CradleMode.day_speed(time_of_day) * Glim.clock_mult(time_of_day), 1.0)
		GameState.flags["time_of_day"] = time_of_day
	if world and world.get("planet") != null:
		var target: float = 1.0 - clampf(world.planet.restored_fraction() * 8.0 + float(GameState.stats.get("air_filtered", 0.0)) * 0.0005 + clear_bonus, 0.0, 0.85)
		haze = lerpf(haze, target, clampf(delta * 0.2, 0.0, 1.0))
	_apply()


func _apply() -> void:
	if sphere:  # [orbE] photo mode and dev hooks call _apply() after setting time_of_day / haze
		_apply_sphere()
		return
	# Sun path: rises at 0.25, sets at 0.75; kept high at midday (max elevation ~70 deg).
	var day_t: float = (time_of_day - 0.25) / 0.5
	var elev: float = sin(clampf(day_t, 0.0, 1.0) * PI) * 70.0
	sun.rotation_degrees = Vector3(-maxf(elev, -10.0), -30.0 + day_t * 60.0, 0.0)
	var sun_up: float = smoothstep(0.0, 12.0, elev)
	sun.light_energy = 3.0 * sun_up
	sun.visible = sun_up > 0.01
	sun.light_color = Color(1.0, 0.7, 0.45).lerp(Color(1.0, 0.93, 0.8), smoothstep(8.0, 40.0, elev))
	# Moon: opposite side of the sky, bright enough to keep playing.
	var night_t: float = fmod(time_of_day + 0.25, 1.0) / 0.5
	var m_elev: float = sin(clampf(night_t, 0.0, 1.0) * PI) * 60.0
	moon.rotation_degrees = Vector3(-maxf(m_elev, -10.0), 150.0 - night_t * 60.0, 0.0)
	moon.light_energy = 0.55 * smoothstep(0.0, 10.0, m_elev) * (1.0 - sun_up)
	var lift: float = night_lift() * (1.0 - sun_up)  # [buddy] brighter early nights
	if lift > 0.0:
		# A low moon still lights the street a little (no "pitch black" between moonset and dawn).
		moon.light_energy = maxf(moon.light_energy, 0.2 * (1.0 - sun_up)) + 0.4 * lift * smoothstep(-5.0, 10.0, m_elev)
		moon.light_color = Color(0.62, 0.72, 1.0).lerp(Color(0.78, 0.84, 1.0), lift * 0.6)
	moon.visible = moon.light_energy > 0.01
	_apply_stars(star_level(sun_up))  # [vqa2]
	# Haze drives sky scattering, fog and saturation.
	sky_mat.turbidity = lerpf(3.0, 6.0, haze)
	sky_mat.mie_coefficient = lerpf(0.003, 0.006, haze)
	# Dusty but sunlit: the haze is warm and golden, the sky above it still clearly blue.
	sky_mat.rayleigh_color = Color(0.24, 0.48, 0.98).lerp(Color(0.3, 0.47, 0.9), haze)
	sky_mat.mie_color = Color(1.0, 0.92, 0.84).lerp(Color(1.0, 0.86, 0.7), haze)
	env.fog_density = lerpf(0.0010, 0.0022, haze)
	env.fog_light_color = Color(0.72, 0.82, 1.0).lerp(Color(0.98, 0.88, 0.76), haze * sun_up * 0.7)
	if night_tint.a > 0.0:
		env.fog_light_color = env.fog_light_color.lerp(Color(night_tint.r, night_tint.g, night_tint.b), night_tint.a * (1.0 - sun_up))
	env.volumetric_fog_density = lerpf(0.0015, 0.0045, haze)
	env.volumetric_fog_albedo = Color(0.88, 0.91, 0.96).lerp(Color(0.97, 0.92, 0.86), haze)
	env.adjustment_saturation = lerpf(1.28, 1.22, haze)
	env.adjustment_contrast = 1.1
	env.ambient_light_energy = lerpf(0.55, 1.25 if env.sdfgi_enabled else 1.7, maxf(sun_up, 0.35))
	env.tonemap_exposure = lerpf(1.6, 1.3, sun_up)
	if lift > 0.0:  # [buddy] more ambient and exposure at night; the sky stays dark and starry
		env.ambient_light_energy *= 1.0 + 0.45 * lift
		env.tonemap_exposure *= 1.0 + 0.2 * lift
	if not grade.is_empty() or storm > 0.0:
		_apply_grade(sun_up)
	if night_dark > 0.0:  # [worlds2] Long Nights: a dimmer moon, less ambient, a darker sky
		var nd: float = clampf(night_dark, 0.0, 1.0) * (1.0 - sun_up)
		moon.light_energy *= 1.0 - 0.45 * nd
		env.ambient_light_energy *= 1.0 - 0.4 * nd
		env.tonemap_exposure *= 1.0 - 0.22 * nd
		sky_mat.energy_multiplier = 1.0 - 0.5 * nd
	if binary:  # [worlds2] the companion sun follows the primary; orbit-scaled energies
		binary.update(sun, sun_up)


## [buddy] How much early nights are lifted (moon, ambient, exposure): full until Glim (the
## lantern bot) is found, then a gentler lift that stays (nights are moody, never unreadable).
## --night-classic turns it off (before/after renders).
static func night_lift() -> float:
	if DevHooks.has("night-classic"):
		return 0.0
	return 1.0 if not Glim.is_found() else float(SolarSystem.globe_day(current_planet_id())["night_lift_found"])


## [biomes] Blend the frontier grade over the computed sky and fog; then the storm on top.
func _apply_grade(_sun_up: float) -> void:
	var a: float = clampf(grade_amt, 0.0, 1.0)
	if not grade.is_empty():
		var fog: Color = _col(grade.get("fog", []), env.fog_light_color)
		env.fog_light_color = env.fog_light_color.lerp(fog, float(grade.get("fog_amt", 0.5)) * a)
		env.fog_density *= lerpf(1.0, float(grade.get("fog_mult", 1.0)), a)
		env.volumetric_fog_density *= lerpf(1.0, float(grade.get("fog_mult", 1.0)), a)
		env.volumetric_fog_albedo = env.volumetric_fog_albedo.lerp(fog, float(grade.get("fog_amt", 0.5)) * a * 0.7)
		var sk: float = float(grade.get("sky_amt", 0.5)) * a
		sky_mat.rayleigh_color = sky_mat.rayleigh_color.lerp(_col(grade.get("rayleigh", []), sky_mat.rayleigh_color), sk)
		sky_mat.mie_color = sky_mat.mie_color.lerp(_col(grade.get("mie", []), sky_mat.mie_color), sk)
		env.adjustment_saturation *= lerpf(1.0, float(grade.get("sat", 1.0)), a)
		env.tonemap_exposure *= lerpf(1.0, float(grade.get("exposure", 1.0)), a)
		# [biomes2] Absolute haze targets (clearer air than the planet's dusty default), a sun
		# tint, and optional low-lying height fog (the Sunken City's mist over the water). These
		# hold as the district is restored (the planet haze only lowers them further).
		var keep: float = clampf(grade_amt + 0.6, 0.0, 1.0)
		if grade.has("fog_density"):
			env.fog_density = minf(env.fog_density, lerpf(env.fog_density, float(grade["fog_density"]), keep))
		if grade.has("vol_density"):
			env.volumetric_fog_density = minf(env.volumetric_fog_density, lerpf(env.volumetric_fog_density, float(grade["vol_density"]), keep))
		if grade.has("turbidity"):
			sky_mat.turbidity = lerpf(sky_mat.turbidity, float(grade["turbidity"]), keep)
			sky_mat.mie_coefficient = lerpf(sky_mat.mie_coefficient, float(grade.get("mie_coef", 0.0028)), keep)
		if grade.has("fog_sky"):
			env.fog_sky_affect = float(grade["fog_sky"])
			env.volumetric_fog_sky_affect = float(grade["fog_sky"]) * 0.6
		# Aerial perspective: distant land takes the sky's own colour (blue over the dunes, cold
		# over the ice) instead of a flat grey wash, the way clear air looks.
		env.fog_aerial_perspective = float(grade.get("aerial", 0.0)) * keep
		if grade.has("contrast"):
			env.adjustment_contrast = float(grade["contrast"])
		if grade.has("sun"):
			sun.light_color = sun.light_color.lerp(_col(grade["sun"], sun.light_color), 0.6 * keep)
		var hf: Array = grade.get("height_fog", [])
		if hf.size() >= 2:
			env.fog_height = float(hf[0])
			env.fog_height_density = float(hf[1]) * keep
	if storm > 0.0:
		var st: float = clampf(storm, 0.0, 1.0)
		var dust := Color(0.78, 0.6, 0.4)
		env.fog_light_color = env.fog_light_color.lerp(dust, st * 0.85)
		env.fog_density = lerpf(env.fog_density, 0.028, st)
		env.volumetric_fog_density = lerpf(env.volumetric_fog_density, 0.03, st)
		env.volumetric_fog_albedo = env.volumetric_fog_albedo.lerp(dust, st)
		sun.light_energy *= 1.0 - 0.55 * st
		sky_mat.mie_coefficient = lerpf(sky_mat.mie_coefficient, 0.05, st)
		sky_mat.mie_color = sky_mat.mie_color.lerp(dust, st)
		env.adjustment_saturation *= 1.0 - 0.15 * st


static func _col(a: Variant, fallback: Color) -> Color:
	if a is Array and (a as Array).size() >= 3:
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return fallback


# --- [orbE] Round planet (--orbit) ------------------------------------------------------
## On a globe the suns are fixed in space and the planet turns (owner: real day and night sides),
## so `spin` (the rotation phase) is the clock and time_of_day is the local time under the
## player: walking a quarter of the way round moves the clock by six hours. The sky is the
## world-space shader planet/orbit/orbit_sky.gdshader, whose zenith is the local up under the
## camera (a PhysicalSkyMaterial cannot follow a local up: the cloud renders were black).
## - The binary-sun look: the primary carries the shadows; the companion (size, colour, energy and
##   separation from BinarySun.suns_for) is a warm unshadowed fill, its disc drawn by the shader.
## - Nights stay readable: a full moon sits opposite the suns (cool light with shadows), the sky
##   stays deep blue with stars, ambient and exposure lift (night_lift), Glim carries the local light.
## - Weather: haze lifts as the planet is cleaned; a cloud deck anchored to the planet drifts and
##   its cover changes every few minutes; storm and Long Nights work as in the flat sky.
## Writing time_of_day (photo mode, --time) moves the planet so that the player's spot gets it.

const MOON_KEY := Color(0.62, 0.71, 0.85)
const SPHERE_DECL: float = 0.25   # the suns' declination (rad)
const SPHERE_DAY_S: float = 2160.0  # one turn of the planet at speed 1: 36 min (data/solar_system.json globe_day)

var sphere: bool = false
var sky_shader: ShaderMaterial
var companion: DirectionalLight3D
var spin: float = 0.0
var day_period_s: float = SPHERE_DAY_S
var planet_radius: float = 1840.0
var player_fn: Callable  # () -> Vector3: the player's world position (local time, light)
var eye_fn: Callable     # () -> Vector3: the camera position (sky zenith, cloud deck)
var space_fn: Callable   # () -> bool: seen from orbit (black space)
var clean_fn: Callable   # () -> float: 0..1 cleaned share of the planet (haze lifts)
var air_fn: Callable  # (env, sun, sky_shader): the planet's own weather over the hour's light (planet/weather/planet_weather.gd)
var local_clean_fn: Callable  # () -> float: 0..1 cleaned share of the land round the player (planet/local_air.gd)
var rain: float = 0.0  # 0..1 a shower over the player (planet/rainfall.gd): a dimmer sun, softer far land
var snow: float = 0.0  # 0..1 a flurry on Rime. Never wets the ground or sounds like rain.
var fog_scale: float = 1.0  # set by the view: Command height wants thinner fog
var clouds: float = 0.35  # cloud cover 0..1
var daylight: float = 1.0  # 0 night .. 1 day under the player
var weather_frozen: bool = false  # renders and tests: cloud cover stays put
var _suns: Dictionary = {}
var _shadow_blur: float = 1.0
# Fractional solar rotations accumulated by play. Walking around the globe
# or changing the camera clock must not reroll a night's display.
var _sky_turns := 0.0
var _sky_world := "verdance"
var _cloud_t: float = 0.0
const CLOUD_T_WRAP: float = 21.0 * 512.0  # [O060] 10,752 s
var _cloud_target: float = 0.35
var _weather_t: float = 120.0
var weather_grace: float = 0.0  # active seconds of clear sky after a landing
var _tod_out: float = -1.0
var _clean: float = 0.0
var _clean_t: float = 0.0
## [sky] How far the whole planet has come back (0..1, clarity_of the cleaned share). The haze lifts
## within the first tenth of the planet; clarity carries the sky on from there to the end: a deeper
## blue, whiter clouds, crisper suns, more stars and the galaxy at night, clearer far land.
var clarity: float = 0.0
var _clarity_seen: bool = false
## [sky] The planet's own sky (data/globe_skies/<planet id>.json): shader colours and features,
## light tints and weather. Each planet overrides only its own keys.
var planet_sky: Dictionary = {}
## [sky] A weather dust storm (planet weather storm_chance), added to `storm` (frontier / film).
var weather_storm: float = 0.0
var _storm_target: float = 0.0
## The same from a planet's own storm (PlanetWeather, Ochre's sand).
var spell_storm: float = 0.0


## Sphere mode setup. Set player_fn / eye_fn (and optionally space_fn, clean_fn) first. The clock
## comes back from the save (flags.orbit_spin) unless `start_local_time` >= 0 forces the local time.
func setup_sphere(p_env: Environment, p_sun: DirectionalLight3D, p_sky: ShaderMaterial, radius_m: float, start_local_time: float = -1.0) -> void:
	sphere = true
	env = p_env
	sun = p_sun
	_shadow_blur = sun.shadow_blur
	sky_shader = p_sky
	sky_shader.set_shader_parameter("world_to_stars", sky_frame.transposed())
	planet_radius = radius_m
	sky_shader.set_shader_parameter("planet_r", radius_m)
	moon = DirectionalLight3D.new()
	moon.name = "Moon"
	moon.light_color = MOON_KEY  # [light] the art direction's moon key (#9fb4d8)
	moon.light_energy = 0.0
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 50.0
	moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(moon)
	_suns = BinarySun.suns_for(current_planet_id())
	_sky_world = current_planet_id()
	_sky_turns = float(GameState.flags.get("sky_turns_"+_sky_world,0.0))
	_load_planet_sky(_sky_world)
	# The same BinarySun as the flat sky (planet id, the companion's unshadowed warm fill), so
	# everything that reads sky_director.binary works on the globe. Its disc quad stays hidden:
	# the world-space sky shader draws the disc where the companion really is on the curve, and
	# this director drives the fill along the planet's spin (BinarySun.update assumes a flat up).
	binary = BinarySun.new()
	binary.name = "BinarySun"
	add_child(binary)
	binary.setup(current_planet_id(), null)
	if binary._quad:
		binary._quad.visible = false
		binary.set_process(false)
	companion = binary.fill
	companion.light_color = BinarySun.color_of(_suns["b"].get("color"), BinarySun.DEFAULT_B["color"])
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sky_shader.set_shader_parameter("sun1_color", BinarySun.color_of(_suns["a"].get("color"), BinarySun.DEFAULT_A["color"]))
	sky_shader.set_shader_parameter("sun2_color", companion.light_color)
	sky_shader.set_shader_parameter("sun2_size", float(_suns["b"].get("size", 0.55)) / maxf(float(_suns["a"].get("size", 1.0)), 0.01))
	sky_shader.set_shader_parameter("sun2_strength", clampf(0.4 + float(_suns["b"].get("energy", 0.25)), 0.4, 1.0))
	var p: Vector3 = _player_pos()
	if start_local_time >= 0.0 or not GameState.flags.has("orbit_spin"):
		spin = phase_for(start_local_time if start_local_time >= 0.0 else float(SolarSystem.globe_day(current_planet_id())["start_time"]), p)
	else:
		spin = float(GameState.flags["orbit_spin"])
	var weather: Dictionary = planet_sky.get("weather", {})
	clouds = clampf(float(GameState.flags.get("orbit_clouds", weather.get("start_clouds", 0.35))), 0.0, 1.0)
	# Homeward consumes this one-off marker later in the scene build.
	# An ordinary Continue keeps its existing cloud cover and forecast.
	if world and GameState.flags.get("rocket_frame_bent", false):
		weather_grace = 30.0
	elif world and GameState.flags.has("home_arrived_planet"):
		weather_grace = 8.0 if GameState.flags.has("orbit_clouds") else 60.0
	_cloud_target = clouds
	_apply_sphere()


## Keep an entire world's celestial frame fixed to that world. Turning it around
## a chosen home latitude puts dawn over the old port. The light, moon, stars
## and clock agree at every base, even after a flight across the terminator.
var sky_frame: Basis = Basis.IDENTITY


func align_sky(home: Vector3, cfg: Dictionary) -> void:
	sky_frame = Basis.IDENTITY
	if not cfg.has("home_latitude_deg"):
		return
	var latitude: float = deg_to_rad(clampf(float(cfg["home_latitude_deg"]), -89.0, 89.0))
	var longitude: float = atan2(home.x, home.z)
	var home_in_sky: Vector3 = sphere_sun_dir(longitude, latitude)
	var turn := Basis(home.normalized(), deg_to_rad(float(cfg.get("bearing_deg", 0.0))))
	sky_frame = (turn * SphereGrid.frame(home) * SphereGrid.frame(home_in_sky).transposed()).orthonormalized()


func phase_for(t: float, pos: Vector3) -> float:
	return spin_for_local_time(t, sky_frame.transposed() * pos)


## World direction toward the primary at rotation phase s (the spin axis is world +Y).
static func sphere_sun_dir(s: float, decl: float = SPHERE_DECL) -> Vector3:
	return Vector3(sin(s) * cos(decl), sin(decl), cos(s) * cos(decl)).normalized()


## Local time 0..1 (0.5 = noon) at a point for a rotation phase.
static func local_time_at(s: float, p: Vector3) -> float:
	return fposmod(0.5 + (s - atan2(p.x, p.z)) / TAU, 1.0)


## The rotation phase that gives local time t at point p (inverse of local_time_at).
static func spin_for_local_time(t: float, p: Vector3) -> float:
	return fposmod(atan2(p.x, p.z) + (t - 0.5) * TAU, TAU)


## The full moon: opposite the suns, a little off the ecliptic, so the night side has its light.
static func sphere_moon_dir(s: float) -> Vector3:
	return -sphere_sun_dir(s + 0.18, SPHERE_DECL * 0.4)


## Companion direction: the primary turned about the spin axis by the separation, so both rise
## and set together (BinarySun.companion_dir on the flat sky).
func companion_dir(s1: Vector3) -> Vector3:
	return s1.rotated(Vector3.UP, deg_to_rad(BinarySun.separation_of(_suns))).normalized()


func _player_pos() -> Vector3:
	return player_fn.call() if player_fn.is_valid() else Vector3(0, planet_radius, 0)


## Let the first briefing and the bent-frame repair finish in clear air.
## An ordinary shuttle ride just needs time for Lumi to disembark.
func _settle_weather(delta: float, opening: bool, flying: bool, repairing: bool) -> void:
	if opening:
		weather_grace = 60.0
	elif repairing:
		weather_grace = maxf(weather_grace, 30.0)
	elif flying:
		weather_grace = maxf(weather_grace, 8.0)
	else:
		weather_grace = maxf(0.0, weather_grace - delta)


func _process_sphere(delta: float) -> void:
	if _tod_out >= 0.0 and absf(time_of_day - _tod_out) > 0.0005:  # someone set the clock
		spin = phase_for(time_of_day, _player_pos())
	var film: Variant = world.get("intro") if world else null  # [v10pace] the day starts when Lumi wakes, not under the opening film
	if not frozen and not (film is Intro and (film as Intro).running):
		var turns: float = (delta / day_period_s * CradleMode.day_speed(time_of_day) * Glim.clock_mult(time_of_day)
			* SolarSystem.globe_clock_speed(current_planet_id(), time_of_day))
		spin = fposmod(spin + TAU*turns,TAU)
		_sky_turns += turns
		GameState.flags["sky_turns_"+_sky_world] = _sky_turns
		GameState.flags["orbit_spin"] = spin
	_clean_t -= delta  # clean_fn walks every cell (164k+): ask every few seconds, haze eases anyway
	if _clean_t <= 0.0:
		_clean_t = 4.0
		_clean = float(clean_fn.call()) if clean_fn.is_valid() else 0.0
		if not _clarity_seen:  # a loaded save starts with its own sky, not a fade from dusty
			_clarity_seen = true
			clarity = clarity_of(_clean)
	var clean: float = _clean
	clarity = move_toward(clarity, clarity_of(clean), delta * 0.01)
	# The air clears where the land round the player is clean, and everywhere as the planet is.
	var local: float = float(local_clean_fn.call()) if local_clean_fn.is_valid() else 0.0
	var target: float = LocalAir.haze_target(clean, float(GameState.stats.get("air_filtered", 0.0)), clear_bonus, local)
	haze = lerpf(haze, target, clampf(delta * 0.2, 0.0, 1.0))
	_cloud_t += delta
	var changing := not weather_frozen and not Loader.busy()
	if changing and world:
		var sites := OrbitSites.of(world)
		var flying := sites != null and sites.hop != null and sites.hop.flying
		_settle_weather(delta, film is Intro and (film as Intro).busy(), flying, bool(GameState.flags.get("rocket_frame_bent", false)))
	if changing and weather_grace > 0.0:
		var clear := float(planet_sky.get("weather", {}).get("start_clouds", 0.35))
		clouds = move_toward(clouds, minf(clouds, clear), delta * 0.12)
		weather_storm = move_toward(weather_storm, 0.0, delta * 0.3)
	elif changing:
		_weather_t -= delta
		if _weather_t <= 0.0:  # a new spell of weather every few minutes
			_weather_t = randf_range(150.0, 360.0)
			var wx: Dictionary = planet_sky.get("weather", {})
			var c_lo: float = float(wx.get("cloud_min", 0.1))
			var c_hi: float = float(wx.get("cloud_max", 0.75))
			# [sky] A healed planet's weather: its own cleaner spread (fewer storms, kinder skies).
			c_lo = lerpf(c_lo, float(wx.get("cloud_min_clean", c_lo)), clarity)
			c_hi = lerpf(c_hi, float(wx.get("cloud_max_clean", c_hi)), clarity)
			# Snow forms in Rime's own thin cloud layer. Local dust on
			# the ground shouldn't swallow its entire weather range.
			var bias := 0.0 if wx.get("precipitation") == "snow" else (haze - 0.5) * 0.1
			_cloud_target = clampf(randf_range(c_lo, c_hi) + bias, 0.05, 0.9)
			# [sky] Dust storms (Ochre): a spell may blow in while the land is dirty; never on a clean planet.
			var sc: float = float(wx.get("storm_chance", 0.0)) * (1.0 - clarity)
			_storm_target = float(wx.get("storm_amount", 0.6)) if randf() < sc else 0.0
		clouds = move_toward(clouds, _cloud_target, delta * 0.004)
		GameState.flags["orbit_clouds"] = clouds
		weather_storm = move_toward(weather_storm, _storm_target, delta * 0.006)
	_apply_sphere()


# The two slow cycles drift in and out of phase. Quiet nights remain common.
static func night_activity(pid: String, turns: float) -> Vector3:
	var phase := turns*2.39996
	# Different magnetic poles keep the band from repeating at every landing.
	var pole := 0.0
	var pulse := smoothstep(-0.35,0.92,0.7*cos(phase)+0.3*cos(phase*0.43))
	var strength := 0.38
	var hue := 0.12
	match pid:
		"rime":
			strength = 0.54
			pole = 1.8
			hue = 0.43
		"ochre":
			strength = 0.16
			pole = 3.6
			hue = 0.91
		"tidewell":
			strength = 0.44
			pole = 5.1
			hue = 0.02
		"anvil":
			strength = 0.25
			pole = 0.85
			hue = 0.78
	return Vector3(strength*pulse,clampf(hue+0.24*sin(phase*0.67),0,1),fposmod(phase + pole, TAU))


func _apply_sphere() -> void:
	if env == null or sky_shader == null:
		return
	var storm_keep: float = storm
	storm = maxf(storm, maxf(weather_storm, spell_storm))
	_apply_sphere_inner()
	storm = storm_keep


func _apply_sphere_inner() -> void:
	var p: Vector3 = _player_pos()
	var u: Vector3 = p.normalized()
	time_of_day = local_time_at(spin, sky_frame.transposed() * p)
	_tod_out = time_of_day
	GameState.flags["time_of_day"] = time_of_day
	var primary: Vector3 = sphere_sun_dir(spin + film_sun)
	var s1: Vector3 = sky_frame * primary
	var s2: Vector3 = sky_frame * companion_dir(primary)
	var m: Vector3 = sky_frame * sphere_moon_dir(spin + film_sun)
	var e1: float = s1.dot(u)
	var sun_up: float = smoothstep(-0.03, 0.2, e1)
	var comp_up: float = smoothstep(-0.03, 0.2, s2.dot(u))
	var moon_up: float = smoothstep(-0.04, 0.16, m.dot(u))
	var day: float = maxf(sun_up, comp_up * 0.8)
	daylight = day
	var night: float = 1.0 - day
	var lift: float = night_lift() * night
	var nd: float = clampf(night_dark, 0.0, 1.0) * night
	# Primary: warm and low at dawn and dusk, white at noon; it carries the shadows.
	_aim(sun, s1)
	# [art1] One hero light. The primary is stronger against a darker fill (it was 2.2 under an
	# ambient of 1.1 and an unshadowed companion of 0.75: sunlit and shaded ground differed by a third).
	sun.light_energy = 2.7 * sun_up * float(_suns["a"].get("energy", 1.0)) * (1.0 - 0.55 * storm)
	# [v5look] Dusty air warms the noon sun (flat Verdance's golden light); it whitens as the air clears.
	var noon_col: Color = Color(1.0, 0.95, 0.87).lerp(Color(1.0, 0.92, 0.79), haze)
	# [sky] Three steps down the sky: a deep orange as it touches the horizon, gold through the
	# golden hour, the noon white above about 25 degrees.
	var gold_col := Color(1.0, 0.72, 0.45)  # [sky] Lucas's target: a rich amber golden hour
	sun.light_color = Color(1.0, 0.52, 0.28).lerp(gold_col, smoothstep(0.0, 0.14, e1)).lerp(noon_col, smoothstep(0.2, 0.55, e1))
	sun.visible = sun.light_energy > 0.01
	companion.global_basis = _toward_dir(s2)
	# [art1] The companion casts no shadow, so all of its light lands inside the primary's shadows:
	# a warm tint there (1.3), not a second key (3.0).
	companion.light_energy = 1.3 * float(_suns["b"].get("energy", 0.25)) * comp_up * (1.0 - 0.55 * storm)
	companion.visible = companion.light_energy > 0.01
	# The moon: soft cool light on the night side, a little brighter until nights are learned.
	_aim(moon, m)
	moon.light_energy = (0.95 + 0.3 * lift) * moon_up * night * (1.0 - 0.45 * nd)  # [art1] the night's key (0.38)
	moon.visible = moon.light_energy > 0.01
	var e: Vector3 = eye_fn.call() if eye_fn.is_valid() else p
	var space: bool = bool(space_fn.call()) if space_fn.is_valid() else false
	sky_shader.set_shader_parameter("up_dir", e.normalized())
	sky_shader.set_shader_parameter("eye_pos", e)
	sky_shader.set_shader_parameter("sun1_dir", s1)
	sky_shader.set_shader_parameter("sun2_dir", s2)
	sky_shader.set_shader_parameter("moon_dir", m)
	sky_shader.set_shader_parameter("day", day)
	sky_shader.set_shader_parameter("star_phi", spin)
	sky_shader.set_shader_parameter("solar_wind",night_activity(_sky_world,_sky_turns))
	sky_shader.set_shader_parameter("still_night",Settings.reduced_motion)
	sky_shader.set_shader_parameter("space", 1.0 if space else 0.0)
	sky_shader.set_shader_parameter("haze", haze)
	sky_shader.set_shader_parameter("clarity", clarity)
	sky_shader.set_shader_parameter("morning", 1.0 if time_of_day < 0.5 else 0.0)  # [sky] dawn's cooler palette
	sky_shader.set_shader_parameter("clouds", clouds)
	# [O060] Shader floats are 32-bit. Twinkle, aurora and meteors (21 s period) take a wrapped
	# clock (a multiple of 21 s, < 1 ms resolution); the cloud wind keeps an unwrapped offset.
	sky_shader.set_shader_parameter("cloud_t", fposmod(_cloud_t, CLOUD_T_WRAP))
	sky_shader.set_shader_parameter("cloud_wind", Vector3(3.0, 0.35, 1.4) * _cloud_t)
	sky_shader.set_shader_parameter("storm", clampf(maxf(storm, film_dust), 0.0, 1.0))
	sky_shader.set_shader_parameter("rain", clampf(rain + snow * 0.35, 0.0, 1.0))
	# [opening-sky] Under the film's dust the suns are soft warm glows, not crisp discs (0 in play:
	# film_dust is 0 outside the film, and the film zeroes it when it ends or is skipped).
	sky_shader.set_shader_parameter("film_sun_soft", clampf(film_dust * 1.5, 0.0, 1.0))
	sky_shader.set_shader_parameter("night_lift", night_lift())
	sky_shader.set_shader_parameter("night_dark", clampf(night_dark, 0.0, 1.0))
	# Ambient and exposure: the night side keeps a readable blue fill (owner: nights not too dark).
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# [art1] The fill is the sky's radiance map: blue from above, the ground's warm bounce from
	# below (orbit_sky.gdshader paints it), a little flat colour under it. It was 40-70% flat colour.
	var low_sun: float = day * (1.0 - smoothstep(0.1, 0.45, maxf(e1, 0.0)))  # dawn and dusk
	# [sky] Blue hour: the suns are down but the sky still glows (orbit_sky.gdshader keeps it lit
	# to about 14 degrees down); the light is a soft, clear blue for a while before the night.
	var blue_hr: float = smoothstep(-0.24, -0.02, e1) * (1.0 - sun_up)
	# [light] The fill has to carry the shade by itself when the suns are low: by day the unshadowed
	# companion stands high and lights the shadows (a third of the key), at dawn and dusk it grazes
	# the ground and the shade fell to navy (the pad at dusk: 26 of 255). The low sky is bright
	# then: the fill warms and stays close to noon's, so shade reads as shade, not as a hole, and the
	# long shadows still show (more fill than this and a meadow at dusk went flat and grey).
	# At night the same: the fill, not the moon, makes it readable. These numbers are for the fill
	# alone (no SDFGI, see below): shade at noon has to be brighter than the same street at night.
	env.ambient_light_energy = (lerpf(0.72, 1.7, day) + 0.7 * blue_hr * night) * (1.0 + 0.45 * lift) * (1.0 - 0.4 * nd)
	# [v5look] By day the fill is part sky, part warm bounce off the dusty ground (the blue sky
	# alone gave cold, hard shadows next to flat Verdance); at night the blue fill as before.
	env.ambient_light_sky_contribution = lerpf(0.55, 0.85, day) - 0.4 * low_sun
	var amb_day: Color = Color(0.8, 0.86, 0.96).lerp(Color(0.9, 0.9, 0.86), haze)  # shade at noon is the sky's: cool, even in dusty air
	var amb := Color(0.4, 0.47, 0.66).lerp(amb_day, day)  # [light] night fill: cool grey-blue, not pure blue
	amb = amb.lerp(Color(0.5, 0.56, 0.84), blue_hr * 0.7)
	# [sky] With a low sun the fill is a dusty rose from the lit clouds: still cooler than the amber
	# key, but not the slate blue that turned grass and paving grey in the best hour.
	amb = amb.lerp(Color(1.0, 0.72, 0.58), low_sun)
	if night_tint.a > 0.0:
		amb = amb.lerp(Color(night_tint.r, night_tint.g, night_tint.b), night_tint.a * night * 0.5)
	env.ambient_light_color = amb
	env.tonemap_exposure = lerpf(1.55, 0.92, day) * (1.0 + 0.15 * lift) * (1.0 - 0.2 * nd)  # [art1] day 1.25: pale ground clipped to white
	env.tonemap_exposure *= 1.0 + 0.22 * day * (1.0 - smoothstep(0.1, 0.45, maxf(e1, 0.0)))  # the eye opens up as the sun gets low
	# [v11film] The opening film's grade (with its dusty sky): a little darker and harder, so the
	# white landing pad and the pale town hold their shape. It eases off with film_dust.
	var film: float = clampf(film_dust, 0.0, 1.0)
	env.tonemap_exposure *= lerpf(1.0, 0.94, film)  # [art1] was 0.8 under a day exposure of 1.25; the day is 0.98 now
	# Fog: dusty and warm in Act 1, clear blue as the air is scrubbed, deep blue at night.
	env.fog_enabled = not space
	# Volumetric fog is for the flat district's short distances: the quality pass turns it on at
	# Medium+ with Godot's default density (0.05), which washed the globe and its sky flat grey
	# (owner: vivid blue sky with the two suns, not haze). Plain depth fog does the aerial haze.
	env.volumetric_fog_enabled = false
	# The High and Ultra presets turn SDFGI on, and it replaces the sky fill set above with light from
	# its own probes: a street in the shade of a house was pure black at noon (65% of the frame, and
	# more sdfgi_energy did not help), and it cost about 3 ms a frame. The fill lights the shade instead.
	env.sdfgi_enabled = false
	env.set_meta("no_sdfgi", true)  # a quality change in the pause menu keeps it off too (Settings)
	# [art3] Owner's world target (art/concept/world_target.jpg): shafts of light in hazy air and the
	# sky in the puddles. Both need the Forward+ renderer (the Mac) and were written without seeing
	# them: the cloud box renders on software GL, which has neither. So they are OFF unless a run
	# asks with --look-fx, until someone has looked at them on a real GPU and measured their cost.
	# Thin volumetric fog (0.004 at most; Godot's default 0.05 is what washed the globe grey), the
	# sun's scatter strongest when it is low, and screen-space reflections for the wet ground.
	if DevHooks.has("look-fx") and RenderingServer.get_current_rendering_method() == "forward_plus" and not space:
		env.volumetric_fog_enabled = true
		# [light] From the code review on the Mac branch (docs/art/mac/LOOKFX.md there; arithmetic, not
		# frames: this path has still never been seen). The fog ran 260 m but the sun's shadow reaches
		# 80-120 m, so past that it was a flat veil with no shafts: it now ends at 140 m. At haze 1 the
		# old density left 35% of the far town at 260 m on top of the depth fog; 0.003 over 140 m leaves
		# 66%. At night the moon's scatter and the injected ambient lifted the blacks to a blue-grey
		# veil under an exposure of 1.5 and more: both fade with the daylight.
		env.volumetric_fog_density = lerpf(0.0012, 0.003, haze) * fog_scale * DevHooks.get_f("look-fx", 1.0) * lerpf(0.5, 1.0, day)
		env.volumetric_fog_albedo = Color(0.9, 0.9, 0.95).lerp(Color(1.0, 0.9, 0.78), haze)
		env.volumetric_fog_anisotropy = 0.6
		env.volumetric_fog_length = 140.0
		env.volumetric_fog_sky_affect = 0.0
		env.volumetric_fog_ambient_inject = lerpf(0.05, 0.15, day)
		sun.light_volumetric_fog_energy = lerpf(0.6, 1.5, low_sun)
		companion.light_volumetric_fog_energy = 0.0
		moon.light_volumetric_fog_energy = 0.15
		env.ssr_enabled = true
		env.ssr_max_steps = 48
		env.ssr_fade_in = 0.3
		env.ssr_fade_out = 2.0
		env.ssr_depth_tolerance = 0.3
	# [light] The haze lies on the ground. A camera above it (a take-off, the film's shot over the
	# town, a roof) looks down through less of it: at full density the dark sea came out khaki (30%
	# of the tan fog colour at 250 m) and the town from the air was a tan blur.
	var high: float = smoothstep(18.0, 90.0, maxf(e.length() - planet_radius, 0.0))
	env.fog_density = lerpf(0.0005, 0.0014, haze) * fog_scale * lerpf(1.0, 0.7, clarity) * lerpf(1.0, 0.3, high)  # [v5look] a real haze in Act 1; [sky] clean air sees farther
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	# [light] Night keeps less colour than day (the eye does): it was a saturated blue wash (0.6).
	# [sky] Clean air: colours a little richer by day (the dust greys them).
	env.adjustment_saturation = lerpf(0.86, 1.2, day) - 0.08 * low_sun + 0.04 * clarity * day
	# (1.12 by day took 15 of 255 off everything dark and crushed the shade a second time.)
	env.adjustment_contrast = lerpf(0.97, 1.05, day) + 0.03 * low_sun + 0.08 * film
	# [v5look] Warm golden haze (flat Verdance's fog), orange toward dawn and dusk. The sky shader
	# paints its horizon band in this same colour, so far land fades into the sky, not against it.
	var fog_day: Color = Color(0.62, 0.75, 0.94).lerp(Color(0.9, 0.81, 0.68), haze * 0.85)
	fog_day = fog_day.lerp(Color(0.96, 0.62, 0.42), low_sun * (0.55 + 0.3 * (1.0 - haze)))  # [light] clean air has no dust to warm the horizon band at low sun: the band itself warms more
	var fog_night: Color = Color(0.12, 0.16, 0.27) * (1.0 + 0.6 * lift)  # [art1] far land lifts into the night horizon
	fog_night = fog_night.lerp(Color(0.3, 0.32, 0.5), blue_hr * 0.6)  # [sky] the blue hour's horizon
	if night_tint.a > 0.0:
		fog_night = fog_night.lerp(Color(night_tint.r, night_tint.g, night_tint.b) * 0.4, night_tint.a)
	env.fog_light_color = fog_night.lerp(fog_day, day)
	env.fog_sky_affect = 0.0
	if storm > 0.0:
		var st: float = clampf(storm, 0.0, 1.0)
		env.fog_light_color = env.fog_light_color.lerp(Color(0.78, 0.6, 0.4) * lerpf(0.35, 1.0, day), st * 0.85)
		env.fog_density = lerpf(env.fog_density, 0.012, st)
	if snow > 0.0:
		sun.light_energy *= 1.0 - 0.18 * snow
		companion.light_energy *= 1.0 - 0.18 * snow
	if rain > 0.0:  # under a shower: the sun behind the deck, grey distance
		sun.light_energy *= 1.0 - 0.35 * rain
		companion.light_energy *= 1.0 - 0.35 * rain
		env.fog_density *= 1.0 + 1.6 * rain
		env.fog_light_color = env.fog_light_color.lerp(Color(0.62, 0.66, 0.72) * lerpf(0.3, 1.0, day), 0.5 * rain)
	_apply_planet_light(day, night, clarity, maxf(e.length() - planet_radius, 0.0))
	# At grazing angles both the orange key and its reflected sky light the wet
	# road. Compress this overlap without changing a planet's night lighting.
	var light_grade: Dictionary = planet_sky.get("light", {})
	env.ambient_light_energy *= lerpf(1.0, float(light_grade.get("golden_fill", 1.0)), low_sun)
	env.tonemap_exposure *= lerpf(1.0, float(light_grade.get("golden_exposure", 1.0)), low_sun)
	# Clear, ground-level light. Let the low sun catch the air between the
	# roofs on its side of town while the street in shade stays cool.
	var clear_air: float = low_sun * (1.0 - high) * (1.0 - clampf(maxf(film, maxf(storm, rain)), 0.0, 1.0))
	var shade: Color = _col(light_grade.get("golden_shade", []), Color.WHITE)
	env.ambient_light_color *= Color.WHITE.lerp(shade, clear_air)
	env.fog_sun_scatter = float(light_grade.get("golden_scatter", 0.0)) * clear_air
	# Slightly wider existing filter on long shadows. No extra samples,
	# shadow splits or changes to the player's shadow distance.
	sun.shadow_blur = _shadow_blur * lerpf(1.0, float(light_grade.get("golden_blur", 1.0)), clear_air)
	if air_fn.is_valid():
		air_fn.call(env, sun, sky_shader)
	sky_shader.set_shader_parameter("fog_col", env.fog_light_color)  # [v5look]


# One 128 KiB lookup across every visit and camera on Verdance. For each
# red texel the green channel stores the next plane of the same noise field.
# The shader interpolates these slices with one filtered read per octave.
static var _cloud_lut: ImageTexture


static func _bank_texture() -> ImageTexture:
	if _cloud_lut == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 71
		var data := PackedByteArray()
		data.resize(256 * 256 * 2)
		for i: int in 65536:
			var value := rng.randi() & 255
			var previous := ((i - 37) & 255) + ((((i >> 8) - 17) & 255) << 8)
			data[2 * i] = value
			data[2 * previous + 1] = value
		_cloud_lut = ImageTexture.create_from_image(Image.create_from_data(256, 256, false, Image.FORMAT_RG8, data))
	return _cloud_lut


## [sky] Loads data/globe_skies/<id>.json: "shader" sets the sky shader's uniforms (colours as
## [r, g, b]; a key ending in "_clean" is the value on a healed planet, blended by clarity in
## _apply_planet_light), "light" tints the director's lights and fog, "weather" the spells.
func _load_planet_sky(id: String) -> void:
	planet_sky = load_planet_sky(id)
	if float(planet_sky.get("shader", {}).get("harbour_sky", 0.0)) > 0.5:
		sky_shader.set_shader_parameter("cloud_noise", _bank_texture())
	for k: String in planet_sky.get("shader", {}):
		if not k.ends_with("_clean"):
			sky_shader.set_shader_parameter(k, _uniform_value(planet_sky["shader"][k]))


static func load_planet_sky(id: String) -> Dictionary:
	var path: String = "res://data/globe_skies/%s.json" % id
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func _uniform_value(v: Variant) -> Variant:
	if v is Array and (v as Array).size() == 3:
		return Vector3(float(v[0]), float(v[1]), float(v[2]))
	return v


## [sky] Per-planet light: "_clean" shader keys ease toward their healed value with clarity;
## "light" multiplies the key, fill and fog colours (day and night) and scales fog and exposure.
func _apply_planet_light(day: float, night: float, k: float, above: float = 0.0) -> void:
	if planet_sky.is_empty():
		return
	var sh: Dictionary = planet_sky.get("shader", {})
	for key: String in sh:
		if key.ends_with("_clean"):
			var base: String = key.trim_suffix("_clean")
			var a: Variant = _uniform_value(sh.get(base, sh[key]))
			var b: Variant = _uniform_value(sh[key])
			if a is Vector3:
				sky_shader.set_shader_parameter(base, (a as Vector3).lerp(b, k))
			else:
				sky_shader.set_shader_parameter(base, lerpf(float(a), float(b), k))
	var lt: Dictionary = planet_sky.get("light", {})
	if lt.is_empty():
		return
	var sun_t: Color = _col(lt.get("sun", []), Color.WHITE).lerp(_col(lt.get("sun_clean", lt.get("sun", [])), Color.WHITE), k)
	sun.light_color *= sun_t
	sun.light_energy *= float(lt.get("sun_energy", 1.0))
	companion.light_energy *= float(lt.get("companion_energy", 1.0))
	var amb_d: Color = _col(lt.get("ambient_day", []), Color.WHITE).lerp(_col(lt.get("ambient_day_clean", lt.get("ambient_day", [])), Color.WHITE), k)
	var amb_n: Color = _col(lt.get("ambient_night", []), Color.WHITE)
	env.ambient_light_color *= amb_n.lerp(amb_d, day)
	# Lift shaded streets separately from sunlit paving. The sky still drives
	# reflections. Control the strength and color of the diffuse fill independently.
	var fill: float = lerpf(float(lt.get("fill_night", 1.0)), float(lt.get("fill_day", 1.0)), day)
	env.ambient_light_energy *= fill
	env.ambient_light_sky_contribution *= float(lt.get("sky_share", 1.0))
	env.adjustment_contrast *= float(lt.get("contrast", 1.0))
	var fog_d: Color = _col(lt.get("fog_day", []), Color.WHITE).lerp(_col(lt.get("fog_day_clean", lt.get("fog_day", [])), Color.WHITE), k)
	var fog_n: Color = _col(lt.get("fog_night", []), Color.WHITE)
	env.fog_light_color *= fog_n.lerp(fog_d, day)
	env.fog_density *= lerpf(float(lt.get("fog_mult", 1.0)), float(lt.get("fog_mult_clean", lt.get("fog_mult", 1.0))), k)
	# From a roof or a hill the far edge of the land stood dark and hard on the pale band behind it: there
	# the haze thickens a little (fog_lift), and is back to the usual by the height of a take-off.
	if lt.has("fog_lift"):
		env.fog_density *= lerpf(1.0, float(lt["fog_lift"]), smoothstep(6.0, 26.0, above) * (1.0 - smoothstep(60.0, 120.0, above)))
	env.tonemap_exposure *= lerpf(float(lt.get("exposure_night", 1.0)), float(lt.get("exposure_day", 1.0)), day)
	moon.light_energy *= float(lt.get("moon_energy", 1.0))
	moon.light_color = MOON_KEY * _col(lt.get("moon", []), Color.WHITE)  # (set once in setup: never *=)
	env.adjustment_saturation *= float(lt.get("saturation", 1.0))


## [sky] The planet's cleaned share (0..1) as sky clarity: quick at first, so the first hexes are
## seen in the sky, and full at 60% (the planet is green well before the last hex).
static func clarity_of(clean_share: float) -> float:
	return pow(clampf(clean_share / 0.6, 0.0, 1.0), 0.7)


## Degrees a light that casts shadows waits before it follows the sky.
const SHADOW_STEP_DEG: float = 0.25
var _aimed: Dictionary[DirectionalLight3D, Vector3] = {}


## Turns a light that casts shadows. The shadow map's pixels are laid out from the middle of the
## planet, 1.8 km below, so the smallest turn puts them somewhere else: turned every frame, every
## shadow's edge jumped back and forth all day (Lucas, 23 Dec). It follows in small steps, about one
## in two seconds. The discs in the sky have their own directions (sun1_dir, moon_dir) and stay smooth.
func _aim(light: DirectionalLight3D, to: Vector3) -> void:
	var at: Vector3 = _aimed.get(light, Vector3.ZERO)
	if at == Vector3.ZERO or at.angle_to(to) >= deg_to_rad(SHADOW_STEP_DEG):
		at = to
		_aimed[light] = to
	light.global_basis = _toward_dir(at)


static func _toward_dir(d: Vector3) -> Basis:
	var ref: Vector3 = Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
	return Basis.looking_at(-d, ref)
