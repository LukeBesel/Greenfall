extends SceneTree
## V06 (issue #98): Crane Court's installed section from the real play camera, in the real game. Boots the
## game and hands over to v06_steps.gd (a RefCounted loaded at runtime so it can name autoloads).
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##     --resolution 960x540 --fixed-fps 10 -s res://tools/claude/v02_probe.gd -- --fresh --orbit --no-intro \
##     --orbit-hop=1 --hop-skip --quality=0 --v06-shots=/abs/dir [--v06-from=apron|console] [--v06-dist=18] \
##     [--v06-at=1.2,4.5,8.3] [--v06-yaw=DEG]
## Reload: `-- --fresh --orbit --no-intro --orbit-hop=1 --hop-skip --save-dir=NAME --v06-save-mid` saves with
## the unit half jacked and quits; `-- --orbit --no-intro --save-dir=NAME --v06-load` continues it (PASS: settled).
## Headless (no frames, the same steps and [v02] lines): drop xvfb-run and the rendering flags.


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/v06_steps.gd") as GDScript).new()
	steps.call("run", self)
