extends Node
## The one time it rains on Ochre. A diary there says it rained once, with a star drawn beside it;
## late in the cleaning, on a clear day, Lumi sees it too: a short warm shower with the sun out, then
## the mist that smells of rain, then clean air. Once per save.
##
## Attached by PlanetWeather ("extra" in data/weather/ochre.json); its numbers are the "first_rain"
## block there. It drives the real Rainfall node, so the drops, the wet ground, the sound and the
## puddles are the ones every planet has.
##
## GameState.flags.ochre_first_rain is the time left of the whole moment, rain and mist together:
## missing before it, 0 once it is over. A quit in the middle picks it up where it stopped.
## Dev: --weather=first_rain and --weather=rain_scent hold the two halves.

const FLAG: String = "ochre_first_rain"
const RAIN: String = "first_rain"
const MIST: String = "rain_scent"

var weather: PlanetWeather
var amount: float = 0.0
var _calm: float = 0.0  # how long everything has been right for it


func _process(delta: float) -> void:
	if weather and weather.sky and weather.rainfall:
		step(delta)


func num(key: String, fallback: float) -> float:
	return float((weather.cfg.get("first_rain", {}) as Dictionary).get(key, fallback))


func step(delta: float) -> void:
	if weather._held >= 0.0:  # renders
		if weather.spell == RAIN:
			weather.rainfall.amount = num("amount", 0.6) * weather.strength
		return
	if not GameState.flags.has(FLAG):
		_calm = _calm + delta if not _waiting() and may_begin() else 0.0
		if _calm < num("calm_s", 30.0):
			return
		GameState.flags[FLAG] = num("rain_s", 90.0) + num("mist_s", 150.0)
	var left: float = float(GameState.flags[FLAG])
	if left <= 0.0:
		return
	var rain_left: float = left - num("mist_s", 150.0)
	var raining: bool = rain_left > 0.0
	var mine: String = RAIN if raining else MIST
	var dark: bool = raining and weather.sky.daylight < 0.5  # it waits for the next day
	if dark or (raining and weather.spell != RAIN and (weather.spell != "" or weather._event_near())):
		if weather.spell == RAIN:
			weather.left = 0.0
		_pour(0.0, delta)
		return
	if weather.spell == mine:
		weather.left = rain_left if raining else left
	if _waiting():
		amount = minf(amount, weather.rainfall.amount)
		return
	if weather.spell == "":
		weather.spell = mine
		weather.strength = 0.0
		weather.left = rain_left if raining else left
		weather.spell_began.emit(mine)
	_pour(num("amount", 0.6) if raining else 0.0, delta)
	GameState.flags[FLAG] = maxf(0.0, left - delta)


## Late in the cleaning, in the middle of the day, with nothing else in the air or about to happen.
func may_begin() -> bool:
	var sky := weather.sky
	if weather.spell != "" or sky.clarity < num("clarity", 0.85) or sky.daylight < 0.9:
		return false
	if sky.time_of_day < num("from_hour", 0.36) or sky.time_of_day > num("to_hour", 0.62):
		return false
	if weather._event_near() or sky.storm > 0.0 or sky.weather_storm > 0.0 or weather.raining() > 0.0:
		return false
	# No surprise in the middle of it either.
	return _events() == null or float(WorldEvents.persist_state().get("next_in", 999.0)) > num("event_gap_s", 150.0)


## Nobody would see it: a menu, a film, a flight, the map, or the clear minute after a landing.
func _waiting() -> bool:
	var sky := weather.sky
	if Loader.busy() or sky.weather_frozen or sky.weather_grace > 0.0 or sky.fog_scale < 0.99:
		return true
	if sky.space_fn.is_valid() and bool(sky.space_fn.call()):
		return true
	var ev := _events()
	return ev != null and ev._paused()


func _events() -> WorldEvents:
	return weather._world.get("events") as WorldEvents if is_instance_valid(weather._world) else null


## Rainfall eases its own amount toward the clouds' (none here): this holds it up, slowly in, slowly out.
func _pour(to: float, delta: float) -> void:
	amount = move_toward(amount, to, delta * 0.035)
	weather.rainfall.amount = maxf(weather.rainfall.amount, amount)
