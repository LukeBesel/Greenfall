class_name WindStorm
extends Node
## A planet's storm (a spell with a "storm" block in data/weather/<planet>.json): the sign and Juno's
## line before it comes, and its push on Lumi. PlanetWeather makes one in attach() and says when.
##   push   how much of his walking speed a full storm takes from Lumi when he walks into it
##   dust   how much dust it raises in the whole sky, while the land is dirty
##   calm   [from, to] seconds without another storm afterwards
## The wind only bends a walk. It never moves him while he stands, on the sled, in a film or a menu, on
## top of something, or during a race: there he goes as if the air were still.

const WITH_IT: float = 0.6   # of the push, when he walks with the wind
const ACROSS: float = 0.35   # and sideways, when he walks across it
const SIGN_STAYS_S: float = 12.0  # into the storm

static var live: WindStorm

var weather: PlanetWeather
var world: Node
## The way the wind blows where Lumi is, along the ground.
var blows := Vector3.ZERO
var _sign: StormSign
var _sign_t: float = 0.0


static func make(w: PlanetWeather, p_world: Node) -> WindStorm:
	var s := WindStorm.new()
	s.name = "WindStorm"
	s.weather = w
	s.world = p_world
	return s


func _ready() -> void:
	live = self
	_sign = StormSign.new()
	_sign.storm = self
	add_child(_sign)
	weather.storm_coming.connect(_on_coming)


func _exit_tree() -> void:
	if live == self:
		live = null


func _process(delta: float) -> void:
	var on: bool = weather.is_storm()
	if on or weather.coming != "":
		blows = _way()
	if weather.coming != "":
		_sign_t = SIGN_STAYS_S
	elif not on:
		_sign_t = 0.0
	elif _sign_t > 0.0 and not InputGuard.away and not Loader.busy() \
			and is_instance_valid(weather.sky) and not weather.sky.weather_frozen:
		_sign_t -= delta
	_sign.show_it(_sign_t > 0.0, delta)


## The streams of sand in the picture run this way (the first layer of the spell that drifts).
func _way() -> Vector3:
	var id: String = weather.spell if weather.is_storm() else weather.coming
	for l: String in (weather._spells[id] as Dictionary).get("layers", {}):
		var d: Array = weather.cfg["layers"][l].get("drift", [0, 0, 0])
		var along := Vector3(float(d[0]), 0.0, float(d[2]))
		if along.length() > 1.0:
			return weather.global_basis.orthonormalized() * along.normalized()
	return Vector3.ZERO


## What the wind adds to Lumi's speed (m/s) when he walks along `wish` at `speed`.
static func push(lumi: Patch, wish: Vector3, speed: float, scooping: bool = false) -> Vector3:
	if not is_instance_valid(live) or not live.weather.is_storm() or live.blows == Vector3.ZERO or wish.length() < 0.1:
		return Vector3.ZERO
	var m: SphereMotor = lumi.sphere_motor
	if lumi.cine_hold or not is_equal_approx(m.speed_mult, 1.0) or m._perch > 0.0 or lumi.input.get("enabled") == false or Races.running(live.world):
		return Vector3.ZERO
	var full: float = speed * float(live.weather.says("storm").get("push", 0.0)) * live.weather.level() * clampf(live.weather.gust, 0.75, 1.25)
	return bend(wish.normalized(), live.blows, full, scooping)


## The push of a wind that blows along `blow` on a walk along `way`. While he scoops it only holds him back:
## it never drives him past the trash.
static func bend(way: Vector3, blow: Vector3, full: float, scooping: bool = false) -> Vector3:
	var along: float = way.dot(blow)
	if along < 0.0:
		return way * along * full + (Vector3.ZERO if scooping else (blow - way * along) * full * ACROSS)
	return Vector3.ZERO if scooping else way * along * full * WITH_IT + (blow - way * along) * full * ACROSS


func _on_coming(_id: String) -> void:
	if not GameState.flags.get("glim_repaired", false):
		return  # the sign has to do
	var lines: Array[String] = juno()
	var k: int = int(GameState.flags.get("wind_line", -1)) + 1
	GameState.flags["wind_line"] = k % lines.size()
	Subtitles.say(lines[k % lines.size()], "glim")


func juno() -> Array[String]:
	return [
		tr("Strong wind coming, Lumi. Walking into it will be slow."),
		tr("I hear the sand already. Turn your back to it and you walk faster."),
		tr("Here comes the wind again. It blows itself out in a few minutes."),
		tr("Strong wind, Lumi. Hold on to your hat."),
		tr("The dust is getting up. Lean in."),
	]
