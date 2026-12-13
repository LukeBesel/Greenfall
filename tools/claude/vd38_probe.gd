extends SceneTree
## VD38 (issue #98): the feeder's route counter and sale / recycle counts through a full belt, refusals and a route change just before Continue.
## Boots the game, then hands over to vd38_steps.gd (a -s script cannot name autoloads).
## Run (headless): godot --headless --path . -s res://tools/claude/vd38_probe.gd -- --fresh --orbit --no-intro


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/vd38_steps.gd") as GDScript).new()
	steps.call("run", self)
