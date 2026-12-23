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
## The most ticks one frame may catch up. After that the game runs a little slow for a moment,
## so that one long frame does not make the next one long too.
const FULL_STEPS: int = 6
const SLOW_STEPS: int = 4
const LOOK_S: float = 1.5   # how long the frame rate is watched before each decision
const STAY_S: float = 8.0   # back to full only this long after the last change

var _time: float = 0.0
var _frames: int = 0
var _since_change: float = STAY_S
var _last_us: int = 0
var _steps_were: int = 8


## Speed-ups of the clock and headless runs keep the rate they set.
static func wanted() -> bool:
	return DisplayServer.get_name() != "headless" and Engine.physics_ticks_per_second == FULL_HZ and is_equal_approx(Engine.time_scale, 1.0)


## The rate for a frame rate, from the rate now.
static func pick(hz: int, fps: float, since_change: float) -> int:
	if hz > SLOW_HZ and fps < SLOW_UNDER_FPS:
		return SLOW_HZ
	if hz < FULL_HZ and fps > FULL_OVER_FPS and since_change >= STAY_S:
		return FULL_HZ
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
	_since_change += _time
	var hz: int = pick(Engine.physics_ticks_per_second, _frames / _time, _since_change)
	_time = 0.0
	_frames = 0
	if hz != Engine.physics_ticks_per_second:
		_set_rate(hz)
		_since_change = 0.0


func _exit_tree() -> void:
	Engine.physics_ticks_per_second = FULL_HZ
	Engine.max_physics_steps_per_frame = _steps_were
