extends SceneTree
## [O071] Loads the game as a player would (pattern from tools/opus/o022/launch.gd) and hands over
## to tools/opus/o071/trace_run.gd once the loader is done.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/opus/o071/launch.gd -- \
##       --fresh --orbit --no-intro --autoplay --time-scale=8 --save-dir=o071a \
##       --o071-mode=optimizer --o071-minutes=120 --o071-out=/abs/run.jsonl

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
	if _wait < 30:
		return false
	_started = true
	_runner = (load("res://tools/opus/o071/trace_run.gd") as Script).new()
	root.add_child(_runner)
	return false
