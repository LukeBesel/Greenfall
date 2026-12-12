extends SceneTree
## VD29 (issue #98): a save made between a hex's cleanup and its first greenery, loaded (Continue)
## twice: the same hex greens once, with the same reward and feedback, and nothing repeats.
## Boots the game, then hands over to vd29_steps.gd. Driven by tools/claude/vd29_run.sh.
##   save: godot --headless --path . -s res://tools/claude/vd29_probe.gd -- --fresh --orbit --no-intro --save-dir=NAME --vd29=save
##   load: godot --headless --path . -s res://tools/claude/vd29_probe.gd -- --orbit --no-intro --save-dir=NAME --vd29=load [--vd29-save-after] [--vd29-watch=S]


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd29_steps.gd") as GDScript).new()
	steps.call("run", self)
