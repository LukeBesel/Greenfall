class_name PlanetWeather
extends Node3D
## Each planet's own weather (data/weather/<planet>.json), beside the showers and snow that follow
## the clouds (planet/rainfall.gd). A planet has a few spells: sand on the wind, sea fog, diamond
## dust, warm ash, seeds in the evening light. One at a time comes in slowly, stays a few minutes and
## leaves; between them the air rests. As the planet is cleaned its spells turn: the rough ones get
## rare and thin, the beautiful ones come in, so the player sees the work in the sky.
##
## Calm by rule (Lucas): nothing flashes, nothing shakes the camera, everything eases over many
## seconds, and the way ahead always shows (FOG_MAX, and the sheets open round Lumi).
## Cheap by rule: each layer is one draw that moves by itself in the shader (WeatherLayer).
##
## One call from OrbitLayers: PlanetWeather.attach(world, sky). Dev: --weather=SPELL[,AMOUNT] holds a
## spell, --weather-clean=0..1 says how healed the planet is, --no-weather turns it off,
## --weather-log prints every change.

## The most a spell may thicken the distance fog.
const FOG_MAX: float = 2.2
const EASE_S: float = 24.0
const SLOW_S: float = 0.1
const WARN_S: float = 14.0
const LENT_IN_S: float = 7.0
const LENT_OUT_S: float = 10.0

signal spell_began(id: String)
signal spell_ended(id: String)
## A spell with a "storm" block comes in WARN_S (WindStorm: the sign and Juno's word).
signal storm_coming(id: String)

var sky: SkyDirector
var rainfall: Rainfall
var cfg: Dictionary = {}
var planet: String = ""
var layers: Dictionary = {}  # id -> WeatherLayer
## The spell in the air ("" while it rests), and how strong it is now, 0..1.
var spell: String = ""
var strength: float = 0.0
var left: float = 0.0  # seconds until it leaves, or until the next one comes
var coming: String = ""  # the storm that was announced and hasn't begun
var calm: float = 0.0    # seconds without another storm, counted from the end of the last one
## How healed the weather is, 0..1: the planet's cleaned share, with a little of the land round Lumi.
var clean: float = 0.0
# What the layers share each frame.
var moved := Vector3.ZERO    # how far the camera moved this frame, in the layers' own axes
var clock: float = 0.0
var ground_y: float = -3.0
var light := Color.WHITE
var sun_dir := Vector3.UP
var sun_tint := Color.WHITE
var gust: float = 1.0
## True in one frame of every SLOW_S: what changes over seconds is worked out and sent then.
var slow: bool = true

var _world: Node
var _axes := Basis.IDENTITY
var _eye := Vector3.ZERO
var _held: float = -1.0
var _lent: String = ""       # a spell somebody asked for (lend), and what was in the air before it
var _kept: String = ""
var _held_clean: float = -1.0
var _going: bool = false     # the lent one is leaving
var _rng := RandomNumberGenerator.new()
var _save_t: float = 0.0
var _slow_t: float = 0.0
var _spells: Dictionary = {}  # id -> its block
var _has_storm: bool = false


static func load_cfg(id: String) -> Dictionary:
	var path: String = "res://data/weather/%s.json" % id
	if not FileAccess.file_exists(path):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if d is Dictionary else {}


static func attach(world: Node, p_sky: SkyDirector) -> PlanetWeather:
	if DevHooks.has("no-weather"):
		return null
	var id: String = SkyDirector.current_planet_id()
	var c: Dictionary = load_cfg(id)
	if c.is_empty():
		return null
	var w := PlanetWeather.new()
	w.name = "PlanetWeather"
	w.sky = p_sky
	w.planet = id
	w._world = world
	w.rainfall = world.get_node_or_null("Rainfall") as Rainfall
	w.setup(c)
	world.add_child(w)
	w.add_child(WeatherReactions.make(w, world))  # Lumi, the crew and the plants take a little notice
	w.add_child(WindStorm.make(w, world))
	p_sky.air_fn = w.color_air
	return w


static func of(world: Node) -> PlanetWeather:
	return world.get_node_or_null("PlanetWeather") as PlanetWeather if world else null


