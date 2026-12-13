extends SceneTree
## VD33 (issue #98): a save in the middle of a Recycler cycle, three slots taken, a fourth bale on the belt.
## Boots the game, then hands over to vd33_steps.gd (a -s script cannot name autoloads).
## Run (headless): godot --headless --path . -s res://tools/claude/vd33_probe.gd -- --fresh --orbit --no-intro


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd33_steps.gd") as GDScript).new()
	steps.call("run", self)
