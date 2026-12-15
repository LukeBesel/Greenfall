extends SceneTree
## [F236] Loads a save written by another build as Continue and hands over to
## tools/fable/f236/build_run.gd, which compares what the save meant on disk with what the
## running game writes back.
##
##   cp -r OLD_DATA_DIR $NEW && cp $NEW/.../p1/slot_0.save /tmp/before.save
##   XDG_DATA_HOME=$NEW godot --headless --path . -s tools/fable/f236/build_probe.gd -- \
##       --orbit --no-intro --save-dir=NAME --f236-before=/tmp/before.save --f236-out=/abs/out.json
## Work on a copy: the game writes to the folder it loads from.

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
	_runner = (load("res://tools/fable/f236/build_run.gd") as Script).new()
	root.add_child(_runner)
	return false
