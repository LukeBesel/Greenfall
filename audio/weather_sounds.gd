class_name WeatherSounds
extends Node
## The sound of the planets' own weather: one soft recorded loop for each spell (sand on the wind,
## sea fog, warm embers, ...), and for the showers and snow that follow the clouds. The loops are
## data/sounds/weather.json, "weather_<spell id>"; a spell without one is silent.
##
## What the air does is read, never set: the world's "PlanetWeather" node (planet/weather/
## planet_weather.gd: spell, level()) and its sky's rain and snow (planet/rainfall.gd). Both are
## looked up by name and read with get / call, so this file also runs where they do not exist.
##
## Two players at most: a spell and a shower, or a spell leaving while the next one comes. A player
## with nothing to say is stopped and lets go of its recording. Ambience bus: the "Wind and animals"
## slider sets it, and the pause holds it like every other world sound (Audio.is_world_paused).
##
## Verdance's shower has its sound already (audio/rain_bed.gd). A planet with a recorded shower
## (RAIN) plays that one instead, and its RainBed is kept still so that it never rains twice.
##
## One call: var ws := WeatherSounds.new(); world.add_child(ws); ws.setup(world).

const PREFIX: String = "weather_"
## The shower's loop on each planet. A planet that is not here keeps RainBed's.
const RAIN: Dictionary = {"ochre": "rain_soft", "tidewell": "rain_sea", "anvil": "rain_iron"}
const SNOW: String = "snow_soft"
## Spells that share another one's recording. A spell with neither (first_rain, rain_scent) is silent:
## the first has the shower's own sound, the second is a smell.
const SAME_AS: Dictionary = {"ember_night": "warm_embers", "ground_steam": "steam", "clear_wind": "clean_wind",
	"rain_breath": "ground_mist", "night_mist": "ground_mist", "silver_haze": "gold_dust", "copper_dusk": "gold_dust",
	"diamond_dusk": "diamond_dust"}
const FADE_S: float = 5.0  # from silence to full; the weather itself eases over about 24 s
const LEVEL_DB: float = 0.0  # a loop at full strength: the files are made at their own level
## The spells that are wind themselves: the planet's own wind loop gives way to them by up to
## WIND_DUCK_DB (it needs `duck_db` in audio/ambience.gd; without it nothing happens).
const WINDY: Array[String] = ["dust_wind", "sand_drift", "blowing_snow", "clean_wind", "sea_breeze"]
const WIND_DUCK_DB: float = -4.0

var world: Node
var planet: String = ""
var _voices: Array[Dictionary] = []  # {player, id, cur}: cur is what is heard now, 0..1
var _bed_stilled: bool = false


func setup(p_world: Node, p_planet: String = "") -> void:
	name = "WeatherSounds"
	world = p_world
	planet = p_planet if p_planet != "" else SkyDirector.current_planet_id()
	for i: int in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Weather%d" % (i + 1)
		p.bus = "Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else "SFX"
		p.volume_db = -80.0
		add_child(p)
		_voices.append({"player": p, "id": "", "cur": 0.0})


## Linear gain for a strength 0..1: in gently from the first of it, full at 1.
static func gain(strength: float) -> float:
	return sqrt(smoothstep(0.02, 1.0, clampf(strength, 0.0, 1.0)))


## What should be heard now: loop name -> strength 0..1. Empty when the air rests, and in space and
## on the map, where the weather is not drawn either.
func wanted() -> Dictionary:
	var out: Dictionary = {}
	if not is_instance_valid(world):
		return out
	var weather: Node = world.get_node_or_null("PlanetWeather")
	var sky: Object = world.get("sky_director") as Object
	if sky == null and weather:
		sky = weather.get("sky") as Object
	if sky and _hidden(sky):
		return out
	if weather and weather.has_method("level"):
		var spell: String = str(weather.get("spell"))
		_want(out, str(SAME_AS.get(spell, spell)), float(weather.call("level")))
	if sky:
		_want(out, str(RAIN.get(planet, "")), _num(sky, "rain"))
		_want(out, SNOW, _num(sky, "snow"))
	return out