func setup(c: Dictionary) -> void:
	cfg = c
	for s: Dictionary in cfg.get("spells", []):
		_spells[str(s["id"])] = s
		_has_storm = _has_storm or s.has("storm")
	for id: String in cfg.get("layers", {}):
		var l := WeatherLayer.make(id, cfg["layers"][id])
		layers[id] = l
		add_child(l)
	var saved: Dictionary = GameState.flags.get(_flag(), {}) if GameState.flags.get(_flag()) is Dictionary else {}
	# Seed old saves from this world. JSON numbers can't round-trip the
	# 64-bit generator state, so subsequent visits resume it as text.
	_rng.seed = ("%s|%d" % [_flag(), int(GameState.created_unix)]).hash()
	var roll: Variant = saved.get("roll")
	if roll is String and str(roll).is_valid_int():
		_rng.state = str(roll).to_int()
	calm = float(saved.get("calm", 0.0))
	if _spells.has(str(saved.get("spell", ""))):  # a Continue finds the weather it left
		spell = str(saved["spell"])
		var fade: Variant = saved.get("strength")
		if fade is float or fade is int:
			left = maxf(0.0, float(saved.get("left", 60.0)))
			strength = clampf(float(fade), 0.0, 1.0)
		else:
			left = maxf(20.0, float(saved.get("left", 60.0)))
			strength = 1.0
		_said.call_deferred("goes on")
	else:
		left = float(saved.get("left", cfg.get("first_rest", 90.0)))
		# WindStorm reads coming to keep the sign up. The spoken warning
		# already played, and turn() still waits for an unobstructed view.
		var warned := str(saved.get("coming", ""))
		if _spells.has(warned) and _spells[warned].has("storm") and calm <= 0.0:
			coming = warned
			left = clampf(left, 0.0, WARN_S)
	if cfg.has("extra"):  # a planet's own moment, with its own rules (a node script with `weather`)
		var extra: Node = (load(str(cfg["extra"])) as GDScript).new()
		extra.name = "Extra"
		extra.set("weather", self)
		add_child(extra)
	if DevHooks.has("weather"):
		hold(DevHooks.get_s("weather", ""))
	if DevHooks.has("weather-clean"):
		_held_clean = clampf(DevHooks.get_f("weather-clean", 1.0), 0.0, 1.0)


## Renders and tests: keep one spell ("SPELL" or "SPELL,AMOUNT"; "-" for none) and, if given, one health.
func hold(what: String, p_clean: float = -1.0) -> void:
	var a: PackedStringArray = what.split(",")
	spell = a[0] if _spells.has(a[0]) else ""
	_held = clampf(float(a[1]) if a.size() > 1 else 1.0, 0.0, 1.0)
	strength = _held if spell != "" else 0.0
	if p_clean >= 0.0:
		_held_clean = p_clean
	if spell == "" and a[0] != "-":
		push_warning("--weather=%s: %s has %s" % [a[0], planet, ", ".join(_spells.keys())])


## A race brings its own weather (planet/races/races.gd): `id` comes in within a few seconds and stays
## until "" is asked for. Then it settles, and what was in the air before goes on. Never saved.
func lend(id: String) -> void:
	if id != "" and _spells.has(id) and _held < 0.0:
		if _lent == "":
			_kept = spell
			if is_storm() or coming != "":  # no storm of the planet's own right after the race's
				_kept = ""
				coming = ""
				left = 30.0
				calm = _span(_storm_calm(), 240.0, 420.0)
		if spell != id:
			spell = id
			strength = 0.0
			spell_began.emit(id)
		_lent = id
		_going = false
	elif id == "" and _lent != "":
		_going = true


func _turn_lent(delta: float) -> void:
	strength = move_toward(strength, 0.0 if _going else 1.0, delta / (LENT_OUT_S if _going else LENT_IN_S))
	if _going and strength <= 0.0:
		spell_ended.emit(_lent)
		_lent = ""
		_going = false
		spell = _kept
		if spell != "":
			spell_began.emit(spell)


func _flag() -> String:
	return "weather_" + planet


## Whether a spell may come now: the hour it asks for, and wet ground for the ones that follow rain.
## "when": any, day, night, low_sun (dawn and dusk), after_rain.
static func fits(when: String, daylight: float, time_of_day: float, wet: float, raining: float) -> bool:
	match when:
		"day": return daylight > 0.6
		"night": return daylight < 0.25
		"low_sun": return absf(time_of_day - 0.25) < 0.07 or absf(time_of_day - 0.75) < 0.07
		"after_rain": return wet > 0.25 and raining < 0.2
	return true


## Whether this spell suits the hour. "sun_height" [from, to] (sine of the sun's height), if given,
## stands for the hour in "when": far from the equator the sun is low much of the day.
func _hour_fits(s: Dictionary, wet: float, shower: float) -> bool:
	if s.has("sun_height") and sky.sun and sky.player_fn.is_valid():
		var h: float = sky.sun.global_basis.z.dot((sky.player_fn.call() as Vector3).normalized())
		return h >= float(s["sun_height"][0]) and h <= float(s["sun_height"][1])
	return fits(str(s.get("when", "any")), sky.daylight, sky.time_of_day, wet, shower)


