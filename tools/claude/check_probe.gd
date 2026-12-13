extends SceneTree
## CHECK-verdance-<site>-<state> (issue #98): boots the game and hands over to check_steps.gd (a -s
## script cannot name autoloads; the steps script is loaded once they exist).
## Run (headless):
##   godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
##     --chk-site=8 --chk-state=sleeping|restored|live|reloaded [--chk-dirs=8] [--chk-lane=150]
## reloaded: first `--chk-phase=save --save-dir=NAME` (with --fresh), then `--chk-phase=load --save-dir=NAME`
## (no --fresh: Continue). Prints [chk] lines; exit 1 on a FAIL.


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/check_steps.gd") as GDScript).new()
	steps.call("run", self)
