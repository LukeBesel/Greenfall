extends SceneTree
## [C278] Loads the game as a player would (main scene, --fresh --orbit --no-intro --autoplay) and
## adds tools/claude2/c276/c278_run.gd once the loader is done (O022/O172 launcher pattern).
##   godot --headless --path . -s res://tools/claude2/c276/c278_launch.gd -- --fresh --orbit --no-intro \
##     --autoplay --time-scale=8 --save-dir=c278X --c278-spend=none|parts|all --c278-minutes=70 --c278-out=/abs.json

var _budget: Script
var _seen := false
var _wait := 0
var _started := false
var _runner: Node


func _initialize() -> void:
	change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _process(_d: float) -> bool:
	if _started:
		return false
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
	_runner = (load("res://tools/claude2/c276/c278_run.gd") as Script).new()
	root.add_child(_runner)
	return false
