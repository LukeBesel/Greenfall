extends SceneTree
## V03 (issue #98): Tank Hill's reservoir gauge from the real play camera, in the real game. Boots the
## game and hands over to v03_steps.gd (a RefCounted loaded at runtime so it can name autoloads).
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##     --resolution 960x540 --fixed-fps 10 -s res://tools/claude/v02_probe.gd -- --fresh --orbit --no-intro \
##     --orbit-hop=3 --hop-skip --quality=0 --v03-shots=/abs/dir [--v03-from=apron|console] [--v03-dist=18] \
##     [--v03-at=1.2,4.5,8.3] [--v03-yaw=DEG]
## Reload: `-- --fresh --orbit --no-intro --orbit-hop=3 --hop-skip --save-dir=NAME --v03-save-mid` saves with
## the gauge half way and quits; `-- --orbit --no-intro --save-dir=NAME --v03-load` continues it (PASS: settled).
## Headless (no frames, the same steps and [v02] lines): drop xvfb-run and the rendering flags.


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/v03_steps.gd") as GDScript).new()
	steps.call("run", self)
