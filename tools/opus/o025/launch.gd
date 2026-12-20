extends SceneTree
## [O025] Loads the game as a player would and hands over to tools/opus/o025/parts_run.gd.
##
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/opus/o025/launch.gd -- \
##       --fresh --orbit --no-intro --autoplay --time-scale=4 --save-dir=o025 \
##       --o025-mode=lumi --o025-minutes=90 --o025-out=/abs/run.json
## Modes: lumi (tools/autoplay.gd as shipped: never hires the Parts Finder, digs detector finds),
## finder (plus the one Parts Finder once researched), lumi_nodig and finder_nodig (the same, never
## digging). Switches live in tools/opus/o025/finder_bot.gd.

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
	_runner = (load("res://tools/opus/o025/parts_run.gd") as Script).new()
	root.add_child(_runner)
	return false
