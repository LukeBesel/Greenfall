extends SceneTree
## [C211] Boots the real game as a player would (scenes/boot.tscn via the project's main scene),
## then hands over to tools/claude2/c211/lumi_rate_run.gd once the world has finished building.
## Launcher pattern reused from opus/O028-6762a034 (aa9cde49, tools/opus/o028/launch.gd).
##
##   godot --headless --path . -s tools/claude2/c211/launch.gd -- --fresh --orbit \
##       --orbit-planet=tidewell --no-intro --autoplay --time-scale=8 --save-dir=c211_x \
##       --c211-minutes=20 --c211-upgrades=baler:1,compartment_size:6 --c211-out=/abs/x.json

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
	_runner = (load("res://tools/claude2/c211/lumi_rate_run.gd") as Script).new()
	root.add_child(_runner)
	return false
