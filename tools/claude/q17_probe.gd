extends SceneTree
## [claude Q17] Held input and skip during a base-to-base flight (launch, mid-flight, landing).
## Run (headless, about 4 min):
##   godot --headless --path . -s res://tools/claude/q17_probe.gd -- --fresh --orbit --no-intro --walk-travel=100000 --save-dir=q17
## --walk-travel=100000 only arms WalkTravel's helpers (its own walk waits that long); this script
## drives the game with WalkTravel's real-input helpers (key events, clicks). Lines: "[q17] PASS|FAIL|INFO",
## exit 1 on a FAIL. Issue #98 Q17; findings in docs/qa/claude/q17.md.
##   1. The pause key during the engines' run-up (_spool): does the run-up wait under the menu?
##   2. W and E held from the click on Fly through the landing: Lumi gets control back once, the
##      held E does not skip a leg or reopen the rocket's list on landing.
##   3. E tapped during landing. Land once and then test the next orbital lift-off and recovery.
##   4. Quit and Continue after that: Lumi on the ground, in control.

func _initialize() -> void:
	var isolated := false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--save-dir=q17") and arg.is_valid_filename():
			isolated = true
	if not isolated or not OS.get_cmdline_user_args().has("--fresh"):
		printerr("[q17] Use a fresh dedicated --save-dir=q17 slot.")
		quit(1)
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_go.call_deferred()


var _steps: RefCounted


func _go() -> void:
	_steps = load("res://tools/claude/q17_steps.gd").new()
	_steps.call("run", self)