func _want(out: Dictionary, id: String, strength: float) -> void:
	if id != "" and strength > 0.02 and Audio.has_sound(PREFIX + id):
		out[PREFIX + id] = maxf(clampf(strength, 0.0, 1.0), float(out.get(PREFIX + id, 0.0)))


static func _num(o: Object, key: String) -> float:
	var v: Variant = o.get(key)
	return float(v) if v is float or v is int else 0.0


static func _hidden(sky: Object) -> bool:
	var scale: Variant = sky.get("fog_scale")  # the map's height thins the fog
	if scale is float and float(scale) < 0.99:
		return true
	var space: Variant = sky.get("space_fn")
	return space is Callable and (space as Callable).is_valid() and bool((space as Callable).call())


func _process(delta: float) -> void:
	if Audio.is_world_paused():  # a story pause does not stop the tree: no fades, no new loop
		return
	step(minf(delta, 0.25), wanted())


## One step toward `want` (tests call it directly).
func step(dt: float, want: Dictionary) -> void:
	_still_rain_bed()
	for id: String in want:  # a new sound takes a silent player, or waits for one
		if _voice_of(id).is_empty():
			var idle: Dictionary = _voice_of("")
			if not idle.is_empty():
				_give(idle, id)
	var wind: float = 0.0
	for v: Dictionary in _voices:
		if v["id"] == "":
			continue
		var target: float = float(want.get(v["id"], 0.0))
		v["cur"] = move_toward(float(v["cur"]), target, dt / FADE_S)
		if str(v["id"]).trim_prefix(PREFIX) in WINDY:
			wind = maxf(wind, float(v["cur"]))
		_drive(v, target)
	_duck_wind(WIND_DUCK_DB * wind)


func _voice_of(id: String) -> Dictionary:
	for v: Dictionary in _voices:
		if v["id"] == id:
			return v
	return {}


func _give(v: Dictionary, id: String) -> void:
	var takes: Array = Audio.streams_of(id)
	if takes.is_empty():
		return
	v["id"] = id
	v["cur"] = 0.0
	(v["player"] as AudioStreamPlayer).stream = takes[0]


func _drive(v: Dictionary, target: float) -> void:
	var p: AudioStreamPlayer = v["player"]
	var g: float = gain(float(v["cur"]))
	if g > 0.003:
		AudioVol.set_db(p, LEVEL_DB + linear_to_db(g))
		if not p.playing and not Audio.holds(p):  # a paused loop stays paused
			p.play(randf() * maxf(0.0, p.stream.get_length() - 1.0))
		return
	if p.playing:
		p.stop()
	if target <= 0.0:
		p.stream = null
		p.volume_db = -80.0
		v["id"] = ""
		v["cur"] = 0.0


## The loops that sound now, for tests and dev prints.
func heard() -> Array[String]:
	var out: Array[String] = []
	for v: Dictionary in _voices:
		if (v["player"] as AudioStreamPlayer).playing:
			out.append(str(v["id"]))
	return out


## This planet's shower is a recording of its own: RainBed stays silent here.
func _still_rain_bed() -> void:
	if _bed_stilled or not RAIN.has(planet) or not Audio.has_sound(PREFIX + str(RAIN[planet])):
		return
	var bed: Node = world.get_node_or_null("RainBed") if is_instance_valid(world) else null
	if bed and bed.get("cfg") is Dictionary:
		(bed.get("cfg") as Dictionary)["enabled"] = false
		_bed_stilled = true


func _duck_wind(db: float) -> void:
	var beds: Object = Audio.get("_ambience") as Object
	if beds and beds.get("duck_db") != null:
		beds.set("duck_db", db)


func _exit_tree() -> void:
	_duck_wind(0.0)
	for v: Dictionary in _voices:
		(v["player"] as AudioStreamPlayer).stop()