## How likely a spell is on a planet this healed.
static func weight_of(s: Dictionary, p_clean: float) -> float:
	var w: float = float(s.get("weight", 1.0))
	return maxf(0.0, lerpf(w, float(s.get("weight_clean", w)), p_clean))


## How strong it gets on a planet this healed.
static func full_of(s: Dictionary, p_clean: float) -> float:
	var a: float = float(s.get("amount", 1.0))
	return clampf(lerpf(a, float(s.get("amount_clean", a)), p_clean), 0.0, 1.0)


func _pick() -> String:
	var total: float = 0.0
	var can: Array[Dictionary] = []
	var wet: float = rainfall.wet if rainfall else 0.0
	var shower: float = raining()
	for id: String in _spells:
		var s: Dictionary = _spells[id]
		var w: float = weight_of(s, clean)
		if shower > 0.3 and not bool(s.get("with_rain", false)):
			continue
		if calm > 0.0 and s.has("storm"):
			continue
		if w > 0.0 and _hour_fits(s, wet, shower):
			can.append(s)
			total += w
	var at: float = _rng.randf() * total
	for s: Dictionary in can:
		at -= weight_of(s, clean)
		if at <= 0.0:
			return str(s["id"])
	return ""


func _span(v: Variant, lo: float, hi: float) -> float:
	return _rng.randf_range(float(v[0]), float(v[1])) if v is Array and (v as Array).size() == 2 else _rng.randf_range(lo, hi)


## The spells' own clock.
func turn(delta: float) -> void:
	if _held >= 0.0:
		strength = _held if spell != "" else 0.0
		return
	if delta <= 0.0:
		return  # a paused film still gives us frames
	if _lent != "":
		_turn_lent(delta)
		return
	var before := _rng.state
	var fading: bool = left <= 0.0 and spell != ""
	if sky.weather_grace > 0.0:  # clear air for the opening, a landing, a repair
		strength = move_toward(strength, 0.0, delta * 0.25)
		return
	# The sign needs the window in front and no film or map. Wait to draw the next spell
	# if it could be a storm, and give an announced one all its visible seconds.
	# Weather already in progress, including a race taking over, goes on as usual.
	if _has_storm and spell == "" and (coming != "" or left <= delta) and not _racing() \
			and (InputGuard.away or StoryScene.taken(_world)):
		return
	if not fading:
		left -= delta
	if spell != "":
		coming = ""
	calm = maxf(0.0, calm - delta)
	if is_storm() and _racing():
		left = minf(left, 0.0)  # a race has its own weather
	if spell == "":
		if left > 0.0:
			pass
		elif _racing() or (coming == "" and (_event_near() or _too_early())):
			coming = ""
			left = 30.0
		elif coming != "":
			_begin(coming)
		else:
			var next: String = _pick()
			if next == "":
				left = 20.0  # nothing fits this hour
			elif _spells[next].has("storm"):
				coming = next
				left = WARN_S
				storm_coming.emit(next)
			else:
				_begin(next)
	elif fading:
		strength = move_toward(strength, 0.0, delta / EASE_S)
		if strength <= 0.0:
			var was := spell
			if is_storm():
				calm = _span(says("storm").get("calm"), 240.0, 420.0)
			spell = ""
			left = _span(cfg.get("rests"), 80.0, 200.0)
			_said("%s is over, rest" % was)
			spell_ended.emit(was)
	else:
		strength = move_toward(strength, 1.0, delta / EASE_S)
		# An evening's spell doesn't stay on into noon.
		var hour: String = str(_spells[spell].get("when", "any"))
		if hour in ["day", "night", "low_sun"] and strength >= 1.0 and not _hour_fits(_spells[spell], 0.0, 0.0):
			left = minf(left, 5.0)
		elif raining() > 0.3 and not bool(_spells[spell].get("with_rain", false)):
			left = minf(left, 0.0)  # a shower takes over
	_save_t -= delta
	if _save_t <= 0.0 or before != _rng.state:
		_save_t = 5.0
		GameState.flags[_flag()] = {"spell": spell, "coming": coming, "strength": strength,
			"left": maxf(left, 0.0), "calm": calm, "roll": str(_rng.state)}


func _begin(id: String) -> void:
	coming = ""
	spell = id
	left = _span(_spells[id].get("lasts"), 120.0, 240.0)
	_said("begins")
	spell_began.emit(id)


