extends SceneTree
## [F093] Frame cost when a crew finishes several joined patches at once: a controlled replay on
## the loaded game. Starts a fresh Verdance game, waits for the loader and a few seconds of play,
## then hands over to tools/fable/f093/burst_bench.gd (which names game classes, so it is loaded
## only once the autoloads exist).
##
##   XDG_DATA_HOME=/abs/throwaway godot --headless --path . -s tools/fable/f093/burst_probe.gd -- \
##       --fresh --orbit --no-intro --burst-json=/abs/out.json \
##       [--burst-patches=4] [--burst-size=4] [--burst-spread=0] [--burst-near=0] [--burst-mute=0]
##
##   --burst-patches / --burst-size   how many joined patches, and cells in each
##   --burst-spread=N                 0: every cell finishes in one frame; N: one cell every N frames
##   --burst-near=1                   patches within 60 m of Lumi (the loud path: chime, sparkles)
##   --burst-mute=1                   listeners of the clean signals taken off for the burst, then
##                                    called one by one for the same cells and timed (the fan-out)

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
	var bench: Node = (load("res://tools/fable/f093/burst_bench.gd") as GDScript).new()
	bench.name = "F093Bench"
	bench.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(bench)
	return false
