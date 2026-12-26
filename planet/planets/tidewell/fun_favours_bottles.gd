extends "res://planet/planets/tidewell/fun_favours_play.gd"
## Pim's Hill: five bottles on a rail that played the harbour's old call in the wind. Each use pours a
## little more water into a bottle and lowers its note. The brass horn plays the call note by note and
## lets each bottle answer; a bottle that has its note right swings along with the horn by itself, so
## it can be seen as well as heard. In tune, the wind plays it from then on.

const NOTES: Array = [12, 9, 7, 4, 2, 0]   # half tones over the lowest, by the water in the bottle
const CALL: Array = [2, 0, 1, 2, 3]        # the water each bottle needs for the old call
const RAINED: Array = [4, 3, 5, 0, 1]      # how the rain has left them
const LOWEST: float = 0.75                 # pitch of a full bottle, of a sound at G5 (784 Hz)
const BOTTLE: Array = ["tw_fun_bottle", "ding"]
const HORN: Array = ["tw_fun_horn_note", "ding"]
const BEAT_S: float = 1.25
const WIND_S: Vector2 = Vector2(50.0, 95.0)

var _rail: Node3D
var _horn: Node3D
var _paddle: Node3D
var _bottles: Array[Node3D] = []
var _swing: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _clock: float = 0.0
var _playing: bool = false
var _wind: float = 6.0


func moment() -> bool:
	return _playing  # seven seconds


func water(k: int) -> int:
	return int((st()["water"] as Array)[k])


func in_tune(k: int) -> bool:
	return water(k) == int(CALL[k])


func lay_out() -> void:
	if not st().get("water") is Array:
		st()["water"] = RAINED.duplicate()
	var here: Transform3D = facing(at, fun.pad(site))
	_rail = put(Props.bottle_rail(), here)
	_paddle = _rail.get_node("Paddle") as Node3D
	for s: float in [-1.0, 1.0]:
		Props.solid(_rail, Vector3(0.2, 1.8, 0.7), Vector3(s * 1.68, 0.9, 0))
	await StoryScene.frame(self)
	for k: int in Props.BOTTLES:
		var b: Node3D = Props.bottle(k)
		_rail.add_child(b)
		b.position = Props.bottle_at(k)
		_bottles.append(b)
		Props.set_water(b, water(k) / 5.0)
		if not is_done():
			var foot := Node3D.new()
			_rail.add_child(foot)
			foot.position = Vector3(Props.bottle_at(k).x * 1.12, 0, 0.75)
			usable(foot, 1.5, _pour_words.bind(k), _pour.bind(k), func() -> bool: return not _playing and not is_done())
	await StoryScene.frame(self)
	_horn = put(Props.horn(), beside(here, 2.9, 0.9, -0.5))
	Props.solid(_horn, Vector3(0.45, 1.3, 0.4), Vector3(0, 0.65, 0))
	usable(_horn, 2.0, func() -> String: return tr("crank the horn"), _crank, func() -> bool: return not _playing)


func _pour_words(k: int) -> String:
	return tr("tip the bottle out") if water(k) == NOTES.size() - 1 else tr("pour in a little water")


func _pour(k: int) -> void:
	var w: Array = st()["water"]
	w[k] = (water(k) + 1) % NOTES.size()
	var full: float = water(k) / 5.0
	var from: float = 1.0 if water(k) == 0 else full - 0.2
	sound(["tw_fun_pour", "sweep"], 1.5, -9.0)
	create_tween().tween_method(func(v: float) -> void: Props.set_water(_bottles[k], v), from, full, 0.3)
	later(0.36, _strike.bind(k))


func _pitch(notes: int) -> float:
	return LOWEST * pow(2.0, float(NOTES[notes]) / 12.0)


func _strike(k: int) -> void:
	_swing[k] = 1.0
	tone(BOTTLE, _pitch(water(k)), -3.0, _bottles[k])


func _blow(k: int) -> void:
	tone(HORN, _pitch(int(CALL[k])) * 0.5, -1.0, _horn)
	if in_tune(k):
		_swing[k] = 0.65  # it hums along


## The whole call: the horn, then the bottle, five times.
func _crank() -> void:
	if _playing:
		return
	_playing = true
	sound(["tw_fun_crank", "servo"], 0.8, -8.0)
	for k: int in Props.BOTTLES:
		later(0.5 + k * BEAT_S, _blow.bind(k))
		later(0.5 + (k + 0.5) * BEAT_S, _strike.bind(k))
	later(0.9 + Props.BOTTLES * BEAT_S, _after_call)


