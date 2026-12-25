class_name OchreLandAir
extends Node
## [ochre-land] What the wind and the hour do to the land between Ochre's bases: it tells the haul
## roads how hard the sand blows across them (ochre_haul_road.gdshader), and the flowers whether it is
## day (OchreLandBlooms). The planet's own weather decides (planet/weather/planet_weather.gd,
## data/weather/ochre.json): a light breeze most of the time, streams of sand in a sand drift, next to
## nothing on a still noon.
## Four small numbers, a few times a second, for all the road there is: nothing is done per strip, and
## while the air is as it was nothing is sent at all.

const EVERY_S: float = 0.25
const EASE: float = 0.08              # blow changes no faster than this a second
const BREEZE: float = 0.3
const STILL: float = 0.06
const WIND := Vector3(5.5, 0.0, 1.0)  # in the weather's axes, when its data names none ("ribbons")
const LOOK_AGAIN_S: float = 5.0

var land: OchreHinter
var blooms: OchreLandBlooms
var blow: float = BREEZE
var wind := Vector3.RIGHT
var awake: float = 1.0
var sent: int = 0                     # for the checks: how often something went to the road's material
var _weather: PlanetWeather
var _look_in: float = 0.0
var _t: float = 0.0
var _last: Array = []


static func make(p_land: OchreHinter, p_blooms: OchreLandBlooms) -> OchreLandAir:
	var a := OchreLandAir.new()
	a.name = "Air"
	a.land = p_land
	a.blooms = p_blooms
	return a


func _process(delta: float) -> void:
	_t += delta
	if _t < EVERY_S:
		return
	step(_t)
	_t = 0.0


func step(dt: float) -> void:
	if land.focus == null or not is_instance_valid(land.focus) or not land.focus.is_inside_tree():
		return
	_find_weather(dt)
	blow = move_toward(blow, goal(_weather), EASE * dt)
	wind = _wind_at(land.focus.global_position)
	awake = 1.0
	if _weather != null and is_instance_valid(_weather.sky):
		awake = lerpf(0.45, 1.0, _weather.sky.daylight)
	if blooms != null:
		blooms.set_awake(awake)
	_send()


## How hard the sand blows, 0..1, in this weather: from the spell's own "wind" (1 is a usual day, 1.4 a
## sand drift, 0.7 a still noon), with its slow gusts.
static func goal(w: PlanetWeather) -> float:
	if w == null or not is_instance_valid(w):
		return BREEZE
	return strength(w.eased("wind", 1.0), w.gust)


static func strength(p_wind: float, gust: float) -> float:
	return clampf((BREEZE + (p_wind - 1.0) * 1.75) * lerpf(1.0, gust, 0.6), STILL, 1.0)


## The world is still being put together when the land is made: the weather comes later.
func _find_weather(dt: float) -> void:
	if _weather != null and is_instance_valid(_weather):
		return
	_weather = null
	_look_in -= dt
	if _look_in > 0.0:
		return
	_look_in = LOOK_AGAIN_S
	var host: Node = land.get_parent()
	while host != null and _weather == null:
		_weather = PlanetWeather.of(host)
		host = host.get_parent()


## Where the air goes at `pos`: the way the weather's own sand flies, level with the ground.
func _wind_at(pos: Vector3) -> Vector3:
	var up: Vector3 = pos.normalized()
	var v: Vector3 = WIND
	var axes: Basis = SphereGrid.frame(up)
	if _weather != null:
		axes = _weather.global_basis
		var d: Variant = ((_weather.cfg.get("layers", {}) as Dictionary).get("ribbons", {}) as Dictionary).get("drift")
		if d is Array and (d as Array).size() == 3:
			v = Vector3(float(d[0]), 0.0, float(d[2]))
	var out: Vector3 = axes * v
	out -= up * out.dot(up)
	return out.normalized() if out.length() > 0.01 else SphereGrid.frame(up).x


func _send() -> void:
	if land._road_mm == null:
		return
	var calm: bool = Settings.reduced_motion
	var next: Array = [snappedf(blow * (0.5 if calm else 1.0), 0.01), wind.snappedf(0.02), 0.4 if calm else 1.0, 0.0 if Settings.quality <= 0 else 1.0]
	if next == _last:
		return
	_last = next
	sent += 1
	var mat := land._road_mm.multimesh.mesh.surface_get_material(0) as ShaderMaterial
	mat.set_shader_parameter(&"blow", next[0])
	mat.set_shader_parameter(&"wind", wind)
	mat.set_shader_parameter(&"pace", next[2])
	mat.set_shader_parameter(&"fine_sand", next[3])
