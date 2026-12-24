class_name WeatherReactions
extends Node
## How Lumi, the crew and the plants take a little notice of the planet's weather. PlanetWeather
## makes one in attach(). All of it is small, and none of it touches how Lumi or a robot moves:
##   plants and cloth  sway more or less with the spell's "wind", and a little more in rain or snow
##   robot lamps       brighten with the spell's "lamps"
##   Lumi, standing    keeps his lids a little lower in sand and ash; now and then shakes off what
##                     the spell "leaves" on him; looks up once when a "lovely" spell begins
##   one near robot    nods now and then in sand, snow or ash
## It works a few times a second, and everything is back as it was when it leaves the tree.

const EVERY_S: float = 0.2
## Wind and lamps change no faster than this a second, in steps no smaller than STEP.
const EASE: float = 0.1
const STEP: float = 0.02
const RAIN_WIND: float = 0.15
const SNOW_WIND: float = 0.08
const SQUINT := {"sand": 0.22, "ash": 0.18}
## Seconds between two shakes, and in the weather before the first.
const SHAKE_GAP: float = 90.0
const SHAKE_FIRST: float = 25.0
## Idle seconds in which he may shake: after he has settled, before he gets drowsy.
const SHAKE_IDLE := Vector2(2.5, 26.0)
const GLANCE_S: float = 3.2
const GLANCE_WITHIN: float = 90.0
const NOD_GAP := Vector2(45.0, 100.0)
const NOD_NEAR_M: float = 14.0

var weather: PlanetWeather
var world: Node
var wind: float = 1.0
var lamps: float = 1.0
var _wind_sent: float = 1.0
var _lamps_sent: float = 1.0
var _t: float = 0.0
var _spell: String = ""
var _look_up: float = 0.0      # seconds left in which a new lovely spell is worth a look
var _shake_in: float = SHAKE_FIRST
var _asked: String = ""        # the fidget asked for and not begun yet
var _asked_s: float = 0.0
var _nod_in: float = NOD_GAP.x
var _idle: LumiIdle


static func make(w: PlanetWeather, p_world: Node) -> WeatherReactions:
	var r := WeatherReactions.new()
	r.name = "Reactions"
	r.weather = w
	r.world = p_world
	return r


func _process(delta: float) -> void:
	_t += delta
	if _t < EVERY_S:
		return
	step(_t)
	_t = 0.0


func step(dt: float) -> void:
	if not is_instance_valid(weather.sky):
		return
	_things(dt)
	_lumi(dt)
	_crew(dt)


## What sticks to him now: the spell's own, or the shower's ("" for nothing).
func leaves() -> String:
	if weather.level() > 0.35 and weather.says("leaves") is String:
		return weather.says("leaves")
	if weather.sky.rain > 0.4:
		return "wet"
	return "snow" if weather.sky.snow > 0.4 else ""


func _things(dt: float) -> void:
	var goal: float = clampf(weather.eased("wind", 1.0) + weather.sky.rain * RAIN_WIND + weather.sky.snow * SNOW_WIND, 0.5, 1.6)
	if Settings.reduced_motion:
		goal = minf(goal, 1.0)
	wind = move_toward(wind, goal, EASE * dt)
	if absf(wind - _wind_sent) >= STEP or (wind == 1.0 and _wind_sent != 1.0):
		_wind_sent = wind
		FloraKit.set_wind(wind)
	lamps = move_toward(lamps, clampf(weather.eased("lamps", 1.0), 1.0, 1.6), EASE * dt)
	if absf(lamps - _lamps_sent) >= STEP or (lamps == 1.0 and _lamps_sent != 1.0):
		if RobotVisual.light_lamps(lamps):
			_lamps_sent = lamps


func _lumi(dt: float) -> void:
	if weather.spell != _spell:
		_spell = weather.spell
		_look_up = GLANCE_WITHIN if bool(weather.says("lovely", false)) else 0.0
	var p: Patch = world.get("patch") as Patch if is_instance_valid(world) else null
	if p == null or p.model == null:
		return
	_idle = p.idle_life
	_look_up = maxf(_look_up - dt, 0.0)
	var on_him: String = leaves()
	var squint: float = float(SQUINT.get(str(weather.says("leaves", "")), 0.0)) * weather.level()
	_idle.squint = move_toward(_idle.squint, squint, EASE * dt)
	_shake_in = maxf(_shake_in - dt, 0.0) if on_him != "" else maxf(_shake_in, SHAKE_FIRST)
	if _asked != "":
		_wait_for_shake(dt)
		return
	if Settings.reduced_motion or _idle.busy or LumiIdle.patch_busy(p):
		return
	# Up into the air in front of him, a little to one side.
	if _look_up > 0.0 and weather.level() > 0.3 and _idle.glance_at(p.model.global_transform * Vector3(1.8, LumiIdle.EYE_H + 3.0, -6.0), GLANCE_S):
		_look_up = 0.0
		return
	if on_him != "" and _shake_in <= 0.0 and _idle.fidget == "" and _idle.script_fidgets.is_empty() \
			and p._idle_time > SHAKE_IDLE.x and p._idle_time < SHAKE_IDLE.y:
		_asked = "fin" if on_him == "wet" and _idle.kinds.has("fin") else "shake"
		_asked_s = 0.0
		_idle.script_fidgets = [[p._idle_time, _asked]]


## He takes it up as soon as his head is home. If he walks off first, it is forgotten.
func _wait_for_shake(dt: float) -> void:
	_asked_s += dt
	if _idle.script_fidgets.is_empty():
		_asked = ""
		_shake_in = SHAKE_GAP
	elif _idle.busy or _asked_s > 3.0:
		_forget()
		_shake_in = 5.0


func _forget() -> void:
	if _asked == "":
		return
	_asked = ""
	_idle.script_fidgets = []
	_idle._fidget_at = maxf(_idle._fidget_at, _idle.idle_time + LumiIdle.FIDGET_GAP.x)


func _crew(dt: float) -> void:
	if not leaves() in ["sand", "snow", "ash"]:
		return
	_nod_in -= dt
	if _nod_in > 0.0:
		return
	_nod_in = randf_range(NOD_GAP.x, NOD_GAP.y)
	if Settings.reduced_motion:
		return
	var best: RobotVisual = null
	var near: float = NOD_NEAR_M
	var at: Vector3 = weather.sky.player_fn.call() if weather.sky.player_fn.is_valid() else weather.global_position
	for n: Node in get_tree().get_nodes_in_group("robot"):
		var v: RobotVisual = n.get("visual") as RobotVisual
		if v == null or not v.full_body or v.mood == RobotVisual.MOOD_REST or not v.is_visible_in_tree():
			continue
		var d: float = v.global_position.distance_to(at)
		if d < near:
			near = d
			best = v
	if best:
		best.nod(0.3)


func _exit_tree() -> void:
	wind = 1.0
	lamps = 1.0
	_wind_sent = 1.0
	_lamps_sent = 1.0
	FloraKit.set_wind(1.0)
	RobotVisual.light_lamps(1.0)
	if _idle:
		_forget()
		_idle.squint = 0.0
	_idle = null
