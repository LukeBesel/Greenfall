class_name WeatherLayer
extends MultiMeshInstance3D
## One thing the air carries, drawn in one call: small pieces ("drift": sand, crystals, ash, pollen,
## petals, embers) or low thin sheets ("veil": blown sand, sea fog, mist, steam). Everything moves in
## the vertex shader; the script sends a handful of numbers a frame and only while the layer shows.
## Settings come from data/weather/<planet>.json "layers"; every key is explained there or in
## docs/WEATHER.md.

const DRIFT := preload("res://art/shaders/weather_drift.gdshader")
const VEIL := preload("res://art/shaders/weather_veil.gdshader")

var cfg: Dictionary = {}
var veil: bool = false
var mat: ShaderMaterial
## 0..1, set by PlanetWeather.
var amount: float = 0.0
var box := Vector3.ONE
var _travel := Vector3.ZERO
var _walked := Vector3.ZERO  # how far the camera has moved, wrapped to this layer's own box
var _above: float = -1.0
var _tint := Color.WHITE
var _tint_b := Color.WHITE
var _tint_clean := Color.WHITE
var _tint_b_clean := Color.WHITE
var _wind := Vector3.ZERO    # its own drift, before gusts
var _drift := Vector3.ZERO
var _alpha: float = 0.6
var _alpha_clean: float = 0.6
var _low_sun := Vector2.ONE  # light and alpha left when the sun is low
var _fresh: bool = true      # just come into view: everything goes to the shader once
var _amount_sent: float = -1.0
var _ground_sent: float = INF


static func make(id: String, p_cfg: Dictionary) -> WeatherLayer:
	var l := WeatherLayer.new()
	l.name = id
	l.cfg = p_cfg
	l.veil = str(p_cfg.get("kind", "drift")) == "veil"
	l._build(id)
	return l


static func color(v: Variant, fallback: Color) -> Color:
	return SkyDirector._col(v, fallback)


func _build(id: String) -> void:
	mat = ShaderMaterial.new()
	mat.shader = VEIL if veil else DRIFT
	if cfg.has("shader"):  # a planet's own look, with the same uniforms as its kind
		mat.shader = load(str(cfg["shader"]))
	var b: Array = cfg.get("box", [45, 1, 45] if veil else [12, 6, 12])
	box = Vector3(b[0], b[1], b[2])
	_above = float(cfg.get("above", -1.0))
	mat.set_shader_parameter("box", box)
	# Plain numbers of the shader, by name.
	for k: String in ["size", "stretch", "sway", "sway_speed", "shape", "glow", "glint", "clear_m", "ribbon", "rise"]:
		if cfg.has(k):
			mat.set_shader_parameter(k, float(cfg[k]))
	if cfg.has("card"):
		mat.set_shader_parameter("card", Vector2(cfg["card"][0], cfg["card"][1]))
	if cfg.has("glow_color"):
		var gc := color(cfg["glow_color"], Color.WHITE)
		mat.set_shader_parameter("glow_tint", Vector3(gc.r, gc.g, gc.b))
	_tint = color(cfg.get("color"), Color.WHITE)
	_tint_b = color(cfg.get("color_b"), _tint)
	_tint_clean = color(cfg.get("color_clean"), _tint)
	_tint_b_clean = color(cfg.get("color_b_clean"), _tint_clean if cfg.has("color_clean") else _tint_b)
	var v: Array = cfg.get("drift", [1.0, 0.0, 0.0])
	_wind = Vector3(v[0], v[1], v[2])
	_alpha = float(cfg.get("alpha", 0.16 if veil else 0.6))
	_alpha_clean = float(cfg.get("alpha_clean", _alpha))
	if cfg.has("low_sun"):
		_low_sun = Vector2(cfg["low_sun"][0], cfg["low_sun"][1])
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	var count: int = int(cfg.get("count", 24 if veil else 300))
	if Settings.quality <= 0:
		count = ceili(count * 0.6)
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for i: int in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	multimesh = mm
	custom_aabb = AABB(-box - Vector3.ONE * 20.0, box * 2.0 + Vector3.ONE * 40.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visible = false


## What is left of a layer's light (x) and alpha (y) with the sun this high (the sine of its height).
## The sheets take no light of their own: over ground that a low sun leaves dark they would glow.
static func by_sun(low: Vector2, height: float) -> Vector2:
	return low.lerp(Vector2.ONE, smoothstep(0.12, 0.6, height))


## One frame. `gust` scales this layer's own wind; `clean` 0..1 is how healed the planet's weather is.
## Only what moves goes to the shader each frame. Colours, wind and light change over seconds: they
## go when PlanetWeather says so (w.slow, ten times a second) and when the layer comes into view.
func step(delta: float, p_amount: float, gust: float, clean: float, w: PlanetWeather) -> void:
	amount = p_amount
	var show_now: bool = amount > 0.01
	if show_now != visible:
		visible = show_now
		_fresh = true
	if not show_now:
		return
	if _fresh or w.slow:
		_fresh = false
		_send_slow(gust, clean, w)
	_travel += _drift * delta
	mat.set_shader_parameter(&"travel", _travel)
	_walked = (_walked + w.moved).posmodv(box * 2.0)
	if _above >= 0.0:  # the box keeps to the ground, this many metres over it, not to the camera
		position.y = w.ground_y + _above
		mat.set_shader_parameter(&"anchor", (_walked + Vector3(0.0, w.ground_y, 0.0)).posmodv(box * 2.0))
	else:
		mat.set_shader_parameter(&"anchor", _walked)
	mat.set_shader_parameter(&"clock", w.clock)
	if veil and absf(w.ground_y - _ground_sent) > 0.002:
		_ground_sent = w.ground_y
		mat.set_shader_parameter(&"ground", _ground_sent)
	if absf(amount - _amount_sent) > 0.001:
		_amount_sent = amount
		mat.set_shader_parameter(&"strength", amount)


func _send_slow(gust: float, clean: float, w: PlanetWeather) -> void:
	var calm: bool = Settings.reduced_motion
	_drift = Vector3(_wind.x * gust, _wind.y, _wind.z * gust) * (0.4 if calm else 1.0)
	var sun: Vector2 = by_sun(_low_sun, w.sun_dir.dot(w.global_basis.y.normalized())) if cfg.has("low_sun") else Vector2.ONE
	mat.set_shader_parameter(&"alpha", lerpf(_alpha, _alpha_clean, clean) * (0.6 if calm else 1.0) * sun.y)
	if not veil:
		mat.set_shader_parameter(&"drift", _drift)
		if cfg.has("glow"):  # own light shows at night and fades by day
			mat.set_shader_parameter(&"glow", float(cfg["glow"]) * lerpf(1.0, float(cfg.get("glow_day", 0.0)), w.sky.daylight))
	var a := _tint.lerp(_tint_clean, clean) * w.light * sun.x
	mat.set_shader_parameter(&"tint", Vector3(a.r, a.g, a.b))
	if not veil:
		var b := _tint_b.lerp(_tint_b_clean, clean) * w.light
		mat.set_shader_parameter(&"tint_b", Vector3(b.r, b.g, b.b))
	if cfg.has("glint"):
		mat.set_shader_parameter(&"sun_dir", w.sun_dir)
		mat.set_shader_parameter(&"sun_tint", Vector3(w.sun_tint.r, w.sun_tint.g, w.sun_tint.b) * sun.x)