func _after_call() -> void:
	_playing = false
	if is_done():
		return
	if range(Props.BOTTLES).all(in_tune):
		_wind_plays(0.42)
		host.call("finish", id, _rail.global_position + _rail.global_basis.y * 1.5)
		return
	st()["cranks"] = int(st().get("cranks", 0)) + 1
	var times: int = int(st()["cranks"])
	if times == 2:
		hint("bottles_swing", tr("Did you see that? A bottle swings along when the horn has its note."))
	elif times >= 4 and times % 3 == 1:  # and again every third time: nobody needs a good ear for this
		var k: int = range(Props.BOTTLES).filter(func(i: int) -> bool: return not in_tune(i))[0]
		var high: bool = water(k) < int(CALL[k])
		hint("bottles_%d" % k, _too_high(k) if high else _too_low(k))


static func _too_high(k: int) -> String:
	return [_t("The first bottle sounds too high to me."), _t("The second bottle sounds too high to me."), _t("The third bottle sounds too high to me."),
		_t("The fourth bottle sounds too high to me."), _t("The last bottle sounds too high to me.")][k]


static func _too_low(k: int) -> String:
	return [_t("The first bottle sounds too low to me."), _t("The second bottle sounds too low to me."), _t("The third bottle sounds too low to me."),
		_t("The fourth bottle sounds too low to me."), _t("The last bottle sounds too low to me.")][k]


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


func _wind_plays(beat: float) -> void:
	for k: int in Props.BOTTLES:
		later(0.1 + k * beat, _strike.bind(k))
	later(0.1 + 5.0 * beat, func() -> void:
		for k: int in [0, 2, 4]:
			_strike(k))


func poll(dt: float) -> void:
	if not is_done() or _playing:
		return
	_wind -= dt
	if _wind <= 0.0:
		_wind = randf_range(WIND_S.x, WIND_S.y)
		if fun.at_ease() and fun.near_m(at) < 45.0:
			_wind_plays(0.5)


func _process(delta: float) -> void:
	_clock += delta
	if _paddle != null and is_done():
		_paddle.rotation.x += delta * (1.6 + 0.7 * sin(_clock * 0.4))
	for k: int in _bottles.size():
		if _swing[k] > 0.004:
			_swing[k] *= exp(-0.9 * delta)
			_bottles[k].rotation.x = sin(_clock * 5.2 + k) * 0.2 * _swing[k]


func demo(p: Node) -> void:
	await p.call("stand_at", _rail.global_transform * Vector3(0.0, 0, 0.6), 1.6)
	await p.call("pic", "bottles_before")
	await p.call("stand_at", _horn.global_position, 1.3)
	await p.call("press")
	p.call("say", "bottles: the crank rests while playing", _playing and not str(p.call("prompt")).contains(tr("crank the horn")))
	await p.call("until", func() -> bool: return not _playing, 20.0)
	p.call("say", "bottles: out of tune is not done", not is_done())
	for k: int in 5:
		var foot: Vector3 = _rail.global_transform * Vector3(Props.bottle_at(k).x * 1.12, 0, 0.75)
		lumi.global_position = foot + lumi.up() * 0.9
		lumi.sphere_motor.hv = Vector3.ZERO
		await p.call("seconds", 0.5)
		for n: int in 6:
			if in_tune(k):
				break
			await p.call("press")
			await p.call("seconds", 0.3)
	p.call("say", "bottles: poured until each has its note %s" % [st()["water"]], range(5).all(in_tune))
	await p.call("stand_at", _horn.global_position, 1.3)
	await p.call("press")
	await p.call("seconds", 3.0)
	await p.call("pic", "bottles_call", _rail.global_transform * Vector3(0.6, 1.2, 0), _rail.global_transform * Vector3(1.0, 2.0, 4.6))
	await p.call("until", is_done, 20.0)


func half(p: Node) -> void:
	await p.call("stand_at", _rail.global_transform * Vector3(Props.bottle_at(0).x * 1.12, 0, 0.75), 0.4)
	await p.call("press")
	await p.call("seconds", 0.6)


func half_ok() -> bool:
	return water(0) == 5 and (_bottles[0].get_node("Water") as Node3D).scale.y > 0.39
