extends RefCounted
## Run more real physics ticks per wall second without lengthening a step.
## At 120 Hz and 4x the engine still hands each body 4 / 480 = 1 / 120 s.
## Keep the same catch-up window on slow frames. In a drawn game TickRate
## can change these settings itself, so leave that clock entirely alone.

var running := false
var step_s := 0.0
var _hz: int
var _steps: int
var _scale: float


func start(factor: int) -> void:
	if running or DisplayServer.get_name() != "headless":
		return
	_hz = Engine.physics_ticks_per_second
	_steps = Engine.max_physics_steps_per_frame
	_scale = Engine.time_scale
	step_s = _scale / _hz
	Engine.max_physics_steps_per_frame = _steps * factor
	Engine.physics_ticks_per_second = _hz * factor
	Engine.time_scale = _scale * factor
	running = true


func restore() -> void:
	if not running:
		return
	Engine.time_scale = _scale
	Engine.physics_ticks_per_second = _hz
	Engine.max_physics_steps_per_frame = _steps
	running = false
