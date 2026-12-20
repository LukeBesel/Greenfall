extends SceneTree
## [O206] Loads the game as a player would (main scene, --fresh --orbit --no-intro) and, once the
## loader has gone and play has settled, hands over to tools/opus/o206/leak_run.gd, which flies
## real production flights and samples retained objects after every settled landing.
##
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s tools/opus/o206/leak_probe.gd -- \
##       --fresh --orbit --no-intro --hop-skip --save-dir=o206 --o206-mode=hops --o206-n=12 \
##       --o206-out=/abs/out.json
## Modes: hops (home <-> one far base on Verdance), planets (Verdance <-> Ochre round trips),
## pingpong=A,B (two far bases, home never revisited), mixed, and fiveworld (O206: Verdance ->
## Ochre -> Tidewell -> Rime -> Anvil -> Verdance, --o206-n loops). Copied from O053's rig. docs/opus/O206.md.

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
	if _wait < 240:
		return false
	_started = true
	_runner = (load("res://tools/opus/o206/leak_run.gd") as Script).new()
	_runner.name = "O206Runner"
	root.add_child(_runner)
	return false
