extends Node
## Skips the physics step while the engine's workers have a queue, so that a frame never waits for it.
## Godot's Jolt step hands its jobs to the same workers that build shaders, and before it ends it waits
## until one of them has picked up every job, also the ones already done. Behind a queue of new shaders
## that stopped the whole game for seconds. Only bales are rigid bodies: one in the air stands still for
## that moment. Lumi, the robots and every ray go on, they ask the space directly.
##
## How: after each picture a task that does nothing joins the queue, in the order the step's own jobs
## would. Not done by the next step: that step would have waited too.

## A worker that sleeps needs a moment to wake up; that is not a queue.
const WAKE_US: int = 1000
## Then one step runs whatever it costs: other long work must not hold the bales for ever.
## Not behind the loading screen: nobody sees a bale there, and that step would wait for every shader.
const MAX_SKIP_MS: int = 5000

var skipped: int = 0  # steps, since the start
var _task: int = -1
var _asked_us: int = 0
var _off: bool = false
var _off_since: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() == "headless" or DevHooks.has("no-physics-guard"):
		return  # no shaders are built: every step runs, tests stay exact
	RenderingServer.frame_post_draw.connect(_ask)
	get_tree().physics_frame.connect(_before_step)


func _ask() -> void:
	if _task < 0:
		_asked_us = Time.get_ticks_usec()
		_task = WorkerThreadPool.add_task(_nothing, true, "physics guard")


static func _nothing() -> void:
	pass


## True while the task sent after the last picture still waits for a worker.
func queue_is_long() -> bool:
	if _task < 0:
		return false
	while not WorkerThreadPool.is_task_completed(_task):
		if Time.get_ticks_usec() - _asked_us > WAKE_US:
			return true
		OS.delay_usec(50)
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	return false


func _before_step() -> void:
	var now: int = Time.get_ticks_msec()
	var skip: bool = queue_is_long()
	if skip and _off and now - _off_since > MAX_SKIP_MS and not Loader.active:
		skip = false
	if skip != _off:
		_off_since = now
	if skip:
		skipped += 1
		PhysicsServer3D.set_active(false)  # each time: the end of a pause switches it on
	elif _off:
		PhysicsServer3D.set_active(not get_tree().paused)
	_off = skip


func _exit_tree() -> void:
	if _off:
		PhysicsServer3D.set_active(not get_tree().paused)
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
