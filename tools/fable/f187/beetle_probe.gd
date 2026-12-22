extends SceneTree
## [F187] Beetle rewards across leaving, returning, saving and Continue.
## tools/fable/f187/beetle_run.gd does one step on the loaded game:
##   --f187-step=play      clear beetle X, try to farm it (leave and return from
##                         each side, a 400 m trip), hit beetle Y once, save
##   --f187-step=continue  after a restart: X stays paid, Y starts at 0 hits and
##                         pays once
##   --f187-step=nosave    clear beetle Z with saving off (a crash before the save)
##   --f187-step=after     after that restart: Z and its Parts are both gone
## Steps share --f187-state=/abs/state.json and one XDG_DATA_HOME (no --fresh,
## so the game saves and continues that throwaway profile).
##
##   H=$(mktemp -d); for s in play continue nosave after; do XDG_DATA_HOME=$H godot --headless --path . \
##       -s tools/fable/f187/beetle_probe.gd -- --orbit --no-intro --f187-step=$s --f187-state=$H/state.json; done

var _budget: Script
var _seen: bool = false
var _wait: int = 0
var _started: bool = false
var _runner: Node


func _initialize() -> void:
	change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _process(_d: float) -> bool:
	if _started:
		return _runner == null or bool(_runner.get("done"))
	if _budget == null:
		_budget = load("res://systems/build_budget.gd")
	if _budget.get("current") != null:
		_seen = true
		_wait = 0
		return false
	if not _seen:
		return false
	_wait += 1
	if _wait < 240:  # the loader is gone: let the first seconds of play settle
		return false
	_started = true
	# Game classes exist only now, so the trips live in a script loaded here.
	_runner = (load("res://tools/fable/f187/beetle_run.gd") as Script).new()
	root.add_child(_runner)
	return false
