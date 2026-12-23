class_name TickRate
extends Node
## Physics runs 120 times a second so that Lumi moves smoothly on fast screens. A computer that
## draws 15 frames a second has to do eight of those ticks for every frame, and that work alone
## keeps it slow. While the frame rate is low, physics runs 60 times a second instead: the same
## speed and the same game, in half the ticks. Only then, because at 60 a fast screen would show
## Lumi standing still on every other frame.

const FULL_HZ: int = 120
const SLOW_HZ: int = 60
const SLOW_UNDER_FPS: float = 32.0
const FULL_OVER_FPS: float = 50.0
## Between the two the ticks may or may not be what holds the picture back, so 60 is tried: it stays
## if the picture gets this much faster. On a 2019 MacBook the start yard drew 47 frames a second with
## 120 ticks and 60 with 60 (measured 23 Dec 2026).
const WORTH: float = 1.1
## The most ticks one frame may catch up. After that the game runs a little slow for a moment,
## so that one long frame does not make the next one long too.
const FULL_STEPS: int = 6
const SLOW_STEPS: int = 4
const LOOK_S: float = 1.5   # how long the frame rate is watched before each decision
const STAY_S: float = 8.0   # back to full only this long after the last change
## A computer that is only fast at 60 ticks would go back to 120 and lose it again every few seconds.
## Each time that happens it waits twice as long before the next try, up to this.
const STAY_MOST_S: float = 240.0
const TRY_AGAIN_S: float = 60.0  # after 60 ticks made nothing faster

var _time: float = 0.0
var _frames: int = 0
var _since_change: float = STAY_S
var _stay: float = STAY_S    # how long 60 is kept before 120 is tried again
var _went_up: bool = false   # the last change was such a try
var _before: float = 0.0     # frames a second before 60 was tried (0: no trial running)
var _no_try: float = 0.0
var _last_us: int = 0
var _steps_were: int = 8


## Speed-ups of the clock and headless runs keep the rate they set.
static func wanted() -> bool:
	return DisplayServer.get_name() != "headless" and Engine.physics_ticks_per_second == FULL_HZ and is_equal_approx(Engine.time_scale, 1.0)


## The rate to go on with, `fps` measured over the last `seconds` at the rate `hz`.
func pick(hz: int, fps: float, seconds: float) -> int:
	_since_change += seconds
	_no_try = maxf(0.0, _no_try - seconds)
	if hz > SLOW_HZ:
		if fps >= FULL_OVER_FPS:
			if _since_change >= STAY_S:
				_stay = STAY_S  # it holds
			return hz
		var fell_back: bool = _went_up and _since_change < STAY_S
		if fps >= SLOW_UNDER_FPS and not fell_back and _no_try > 0.0:
			return hz
		if fell_back:
			_stay = minf(_stay * 2.0, STAY_MOST_S)
		_before = fps if fps >= SLOW_UNDER_FPS and not fell_back else 0.0
		return _change(SLOW_HZ)
	if _before > 0.0:
		var worth: bool = fps >= _before * WORTH
		_before = 0.0
		if not worth and fps >= SLOW_UNDER_FPS:  # slower than that, 60 is the rate anyway
			_no_try = TRY_AGAIN_S
			return _change(FULL_HZ, false)
	if fps > FULL_OVER_FPS and _since_change >= _stay:
		return _change(FULL_HZ)
	return hz


func _change(hz: int, up: bool = true) -> int:
	_since_change = 0.0
	_went_up = up and hz == FULL_HZ
	return hz


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_steps_were = Engine.max_physics_steps_per_frame
	_set_rate(FULL_HZ)


func _set_rate(hz: int) -> void:
	Engine.physics_ticks_per_second = hz
	Engine.max_physics_steps_per_frame = SLOW_STEPS if hz == SLOW_HZ else FULL_STEPS


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var real: float = (now - _last_us) / 1e6 if _last_us > 0 else 0.0
	_last_us = now
	if real <= 0.0 or real > 1.0:  # a stall says nothing about the frame rate
		return
	_time += real
	_frames += 1
	if _time < LOOK_S:
		return
	var fps: float = _frames / _time
	var hz: int = pick(Engine.physics_ticks_per_second, fps, _time)
	_time = 0.0
	_frames = 0
	if hz != Engine.physics_ticks_per_second:
		if DevHooks.has("tick-log"):
			print("[ticks] %.1f s: %d ticks a second from now on, the picture ran at %.0f" % [now / 1e6, hz, fps])
		_set_rate(hz)


func _exit_tree() -> void:
	Engine.physics_ticks_per_second = FULL_HZ
	Engine.max_physics_steps_per_frame = _steps_were