## The calm the planet's storm asks for after itself.
func _storm_calm() -> Variant:
	for id: String in _spells:
		if _spells[id].has("storm"):
			return _spells[id]["storm"].get("calm")
	return null


func _racing() -> bool:
	return is_instance_valid(_world) and _world.is_inside_tree() and Races.running(_world)


func is_storm() -> bool:
	return says("storm") is Dictionary


## A surprise event (systems/events.gd) is on, or about to be: no weather starts on top of it.
func _event_near() -> bool:
	var ev: WorldEvents = _world.get("events") as WorldEvents if is_instance_valid(_world) else null
	if ev == null:
		return false
	return not ev.active.is_empty() or float(WorldEvents.persist_state().get("next_in", 999.0)) < EASE_S * 2.0


## "from_hexes": no spell before the save has cleaned this many hexes (the first lesson has clear air).
func _too_early() -> bool:
	return int(GameState.stats.get("hexes_cleaned", 0)) < int(cfg.get("from_hexes", 0))


## The other way round, for the events: a spell is just coming in, so an event should wait a little.
func arriving() -> bool:
	return coming != "" or (spell != "" and left > 0.0 and strength < 1.0)


## A shower from the clouds, or the Rain Shower event.
func raining() -> float:
	var ev: WorldEvents = _world.get("events") as WorldEvents if is_instance_valid(_world) else null
	return 1.0 if ev and str(ev.active.get("id", "")) == "rain_shower" else maxf(sky.rain, sky.snow)


func _said(what: String) -> void:
	if DevHooks.has("weather-log"):
		print("[weather] %s: %s %s, %.0f s, clean %.2f, hour %.2f" % [planet, spell, what, left, clean, sky.time_of_day])


## How strong the present spell shows, with the planet's health in it.
func level() -> float:
	if spell == "":
		return 0.0
	return smoothstep(0.0, 1.0, strength) * full_of(_spells[spell], clean)


## A number of the present spell (its "wind", "lamps", ...), eased in from `rest` with the spell.
func eased(key: String, rest: float) -> float:
	if spell == "" or not _spells[spell].has(key):
		return rest
	return lerpf(rest, float(_spells[spell][key]), level())


## How many times thicker than usual the present spell makes the air (its "fog_mult", with the planet's health
## in it). It counts from the spell's first seconds to its last ones: 1.0 without a spell.
func thickness() -> float:
	var air: Dictionary = says("air", {})
	var dirty: float = float(air.get("fog_mult", 1.0))
	return lerpf(dirty, float(air.get("fog_mult_clean", dirty)), clean)


## Anything else the present spell says ("leaves", "lovely"), or `fallback`.
func says(key: String, fallback: Variant = null) -> Variant:
	return (_spells[spell] as Dictionary).get(key, fallback) if spell != "" else fallback


func _process(delta: float) -> void:
	if sky == null or not sky.eye_fn.is_valid():
		return
	if not Loader.busy() and not sky.weather_frozen:
		turn(delta)
	elif _held >= 0.0:
		strength = _held
	clean = _held_clean if _held_clean >= 0.0 else clampf(sky.clarity * 0.8 + (1.0 - sky.haze) * 0.2, 0.0, 1.0)
	_slow_t -= delta
	slow = _slow_t <= 0.0
	if slow:
		_slow_t = SLOW_S
	_follow(delta)
	var shown: float = level()
	# The dust a storm raises in the whole sky; a healed planet has none left to raise.
	sky.spell_storm = shown * float((says("storm") as Dictionary).get("dust", 0.0)) * (1.0 - clean) if is_storm() else 0.0
	var hidden: bool = sky.fog_scale < 0.99 or (sky.space_fn.is_valid() and bool(sky.space_fn.call()))
	if shown <= 0.0 or hidden:
		for id: String in layers:
			(layers[id] as WeatherLayer).step(delta, 0.0, gust, clean, self)
		return
	var uses: Dictionary = _spells[spell].get("layers", {})
	for id: String in layers:
		var a: float = shown * float(uses.get(id, 0.0))
		(layers[id] as WeatherLayer).step(delta, clampf(a, 0.0, 1.0), gust, clean, self)


