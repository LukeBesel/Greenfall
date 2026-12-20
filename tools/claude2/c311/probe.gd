extends SceneTree
## [C311-C315] Boots the game as a player would and hands over to tools/claude2/c311/runner.gd once
## the loader has gone and play has settled (pattern of opus/O053 leak_probe.gd, 5fee6148).
##   godot --headless --path . -s res://tools/claude2/c311/probe.gd -- --fresh --orbit --no-intro \
##       --save-dir=c311_X --c2-mode=hops --c2-n=6 --c2-out=/tmp/c311/X.json
## --c2-boot=title boots scenes/boot.tscn instead (the title, then the game through --menu=...).

var _budget: Script
var _seen := false
var _wait := 0
var _started := false
var _runner: Node
var _title := false


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a == "--c2-boot=title":
			_title = true
	if _title:
		change_scene_to_file.call_deferred("res://scenes/boot.tscn")
	else:
		change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _process(_d: float) -> bool:
	if _started:
		return _runner == null or bool(_runner.get("done"))
	if _title:
		_wait += 1
		if _wait < 5:
			return false
		_start()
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
	if _wait < 240:
		return false
	_start()
	return false


func _start() -> void:
	_started = true
	_runner = (load("res://tools/claude2/c311/runner.gd") as Script).new()
	_runner.name = "C2Runner"
	_runner.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(_runner)
