extends SceneTree
## [F094] Near and far crew simulation timed apart while the crew's focus walks a dense yard.
## Starts a fresh Verdance game with robots at the home base (--robots=...), waits for the loader
## and a few seconds of play, then hands over to tools/fable/f094/tick_bench.gd.
##
##   XDG_DATA_HOME=/abs/throwaway godot --headless --path . -s tools/fable/f094/tick_probe.gd -- \
##       --fresh --orbit --no-intro --robots=scoopie:20,haulbug:4 --tick-json=/abs/out.json \
##       [--tick-far=24] [--tick-count=3000] [--tick-stagger=0]
##
##   --tick-far=N       N more robots at the nearest other base (far records)
##   --tick-count=N     ticks to record (after 300 warm-up ticks)
##   --tick-stagger=K   candidate: far robots stepped in K groups that take turns

var _budget: Script
var _seen: bool = false
var _wait: int = 0
var _started: bool = false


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
	if _wait < 300:
		return false
	_started = true
	var bench: Node = (load("res://tools/fable/f094/tick_bench.gd") as GDScript).new()
	bench.name = "F094Bench"
	bench.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(bench)
	return false
