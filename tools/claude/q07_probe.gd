extends SceneTree
## [claude Q07] The workbench on a controller alone: open it at the start yard, walk every unlocked
## tab with the bumpers, roam each tab with the D-pad, buy with A, lose focus on purpose and see it
## come back, cancel with B, reopen. Joypad events only once the bench is open.
## Run (headless):
##   godot --headless --path . -s res://tools/claude/q07_probe.gd -- --fresh --orbit --no-intro [--bench-all]
## Lines "[q07] ok|FAIL ...", exit 1 on a failure. Test only. Issue #98 Q07; docs/qa/claude/q07.md.

var _steps: RefCounted


func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_go.call_deferred()


func _go() -> void:
	_steps = load("res://tools/claude/q07_steps.gd").new()
	_steps.call("run", self)
