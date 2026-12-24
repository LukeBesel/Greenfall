class_name Rainfall
extends Node3D
## Precipitation on the globe. Verdance's rain needs a thick cloud deck
## AND clear air where Lumi stands, so it falls on the land that has been cleaned (and, late in
## the game, anywhere). Light, straight, quiet rain round the camera, the sun a little dimmer and
## the far land a little softer while it lasts, and the ground darker with more puddles until it
## dries. Rime's much thinner cloud deck can instead bring drifting snow.
## Nothing is saved: the cloud cover is (SkyDirector).
##
## One call from OrbitLayers: Rainfall.attach(world, sky). Renders and tests: --rain=0..1 holds
## the amount, --no-rain turns it off.

## Cards of streaks, not single drops (see _streak_mesh).
const DROPS: int = 150
const BOX := Vector3(16.0, 9.0, 16.0)  # half extents round the camera, y = up
const FALL_MPS: float = 15.0
const ALPHA: float = 0.42
const FLAKES: int = 580
const SNOW_MPS: float = 1.45
const SNOW_SHADER := preload("res://art/shaders/snow_flake.gdshader")

var sky: SkyDirector
## 0 dry .. 1 a steady shower. Eased: a shower builds and thins over about 20 s.
var amount: float = 0.0
## How wet the ground is from rain, 0..1: soaks in a shower, dries over a few minutes after it.
var wet: float = 0.0
var ground: ShaderMaterial  # the near ground (planet/sphere/sphere_ground.gdshader `wetness`)
var _ground_base: float = 0.85
var drops: CPUParticles3D
var snowing: bool:
	get:
		return _ice and amount > 0.03
var _ice: bool = false
var _mat: StandardMaterial3D
var _snow_mat: ShaderMaterial
var _held: bool = false
# A planet's own rain (data/globe_skies/<planet>.json "weather"): "rain_tint" [r, g, b] over the
# day's pale drops, "rain_soft" 0..1 how strong they show, "rain_fall" times the usual speed.
var _tint := Color.WHITE
var _soft: float = 1.0
var _fall: float = 1.0


static func attach(world: Node, p_sky: SkyDirector, p_ground: ShaderMaterial = null) -> Rainfall:
	if DevHooks.has("no-rain"):
		return null
	var r := Rainfall.new()
	r.name = "Rainfall"
	r.sky = p_sky
	r._ice = p_sky.planet_sky.get("weather", {}).get("precipitation") == "snow"
	var wx: Dictionary = p_sky.planet_sky.get("weather", {})
	r._tint = SkyDirector._col(wx.get("rain_tint"), Color.WHITE)
	r._soft = float(wx.get("rain_soft", 1.0))
	r._fall = clampf(float(wx.get("rain_fall", 1.0)), 0.5, 1.5)
	world.add_child(r)
	if DevHooks.has("rain"):
		r._held = true
		r.amount = clampf(DevHooks.get_f("rain", 1.0), 0.0, 1.0)
	r.ground = p_ground
	if p_ground and p_ground.get_shader_parameter("wetness") != null:
		r._ground_base = float(p_ground.get_shader_parameter("wetness"))
	r._build()
	return r


## How hard it should rain for a cloud cover and haze (both 0..1): nothing under a thin deck or in
## dusty air, a full shower under cover 0.8 in clear air.
static func wanted(clouds: float, haze: float) -> float:
	return smoothstep(0.6, 0.8, clouds) * (1.0 - smoothstep(0.4, 0.7, haze))


## Thin clouds over the ice cap, in the same units as Rime's weather table.
static func snow_wanted(clouds: float) -> float:
	return smoothstep(0.07, 0.16, clouds)


## The ground's wetness after `delta` s: it soaks toward the shower's strength in about 25 s and
## dries in about 4 min once the rain thins.
static func soak(p_wet: float, p_amount: float, delta: float) -> float:
	if p_amount > p_wet:
		return move_toward(p_wet, p_amount, delta / 25.0)
	return move_toward(p_wet, p_amount, delta / 240.0)


var _wind_time := 0.0

# Slow fronts carry new flakes sideways. Airborne flakes keep their momentum.
static func snow_drift(seconds: float, strength: float, gentle: bool) -> Vector3:
	if gentle:
		return Vector3(0.12,-1,0.04)
	var front := smoothstep(0.24,0.94,sin(seconds*0.37)+0.24*sin(seconds*0.91))
	return Vector3(0.24+front*strength*0.8,-1.0,0.06+0.13*sin(seconds*0.31))


