class_name FilmRehearsal
extends Intro
## The opening film's off-world shots, run through once in small and without a sound while the loading
## screen is up. Everything they show is drawn there for the first time, so its shaders, pipelines and
## textures are ready when the film plays. (On two 2019 Intel MacBooks the first minute of the film
## ran at 1 to 3 pictures a second while they were being made.)
## It has a stage of its own, so the film starts from an untouched one. The loading screen waits for it, so
## it runs while the world is still being built: played after that, it was most of the wait for the shaders.

## The stage is drawn at a quarter of the window's width: which shaders it needs does not change.
const SHRINK: int = 4
## Pictures a shot gets beside one after each of its cues: this long after its start, half way, and
## this long before its end.
const EDGE_S: float = 0.08
## A cue's flash, sparks or smoke are on screen this long after it.
const CUE_S: float = 0.12

var _plan: Array[Vector2] = []  # (shot, second in it), in film order
var _next: int = 0
var _loader: LoadingScreen
var _t0: int = 0


## Starts one under `parent` when the film will play behind a loading screen; null = none needed.
static func begin(parent: Node) -> FilmRehearsal:
	var ld: LoadingScreen = parent.get_node_or_null("/root/Loader") as LoadingScreen
	if ld == null or not ld.busy() or DisplayServer.get_name() == "headless" or DevHooks.has("no-rehearsal"):
		return null
	var r := FilmRehearsal.new()
	r.name = "FilmRehearsal"
	r._loader = ld
	parent.add_child(r)
	return r


## The pictures to draw: Vector2(shot, second in it) for every shot off the planet.
static func plan(shots: Array) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for i: int in shots.size():
		var s: Dictionary = shots[i]
		if str(s["set"]) == "world":
			continue
		var d: float = float(s["d"])
		var at: Array[float] = [EDGE_S, d * 0.5, d - EDGE_S]
		for c: Variant in s["cues"]:
			at.append(clampf(float(c[0]) + CUE_S, EDGE_S, d - EDGE_S))
		at.sort()
		var last: float = -1.0
		for t: float in at:
			if t - last > 0.05:
				out.append(Vector2(i, t))
				last = t
	return out


func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	silent = true
	process_mode = Node.PROCESS_MODE_ALWAYS  # the game round it stands still until it is whole
	set_process(false)
	_loader.hold(self)
	_shots = timeline(load_table())
	_plan = plan(_shots)
	_build_overlay()
	await _prebuild_stage(true)
	_stage.stretch_shrink = SHRINK
	_stage_layer.visible = true
	_stage.set_live(true)
	set_process(true)


## The game's own view is the loading screen's business meanwhile.
func _open_stage() -> void:
	pass


func _process(_delta: float) -> void:
	if _next >= _plan.size():
		print("[intro] film rehearsed in %d ms (%d pictures)" % [Time.get_ticks_msec() - _t0, _plan.size()])
		set_process(false)
		queue_free()
		return
	var p: Vector2 = _plan[_next]
	_next += 1
	var step: float = p.y
	if int(p.x) != _si or _next == 1:
		_enter(int(p.x), 0.0)
	else:
		step = p.y - _lt
	_lt = p.y
	_t = float(_shots[_si]["t0"]) + _lt
	_pose(step)


func _unhandled_input(_event: InputEvent) -> void:
	pass


func _exit_tree() -> void:
	if is_instance_valid(_loader):
		_loader.release(self)
