extends SceneTree
## [F128] Loads the game as a player would, flies Lumi to far bases and reads the
## real landing: pad pose, the parked ship's solid, the yard's machines and
## where Lumi stands. tools/fable/f128/pad_run.gd runs the checks of
## systems/fable/f128/landing_offsets.gd on that state and prints them.
##
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/fable/f128/pad_probe.gd -- \
##       --fresh --orbit --no-intro --hop-skip [--ship-tier=7] [--f128-build-yard] [--f128-sites=9,7] [--f128-json=/abs/out.json]
##
## --f128-build-yard shows every home yard machine as built (state only).
## Use a throwaway XDG_DATA_HOME: --fresh starts a new game in the user folder.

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
	_runner = (load("res://tools/fable/f128/pad_run.gd") as Script).new()
	root.add_child(_runner)
	return false