func _process(delta: float) -> void:
	if sky == null or drops == null:
		return
	if not _held:
		var target := snow_wanted(sky.clouds) if _ice else wanted(sky.clouds, sky.haze)
		if sky.weather_grace > 0.0:
			amount = move_toward(amount, 0.0, delta)
		else:
			amount = move_toward(amount, target, delta * 0.05)
	sky.rain = 0.0 if _ice else amount
	sky.snow = amount if _ice else 0.0
	var w0: float = wet
	wet = sky.rain if _held else soak(wet, sky.rain, delta)
	if not _ice and ground and (not is_equal_approx(wet, w0) or _held):  # darker, more puddles; back to the art's own value when dry
		ground.set_shader_parameter("wetness", lerpf(_ground_base, 1.0, wet))
	var in_play: bool = amount > 0.03 and sky.eye_fn.is_valid() and sky.fog_scale >= 1.0
	drops.visible = in_play and not (sky.space_fn.is_valid() and bool(sky.space_fn.call()))
	if not drops.visible:
		drops.emitting = false
		return
	var e: Vector3 = sky.eye_fn.call()
	# Spawn above the lens. Particles already in flight keep their own
	# world position while the emitter follows the player around the globe.
	var soft: float = sky.clarity if _ice else 0.0  # a healed planet's snow: fewer, larger, slower flakes
	var height := lerpf(4.0, 3.0, soft) if _ice else BOX.y
	drops.global_transform = Transform3D(SphereGrid.frame(e), e + e.normalized() * height)
	drops.emitting = true
	if _ice:
		if not _held:
			_wind_time += delta
		drops.direction = snow_drift(_wind_time, amount * (1.0 - 0.7 * soft), Settings.reduced_motion)
		drops.initial_velocity_min = SNOW_MPS * lerpf(0.73, 0.5, soft)
		drops.initial_velocity_max = SNOW_MPS * lerpf(1.27, 0.85, soft)
		_snow_mat.set_shader_parameter("soft", soft)
		_snow_mat.set_shader_parameter("strength", amount)
		_snow_mat.set_shader_parameter("daylight", sky.daylight)
		_snow_mat.set_shader_parameter("gentle", Settings.reduced_motion)
		return
	# Lit by the sky it falls from: pale by day, a dim blue at night.
	# (Looked at by night: at the day's strength the streaks read as beams of light.)
	var c: Color = (Color(0.86, 0.9, 0.95) * _tint).lerp(Color(0.36, 0.42, 0.58), 1.0 - sky.daylight)
	var alpha := ALPHA * _soft * amount * lerpf(0.7, 1.0, sky.daylight)
	_mat.albedo_color = Color(c.r, c.g, c.b, alpha * (0.35 if Settings.reduced_motion else 1.0))


func _build() -> void:
	drops = CPUParticles3D.new()
	drops.name = "Flakes" if _ice else "Drops"
	drops.amount = (360 if Settings.quality <= 0 else FLAKES) if _ice else DROPS
	drops.lifetime = 6.8 if _ice else BOX.y * 2.0 / (FALL_MPS * _fall)
	drops.preprocess = drops.lifetime if _held else 0.0
	drops.local_coords = false
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	if _ice:
		drops.emission_box_extents = Vector3(11.5, 4.0, 11.5)
		drops.direction = Vector3(0.24, -1.0, 0.06)
		drops.spread = 9.0
		drops.initial_velocity_min = SNOW_MPS * 0.73
		drops.initial_velocity_max = SNOW_MPS * 1.27
		var flake := QuadMesh.new()
		flake.size = Vector2.ONE * 0.085
		_snow_mat = ShaderMaterial.new()
		_snow_mat.shader = SNOW_SHADER
		flake.material = _snow_mat
		drops.mesh = flake
	else:
		drops.emission_box_extents = Vector3(BOX.x, 0.5, BOX.z)
		drops.direction = Vector3(0.06, -1.0, 0.02)
		drops.spread = 1.5
		drops.initial_velocity_min = FALL_MPS * _fall * 0.9
		drops.initial_velocity_max = FALL_MPS * _fall * 1.1
		drops.mesh = _streak_mesh()
	drops.gravity = Vector3.ZERO
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.emitting = false
	add_child(drops)


## A card of fine streaks that faces the camera. Single thin blades were tried first: at any
## distance they fell under a pixel and vanished, and the few near the lens drew as white sticks.
func _streak_mesh() -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 4.2)
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	_mat.billboard_keep_scale = true
	_mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	_mat.distance_fade_min_distance = 1.6
	_mat.distance_fade_max_distance = 4.0
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.albedo_texture = _streak_texture()
	_mat.albedo_color = Color(0.86, 0.9, 0.95, 0.0)
	q.material = _mat
	return q


## Fine vertical streaks of mixed length and strength, fading at both ends, on clear.
static func _streak_texture() -> ImageTexture:
	var w: int = 128
	var h: int = 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i: int in 16:
		var x: int = rng.randi_range(6, w - 7)
		var len: int = rng.randi_range(28, 70)
		var y0: int = rng.randi_range(8, h - len - 8)
		var k: float = rng.randf_range(0.35, 1.0)
		for y: int in len:
			var t: float = float(y) / len
			var a: float = k * sin(t * PI)
			img.set_pixel(x, y0 + y, Color(1, 1, 1, maxf(a, img.get_pixel(x, y0 + y).a)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
