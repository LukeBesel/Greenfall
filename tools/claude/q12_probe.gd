extends SceneTree
## Q12 (issue #98): night legibility of each planet's starting yard, with and without Glim.
## This file only boots the game and hands over to q12_steps.gd (a -s script cannot name autoloads).
## Run (rendered, inside the render lock):
##   flock /tmp/gf-render.lock xvfb-run -a -s "-screen 0 1280x720x24" godot --path . \
##     --rendering-driver opengl3 --resolution 960x540 -s res://tools/claude/q12_probe.gd -- \
##     --fresh --orbit --no-intro --no-hud --quality=0 [--orbit-planet=ochre] --q12-out=/abs/prefix
##   --q12-list  (headless is fine): print the stations round the home pad and quit.
## Prints [q12] lines; tools/claude/q12_stats.py measures the frames from them.


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/q12_steps.gd") as GDScript).new()
	steps.call("run", self)
