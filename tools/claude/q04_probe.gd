extends SceneTree
## Q04 (issue #98): frames of one Verdance base's existing restart (the wake at its landmark
## console) from the real play camera, before / during / after. Boots the game, then hands over to
## tools/claude/q04_steps.gd. Rendered; run one base at a time through tools/claude/q04_run.sh:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     -s res://tools/claude/q04_probe.gd -- --fresh --orbit --no-intro --orbit-hop=N --hop-skip \
##     --quality=0 --q04-out=/abs/dir [--q04-tod=0.62]


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/q04_steps.gd") as GDScript).new()
	steps.call("run", self)
