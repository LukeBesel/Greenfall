extends SceneTree
## [F188] Which beetle cells does the game really show, and where do they stand?
## tools/fable/f188/spawn_run.gd walks Lumi towards candidate cells at walking
## speed (no teleport next to them), then reads what the beetle's own
## open-ground box touches, the water and the ground round it.
##
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/fable/f188/spawn_probe.gd -- \
##       --fresh --orbit --no-intro [--f188-cells=12] [--f188-speed=6] [--f188-json=/abs/out.json]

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
	_runner = (load("res://tools/fable/f188/spawn_run.gd") as Script).new()
	root.add_child(_runner)
	return false