## The layers' axes travel with the camera round the globe: up is always the local up, and the turn
## from one place to the next is the smallest one, so the air never swings while Lumi walks.
func _follow(delta: float) -> void:
	var e: Vector3 = sky.eye_fn.call()
	if e.length_squared() < 1.0:
		return
	var up := e.normalized()
	if _eye == Vector3.ZERO or _eye.distance_squared_to(e) > 40000.0:  # the first frame, or a flight
		_axes = SphereGrid.frame(e)
		moved = Vector3.ZERO
	else:
		_axes = (Basis(Quaternion(_axes.y, up)) * _axes).orthonormalized()
		moved = _axes.inverse() * (e - _eye)
	_eye = e
	global_transform = Transform3D(_axes, e)
	if not Settings.reduced_motion:
		clock = fposmod(clock + delta, 36000.0)
	# Gusts: long slow waves, never a jolt.
	gust = 1.0 if Settings.reduced_motion else 1.0 + 0.28 * sin(clock * 0.21) + 0.16 * sin(clock * 0.53 + 1.3)
	var p: Vector3 = sky.player_fn.call() if sky.player_fn.is_valid() else e - up * 3.0
	ground_y = lerpf(ground_y, clampf(p.length() - e.length(), -12.0, 0.5), clampf(delta * 6.0, 0.0, 1.0))
	# The colour of the hour: pale by day, gold with a low sun, dim blue at night.
	if slow and sky.sun:
		sun_dir = sky.sun.global_basis.z
		sun_tint = sky.sun.light_color * clampf(sky.sun.light_energy * 0.4, 0.0, 1.0)
		var by_day := Color(1, 1, 1).lerp(sky.sun.light_color, 0.55)
		light = (Color(0.2, 0.25, 0.38)).lerp(by_day, sky.daylight)


## Called by SkyDirector after it has set the hour's light and fog. A spell's "air":
## fog_mult (how much thicker the distance gets), fog (colour) and fog_mix, sun (light left),
## ambient (fill left), ambient_tint (its colour); "sky": sky shader numbers it eases toward. "_clean" values are the healed
## planet's.
func color_air(env: Environment, sun: DirectionalLight3D, shader: ShaderMaterial) -> void:
	var k: float = level()
	if k <= 0.001:
		_sky_back(shader)
		return
	var s: Dictionary = _spells[spell]
	var air: Dictionary = s.get("air", {})
	if not air.is_empty():
		var c := SkyDirector._col(air.get("fog"), env.fog_light_color).lerp(SkyDirector._col(air.get("fog_clean", air.get("fog")), env.fog_light_color), clean)
		c = c * lerpf(0.22, 1.0, sky.daylight) if air.has("fog") else env.fog_light_color
		env.fog_light_color = env.fog_light_color.lerp(c, float(air.get("fog_mix", 0.4)) * k)
		var thick: float = clampf(_num(air, "fog_mult", 1.0), 0.3, FOG_MAX)
		if thick > 1.0:  # a dust storm already fills the distance: the spell adds little to it
			thick = lerpf(thick, 1.0, clampf(maxf(sky.storm, maxf(sky.weather_storm, sky.spell_storm)) * 2.0, 0.0, 1.0))
		env.fog_density *= lerpf(1.0, thick, k)
		sun.light_energy *= lerpf(1.0, _num(air, "sun", 1.0), k)
		env.ambient_light_energy *= lerpf(1.0, _num(air, "ambient", 1.0), k)
		if air.has("ambient_tint"):
			env.ambient_light_color *= Color.WHITE.lerp(SkyDirector._col(air["ambient_tint"], Color.WHITE), k)
	var sk: Dictionary = s.get("sky", {})
	if sk.is_empty():
		_sky_back(shader)
	for key: String in sk:
		var rest: float = _sky_rest(shader, key)
		shader.set_shader_parameter(key, lerpf(rest, float(sk[key]), k))
		_sky_set[key] = rest


var _sky_set: Dictionary = {}


## The value the sky has without this spell. Keys with a "_clean" twin are set afresh by the director
## each frame; the others are remembered from before the spell.
func _sky_rest(shader: ShaderMaterial, key: String) -> float:
	if (sky.planet_sky.get("shader", {}) as Dictionary).has(key + "_clean"):
		return float(shader.get_shader_parameter(key))
	if _sky_set.has(key):
		return float(_sky_set[key])
	var v: Variant = shader.get_shader_parameter(key)
	if v == null:
		v = RenderingServer.shader_get_parameter_default(shader.shader.get_rid(), key)
	return float(v) if v != null else 0.0


func _sky_back(shader: ShaderMaterial) -> void:
	if _sky_set.is_empty():
		return
	for key: String in _sky_set:
		if not (sky.planet_sky.get("shader", {}) as Dictionary).has(key + "_clean"):
			shader.set_shader_parameter(key, _sky_set[key])
	_sky_set.clear()


func _num(d: Dictionary, key: String, fallback: float) -> float:
	var a: float = float(d.get(key, fallback))
	return lerpf(a, float(d.get(key + "_clean", a)), clean)
