extends SceneTree
## [F237] Loads a new game as a player would and hands over to tools/fable/f237/seq_run.gd,
## which plays one sequence of operations and checks the invariants after each.
##
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/fable/f237/seq_probe.gd -- \
##       --fresh --orbit --no-intro --save-dir=f237 --f237-ops=P,B,W,R,F,S,X --f237-out=/abs/out.json
## tools/fable/f237/search.py makes random sequences, runs them and shrinks the first failure.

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
	_runner = (load("res://tools/fable/f237/seq_run.gd") as Script).new()
	root.add_child(_runner)
	return false
