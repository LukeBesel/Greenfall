extends SceneTree
## CHECK-verdance-<site>-<state> (issue #98): boots the game and hands over to
## tools/claude/check_vd_steps.gd (one Verdance far base, one state). Headless:
##   godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --fresh --orbit --no-intro \
##     --orbit-hop=N --hop-skip --check-state=sleeping|live|restored|save [--save-dir=NAME]
##   godot --headless --path . -s res://tools/claude/check_vd_probe.gd -- --orbit --no-intro \
##     --save-dir=NAME --check-state=load --check-hub=N
## See check_vd_steps.gd for what is traced.


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/check_vd_steps.gd") as GDScript).new()
	steps.call("run", self)
