extends SceneTree
## [F129] Loads the game as a player would and hands over to tools/fable/f129/tick_run.gd.
##
## Case (a new game, a real flight to the next base, the three events placed round the landing):
##   XDG_DATA_HOME=$DIR godot --headless --path . -s tools/fable/f129/tick_probe.gd -- \
##       --fresh --orbit --no-intro --hop-skip --save-dir=f129 --f129-case=N --f129-out=/abs/case.json
## Resume (the save as it was on disk at the landing, loaded as Continue):
##   XDG_DATA_HOME=$DIR godot --headless --path . -s tools/fable/f129/tick_probe.gd -- \
##       --orbit --no-intro --save-dir=f129_snap --f129-resume=/abs/case.json --f129-out=/abs/resume.json
##
## tools/fable/f129/run_all.sh runs every case and its resume. Use a throwaway XDG_DATA_HOME.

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
	_runner = (load("res://tools/fable/f129/tick_run.gd") as Script).new()
	root.add_child(_runner)
	return false
