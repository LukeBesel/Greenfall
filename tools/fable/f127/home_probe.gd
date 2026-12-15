extends SceneTree
## [F127] Loads the game as a player would, then flies Lumi to every far base
## on the planet and back with an empty wallet and a full chest
## (tools/fable/f127/home_run.gd does the trips and prints the results).
##
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/fable/f127/home_probe.gd -- \
##       --fresh --orbit --no-intro [--hop-skip] [--f127-sites=9,7] [--f127-wake-only=9] [--f127-json=/abs/out.json]
##
## --hop-skip skips the flight film. --f127-wake-only leaves the other bases
## visited but asleep (9 then 7 gives the bent frame at Gantry Works).
##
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
	_runner = (load("res://tools/fable/f127/home_run.gd") as Script).new()
	root.add_child(_runner)
	return false
