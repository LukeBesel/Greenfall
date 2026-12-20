extends SceneTree
## [O175] Loads the game as a player would (main scene, --fresh --orbit --no-intro --autoplay) and
## hands over to tools/opus/o175/downtime_run.gd once the loader is done (O022's launcher pattern).
##
##   XDG_DATA_HOME=... godot --headless --path . -s tools/opus/o175/launch.gd -- \
##       --fresh --orbit --no-intro --autoplay --time-scale=8 --save-dir=o175a \
##       --o175-mode=spend|zero|control --o175-minutes=25 --o175-out=/abs/run.json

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
	_runner = (load("res://tools/opus/o175/downtime_run.gd") as Script).new()
	root.add_child(_runner)
	return false
