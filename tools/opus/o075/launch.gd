extends SceneTree
## [O075] Boots the game as a player would (the main scene), waits for the build budget to settle,
## then adds tools/opus/o075/probe.gd. Pattern of opus/O022 tools/opus/o022/launch.gd.
##
##   godot --headless --path . -s tools/opus/o075/launch.gd -- --fresh --orbit --no-intro \
##       --save-dir=o075 --o075-out=/abs/o075.jsonl [--o075-only=story,far,goals]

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
	_runner = (load("res://tools/opus/o075/probe.gd") as Script).new()
	root.add_child(_runner)
	return false
