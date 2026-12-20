extends SceneTree
## [O022] Loads the game as a player would and hands over to tools/opus/o022/first_hour_run.gd.
##
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/opus/o022/launch.gd -- \
##       --fresh --orbit --no-intro --autoplay --time-scale=4 --save-dir=o022 \
##       --o022-mode=optimizer --o022-minutes=60 --o022-out=/abs/run.json
## Modes: optimizer (tools/autoplay.gd as shipped), idle (autoplay until the first robot is built,
## then no input at all), novice (card-only shopping: tools/opus/o022/novice_bot.gd).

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
	_runner = (load("res://tools/opus/o022/first_hour_run.gd") as Script).new()
	root.add_child(_runner)
	return false
